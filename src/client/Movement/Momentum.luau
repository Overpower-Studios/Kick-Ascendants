--!strict
-- Schwung-Modell (T-106, GDD "Schwung-Modell & Balance"): reine Rechenfunktionen auf Geschwindigkeitsvektoren, ohne
-- Zustand ausser den Debug-Werten des letzten Schritts. Der FlightController ruft sie in step() auf; Folge-Tasks
-- (T-103 Sturzflug, T-004 Schub, T-007 Haken, Kampf) nutzen GetExcess/ScaleExcess/ClampAbsolute ueber den Controller.
--
-- Begriffe: Ueberschuss = Tempo - Move.BaseSpeed (>= 0). "Ueberschuss-Regime" gilt, solange das Tempo ueber dem
-- Grundtempo liegt; darunter regelt weiter die Rampe des FlightController (T-002/T-104, Anfaenger-Komfort).

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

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
	return math.max(velocity.Magnitude - FlightConfig.Move.BaseSpeed, 0)
end

-- true, wenn das Tempo ueber dem Grundtempo liegt (Ueberschuss-Regime).
function Momentum.HasExcess(velocity: Vector3): boolean
	return velocity.Magnitude > FlightConfig.Move.BaseSpeed + EXCESS_EPSILON
end

-- Skaliert den Ueberschuss (factor >= 0), die Richtung bleibt. Ohne Ueberschuss unveraendert.
function Momentum.ScaleExcess(velocity: Vector3, factor: number): Vector3
	if not Momentum.HasExcess(velocity) then
		return velocity
	end
	local base = FlightConfig.Move.BaseSpeed
	return velocity.Unit * (base + (velocity.Magnitude - base) * factor)
end

-- Begrenzt den Betrag des Gesamtvektors auf Momentum.AbsoluteMaxSpeed (Richtung bleibt).
function Momentum.ClampAbsolute(velocity: Vector3): Vector3
	local limit = FlightConfig.Momentum.AbsoluteMaxSpeed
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

-- Rampen-Regime (Tempo <= Grundtempo): Sinken erhoeht den Tempo-Betrag mit HeightToSpeed x Abwaertsanteil
-- (auch unter dem Grundtempo; Steigen kostet hier nichts, es gibt keinen Ueberschuss). Richtung bleibt.
function Momentum.ApplyHeightGain(velocity: Vector3, dt: number): Vector3
	local speed = velocity.Magnitude
	if speed < EXCESS_EPSILON then
		return velocity
	end
	local down = -velocity.Y / speed
	if down <= 0 then
		return velocity
	end
	local rate = FlightConfig.Momentum.HeightToSpeed * down
	stats.heightRate = rate
	return velocity * ((speed + rate * dt) / speed)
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
-- hasInput). Reihenfolge je Frame: Kurve (Richtung dreht hoechstens mit MaxLateralAccel, Ueberschuss * exp(-k * Winkel)),
-- Hoehe <-> Tempo, Verfall. Gibt den neuen Geschwindigkeitsvektor zurueck; Tempo faellt nie unter das Grundtempo
-- (darunter uebernimmt die Rampe).
function Momentum.StepExcess(velocity: Vector3, targetDirection: Vector3, hasInput: boolean, dt: number): Vector3
	local config = FlightConfig.Momentum
	local base = FlightConfig.Move.BaseSpeed
	local speed = velocity.Magnitude
	local direction = velocity / speed
	local excess = speed - base

	-- Kurve
	local angle = 0
	if hasInput and targetDirection ~= Vector3.zero then
		direction, angle = rotateToward(direction, targetDirection, config.MaxLateralAccel * dt / speed)
	end
	local excessBeforeTurn = excess
	excess *= math.exp(-config.TurnExcessLossPerRad * angle)
	local turnLoss = excessBeforeTurn - excess

	-- Hoehe <-> Tempo: Sinken gewinnt (bis MaxDiveSpeed, nie ueber einen schon hoeheren Wert hinaus), Steigen kostet
	local down = -direction.Y
	local heightRate = config.HeightToSpeed * down
	local capExcess = config.CruiseCap - base
	local maxExcess = config.MaxDiveSpeed - base
	local newExcess = excess + heightRate * dt
	if heightRate > 0 then
		newExcess = math.min(newExcess, math.max(excess, maxExcess))
	end

	-- Verfall: ueber dem Deckel schnell (ausser im Gefaelle, dort proportional weniger), darunter langsam bzw. beim Ausgleiten
	local decay: number
	if newExcess > capExcess then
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
