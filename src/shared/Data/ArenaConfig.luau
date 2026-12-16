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
	MinHeight = 10, -- Studs; Absturzgrenze (Y), nur der Server wertet sie aus (T-012); KEIN Rueckdruck nach oben, unten begrenzt die Map-Geometrie -- Tuning (P)
	MaxHeight = 300, -- Studs; obere Grenze (Y) -- Tuning (P)
	SoftZoneWidth = 40, -- Studs; Breite der Randzone -- Tuning (P)
	PushbackAcceleration = 360, -- Studs/s^2; Rueckdruck voll am Rand, linear ab Zonenbeginn; faengt sqrt(360 * 40) = 120 Studs/s ab (Schub auf Schwung) -- Tuning (P)
	HardLimitMargin = 60, -- Studs; harte Server-Grenze jenseits der weichen -- Tuning (P)
}

return table.freeze(config)
