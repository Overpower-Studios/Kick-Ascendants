--!strict
-- Graybox-Testarena (T-016). Nur Hälfte A ist beschrieben, Hälfte B entsteht durch Spiegelung
-- (GDD K-11). Alle Positionen liegen innerhalb der Flug-Grenzen aus ArenaConfig (inkl. Randzone).
-- Distanzen in Studs.

export type Row = {
	Start: Vector3,
	Direction: Vector3, -- Einheitsvektor entlang der Reihe
	Count: number,
}

export type Island = {
	Position: Vector3,
	Size: Vector3,
}

export type TeamInfo = {
	Name: string,
	Color: Color3,
}

export type TestArena = {
	MirrorPlane: string, -- "X": x -> -x, "Z": z -> -z
	Teams: { A: TeamInfo, B: TeamInfo }, -- A = Hälfte A, B = gespiegelte Hälfte
	Bounds: { Min: Vector3, Max: Vector3 },
	SpawnPosition: Vector3,
	VaultOffset: Vector3, -- Hort relativ zum eigenen Spawn (Länge = Hort-Abstand)
	CrystalSpacing: number,
	CrystalRows: { Row },
	CrystalSingles: { Vector3 },
	Islands: { Island },
	SpawnMarkerSize: Vector3,
	VaultSize: Vector3,
	CrystalMarkerSize: Vector3,
}

local CRYSTAL_SPACING = 6

-- Teamnamen/-farben sind Platzhalter (Teamfarben in STYLE.md offen, GDD F8).
local arena: TestArena = {
	MirrorPlane = "X",

	Teams = {
		A = { Name = "Rot", Color = Color3.fromRGB(200, 60, 60) },
		B = { Name = "Blau", Color = Color3.fromRGB(60, 100, 210) },
	},

	-- Symmetrisch zur Mittelebene; passt in ArenaConfig (Zylinder R400 um (0,150,0), Y 10-300, Randzone 40).
	Bounds = {
		Min = Vector3.new(-260, 50, -160),
		Max = Vector3.new(260, 250, 160),
	},

	-- Abstand der beiden Spawns = 2 * 150 = 300 Studs
	SpawnPosition = Vector3.new(-150, 100, 0),
	-- Länge = sqrt(18^2 + 24^2) = 30 Studs
	VaultOffset = Vector3.new(-18, 0, 24),

	CrystalSpacing = CRYSTAL_SPACING,

	-- 3 Reihen à 6 = 18 Fundorte, dazu 7 Einzelne = 25 pro Hälfte
	CrystalRows = {
		{ Start = Vector3.new(-70, 110, -15), Direction = Vector3.new(0, 0, 1), Count = 6 },
		{ Start = Vector3.new(-120, 130, 90), Direction = Vector3.new(1, 0, 0), Count = 6 },
		{ Start = Vector3.new(-120, 90, -90), Direction = Vector3.new(1, 0, 0), Count = 6 },
	},
	CrystalSingles = {
		Vector3.new(-40, 150, 60),
		Vector3.new(-40, 150, -60),
		Vector3.new(-100, 70, 40),
		Vector3.new(-100, 70, -40),
		Vector3.new(-20, 120, 30),
		Vector3.new(-20, 120, -30),
		Vector3.new(-200, 140, 60),
	},

	-- Inseln als Orientierung (Spieler fliegen immer); unterhalb der Objekte, über Flug-Untergrenze
	Islands = {
		{ Position = Vector3.new(-150, 70, 0), Size = Vector3.new(90, 4, 90) },
		{ Position = Vector3.new(-70, 80, 0), Size = Vector3.new(40, 4, 60) },
		{ Position = Vector3.new(-100, 60, 90), Size = Vector3.new(70, 4, 40) },
		{ Position = Vector3.new(-100, 60, -90), Size = Vector3.new(70, 4, 40) },
		{ Position = Vector3.new(-40, 110, 60), Size = Vector3.new(24, 4, 24) },
		{ Position = Vector3.new(-40, 110, -60), Size = Vector3.new(24, 4, 24) },
	},

	SpawnMarkerSize = Vector3.new(20, 1, 20),
	VaultSize = Vector3.new(10, 8, 10),
	CrystalMarkerSize = Vector3.new(1, 1, 1),
}

return table.freeze(arena)
