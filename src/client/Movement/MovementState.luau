--!strict
-- Bewegungszustand (T-101): einzige Zustandsquelle fuer Movement/Combat/UI. Zustaende (Code-IDs):
--   "Ground"  Bodengang: Humanoid laeuft/springt (Eingabe ueber FlightInput.GetMove -> Humanoid:Move), Flug-Constraints aus.
--   "Flight"  Gleitflug (FlightController mit aktiven Constraints).
--   "Descent" Segelabstieg (erst T-102; hier nur reserviert, Zustand wird in T-101 nie gesetzt).
--
-- Lesen:
--   MovementState.Get() -> State
--   MovementState.Is(state) -> boolean
--   MovementState.OnChanged(callback(newState, oldState)) -> disconnect   (synchron im Frame des Wechsels)
--   Attribut am LocalPlayer (nur lokal): FlightConfig.Attributes.MovementState = Code-ID
-- Schreiben (nur Zustands-Module, nie Combat/UI):
--   MovementState.RequestToggle()  -- Doppeltipp-Wirkung: Ground <-> Flight (Descent: T-102)
--
-- ZIEL-PROVIDER (Loesung fuer den einzelnen Provider-Slot des FlightController, gilt fuer T-102/T-105):
-- MovementState ist der EINZIGE Aufrufer von FlightController.SetTargetProvider. Es installiert einen Dispatcher, der
-- pro Frame den Provider des aktuellen Zustands aufruft. Zustands-Module registrieren sich mit
--   MovementState.RegisterStateProvider("Descent", provider)   (provider: FlightController.TargetProvider)
-- statt SetTargetProvider zu rufen. Pro Zustand genau ein Provider; Wechsel zwischen Zustaenden braucht keine
-- Provider-Umschaltung, der Dispatcher waehlt nach dem aktuellen Zustand. Der Abheb-Sprung (Hop) ist ein interner
-- Zusatz im Zustand Flight und wirkt vor dem Flight-Provider.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightController = require(script.Parent.FlightController)
local FlightInput = require(script.Parent.FlightInput)

local GROUND_MOVE_BINDING = "KickAscendantsGroundMove"
-- Nach der Flugkamera (Prioritaet Camera + 1), damit die Laufrichtung die Kamera dieses Frames nutzt.
local GROUND_MOVE_PRIORITY = Enum.RenderPriority.Camera.Value + 2
-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3

export type State = "Ground" | "Flight" | "Descent"
type ChangedCallback = (newState: State, oldState: State) -> ()

local MovementState = {}

local player = Players.LocalPlayer

local state: State = FlightConfig.States.StartState
local changedCallbacks: { ChangedCallback } = {}
local stateProviders: { [string]: FlightController.TargetProvider } = {}
local currentHumanoid: Humanoid? = nil
local currentRoot: BasePart? = nil
local started = false

-- Abheb-Sprung: zusaetzlicher Aufwaertsanteil auf dem Flug-Ziel, bis HopHeight erreicht ist (oder HopDuration um).
local hop: { startedAt: number, risen: number, speed: number }? = nil

local function horizontal(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return flat.Unit
end

local function setState(newState: State)
	local old = state
	state = newState
	player:SetAttribute(FlightConfig.Attributes.MovementState, newState)
	if old == newState then
		return
	end
	for _, callback in table.clone(changedCallbacks) do
		local ok, err = pcall(callback, newState, old)
		if not ok then
			warn("MovementState: OnChanged-Rueckruf hat einen Fehler geworfen: " .. tostring(err))
		end
	end
end

-- Abheb-Provider: ergaenzt das Eingabe-Ziel um den Aufwaertsanteil. Der Anstieg endet, sobald die bisherige Hoehe
-- plus der noch folgende Auslauf (lineare Rampe des Controllers vom Hop-Tempo auf das Eingabe-Ziel) HopHeight
-- erreicht. Ohne diese Rechnung wuerde der Auslauf den Sprung deutlich ueber HopHeight treiben.
-- Vertikale Eingabe (gehaltener zweiter Tipp) ist per FlightInput.SuppressAscendUntilRelease ausgeblendet, daher
-- ist ty = 0 bzw. nur Sinken; Hoehe und Dauer sind unabhaengig davon, wie lange der zweite Tipp gehalten wird.
local function hopSpec(dt: number, inputTarget: Vector3, inputMaxRate: number): FlightController.TargetSpec?
	local current = hop
	if current == nil then
		return nil
	end
	local velocity = FlightController.GetVelocity()
	local config = FlightConfig.Takeoff
	local overBase = velocity.Y - inputTarget.Y -- Aufwaertsanteil ueber dem, was die Eingabe ohnehin liefert
	current.risen += math.max(overBase, 0) * dt
	local rampTime = (inputTarget - velocity).Magnitude / inputMaxRate
	local tail = math.max(overBase, 0) / 2 * rampTime
	if current.risen + tail >= config.HopHeight or os.clock() - current.startedAt >= config.HopDuration then
		hop = nil
		return nil
	end
	return {
		target = inputTarget + Vector3.yAxis * current.speed,
		maxRate = inputMaxRate,
	}
end

-- Dispatcher im einzigen Provider-Slot des FlightController.
local function dispatch(dt: number, inputTarget: Vector3, inputMaxRate: number): FlightController.TargetSpec?
	if state == "Ground" then
		return nil
	end
	if state == "Flight" and hop then
		return hopSpec(dt, inputTarget, inputMaxRate)
	end
	local provider = stateProviders[state]
	if provider then
		local ok, spec = pcall(provider, dt, inputTarget, inputMaxRate)
		if ok then
			return spec
		end
		-- Fehlerhaften Provider nur dieses Zustands entfernen (einmal warnen), andere bleiben unberuehrt.
		stateProviders[state] = nil
		warn("MovementState: Provider fuer Zustand " .. state .. " hat einen Fehler geworfen und wurde entfernt: " .. tostring(spec))
	end
	return nil
end

-- Bodengang: Eingabe -> kamerarelative, horizontale Richtung -> Humanoid:Move. Einzeltipp/Halten Leertaste = Sprung.
local function groundStep()
	local humanoid = currentHumanoid
	local camera = workspace.CurrentCamera
	if state ~= "Ground" or humanoid == nil or camera == nil or humanoid.Health <= 0 then
		return
	end
	local move = FlightInput.GetMove()
	local forward = horizontal(camera.CFrame.LookVector)
	local right = horizontal(camera.CFrame.RightVector)
	local direction = right * move.X + forward * move.Z
	if direction.Magnitude > 1 then
		direction = direction.Unit
	end
	humanoid:Move(direction, false)
	humanoid.Jump = FlightInput.IsActionDown("Ascend")
end

-- Roblox-Standardsteuerung (PlayerModule) abschalten; Laufen/Springen laufen ueber FlightInput. Wird bei jedem
-- Session-Start und bei Eingabegeraete-Wechsel wiederholt (Disable ist idempotent), weil die Controls sich dabei
-- wieder einschalten koennen.
local function disableDefaultControls()
	local playerScripts = player:WaitForChild("PlayerScripts")
	local module = playerScripts:WaitForChild("PlayerModule") :: ModuleScript
	local ok, result = pcall(function()
		local playerModule = require(module) :: any
		playerModule:GetControls():Disable()
	end)
	if not ok then
		warn("MovementState: Standard-Steuerung konnte nicht deaktiviert werden: " .. tostring(result))
	end
end

-- Zustand fuer einen frischen Charakter (Spawn/Respawn): States.StartState.
local function applyStartState()
	hop = nil
	local humanoid = currentHumanoid
	if humanoid then
		humanoid.WalkSpeed = FlightConfig.Walk.Speed
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = FlightConfig.Walk.JumpHeight
	end
	local start: State = FlightConfig.States.StartState
	FlightController.SetActive(start ~= "Ground", start, if start == "Ground" then nil else Vector3.zero)
	setState(start)
end

local function onSession(active: boolean, humanoid: Humanoid?, root: BasePart?)
	hop = nil
	if active then
		currentHumanoid = humanoid
		currentRoot = root
		task.spawn(disableDefaultControls)
		applyStartState()
	else
		currentHumanoid = nil
		currentRoot = nil
		-- Tod/Entfernen: Zustand (und Attribut) zurueck auf den Startzustand, nicht im alten Zustand haengen lassen.
		setState(FlightConfig.States.StartState)
	end
end

local function takeoff()
	local root = currentRoot
	if root == nil then
		return
	end
	local config = FlightConfig.Takeoff
	-- Schwung bleibt: waagrechte Ist-Geschwindigkeit + als Impuls markierter Aufwaertsanteil.
	local actual = root.AssemblyLinearVelocity
	local hopSpeed = config.HopHeight / config.HopDuration
	local initial = Vector3.new(actual.X, 0, actual.Z) + Vector3.yAxis * hopSpeed
	hop = { startedAt = os.clock(), risen = 0, speed = hopSpeed }
	if not FlightController.SetActive(true, "Flight", initial) then
		hop = nil
		return
	end
	-- Der noch gehaltene zweite Tipp zaehlt nicht als Steigen (sonst +45 Studs/s im Hop), erst nach dem Loslassen.
	FlightInput.SuppressAscendUntilRelease()
	setState("Flight")
end

local function land()
	-- T-101 vorlaeufig: Flug aus, normale Schwerkraft. T-102 ersetzt das in grosser Hoehe durch den Segelabstieg.
	hop = nil
	FlightInput.SuppressAscendUntilRelease() -- gehaltener zweiter Tipp loest keinen Sprung aus
	if FlightController.SetActive(false, "Ground") then
		setState("Ground")
	end
end

-- Doppeltipp-Wirkung. Ohne lebenden Charakter / Session wirkungslos.
function MovementState.RequestToggle()
	local humanoid = currentHumanoid
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end
	if state == "Ground" then
		takeoff()
	elseif state == "Flight" then
		land()
	end
end

function MovementState.Get(): State
	return state
end

function MovementState.Is(query: State): boolean
	return state == query
end

-- Rueckruf bei jedem Wechsel (neu, alt). Laeuft synchron im Frame des Wechsels. Gibt eine Funktion zurueck,
-- die den Rueckruf entfernt.
function MovementState.OnChanged(callback: ChangedCallback): () -> ()
	table.insert(changedCallbacks, callback)
	return function()
		local index = table.find(changedCallbacks, callback)
		if index then
			table.remove(changedCallbacks, index)
		end
	end
end

-- Registriert den Ziel-Provider eines Zustands (siehe Kopfkommentar). Ersetzt einen vorhandenen Provider desselben Zustands.
function MovementState.RegisterStateProvider(forState: State, provider: FlightController.TargetProvider)
	stateProviders[forState] = provider
end

function MovementState.Start()
	if started then
		return
	end
	started = true
	player:SetAttribute(FlightConfig.Attributes.MovementState, state)
	FlightInput.Start()
	FlightController.SetTargetProvider(dispatch)
	FlightController.OnSession(onSession)
	FlightInput.OnToggleFlight(MovementState.RequestToggle)
	RunService:BindToRenderStep(GROUND_MOVE_BINDING, GROUND_MOVE_PRIORITY, groundStep)
	task.spawn(disableDefaultControls)
	UserInputService.LastInputTypeChanged:Connect(function()
		task.spawn(disableDefaultControls)
	end)
end

return MovementState
