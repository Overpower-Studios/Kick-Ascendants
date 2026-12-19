--!strict
-- Haken (T-007, GDD "Manoever je Zustand" und "Schwung-Modell & Balance"): kurzer, sehr schneller Ausweich-Dash (Taste Q, Aktion
-- "Dash"). Clientseitig wie das ganze Movement; eine Server-Pruefung kommt mit T-012 (siehe Task, Notizen). Unverwundbarkeit und
-- Konter-Haken gehoeren zum Kampf-Feature und sind hier nicht gebaut (Werte stehen ungenutzt in FlightConfig.Dash).
--
-- Der Start ist ein als Impuls markierter Sprung auf das Haken-Tempo, das Ende weich ueber die eigene Rate Dash.EndDecel (in allen
-- Zustaenden gleich):
--   * Flug:      Tempo Dash.Speed in Richtung der Bewegungseingabe (3D, kamerarelativ, inkl. Steigen/Sinken), ohne Eingabe nach hinten
--                (von der Kamera weg). FlightController.SetSpeedOverride mit endRate = Dash.EndDecel und endExcess = gehaltener Schwung
--                x (1 - Dash.ExcessLoss); der Auslauf kehrt in die vorherige Schwung-Richtung zurueck (endOptions.direction), nie
--                darueber. Ohne Schwung laeuft er auf das Eingabeziel aus.
--   * Bodengang: nur waagrecht (Steigen-Eingabe wird ignoriert), Tempo Dash.GroundSpeed ueber GroundMovement.SetImpulse (Abbau mit
--                Dash.EndDecel auf Walk.Speed); der Zustand bleibt Ground.
--   * Segelabstieg: wie Bodengang waagrecht, die aktuelle Sinkrate bleibt (Gesamttempo hoechstens Momentum.AbsoluteMaxSpeed); der
--                Zustand bleibt Descent. Der Segel-Provider deckelt waehrenddessen sein Sturz-Ziel (FlightController.GetDashHeldSpeed).
-- Schwung-Grenzen: Haken baut nie Schwung auf (gehaltener Schwung wird OHNE Haken-Anteil gelesen, FlightController.GetHeldMomentum),
-- kostet Dash.ExcessLoss davon, ein Zustandswechsel oder eine Landung waehrend Haken/Auslauf uebernimmt nie das Haken-Tempo als Schwung
-- (Merker in Boost.NoteDashAir/NoteDashGround), Gesamtklemme Momentum.AbsoluteMaxSpeed gilt immer. Ein Haken ersetzt einen laufenden
-- Schub (IsBoosting false). Kein Haken bei gehaltener/laufender Vollbremsung (Flug) und waehrend einer Kehre.
--
-- Zustand fuer andere Systeme (nur lokal, am LocalPlayer; Namen aus FlightConfig.Attributes):
--   IsDashing (true waehrend des Stosses, Dash.Duration), LastDashTime (workspace:GetServerTimeNow() des letzten Haken-Starts;
--   fuer den Konter-Haken des Kampf-Features).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local Boost = require(script.Parent.Boost)
local BrakeAndTurn = require(script.Parent.BrakeAndTurn)
local FlightController = require(script.Parent.FlightController)
local FlightDebugOverlay = require(script.Parent.FlightDebugOverlay)
local FlightInput = require(script.Parent.FlightInput)
local GroundMovement = require(script.Parent.GroundMovement)
local MovementState = require(script.Parent.MovementState)

-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3
local MOVING_SPEED = 1 -- Studs/s; darunter gilt der Spieler als stehend (Bezugsrichtung des Vorwaertsanteils = Kamera)

local Dash = {}

local player = Players.LocalPlayer

local alive = false -- true, solange eine Session (lebender Charakter) laeuft
local started = false
local lastDashAt = -math.huge -- os.clock() des letzten Haken-Starts (Abklingzeit ab dem Start)
local dashing = false
local dashEndsAt = 0
local dashState = "" -- Zustand, in dem der Haken gestartet wurde
local lastDirection = Vector3.zero -- gewaehlte Haken-Richtung (Welt, Einheitslaenge), vor setDashing(true) gesetzt (T-108)

local function horizontalUnit(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return flat.Unit
end

local function setDashing(value: boolean)
	dashing = value
	player:SetAttribute(FlightConfig.Attributes.IsDashing, value)
end

-- Skaliert den Vorwaertsanteil von `direction` (relativ zur Bezugsrichtung `reference`: Flug-/Bewegungsrichtung, ohne Bewegung die
-- Kamera) mit Dash.ForwardFactor und normiert neu (Ausweichmanoever, kein Tempo-Werkzeug). Rueckwaerts-Anteile bleiben. Nullvektor
-- bei reinem Vorwaerts (Eingabe nur W, `pureForward`: Seiten-/Vertikalanteil unter Dash.InputDeadzone, bzw. nichts uebrig): der Aufrufer nimmt dann "nach hinten" wie ohne Eingabe.
local function applyForwardFactor(direction: Vector3, reference: Vector3, pureForward: boolean): Vector3
	local factor = FlightConfig.Dash.ForwardFactor
	if reference == Vector3.zero then
		return direction
	end
	-- Nur W: Ein Rest quer zur Bezugsrichtung (Kamera zeigt etwas anders als die Flugrichtung) soll keinen Seiten-Haken ausloesen.
	if pureForward and factor <= 0 then
		return Vector3.zero
	end
	local forwardPart = direction:Dot(reference)
	if forwardPart <= 0 then
		return direction
	end
	local scaled = direction - reference * (forwardPart * (1 - factor))
	if scaled.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return scaled.Unit
end

-- Bezugsrichtung "vorwaerts": Richtung der Bewegung, ohne Bewegung (< MOVING_SPEED) die Kamerarichtung. `horizontalOnly`: waagrecht.
local function forwardReference(velocity: Vector3, camera: Camera, horizontalOnly: boolean): Vector3
	local moving = if horizontalOnly then Vector3.new(velocity.X, 0, velocity.Z) else velocity
	if moving.Magnitude >= MOVING_SPEED then
		return moving.Unit
	end
	local look = camera.CFrame.LookVector
	return if horizontalOnly then horizontalUnit(look) else look
end

-- Waagrechte Haken-Richtung (Bodengang, Segelabstieg): Eingabe kamerarelativ, Steigen/Sinken ignoriert, Diagonalen normiert,
-- Vorwaertsanteil mit Dash.ForwardFactor skaliert (`velocity` = aktuelles Tempo als Bezug); ohne Eingabe nach hinten (von der Kamera
-- weg). Nullvektor nur, wenn auch das nicht bestimmbar ist (Blick senkrecht, kein Charakter).
local function horizontalDirection(camera: Camera, velocity: Vector3): Vector3
	local move = FlightInput.GetMove()
	local forward = horizontalUnit(camera.CFrame.LookVector)
	local right = horizontalUnit(camera.CFrame.RightVector)
	local direction = right * move.X + forward * move.Z
	if direction.Magnitude >= DIRECTION_EPSILON then
		local deadzone = FlightConfig.Dash.InputDeadzone
		-- Relativ zur Auslenkung: Seitenanteil der normierten Planareingabe unter der Totzone (Stick leicht schraeg = kein "nur vorwaerts")
		local pureForward = move.Z > 0 and math.abs(move.X) < deadzone * Vector2.new(move.X, move.Z).Magnitude
		local scaled = applyForwardFactor(direction.Unit, forwardReference(velocity, camera, true), pureForward)
		if scaled ~= Vector3.zero then
			return scaled
		end
	end
	if forward ~= Vector3.zero then
		return -forward
	end
	-- Blick senkrecht nach oben/unten: "hinten" ist dann die Rueckseite des Charakters.
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return -horizontalUnit(root.CFrame.LookVector)
	end
	return Vector3.zero
end

-- Gehaltener Schwung nach dem Haken: Ueberschuss ohne Haken-/Schub-Anteil, um Dash.ExcessLoss gemindert (kein Aufbau, Ketten kosten).
local function storedAfterDash(): (number, Vector3)
	local held, heldDirection = FlightController.GetHeldMomentum()
	return held * (1 - FlightConfig.Dash.ExcessLoss), heldDirection
end

local function triggerFlight(): boolean
	local camera = workspace.CurrentCamera
	if camera == nil then
		return false
	end
	-- Vollbremsung hat Vorrang (T-006): sie verwirft jeden Override, der Haken wuerde Abklingzeit/Energie ohne Wirkung kosten.
	if FlightController.IsBraking() or FlightInput.IsActionDown("Brake") then
		return false
	end
	local config = FlightConfig.Dash
	local direction = FlightController.GetInputDirection()
	if direction ~= Vector3.zero then
		local move = FlightInput.GetMove()
		local deadzone = FlightConfig.Dash.InputDeadzone
		-- Relativ zur Auslenkung (normierte Richtung): Seiten- und Vertikalanteil unter der Totzone
		local pureForward = move.Z > 0
			and math.abs(move.X) < deadzone * move.Magnitude
			and math.abs(move.Y) < deadzone * move.Magnitude
		direction = applyForwardFactor(direction, forwardReference(FlightController.GetVelocity(), camera, false), pureForward)
	end
	if direction == Vector3.zero then
		direction = -camera.CFrame.LookVector
	end
	local stored, heldDirection = storedAfterDash()
	if heldDirection == Vector3.zero then
		heldDirection = direction
	end
	-- Tempo ohne Haken (fuer den Sturz-Deckel des Segel-Providers nach einem Zustandswechsel waehrend des Hakens).
	local heldSpeed = math.min(FlightController.GetSpeed(), FlightConfig.Move.BaseSpeed + stored)
	local rate = config.EndDecel
	local ok = FlightController.SetSpeedOverride(
		config.Speed,
		config.Duration,
		direction,
		rate,
		stored,
		{ direction = heldDirection, keepRate = true, heldSpeed = heldSpeed }
	)
	if ok then
		lastDirection = direction.Unit
		Boost.NoteDashAir(stored, config.Duration + config.Speed / rate)
	end
	return ok
end

local function triggerGround(): boolean
	local camera = workspace.CurrentCamera
	-- Sitzen, Klettern, Ragdoll: GroundMovement verwirft den Impuls sofort, also kein Haken (keine Kosten, keine Abklingzeit).
	if camera == nil or not GroundMovement.CanImpulse() then
		return false
	end
	local config = FlightConfig.Dash
	local direction = horizontalDirection(camera, GroundMovement.GetVelocity())
	if direction == Vector3.zero then
		return false
	end
	-- Nie langsamer als das aktuelle Tempo (z. B. nach einer Landung mit Schwung); Gesamtklemme in GroundMovement.
	local before = GroundMovement.GetVelocity().Magnitude
	local speed = math.max(config.GroundSpeed, before)
	local ok = GroundMovement.SetImpulse(speed, direction, config.Duration, config.EndDecel)
	if ok then
		lastDirection = direction.Unit
		Boost.NoteDashGround(before, config.Duration)
	end
	return ok
end

local function triggerDescent(): boolean
	local camera = workspace.CurrentCamera
	if camera == nil then
		return false
	end
	local config = FlightConfig.Dash
	local direction = horizontalDirection(camera, FlightController.GetVelocity())
	if direction == Vector3.zero then
		return false
	end
	-- Sinkrate bleibt; das Gesamttempo bleibt unter Momentum.AbsoluteMaxSpeed (im Sturz sonst darueber).
	local velocity = FlightController.GetVelocity()
	local sink = velocity.Y
	local limit = FlightConfig.Momentum.AbsoluteMaxSpeed
	local capped = math.sqrt(math.max(limit * limit - sink * sink, 0))
	local dashVelocity = direction * math.min(config.GroundSpeed, capped) + Vector3.yAxis * sink
	local stored, heldDirection = storedAfterDash()
	if heldDirection == Vector3.zero then
		heldDirection = direction
	end
	-- Tempo ohne Haken fuer den Sturz-Deckel des Segel-Providers: nie mehr als vorher und nie mehr als Grundtempo + gehaltener Schwung.
	local heldSpeed = math.min(velocity.Magnitude, FlightConfig.Move.BaseSpeed + stored)
	local rate = config.EndDecel
	local ok = FlightController.SetSpeedOverride(
		dashVelocity.Magnitude,
		config.Duration,
		dashVelocity.Unit,
		rate,
		stored,
		{ direction = heldDirection, keepRate = true, heldSpeed = heldSpeed }
	)
	if ok then
		lastDirection = dashVelocity.Unit
		Boost.NoteDashAir(stored, config.Duration + dashVelocity.Magnitude / rate)
	end
	return ok
end

-- Loest einen Haken aus (Taste, Debug). Gibt true zurueck, wenn er gestartet wurde. Ohne Charakter, in der Abklingzeit, bei zu wenig
-- Energie (Dash.EnergyCost), waehrend einer Kehre oder der Vollbremsung passiert nichts (keine Kosten, keine Abklingzeit).
function Dash.Trigger(): boolean
	if not alive then
		return false
	end
	local config = FlightConfig.Dash
	local now = os.clock()
	if now - lastDashAt < config.Cooldown then
		return false
	end
	if Boost.GetEnergy() < config.EnergyCost or BrakeAndTurn.IsTurning() then
		return false
	end
	local state = MovementState.Get()
	-- Kosten vorab reservieren (Ergebnis auswerten); scheitert der Start, werden sie erstattet.
	if not Boost.SpendEnergy(config.EnergyCost) then
		return false
	end
	local ok = if state == "Ground" then triggerGround() elseif state == "Descent" then triggerDescent() else triggerFlight()
	if not ok then
		Boost.RefundEnergy(config.EnergyCost)
		return false
	end
	lastDashAt = now
	dashState = state
	dashEndsAt = now + config.Duration
	setDashing(true)
	player:SetAttribute(FlightConfig.Attributes.LastDashTime, workspace:GetServerTimeNow())
	return true
end

-- Richtung des zuletzt gestarteten Hakens (Weltvektor, Einheitslaenge, auch am Boden); gueltig, sobald IsDashing true wird (T-108).
function Dash.GetLastDirection(): Vector3
	return lastDirection
end

function Dash.IsDashing(): boolean
	return dashing
end

-- Verbleibende Abklingzeit in Sekunden (0 = bereit). Nur zur Anzeige (Touch-Button, T-010).
function Dash.GetCooldownLeft(): number
	return math.max(FlightConfig.Dash.Cooldown - (os.clock() - lastDashAt), 0)
end

-- IsDashing endet mit der Dauer, einem Zustandswechsel oder - in allen Zustaenden - sobald der Stoss vorzeitig weg ist (Kehre, Bremse,
-- Schub, Landen; am Boden: Sitzen/Ragdoll verwerfen den Impuls).
local function step()
	if not dashing then
		return
	end
	local ended = os.clock() >= dashEndsAt or MovementState.Get() ~= dashState
	if not ended then
		local pushing = if dashState == "Ground" then GroundMovement.IsImpulseActive() else FlightController.IsSpeedOverrideActive()
		ended = not pushing
	end
	if ended then
		setDashing(false)
	end
end

local function onSession(active: boolean, _humanoid: Humanoid?, _root: BasePart?)
	alive = active
	lastDashAt = -math.huge
	setDashing(false)
end

-- Einmal starten (init.client, nach Boost.Start und BrakeAndTurn.Start und vor FlightController.Start, damit der Session-Rueckruf
-- die erste Session sieht).
function Dash.Start()
	if started then
		return
	end
	started = true
	player:SetAttribute(FlightConfig.Attributes.IsDashing, false)
	player:SetAttribute(FlightConfig.Attributes.LastDashTime, 0)
	FlightController.OnSession(onSession)
	MovementState.OnCorrection(function() -- Server-Korrektur (T-012): laufender Haken endet sofort (Abklingzeit bleibt)
		setDashing(false)
	end)
	FlightInput.OnActionPressed("Dash", function()
		Dash.Trigger()
	end)
	-- Ein Schub waehrend des Hakens ersetzt ihn (neuer Override): IsDashing endet.
	Boost.OnStarted(function()
		if dashing then
			setDashing(false)
		end
	end)
	RunService.Heartbeat:Connect(step)
	if FlightConfig.Debug.ShowOverlay then
		FlightDebugOverlay.AddExtraProvider(function(): string
			return string.format(
				"Haken: %s  Abkling. %.2f s",
				if dashing then "aktiv" else "bereit",
				math.max(FlightConfig.Dash.Cooldown - (os.clock() - lastDashAt), 0)
			)
		end)
	end
end

return Dash
