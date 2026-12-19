--!strict
-- Tempo-Modifikator, Client-Seite (T-014): liest den vom Server gesetzten Multiplikator (Player-Attribut
-- FlightConfig.Attributes.FlightSpeedMultiplier, siehe src/server/Movement/SpeedModifiers.luau) und liefert die skalierten Tempi.
-- EINE Stelle fuer alle Movement-Module: Flug-Grund-, Steig-, Schub-, Haken-, Segel-Horizontal- und Lauftempo sowie alle
-- Schwung-Grenzen (CruiseCap, MaxDiveSpeed, AbsoluteMaxSpeed) werden mit dem Multiplikator multipliziert. NICHT skaliert:
-- Sprunghoehe, Abheb-Sprung, Segel-Sinkraten, Momentum.HeightToSpeed, alle Verfalls-/Dreh-/Rueckdruck-Raten (ArenaConfig).
--
-- Gesamtklemme: Beim SENKEN faellt sie nur mit SpeedModifier.ClampDecay (kein Tempo-Sprung); beim Erhoehen gilt sie sofort.
-- Der Server (FlightValidator) haelt dafuer SpeedModifier.TransitionTime lang die alte Grenze.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local player = Players.LocalPlayer

local SpeedScale = {}

-- Geglaettete Klemme (Studs/s) und Zeitstempel der letzten Auswertung; nil = noch nie ausgewertet.
local clampCap: number? = nil
local clampAt = 0

-- Aktueller Multiplikator in [SpeedModifier.MinMultiplier, 1]; ohne (gueltiges) Attribut 1.
function SpeedScale.Get(): number
	local value = player:GetAttribute(FlightConfig.Attributes.FlightSpeedMultiplier)
	if type(value) ~= "number" or value ~= value then
		return 1
	end
	return math.clamp(value, FlightConfig.SpeedModifier.MinMultiplier, 1)
end

-- Grundtempo Gleitflug (Studs/s, skaliert).
function SpeedScale.BaseSpeed(): number
	return FlightConfig.Move.BaseSpeed * SpeedScale.Get()
end

-- Lauftempo am Boden (Studs/s, skaliert).
function SpeedScale.WalkSpeed(): number
	return FlightConfig.Walk.Speed * SpeedScale.Get()
end

-- Schwung-Deckel fuer gehaltenes Tempo (Studs/s, skaliert).
function SpeedScale.CruiseCap(): number
	return FlightConfig.Momentum.CruiseCap * SpeedScale.Get()
end

-- Sturz-Hoechsttempo (Studs/s, skaliert).
function SpeedScale.MaxDiveSpeed(): number
	return FlightConfig.Momentum.MaxDiveSpeed * SpeedScale.Get()
end

-- Absolute Klemme ohne Glaettung (Studs/s, skaliert); fuer Rechnungen mit dem Ziel-Wert (z. B. Haken-Deckel).
function SpeedScale.AbsoluteMaxSpeed(): number
	return FlightConfig.Momentum.AbsoluteMaxSpeed * SpeedScale.Get()
end

-- Absolute Klemme fuer den Gesamtvektor mit Glaettung: faellt hoechstens mit SpeedModifier.ClampDecay, steigt sofort. Mehrfache
-- Aufrufe im selben Frame sind unschaedlich (die Zeit zaehlt ab dem letzten Aufruf).
function SpeedScale.ClampLimit(): number
	local target = SpeedScale.AbsoluteMaxSpeed()
	local now = os.clock()
	local current = clampCap
	if current == nil or target >= current then
		current = target
	else
		current = math.max(target, current - FlightConfig.SpeedModifier.ClampDecay * math.max(now - clampAt, 0))
	end
	clampCap = current
	clampAt = now
	return current
end

return SpeedScale
