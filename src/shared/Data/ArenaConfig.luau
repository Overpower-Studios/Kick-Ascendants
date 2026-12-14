--!strict
-- Platzhalter-Arena (Zylinder) bis zur echten Map (GDD, "Arena-Grenzen", Entscheidung F7).
-- Alle Werte: Tuning (P) = Annahme des Planners.

export type ArenaConfig = {
	Center: Vector3,
	Radius: number,
	MinHeight: number,
	MaxHeight: number,
	SoftZoneWidth: number,
	PushbackAcceleration: number,
	HardLimitMargin: number,
}

local config: ArenaConfig = {
	Center = Vector3.new(0, 150, 0), -- Studs; Mittelpunkt -- Tuning (P)
	Radius = 400, -- Studs; horizontaler Radius -- Tuning (P)
	MinHeight = 10, -- Studs; untere Grenze (Y) -- Tuning (P)
	MaxHeight = 300, -- Studs; obere Grenze (Y) -- Tuning (P)
	SoftZoneWidth = 40, -- Studs; Breite der Randzone -- Tuning (P)
	PushbackAcceleration = 320, -- Studs/s^2; Rueckdruck voll am Rand (faengt Schub-Tempo ab) -- Tuning (P)
	HardLimitMargin = 60, -- Studs; harte Server-Grenze jenseits der weichen -- Tuning (P)
}

return table.freeze(config)
