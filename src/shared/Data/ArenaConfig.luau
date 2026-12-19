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
	ReturnSpeed: number,
	HardLimitMargin: number,
	FallbackSpawnPosition: Vector3,
}

local config: ArenaConfig = {
	Center = Vector3.new(0, 150, 0), -- Studs; Mittelpunkt -- Tuning (P)
	Radius = 400, -- Studs; horizontaler Radius -- Tuning (P)
	MinHeight = 0, -- Studs; Absturzgrenze (Y), entschieden GDD M3 (2026-12-17), nur der Server wertet sie aus (T-012); KEIN Rueckdruck nach oben, unten begrenzt die Map-Geometrie -- Tuning (P)
	MaxHeight = 300, -- Studs; obere Grenze (Y) -- Tuning (P)
	SoftZoneWidth = 40, -- Studs; Breite der Randzone -- Tuning (P)
	PushbackAcceleration = 360, -- Studs/s^2; Rueckdruck voll am Rand, linear ab Zonenbeginn; faengt sqrt(360 * 40) = 120 Studs/s ab (Schub auf Schwung) -- Tuning (P)
	ReturnSpeed = 8, -- Studs/s; Rueckdruck wirkt nur, solange die Einwaertskomponente darunter liegt (Daempfung, kein Pendeln; Annahme, Review T-011 W2/R2-K2; im Playtest gegen 15 vergleichen; Untergrenze 6) -- Tuning (P)
	HardLimitMargin = 60, -- Studs; harte Server-Grenze jenseits der weichen -- Tuning (P)
	FallbackSpawnPosition = Vector3.new(0, 250, 0), -- Studs; Absturz-Ruecksetzung (T-012) fuer Spieler ohne Team (Zuschauer) oder ohne gefundenen Team-Spawn. Mitte, ca. 10-15 Studs ueber der Mittelsaeule (Crosswind Achsturm-Plattform ca. Y 232, Ringwall Kernsaeule Oberkante 234): frei in beiden Arenen, MinHeight < Y < MaxHeight; bei neuer Arena pruefen -- Tuning (P)
}

return table.freeze(config)
