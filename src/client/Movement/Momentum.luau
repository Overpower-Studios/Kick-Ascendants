--!strict
-- Schwung-Modell (T-106, GDD "Schwung-Modell & Balance"): reine Rechenfunktionen auf Geschwindigkeitsvektoren, ohne
-- Zustand ausser den Debug-Werten des letzten Schritts. Der FlightController ruft sie in step() auf; Folge-Tasks
-- (T-103 Sturzflug, T-004 Schub, T-007 Haken, Kampf) nutzen GetExcess/ScaleExcess/ClampAbsolute ueber den Controller.
--
-- Begriffe: Ueberschuss = Tempo - Move.BaseSpeed (>= 0). "Ueberschuss-Regime" gilt, solange das Tempo ueber dem
-- Grundtempo liegt; darunter regelt weiter die Rampe des FlightController (T-002/T-104, Anfaenger-Komfort).

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local SpeedScale = require(script.Parent.SpeedScale)

-- Numerische Schwellen (keine Balancing-Werte)
local EXCESS_EPSILON = 1e-3 -- Studs/s; darunter gilt das Tempo als "nicht ueber Grundtempo"
local DIRECTION_EPSILON = 1e-4
local VERTICAL_AXIS_LIMIT = 0.9 -- |Y| darueber: Hilfsachse X statt Y fuer die Drehung um 180 Grad

local Momentum = {}

-- Werte des letzten Schritts (Debug-Overlay/-Log). Raten in Studs/s bzw. Studs/s^2.
export type Stats = {
	excess: number, -- Ueberschuss nach dem Schritt (Studs/s)
	decay: number, -- angewandte Verfallsrate (Studs/s^2), 0 ohne Verfall
	heightRate: number, -- Hoehe <-> Tempo (Studs/s^2): + = Tempo-Gewinn durch Sinken, - = Verlust durch Steigen
	turnLossRate: number, -- Ueberschuss, der in diesem Schritt durch die Kurve verloren ging, pro s (Studs/s)
	turnRate: number, -- Drehgeschwindigkeit der Flugrichtung in diesem Schritt (rad/s)
}

local stats: Stats = { excess = 0, decay = 0, heightRate = 0, turnLossRate = 0, turnRate = 0 }

-- Ueberschuss des Tempos (>= 0).
function Momentum.GetExcess(velocity: Vector3): number
	return math.max(velocity.Magnitude - SpeedScale.BaseSpeed(), 0)
end

-- true, wenn das Tempo ueber dem Grundtempo liegt (Ueberschuss-Regime).
function Momentum.HasExcess(velocity: Vector3): boolean
	return velocity.Magnitude > SpeedScale.BaseSpeed() + EXCESS_EPSILON
end

-- Skaliert den Ueberschuss (factor >= 0), die Richtung bleibt. Ohne Ueberschuss unveraendert.
function Momentum.ScaleExcess(velocity: Vector3, factor: number): Vector3
	if not Momentum.HasExcess(velocity) then
		return velocity
	end
	local base = SpeedScale.BaseSpeed()
	return velocity.Unit * (base + (velocity.Magnitude - base) * factor)
end

-- Begrenzt den Betrag des Gesamtvektors auf Momentum.AbsoluteMaxSpeed (Richtung bleibt).
function Momentum.ClampAbsolute(velocity: Vector3): Vector3
	local limit = SpeedScale.ClampLimit()
	local speed = velocity.Magnitude
	if speed > limit then
		return velocity * (limit / speed)
	end
	return velocity
end

function Momentum.ResetStats()
	stats.excess = 0
	stats.decay = 0
	stats.heightRate = 0
	stats.turnLossRate = 0
	stats.turnRate = 0
end

function Momentum.GetStats(): Stats
	return stats
end

-- Hoehe -> Tempo: Rate (Studs/s^2) fuer einen Abwaertsanteil. EINE Stelle fuer alle Nutzer (Rampen-Regime, Sturzflug T-103):
-- HeightToSpeed x min(kommandierter Abwaertsanteil, tatsaechliche Sinkgeschwindigkeit / Tempo). Nur ECHTER Hoehenverlust
-- zaehlt: wer am Boden/Dach gegen ein Hindernis "nach unten" fliegt, gewinnt nichts. Ohne Tempo (< Epsilon) gilt der
-- kommandierte Anteil. `actualDownSpeed`: tatsaechliche Sinkgeschwindigkeit (Studs/s, >= 0).
function Momentum.HeightGainRate(commandedDown: number, speed: number, actualDownSpeed: number): number
	local actual = if speed < EXCESS_EPSILON then commandedDown else actualDownSpeed / speed
	return FlightConfig.Momentum.HeightToSpeed * math.max(math.min(commandedDown, actual), 0)
end

-- Rampen-Regime (Tempo <= Grundtempo): Sinken erhoeht den Tempo-Betrag mit HeightGainRate (Abwaertsanteil der aktuellen
-- Richtung). Steigen kostet hier nichts (kein Ueberschuss).
function Momentum.ApplyHeightGain(velocity: Vector3, dt: number, actualDownSpeed: number): Vector3
	local speed = velocity.Magnitude
	if speed < EXCESS_EPSILON then
		return velocity
	end
	local rate = Momentum.HeightGainRate(-velocity.Y / speed, speed, actualDownSpeed)
	if rate <= 0 then
		return velocity
	end
	stats.heightRate = rate
	return velocity * ((speed + rate * dt) / speed)
end

-- Sturzflug (T-103): neues Tempo (Betrag) fuer den naechsten Schritt. Wachstum mit HeightGainRate fuer den festen
-- Abwaertsanteil `commandedDown` (sin Dive.Angle), Obergrenze MaxDiveSpeed. Liegt das Tempo schon darueber, verfaellt der
-- Rest mit FastExcessDecay bis MaxDiveSpeed (wie im Flug). Schreibt die Hoehe-Tempo-Rate in die Debug-Werte.
function Momentum.DiveSpeed(speed: number, commandedDown: number, actualDownSpeed: number, dt: number): number
	local config = FlightConfig.Momentum
	local maxDive = SpeedScale.MaxDiveSpeed()
	local rate = Momentum.HeightGainRate(commandedDown, speed, actualDownSpeed)
	stats.heightRate = rate
	if speed > maxDive then
		return math.max(maxDive, speed - config.FastExcessDecay * dt)
	end
	return math.min(speed + rate * dt, maxDive)
end

-- Dreht `direction` hoechstens um `maxAngle` (rad) in Richtung `targetDirection` (beide normiert). Gibt die neue
-- Richtung und den tatsaechlich gedrehten Winkel zurueck.
local function rotateToward(direction: Vector3, targetDirection: Vector3, maxAngle: number): (Vector3, number)
	local cosine = math.clamp(direction:Dot(targetDirection), -1, 1)
	local full = math.acos(cosine)
	if full <= maxAngle then
		return targetDirection, full
	end
	local side = targetDirection - direction * cosine
	if side.Magnitude < DIRECTION_EPSILON then
		-- Gegenrichtung: beliebige, stabile Drehachse waehlen
		local helper = if math.abs(direction.Y) < VERTICAL_AXIS_LIMIT then Vector3.yAxis else Vector3.xAxis
		side = direction:Cross(helper)
	end
	local rotated = direction * math.cos(maxAngle) + side.Unit * math.sin(maxAngle)
	return rotated.Unit, maxAngle
end

-- Ueberschuss-Regime (Tempo > Grundtempo). `targetDirection` ist die normierte Wunschrichtung der Eingabe (nur mit
-- hasInput, nur bei Vorwaerts-/Seiten-/Rueckwaertseingabe; Leertaste/Strg allein drehen nie, siehe FlightController).
-- `actualDownSpeed`: tatsaechliche Sinkgeschwindigkeit (Studs/s, >= 0).
-- Je Frame, eine von zwei Arten:
--  * Bremsen: zeigt die Eingabe gegen die Flugrichtung (Winkel > Momentum.BrakeAngle, z. B. S), baut sich der Ueberschuss mit der
--    normalen Rampenrate (BaseSpeed / AccelTime) ab; keine Kurve, keine Kehrtwende. Unter dem Grundtempo wendet die Rampe.
--  * sonst: Kurve (Richtung dreht hoechstens mit MaxLateralAccel, Ueberschuss * exp(-k * Winkel)), Hoehe <-> Tempo
--    (Gewinn nur mit Eingabe und nur aus echtem Hoehenverlust, Steigen kostet immer), Verfall (ueber MaxDiveSpeed immer
--    FastExcessDecay; zwischen Deckel und MaxDiveSpeed ohne Gefaelle schnell, im Gefaelle proportional weniger; darunter
--    langsam bzw. beim Ausgleiten IdleExcessDecay).
-- Gibt den neuen Geschwindigkeitsvektor zurueck; Tempo faellt nie unter das Grundtempo (darunter uebernimmt die Rampe).
function Momentum.StepExcess(
	velocity: Vector3,
	targetDirection: Vector3,
	hasInput: boolean,
	dt: number,
	actualDownSpeed: number
): Vector3
	local config = FlightConfig.Momentum
	local base = SpeedScale.BaseSpeed()
	local speed = velocity.Magnitude
	local direction = velocity / speed
	local excess = speed - base

	-- Bremsen gegen die Flugrichtung
	if hasInput and targetDirection ~= Vector3.zero and direction:Dot(targetDirection) < math.cos(math.rad(config.BrakeAngleDegrees)) then
		local brakeRate = base / FlightConfig.Move.AccelTime -- base skaliert: gleiche Bremszeit
		local braked = math.max(excess - brakeRate * dt, 0)
		stats.excess = braked
		stats.decay = brakeRate
		stats.heightRate = 0
		stats.turnLossRate = 0
		stats.turnRate = 0
		return direction * (base + braked)
	end

	-- Kurve
	local angle = 0
	if hasInput and targetDirection ~= Vector3.zero then
		direction, angle = rotateToward(direction, targetDirection, config.MaxLateralAccel * dt / speed)
	end
	local excessBeforeTurn = excess
	excess *= math.exp(-config.TurnExcessLossPerRad * angle)
	local turnLoss = excessBeforeTurn - excess

	-- Hoehe <-> Tempo: Gewinn nur mit Eingabe und echtem Hoehenverlust (bis MaxDiveSpeed), Steigen kostet die kommandierte Neigung
	local commandedDown = -direction.Y
	local effectiveDown = if hasInput then math.min(commandedDown, actualDownSpeed / speed) else 0
	local down = if commandedDown < 0 then commandedDown else math.max(effectiveDown, 0)
	local heightRate = config.HeightToSpeed * down
	local capExcess = SpeedScale.CruiseCap() - base
	local maxExcess = SpeedScale.MaxDiveSpeed() - base
	local newExcess = excess + heightRate * dt
	if heightRate > 0 then
		newExcess = math.min(newExcess, math.max(excess, maxExcess))
	end

	-- Verfall
	local decay: number
	if newExcess > maxExcess then
		decay = config.FastExcessDecay
		newExcess = math.max(maxExcess, newExcess - decay * dt)
	elseif newExcess > capExcess then
		decay = config.FastExcessDecay * (1 - math.max(down, 0))
		newExcess = math.max(capExcess, newExcess - decay * dt)
	else
		decay = if hasInput then config.SlowExcessDecay else config.IdleExcessDecay
		newExcess -= decay * dt
	end
	newExcess = math.max(newExcess, 0)

	stats.excess = newExcess
	stats.decay = decay
	stats.heightRate = heightRate
	stats.turnLossRate = turnLoss / dt
	stats.turnRate = angle / dt
	return direction * (base + newExcess)
end

return Momentum
