--!strict
-- Rechenhilfen der Posen (T-126): gedaempfte Feder in geschlossener Form (bildrate-unabhaengig), Catmull-Rom-Gewichte,
-- Atem-/Phasen-Hilfen. Reine Funktionen ohne Zustand; nichts hier allokiert in heissen Pfaden ausser dem Rueckgabe-Vector3.

local PoseMath = {}

export type SpringCoefficients = { ee: number, ev: number, ve: number, vv: number }

local TWO_PI = 2 * math.pi

function PoseMath.newCoefficients(): SpringCoefficients
	return { ee = 1, ev = 0, ve = 0, vv = 1 }
end

-- Exakte Loesung der gedaempften Feder x'' = -w^2 (x - Ziel) - 2 z w x' ueber den Zeitschritt dt (Ziel konstant), mit w = 2 pi f.
-- Mit e = x - Ziel gilt  e(dt) = ee e0 + ev v0,  v(dt) = ve e0 + vv v0.  Gueltig fuer jedes dt > 0 (kein Zeitschritt-Fehler),
-- damit sind 30, 60 und 144 FPS gleichwertig. z = 1: kritisch (kein Ueberschwingen), z < 1: Nachschwingen, z > 1: ueberkritisch.
function PoseMath.springCoefficients(frequency: number, damping: number, dt: number, out: SpringCoefficients)
	local w = TWO_PI * frequency
	local z = damping
	if math.abs(z - 1) < 1e-4 then
		local e = math.exp(-w * dt)
		out.ee = (1 + w * dt) * e
		out.ev = dt * e
		out.ve = -w * w * dt * e
		out.vv = (1 - w * dt) * e
	elseif z < 1 then
		local wd = w * math.sqrt(1 - z * z)
		local e = math.exp(-z * w * dt)
		local c = math.cos(wd * dt)
		local s = math.sin(wd * dt)
		local k = z * w / wd
		out.ee = e * (c + k * s)
		out.ev = e * s / wd
		out.ve = -e * w * w / wd * s
		out.vv = e * (c - k * s)
	else
		local root = w * math.sqrt(z * z - 1)
		local r1 = -z * w + root
		local r2 = -z * w - root
		local e1 = math.exp(r1 * dt)
		local e2 = math.exp(r2 * dt)
		local d = r2 - r1
		out.ee = (r2 * e1 - r1 * e2) / d
		out.ev = (e2 - e1) / d
		out.ve = r1 * r2 * (e1 - e2) / d
		out.vv = (r2 * e2 - r1 * e1) / d
	end
end

-- Ein Federschritt fuer Vector3 (Position x, Geschwindigkeit v) zum Ziel; liefert neues x und v.
function PoseMath.stepVector(x: Vector3, v: Vector3, target: Vector3, c: SpringCoefficients): (Vector3, Vector3)
	local e = x - target
	return target + e * c.ee + v * c.ev, e * c.ve + v * c.vv
end

-- Ein Federschritt fuer eine Zahl (Ziel 0 oder beliebig).
function PoseMath.stepNumber(x: number, v: number, target: number, c: SpringCoefficients): (number, number)
	local e = x - target
	return target + e * c.ee + v * c.ev, e * c.ve + v * c.vv
end

-- Startgeschwindigkeit-zu-Hoechstwert-Verhaeltnis einer unterkritischen Feder (z < 1), die bei x = 0 mit v0 startet:
-- Hoechstwert = v0 * Faktor. Damit laesst sich v0 so waehlen, dass der Hoechstwert genau gewuenscht ist.
function PoseMath.impulsePeakFactor(frequency: number, damping: number): number
	local w = TWO_PI * frequency
	local wd = w * math.sqrt(1 - damping * damping)
	local tPeak = math.atan2(math.sqrt(1 - damping * damping), damping) / wd
	return math.exp(-damping * w * tPeak) * math.sin(wd * tPeak) / wd
end

-- Catmull-Rom (uniform, Spannung 0,5): Gewichte der vier Stuetzwerte p0..p3 fuer t in 0..1 zwischen p1 und p2. Summe = 1,
-- einzelne Gewichte duerfen negativ sein.
function PoseMath.catmullRomWeights(t: number): (number, number, number, number)
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * (-t3 + 2 * t2 - t), 0.5 * (3 * t3 - 5 * t2 + 2), 0.5 * (-3 * t3 + 4 * t2 + t), 0.5 * (t3 - t2)
end

-- Zyklische Catmull-Rom-Abtastung einer Zahlenreihe (Phase 0..1 ueber alle count Werte).
function PoseMath.sampleCyclic(values: { number }, phase: number): number
	local count = #values
	local scaled = (phase % 1) * count
	local index = math.floor(scaled)
	local w0, w1, w2, w3 = PoseMath.catmullRomWeights(scaled - index)
	return values[(index - 1) % count + 1] * w0
		+ values[index % count + 1] * w1
		+ values[(index + 1) % count + 1] * w2
		+ values[(index + 2) % count + 1] * w3
end

-- Versatz 0..1 pro Charakter (goldener Schnitt), damit mehrere Figuren nicht im Gleichtakt atmen/wippen.
function PoseMath.characterOffset(userId: number): number
	return (math.abs(userId) * 0.6180339887) % 1
end

-- Atemwert -1..1 (+1 = eingeatmet). Gleiche Funktion fuer Pose-Mischung (GroundPoses) und Rumpf-Ausschlag (Athletic).
function PoseMath.breath(now: number, period: number, characterOffset: number): number
	return math.sin(TWO_PI * (now / period + characterOffset))
end

return PoseMath
