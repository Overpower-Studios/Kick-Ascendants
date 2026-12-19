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
local SpeedScale = require(script.Parent.SpeedScale)
local GroundMovement = require(script.Parent.GroundMovement)
local MovementState = require(script.Parent.MovementState)

-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3
local CARRY_SPEED_EPSILON = 1 -- Studs/s; Toleranz, ab der waagrechtes Tempo noch Schub-Anteil enthaelt

local Boost = {}

local player = Players.LocalPlayer

local energy = FlightConfig.Boost.MaxEnergy
local alive = false -- true, solange eine Session (lebender Charakter) laeuft
local boosting = false
local boostEndsAt = 0
local lastEndedAt = -math.huge -- os.clock() des letzten Schub-Endes; Regeneration startet RegenDelay danach
local lastEndedBeforeSpend = -math.huge -- lastEndedAt vor dem letzten SpendEnergy (RefundEnergy stellt es wieder her)
local started = false
local startedCallbacks: { () -> () } = {}

-- Schub-Anteil im Tempo ueber Zustandswechsel (R2-1): Das waagrechte Tempo am Boden gilt als "Schub-verunreinigt", solange es ueber
-- `limit` liegt (Boden-Schub: Tempo VOR dem Stoss, mindestens Walk.Speed; Landung aus einem Flug-/Segel-Schub: Grundtempo +
-- gespeicherter Schwung). Nur ein Wechsel Boden -> Flug/Segelabstieg mit verunreinigtem Tempo startet einen Schub-Auslauf.
-- fast (Haken, T-007): Das Bodentempo stammt (auch) von einem Haken; ein Abheben waehrend des Auslaufs nutzt dann mindestens die
-- Haken-Auslauf-Rate Dash.EndDecel statt der (langsameren) Schub-Rate des Luft-Zustands.
local carry: { limit: number, fast: boolean }? = nil
local carryHoldUntil = -math.huge -- os.clock(); bis dahin loest step() das carry nicht (Haken-Impuls laeuft, Ist-Tempo hinkt einen Frame)
local lastStored = 0 -- gespeicherter Schwung (Ueberschuss) des letzten Flug-/Segel-Schubs
local tailUntil = -math.huge -- os.clock(); bis dahin kann ein Flug-/Segel-Schub (Stoss + Auslauf) noch Tempo enthalten
local dashTailUntil = -math.huge -- os.clock(); bis dahin laeuft ein Luft-Haken (Stoss + Auslauf, T-007): eine Landung begrenzt dann das Bodentempo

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
	local scale = SpeedScale.Get()
	return math.max(FlightConfig.Boost.Speed * scale, SpeedScale.MaxDiveSpeed() + FlightConfig.Boost.MomentumBonus * scale)
end

local function triggerFlight(): boolean
	local camera = workspace.CurrentCamera
	if camera == nil then
		return false
	end
	local config = FlightConfig.Boost
	local base = SpeedScale.BaseSpeed()
	local scale = SpeedScale.Get()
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
	local speed = math.min(math.max(config.Speed * scale, base + stored + config.MomentumBonus * scale), maxBoostSpeed())
	local rate = base / FlightConfig.Move.AccelTime -- base skaliert: gleiche Rampenzeit
	local ok = FlightController.SetSpeedOverride(speed, config.Duration, direction, rate, stored)
	if ok then
		lastStored = stored
		tailUntil = os.clock() + config.Duration + speed / rate
	end
	return ok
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
	local before = GroundMovement.GetVelocity().Magnitude
	-- Haken-Tempo ist kein Schub-Tempo (T-007, M1): Waehrend eines Hakens bzw. seines Auslaufs (carry.fast) zaehlt hoechstens das Tempo
	-- vor dem Haken (carry.limit) als "aktuelles Tempo". Der Schub startet davon und haelt den T-004-Deckel ein.
	local dashCarry = carry
	if dashCarry ~= nil and dashCarry.fast then
		before = math.min(before, dashCarry.limit)
	end
	local speed = math.max(FlightConfig.Boost.GroundSpeed * SpeedScale.Get(), before)
	local ok = GroundMovement.SetImpulse(speed, if direction == Vector3.zero then nil else direction, FlightConfig.Boost.Duration, nil)
	-- Tempo vor dem Stoss merken (ein laufender Schub-Rest zaehlt nicht: dann bleibt die alte Grenze).
	if ok and carry == nil then
		carry = { limit = math.max(before, SpeedScale.WalkSpeed()), fast = false }
	end
	return ok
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
	-- Haken-Tempo ist kein Schub-Tempo (T-007, M1): Waehrend eines Hakens/Auslaufs gilt hoechstens das Tempo ohne Haken.
	current = math.min(current, FlightController.GetDashHeldSpeed() or math.huge)
	-- Der T-004-Deckel (MaxDiveSpeed + MomentumBonus gesamt) gilt unabhaengig vom Ist-Tempo.
	local horizontalSpeed = math.min(math.max(math.min(config.GroundSpeed * SpeedScale.Get(), capped), current), capped)
	local boosted = direction * horizontalSpeed + Vector3.yAxis * sink
	-- Gespeicherter Schwung = Ueberschuss VOR dem Stoss: beim Ausklinken mitten im Schub gilt nur er (nicht das Schub-Tempo).
	local held = FlightController.GetHeldMomentum()
	local rate = FlightConfig.Dive.RecoverRate
	local ok = FlightController.SetSpeedOverride(boosted.Magnitude, config.Duration, boosted.Unit, rate, held)
	if ok then
		lastStored = held
		tailUntil = os.clock() + config.Duration + boosted.Magnitude / rate
	end
	return ok
end

-- Loest einen Schub aus (Taste, Debug). Gibt true zurueck, wenn er gestartet wurde. Ohne Charakter, waehrend eines Schubs
-- oder bei zu wenig Energie passiert nichts (kein Teil-Schub, keine Kosten).
function Boost.Trigger(): boolean
	local config = FlightConfig.Boost
	if not alive or boosting or energy < config.Cost then
		return false
	end
	local state = MovementState.Get()
	-- Waehrend der Vollbremsung (T-006, nur im Flug) startet kein Schub: er wuerde sofort abgebrochen, aber Energie kosten.
	if state == "Flight" and (FlightController.IsBraking() or FlightInput.IsActionDown("Brake")) then
		return false
	end
	local ok = if state == "Ground" then triggerGround() elseif state == "Descent" then triggerDescent() else triggerFlight()
	if not ok then
		return false
	end
	dashTailUntil = -math.huge -- ein Schub ersetzt einen laufenden Haken
	setEnergy(energy - config.Cost)
	setBoosting(true)
	boostEndsAt = os.clock() + config.Duration
	for _, callback in table.clone(startedCallbacks) do
		task.spawn(callback)
	end
	return true
end

-- Bricht einen laufenden Schub ab (Vollbremsung, Kehre; T-006): IsBoosting wird false, die Regeneration startet nach RegenDelay.
-- Die Energiekosten bleiben verbraucht (kein Rueckerstatten). Das Tempo selbst raeumt der FlightController ab (SetBrake bzw.
-- TurnVelocity). `heldExcess`: noch gehaltener Schwung (Studs/s Ueberschuss, nach der Bremse bzw. Kehre); der gemerkte Schwung
-- (lastStored) wird nie GROESSER, nur auf min(lastStored, heldExcess) gesenkt. tailUntil bleibt: Das Tempo kann noch Schub-Anteil
-- enthalten, eine Landung setzt dann weiter die Grenze (carry) mit dem gesenkten Schwung. Ein X-Tipp hinterlaesst so nie mehr
-- Schwung als vor dem Schub (T-004). Ohne laufenden Schub nur die Senkung des Merkers.
function Boost.Cancel(heldExcess: number)
	endBoost(os.clock())
	lastStored = math.min(lastStored, math.max(heldExcess, 0))
end

-- Haken in der Luft (Flug, Segelabstieg; T-007): Der Haken ersetzt einen laufenden Schub (IsBoosting false, Energie nicht erstattet).
-- `stored` = gehaltener Schwung nach dem Haken (Ueberschuss ueber Move.BaseSpeed, um Dash.ExcessLoss gemindert), `tailSeconds` =
-- Stoss + Auslauf. Beides ersetzt die Merker des Schubs (lastStored/tailUntil): Eine Landung waehrend Haken oder Auslauf setzt so
-- die Grenze (carry) auf Grundtempo + stored, ein spaeteres Abheben uebernimmt das Haken-Tempo nie als Schwung.
function Boost.NoteDashAir(stored: number, tailSeconds: number)
	local now = os.clock()
	endBoost(now)
	lastStored = math.max(stored, 0)
	tailUntil = now + math.max(tailSeconds, 0)
	dashTailUntil = tailUntil
end

-- Haken am Boden (T-007): Wie triggerGround merkt sich das Boden-carry das Tempo VOR dem Stoss (`before`, mindestens Walk.Speed);
-- ein Abheben mit Haken-Tempo ueber dieser Grenze startet einen Auslauf (Haken-Tempo wird nie Schwung). `holdSeconds` = Stoss-Dauer:
-- solange laeuft das carry nicht aus (das Ist-Tempo hinkt dem Impuls einen Frame hinterher). Ersetzt einen Boden-Schub.
function Boost.NoteDashGround(before: number, holdSeconds: number)
	local now = os.clock()
	endBoost(now)
	local existing = carry
	if existing == nil then
		carry = { limit = math.max(before, SpeedScale.WalkSpeed()), fast = true }
	else
		existing.fast = true
	end
	carryHoldUntil = now + holdSeconds
end

-- Zieht Schubenergie fuer ein anderes Manoever (Haken, T-007) ab. false (nichts abgezogen), wenn weniger Energie da ist; Kosten 0
-- sind immer moeglich und aendern nichts. Die Regeneration startet RegenDelay nach dem Abzug.
function Boost.SpendEnergy(cost: number): boolean
	if cost <= 0 then
		return true
	end
	if not alive or energy < cost then
		return false
	end
	lastEndedBeforeSpend = lastEndedAt
	setEnergy(energy - cost)
	lastEndedAt = os.clock()
	return true
end

-- Erstattet reservierte Energie (Haken, T-007), wenn der Start nach dem Abzug scheitert. Nur bis MaxEnergy.
function Boost.RefundEnergy(cost: number)
	if cost > 0 then
		setEnergy(energy + cost)
		lastEndedAt = lastEndedBeforeSpend -- ein abgelehnter Haken verschiebt die Regeneration nicht (R2-5)
	end
end

-- Die Kehre (T-006) mindert den gemerkten Schwung des Schubs mit demselben Faktor wie den Ueberschuss im Controller (sonst
-- umginge Schub -> Kehre -> Landen -> Abheben die Kehre-Kosten ueber lastStored/carry). factor in [0, 1].
function Boost.ScaleStored(factor: number)
	lastStored *= math.clamp(factor, 0, 1)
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
	-- Boden: ist das Tempo wieder auf die Grenze abgebaut, enthaelt es keinen Schub-Anteil mehr.
	local pending = carry
	if pending and not boosting and now >= carryHoldUntil and MovementState.Is("Ground") then
		if GroundMovement.GetVelocity().Magnitude <= pending.limit + CARRY_SPEED_EPSILON then
			carry = nil
		end
	end
	-- Regeneration erst RegenDelay nach dem Ende des letzten Schubs.
	if not boosting and energy < config.MaxEnergy and now - lastEndedAt >= config.RegenDelay then
		setEnergy(energy + config.RegenPerSecond * dt, true)
	end
end

local function onSession(active: boolean, _humanoid: Humanoid?, _root: BasePart?)
	alive = active
	lastEndedAt = -math.huge
	carry = nil
	carryHoldUntil = -math.huge
	dashTailUntil = -math.huge
	lastStored = 0
	tailUntil = -math.huge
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
-- Boden <-> Luft (R2-1): Das uebernommene waagrechte Tempo kann noch Schub-Anteil enthalten:
--   * Boden -> Flug/Segelabstieg (Abheben, Auffangen) waehrend des Boden-Schubs oder seines Abbaus: Ein Schub-Auslauf
--     (StartBoostExit) fuehrt auf den Schwung VOR dem Stoss (waagrecht, ueber Walk.Speed hinaus nur ein vorhandener Landeschwung).
--     Ohne Schub-Anteil (Tempo <= Grenze) bleibt alles wie in T-101/T-102/T-105.
--   * Flug/Segelabstieg -> Boden (Landen) mit noch nicht abgebautem Schub: Die Grenze fuer ein spaeteres Abheben ist Grundtempo +
--     gespeicherter Schwung (carry), solange das Bodentempo darueber liegt.
local function onStateChanged(newState: string, oldState: string)
	local now = os.clock()
	local rate: number? = nil
	if newState == "Flight" then
		rate = SpeedScale.BaseSpeed() / FlightConfig.Move.AccelTime
	elseif newState == "Descent" then
		rate = FlightConfig.Dive.RecoverRate
	end
	if newState == "Ground" then
		if oldState ~= "Ground" and (boosting or now < tailUntil) then
			local landedFromDash = now < dashTailUntil
			local landingLimit = math.max(SpeedScale.BaseSpeed() + lastStored, SpeedScale.WalkSpeed())
			carry = { limit = landingLimit, fast = landedFromDash }
			-- Landen waehrend eines Luft-Hakens (T-007, M2/R2-1): Das Tempo bleibt (kein Sprung, F22) und baut ab hier stetig mit
			-- Dash.EndDecel ab, nicht mit Walk.OverspeedDecel (kein "Haken-Rutschen"). Ein Schub dort startet von carry.limit (M1).
			if landedFromDash then
				GroundMovement.SetExitRate(FlightConfig.Dash.EndDecel)
			end
		end
		tailUntil = -math.huge
		dashTailUntil = -math.huge
	elseif rate then
		local pendingCarry = carry
		if oldState == "Ground" then
			carry = nil
			if pendingCarry then
				local velocity = FlightController.GetVelocity()
				local horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
				if horizontalSpeed > pendingCarry.limit + CARRY_SPEED_EPSILON then
					local exitRate = if pendingCarry.fast then math.max(rate, FlightConfig.Dash.EndDecel) else rate
					FlightController.StartBoostExit(exitRate, math.max(pendingCarry.limit - SpeedScale.BaseSpeed(), 0))
				end
			end
		else
			FlightController.RetargetBoostExit(rate)
		end
	end
	endBoost(now)
end

-- Server-Korrektur/-Versetzung (T-012): laufender Schub, Auslauf und Schwung-Merker enden (Energie bleibt verbraucht).
local function onCorrection()
	carry = nil
	carryHoldUntil = -math.huge
	dashTailUntil = -math.huge
	tailUntil = -math.huge
	Boost.Cancel(0)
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
	MovementState.OnCorrection(onCorrection)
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
