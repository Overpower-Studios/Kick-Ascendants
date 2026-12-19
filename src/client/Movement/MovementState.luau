--!strict
-- Bewegungszustand (T-101): einzige Zustandsquelle fuer Movement/Combat/UI. Zustaende (Code-IDs):
--   "Ground"  Bodengang: Humanoid fuer Schwerkraft/Sprung/Boden, waagrechtes Tempo ueber GroundMovement (T-105), Flug-Constraints aus.
--   "Flight"  Gleitflug (FlightController mit aktiven Constraints).
--   "Descent" Segelabstieg (T-102, Modul Descent): Flug-Constraints aktiv, Provider gibt Segel-Ziel vor.
--
-- Lesen:
--   MovementState.Get() -> State
--   MovementState.Is(state) -> boolean
--   MovementState.OnChanged(callback(newState, oldState)) -> disconnect   (synchron im Frame des Wechsels)
--   Attribut am LocalPlayer (nur lokal): FlightConfig.Attributes.MovementState = Code-ID
-- Schreiben (nur Zustands-Module, nie Combat/UI):
--   MovementState.RequestToggle()  -- Doppeltipp-Wirkung: Ground -> Flight, Flight -> Ground oder (ab MinHeight) Descent; Descent: Ausklinken (mit Sperre)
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
local Remotes = require(Shared.Remotes)

local Descent = require(script.Parent.Descent)
local FlightController = require(script.Parent.FlightController)
local FlightDebugOverlay = require(script.Parent.FlightDebugOverlay)
local FlightInput = require(script.Parent.FlightInput)
local GroundMovement = require(script.Parent.GroundMovement)
local SpeedScale = require(script.Parent.SpeedScale)

local GROUND_MOVE_BINDING = "KickAscendantsGroundMove"
-- Sprung-Eingabe am Boden (T-105: Laufrichtung steuert GroundMovement).
local GROUND_MOVE_PRIORITY = Enum.RenderPriority.Camera.Value + 2

export type State = "Ground" | "Flight" | "Descent"
type ChangedCallback = (newState: State, oldState: State) -> ()

local MovementState = {}

local player = Players.LocalPlayer

local state: State = FlightConfig.States.StartState
local changedCallbacks: { ChangedCallback } = {}
local correctionCallbacks: { () -> () } = {} -- Server-Korrektur/Versetzung (T-012): Schub/Haken verwerfen ihre laufenden Zustaende
local stateProviders: { [string]: FlightController.TargetProvider } = {}
local currentHumanoid: Humanoid? = nil
local currentRoot: BasePart? = nil
local started = false

-- Abheb-Sprung: zusaetzlicher Aufwaertsanteil auf dem Flug-Ziel, bis HopHeight erreicht ist (oder HopDuration um).
local hop: { startedAt: number, risen: number, speed: number }? = nil
-- Bodenabstand (Fuesse) dieses Frames, nil = kein Boden in Reichweite oder kein Charakter (Anzeige + Entscheidungen).
local groundDistance: number? = nil

local function setState(newState: State)
	local old = state
	state = newState
	player:SetAttribute(FlightConfig.Attributes.MovementState, newState)
	-- Bodengang (T-105): GroundMovement uebernimmt das waagrechte Tempo; bei Eintritt die Ist-Geschwindigkeit, die
	-- SetActive(false) gerade gesetzt hat (Aufrufer rufen setState immer NACH SetActive).
	if newState == "Ground" then
		if not GroundMovement.IsActive() then
			GroundMovement.Enter(currentRoot, currentHumanoid)
		end
	elseif GroundMovement.IsActive() then
		GroundMovement.Exit()
	end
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
		-- T-106: Ohne Eingabe gleitet der Flug ab jetzt langsam aus (Move.CoastDecel). Der Rest des Sprungs soll aber wie
		-- vorher in rampTime auslaufen (T-101-Kriterien), daher Blend mit genau dieser Dauer. Der Blend wird im selben step()
		-- scharf. Nur ohne Eingabe: mit Eingabe gilt die normale Rampenrate (ein Blend wuerde W im Fenster schneller anfahren lassen).
		if rampTime > 0 and inputTarget == Vector3.zero then
			FlightController.BlendFromCurrent(rampTime)
		end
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

-- Bodengang: Einzeltipp/Halten Leertaste = Sprung. Das waagrechte Tempo (Eingabe, Traegheit, Ueberschuss) steuert
-- GroundMovement (T-105), nicht mehr Humanoid:Move aus diesem Modul.
local function groundStep()
	local humanoid = currentHumanoid
	if state ~= "Ground" or humanoid == nil or humanoid.Health <= 0 then
		return
	end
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

-- Geraeteklasse eines Eingabetyps: Maus und Tastatur teilen sich "Keyboard"; alles andere (Fokus, Accelerometer ...) nil.
local function deviceClass(inputType: Enum.UserInputType): string?
	if inputType == Enum.UserInputType.Keyboard or string.find(inputType.Name, "^Mouse") ~= nil then
		return "Keyboard"
	elseif inputType == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.find(inputType.Name, "^Gamepad") ~= nil then
		return "Gamepad"
	end
	return nil
end

-- Zustand fuer einen frischen Charakter (Spawn/Respawn): States.StartState.
local function applyStartState()
	hop = nil
	local humanoid = currentHumanoid
	if humanoid then
		humanoid.WalkSpeed = SpeedScale.WalkSpeed()
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = FlightConfig.Walk.JumpHeight
	end
	local start: State = FlightConfig.States.StartState
	FlightController.SetActive(start ~= "Ground", start, if start == "Ground" then nil else Vector3.zero)
	setState(start)
end

local function onSession(active: boolean, humanoid: Humanoid?, root: BasePart?)
	hop = nil
	groundDistance = nil
	Descent.Reset()
	GroundMovement.Reset()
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

-- Eintritt in den Segelabstieg. Schwung bleibt: aus dem Flug bleibt currentVelocity, aus dem Bodengang (Auffangen)
-- startet currentVelocity bei der Ist-Geschwindigkeit (Impuls-Markierung nur fuer diesen Start). Danach gleitet
-- BlendFromCurrent(BlendTime) im selben Frame auf die Segel-Werte (Nutzungsvertrag: Aufruf nach dem Zustandswechsel).
local function enterDescent(fromGround: boolean)
	local root = currentRoot
	if root == nil then
		return
	end
	hop = nil
	local initial = if fromGround then root.AssemblyLinearVelocity else nil
	if not FlightController.SetActive(true, "Descent", initial) then
		return
	end
	Descent.NotifyEntered()
	if not fromGround then
		FlightInput.SuppressAscendUntilRelease() -- gehaltener zweiter Tipp zaehlt nicht als neuer Druck
		-- Ein laufender Schub (Override) endet hier: currentVelocity ist bereits sein Tempo, es folgt der weiche Uebergang.
		FlightController.ClearSpeedOverride()
	end
	setState("Descent")
	FlightController.BlendFromCurrent(FlightConfig.Descent.BlendTime)
end

local function landOnGround()
	hop = nil
	FlightInput.SuppressAscendUntilRelease() -- gehaltener zweiter Tipp loest keinen Sprung aus
	if FlightController.SetActive(false, "Ground") then
		setState("Ground")
	end
end

-- Doppeltipp im Flug: knapp ueber dem Boden direkt landen, sonst Einklappen in den Segelabstieg (mit Schwung).
local function foldOrLand()
	local character = player.Character
	local humanoid = currentHumanoid
	local root = currentRoot
	if character == nil or humanoid == nil or root == nil then
		return
	end
	if Descent.IsHighEnough(Descent.GetGroundDistance(character, root, humanoid)) then
		enterDescent(false)
	else
		landOnGround()
	end
end

-- Ausklinken: Segelabstieg -> Flug. Geschwindigkeit bleibt (inkl. Abwaertsanteil), Uebergang ins Flug-Ziel ueber
-- BlendFromCurrent. Gesperrt fuer ExitLockTime nach dem Eintritt. Gibt true zurueck, wenn ausgeklinkt wurde.
local function tryExitDescent(): boolean
	if Descent.IsExitLocked() then
		if FlightConfig.Debug.ShowOverlay then
			print("[Segel] Ausklink-Tipp ignoriert (Sperrzeit nach Eintritt)")
		end
		return false
	end
	hop = nil
	-- Der Ausklink-Tipp ist noch gedrueckt, zaehlt aber nicht als Steigen (nur neue Druecke zaehlen, GDD): Blend startet ohne Steig-Anteil.
	FlightInput.SuppressAscendUntilRelease()
	if not FlightController.SetActive(true, "Flight") then
		return false
	end
	setState("Flight")
	FlightController.BlendFromCurrent(FlightConfig.Descent.ExitToFlightTime)
	return true
end

-- Aufsetzen: Segelabstieg -> Bodengang. Der Abwaertsanteil wird verworfen (kein Zurueckprallen); der waagrechte
-- Schwung uebernimmt GroundMovement (T-105, setState(Ground) ruft Enter).
local function landFromDescent()
	local velocity = FlightController.GetVelocity()
	FlightInput.SuppressAscendUntilRelease() -- ein noch gehaltener Druck loest keinen Sprung aus
	if FlightController.SetActive(false, "Ground", nil, Vector3.new(velocity.X, 0, velocity.Z)) then
		Descent.Reset()
		setState("Ground")
	end
end

-- Pro Frame: Bodenabstand, Aufsetzen (Descent) und Auffangen (Ground im freien Fall).
local function watchStep()
	local character = player.Character
	local humanoid = currentHumanoid
	local root = currentRoot
	if character == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
		groundDistance = nil
		return
	end
	local distance = Descent.GetGroundDistance(character, root, humanoid)
	groundDistance = distance
	if state == "Descent" then
		if Descent.IsGroundContact(distance, humanoid) then
			landFromDescent()
		end
	elseif
		state == "Ground"
		and FlightConfig.States.AutoCatchFall
		and humanoid:GetState() == Enum.HumanoidStateType.Freefall
		and Descent.IsHighEnough(distance)
	then
		enterDescent(true)
	end
end

-- Neuer Ascend-Druck (vor der Doppeltipp-Auswertung): im Segelabstieg ist er der Ausklink-Tipp und zaehlt nie fuer
-- den Doppeltipp (auch nicht, wenn er wegen der Sperre ignoriert wird).
local function onAscendPressed(): boolean
	if state ~= "Descent" then
		return false
	end
	tryExitDescent()
	return true
end

-- Server-Korrektur (T-012, Remote MovementCorrection): Position setzen, Tempo 0. "Teleport" (Server-Versetzung, z. B. Spawn,
-- Absturz-Ruecksetzung): zusaetzlich Zustand Ground, kein Schwung ueber die Versetzung. "Correction" (Verstoss): Zustand bleibt.
local function onCorrection(cframe: CFrame, reason: string)
	if typeof(cframe) ~= "CFrame" then
		return
	end
	hop = nil
	-- Laufender Schub/Haken (Merker, Auslauf, carry) endet mit der Korrektur, sonst wirkt ein Override danach weiter (Review K6).
	for _, callback in table.clone(correctionCallbacks) do
		task.spawn(callback)
	end
	if reason == "Teleport" then
		FlightInput.SuppressAscendUntilRelease()
		if not FlightController.SetActive(false, "Ground", nil, Vector3.zero) then
			return
		end
		Descent.Reset()
	end
	if not FlightController.ApplyCorrection(cframe) then
		return
	end
	if state == "Ground" or reason == "Teleport" then
		-- Bodengang neu aufsetzen: GroundMovement liest die (nun 0) Ist-Geschwindigkeit beim Eintritt.
		GroundMovement.Reset()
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
		foldOrLand()
	elseif state == "Descent" then
		tryExitDescent()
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

-- Rueckruf bei jeder Server-Korrektur/-Versetzung (MovementCorrection), vor dem Setzen der Position. Gibt eine Funktion zurueck,
-- die den Rueckruf entfernt.
function MovementState.OnCorrection(callback: () -> ()): () -> ()
	table.insert(correctionCallbacks, callback)
	return function()
		local index = table.find(correctionCallbacks, callback)
		if index then
			table.remove(correctionCallbacks, index)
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
	GroundMovement.Start()
	FlightController.SetTargetProvider(dispatch)
	MovementState.RegisterStateProvider("Descent", Descent.Provider)
	FlightController.OnSession(onSession)
	Remotes.MovementCorrection.OnClientEvent:Connect(onCorrection)
	FlightInput.OnAscendPressed(onAscendPressed)
	FlightInput.OnToggleFlight(MovementState.RequestToggle)
	RunService:BindToRenderStep(GROUND_MOVE_BINDING, GROUND_MOVE_PRIORITY, groundStep)
	RunService.Heartbeat:Connect(watchStep)
	if FlightConfig.Debug.ShowOverlay then
		FlightDebugOverlay.SetExtraProvider(function(): string
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			-- Soll-Tempo im Flug/Segeln; im Bodengang das Ist-Tempo des Charakters plus Soll (GroundMovement)
			local velocity = FlightController.GetVelocity()
			local groundLine = ""
			if state == "Ground" and root and root:IsA("BasePart") then
				velocity = root.AssemblyLinearVelocity
				groundLine = string.format("\nBoden-Soll: %.1f", GroundMovement.GetVelocity().Magnitude)
			end
			local horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
			local distance = groundDistance
			return string.format(
				"Horizontal: %.1f  Vertikal: %+.1f\nBodenabstand: %s%s",
				horizontalSpeed,
				velocity.Y,
				if distance then string.format("%.1f", distance) else "kein Boden",
				groundLine
			)
		end)
	end
	task.spawn(disableDefaultControls)
	-- Nur bei echtem Wechsel der Geraeteklasse (Tastatur/Gamepad/Touch), nicht bei Maus <-> Tastatur (Review R1).
	-- task.defer: laeuft nach dem eigenen Handler des ControlModule.
	local lastDeviceClass = deviceClass(UserInputService:GetLastInputType())
	UserInputService.LastInputTypeChanged:Connect(function(inputType: Enum.UserInputType)
		local class = deviceClass(inputType)
		if class == nil or class == lastDeviceClass then
			return
		end
		lastDeviceClass = class
		task.defer(disableDefaultControls)
	end)
end

return MovementState
