--!strict
-- Graybox-Testarena (T-016). Nur Hälfte A ist beschrieben, Hälfte B entsteht durch Spiegelung
-- (GDD K-11). Alle Positionen liegen innerhalb der Flug-Grenzen aus ArenaConfig (inkl. Randzone).
-- Distanzen in Studs.

local ArenaLayout = require(script.Parent.ArenaLayout)
local Teams = require(script.Parent.Parent.Teams)

export type Row = ArenaLayout.Row
export type Island = ArenaLayout.Island
export type TeamInfo = ArenaLayout.TeamInfo
export type TestArena = ArenaLayout.ArenaLayout

local CRYSTAL_SPACING = 6

-- Teamnamen/-farben stehen in Data/Teams.luau.
local arena: TestArena = {
	MirrorPlane = "X",

	Teams = Teams,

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

	-- Prüfwerte des ArenaBuilder; für die dichte Testarena bewusst lockerer als der Standard (T-041)
	MinObstacleGap = 10, -- Studs -- Tuning (P)
	MinCrystalClearance = 2, -- Studs -- Tuning (P)
}

return table.freeze(arena)
