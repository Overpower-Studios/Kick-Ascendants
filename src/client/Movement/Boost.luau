--!strict
-- Schub und Schubenergie (T-004, GDD "Manoever je Zustand" und "Schwung-Modell & Balance"). Laeuft clientseitig
-- (Movement ist clientseitig); eine Server-Pruefung der Energie kommt mit T-012 (siehe Task, Notizen).
--
-- Schub = Stoss fester Dauer (Boost.Duration). Der Start ist ein als Impuls markierter Sprung auf das Schub-Tempo, das Ende
-- weich ueber die Rate des jeweiligen Zustands:
--   * Flug:     Tempo = min(max(Boost.Speed, gehaltener Schwung + Boost.MomentumBonus), MaxDiveSpeed + MomentumBonus), Richtung =
--               Bewegungseingabe (3D, kamerarelativ), ohne Eingabe Kamera-Blickrichtung. Ueber FlightController.SetSpeedOverride
--               MIT endRate (Move.BaseSpeed / Move.AccelTime, K5-Vertrag aus T-106) und endExcess = gehaltener Schwung (bei einer
--               Richtungsaenderung um Momentum.TurnExcessLossPerRad pro rad gemindert): danach zurueck auf den gespeicherten Schwung,
--               nie darueber. Der Verfall pausiert waehrend des Overrides.
--   * Bodengang: waagrechter Impuls (Boost.GroundSpeed) ueber GroundMovement.SetImpulse; Abbau mit Walk.OverspeedDecel.
--   * Segelabstieg: waagrechter Impuls, die aktuelle Sinkrate bleibt; Gesamttempo hoechstens MaxDiveSpeed + MomentumBonus
--               (kein Schub-Ueberschuss im Sturz). Ende: zurueck auf das Segel-Ziel mit Dive.RecoverRate.
-- Schwung-Grenzen: Schub baut nie Schwung auf (gehaltener Schwung wird OHNE den Schub-Anteil gelesen, siehe
-- FlightController.GetHeldMomentum), kein Schub waehrend eines Schubs, Gesamtklemme Momentum.AbsoluteMaxSpeed gilt immer.
-- Ein Zustandswechsel beendet den Schub; er laeuft stetig auf den gespeicherten Schwung aus (nie als Schub-Tempo uebernommen).
--
-- Zustand fuer andere Systeme (nur lokal, am LocalPlayer; Namen aus FlightConfig.Attributes):
--   BoostEnergy (0..Boost.MaxEnergy), IsBoosting (true genau waehrend des Stosses). HUD (T-005) und Effekte (T-013) lesen nur diese.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightController = require(script.Parent.FlightController)
local FlightDebugOverlay = require(script.Parent.FlightDebugOverlay)
local FlightInput = require(script.Parent.FlightInput)
local GroundMovement = require(script.Parent.GroundMovement)
local MovementState = require(script.Parent.MovementState)

-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3

local Boost = {}

local player = Players.LocalPlayer

local energy = FlightConfig.Boost.MaxEnergy
local alive = false -- true, solange eine Session (lebender Charakter) laeuft
local boosting = false
local boostEndsAt = 0
local lastEndedAt = -math.huge -- os.clock() des letzten Schub-Endes; Regeneration startet RegenDelay danach
local started = false
local startedCallbacks: { () -> () } = {}

local function horizontalUnit(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return flat.Unit
end

-- Zuletzt am LocalPlayer veroeffentlichter Wert. Die Regeneration veroeffentlicht nur Aenderungen ab Boost.AttributeStep (statt
-- jeden Frame); Kosten, Auffuellen, Respawn sowie Leer und Voll sofort.
local publishedEnergy = FlightConfig.Boost.MaxEnergy

local function setEnergy(value: number, throttled: boolean?)
	local config = FlightConfig.Boost
	energy = math.clamp(value, 0, config.MaxEnergy)
	if throttled and energy > 0 and energy < config.MaxEnergy and math.abs(energy - publishedEnergy) < config.AttributeStep then
		return
	end
	publishedEnergy = energy
	player:SetAttribute(FlightConfig.Attributes.BoostEnergy, energy)
end

local function setBoosting(value: boolean)
	boosting = value
	player:SetAttribute(FlightConfig.Attributes.IsBoosting, value)
end

local function endBoost(endedAt: number)
	if not boosting then
		return
	end
	setBoosting(false)
	lastEndedAt = endedAt
end

-- Hoechsttempo eines Flug-/Segel-Schubs: Sturz-Hoechsttempo + Bonus (GDD: "hoechstens 115"), nie unter Boost.Speed.
local function maxBoostSpeed(): number
	return math.max(FlightConfig.Boost.Speed, FlightConfig.Momentum.MaxDiveSpeed + FlightConfig.Boost.MomentumBonus)
end

local function triggerFlight(): boolean
	local camera = workspace.CurrentCamera
	if camera == nil then
		return false
	end
	local config = FlightConfig.Boost
	local base = FlightConfig.Move.BaseSpeed
	local held, heldDirection = FlightController.GetHeldMomentum()
	local direction = FlightController.GetInputDirection()
	if direction == Vector3.zero then
		direction = camera.CFrame.LookVector
	end
	-- Richtungsaenderung kostet Schwung wie eine Kurve (sonst waere Schub eine kostenlose Kehrtwende mit vollem Schwung).
	local stored = held
	if held > 0 and heldDirection ~= Vector3.zero then
		local angle = math.acos(math.clamp(heldDirection:Dot(direction), -1, 1))
		stored = held * math.exp(-FlightConfig.Momentum.TurnExcessLossPerRad * angle)
	end
	-- Tempo mit dem (kurvengeminderten) gespeicherten Schwung, konsistent zur Rueckkehr.
	local speed = math.min(math.max(config.Speed, base + stored + config.MomentumBonus), maxBoostSpeed())
	return FlightController.SetSpeedOverride(speed, config.Duration, direction, base / FlightConfig.Move.AccelTime, stored)
end

local function triggerGround(): boolean
	local camera = workspace.CurrentCamera
	-- Sitzen, Klettern, Ragdoll: GroundMovement verwirft den Impuls sofort, also kein Schub (keine Kosten, kein IsBoosting).
	if camera == nil or not GroundMovement.CanImpulse() then
		return false
	end
	local move = FlightInput.GetMove()
	local forward = horizontalUnit(camera.CFrame.LookVector)
	local right = horizontalUnit(camera.CFrame.RightVector)
	local direction = right * move.X + forward * move.Z
	if direction.Magnitude < DIRECTION_EPSILON then
		direction = forward -- ohne Eingabe: horizontale Kamerarichtung (bei senkrechtem Blick Nullvektor -> GroundMovement waehlt selbst)
	end
	-- Nie langsamer als das aktuelle Tempo (z. B. nach einer Landung mit Schwung); Gesamtklemme in GroundMovement.
	local speed = math.max(FlightConfig.Boost.GroundSpeed, GroundMovement.GetVelocity().Magnitude)
	return GroundMovement.SetImpulse(speed, if direction == Vector3.zero then nil else direction, FlightConfig.Boost.Duration, nil)
end

local function triggerDescent(): boolean
	local camera = workspace.CurrentCamera
	if camera == nil then
		return false
	end
	local config = FlightConfig.Boost
	local velocity = FlightController.GetVelocity()
	-- Richtung wie der Segel-Provider: Kamera-Vorwaerts plus seitlicher Versatz durch A/D (W/S aendern sie nicht).
	local forward = horizontalUnit(camera.CFrame.LookVector)
	local right = horizontalUnit(camera.CFrame.RightVector)
	local direction = forward + right * FlightInput.GetMove().X
	if direction.Magnitude < DIRECTION_EPSILON then
		direction = horizontalUnit(velocity)
	end
	if direction.Magnitude < DIRECTION_EPSILON then
		return false
	end
	direction = direction.Unit
	-- Sinkrate bleibt. Das Gesamttempo bleibt unter MaxDiveSpeed + MomentumBonus (im Sturz sonst > 100 durch Schub); nie
	-- langsamer als das aktuelle waagrechte Tempo.
	local sink = velocity.Y
	local limit = maxBoostSpeed()
	local capped = math.sqrt(math.max(limit * limit - sink * sink, 0))
	local current = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local horizontalSpeed = math.max(math.min(config.GroundSpeed, capped), current)
	local boosted = direction * horizontalSpeed + Vector3.yAxis * sink
	-- Gespeicherter Schwung = Ueberschuss VOR dem Stoss: beim Ausklinken mitten im Schub gilt nur er (nicht das Schub-Tempo).
	local held = FlightController.GetHeldMomentum()
	return FlightController.SetSpeedOverride(boosted.Magnitude, config.Duration, boosted.Unit, FlightConfig.Dive.RecoverRate, held)
end

-- Loest einen Schub aus (Taste, Debug). Gibt true zurueck, wenn er gestartet wurde. Ohne Charakter, waehrend eines Schubs
-- oder bei zu wenig Energie passiert nichts (kein Teil-Schub, keine Kosten).
function Boost.Trigger(): boolean
	local config = FlightConfig.Boost
	if not alive or boosting or energy < config.Cost then
		return false
	end
	local state = MovementState.Get()
	local ok = if state == "Ground" then triggerGround() elseif state == "Descent" then triggerDescent() else triggerFlight()
	if not ok then
		return false
	end
	setEnergy(energy - config.Cost)
	setBoosting(true)
	boostEndsAt = os.clock() + config.Duration
	for _, callback in table.clone(startedCallbacks) do
		task.spawn(callback)
	end
	return true
end

-- Rueckruf bei jedem gestarteten Schub (Debug-Messung). Gibt eine Funktion zurueck, die ihn entfernt.
function Boost.OnStarted(callback: () -> ()): () -> ()
	table.insert(startedCallbacks, callback)
	return function()
		local index = table.find(startedCallbacks, callback)
		if index then
			table.remove(startedCallbacks, index)
		end
	end
end

function Boost.GetEnergy(): number
	return energy
end

function Boost.IsBoosting(): boolean
	return boosting
end

-- Nur Debug (FlightConfig.Debug.ShowOverlay): Energie voll auffuellen.
function Boost.DebugRefill()
	if FlightConfig.Debug.ShowOverlay then
		setEnergy(FlightConfig.Boost.MaxEnergy)
	end
end

local function step(dt: number)
	if not alive then
		return
	end
	local config = FlightConfig.Boost
	local now = os.clock()
	if boosting and now >= boostEndsAt then
		endBoost(boostEndsAt)
	end
	-- Regeneration erst RegenDelay nach dem Ende des letzten Schubs.
	if not boosting and energy < config.MaxEnergy and now - lastEndedAt >= config.RegenDelay then
		setEnergy(energy + config.RegenPerSecond * dt, true)
	end
end

local function onSession(active: boolean, _humanoid: Humanoid?, _root: BasePart?)
	alive = active
	lastEndedAt = -math.huge
	setBoosting(false)
	-- Respawn: Energie wieder voll; ohne Charakter bleibt der Wert fuer die Anzeige unveraendert.
	if active then
		setEnergy(FlightConfig.Boost.MaxEnergy)
	end
end

-- Zustandswechsel (Doppeltipp, Ausklinken, Aufsetzen, Auffangen) beendet den Schub.
-- Der laufende Schub (oder sein Auslauf) wird NICHT abgeschnitten und nicht als Ueberschuss uebernommen: er laeuft stetig auf
-- den gespeicherten Schwung aus, mit der Schub-Rate des NEUEN Zustands (Flug 171, Segelabstieg Dive.RecoverRate). Danach gelten
-- die normalen Regeln des neuen Zustands (Blend/Ausklinken). Gleiches Verhalten, ob der Stoss noch laeuft oder gerade endete.
local function onStateChanged(newState: string, _oldState: string)
	local rate: number? = nil
	if newState == "Flight" then
		rate = FlightConfig.Move.BaseSpeed / FlightConfig.Move.AccelTime
	elseif newState == "Descent" then
		rate = FlightConfig.Dive.RecoverRate
	end
	if rate then
		FlightController.RetargetBoostExit(rate)
	end
	endBoost(os.clock())
end

-- Einmal starten (init.client, nach MovementState.Start und vor FlightController.Start, damit der Session-Rueckruf die erste
-- Session sieht).
function Boost.Start()
	if started then
		return
	end
	started = true
	player:SetAttribute(FlightConfig.Attributes.BoostEnergy, energy)
	player:SetAttribute(FlightConfig.Attributes.IsBoosting, false)
	FlightController.OnSession(onSession)
	MovementState.OnChanged(onStateChanged)
	FlightInput.OnActionPressed("Boost", function()
		Boost.Trigger()
	end)
	RunService.Heartbeat:Connect(step)
	if FlightConfig.Debug.ShowOverlay then
		FlightDebugOverlay.AddExtraProvider(function(): string
			return string.format(
				"Schub: Energie %.1f/%.0f  aktiv: %s",
				energy,
				FlightConfig.Boost.MaxEnergy,
				if boosting then "ja" else "nein"
			)
		end)
	end
end

return Boost
