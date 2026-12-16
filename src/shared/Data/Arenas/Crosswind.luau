--!strict
-- Arena "Kreuzwind" (T-040, Arbeitsname). Nur Hälfte A (x < 0), Hälfte B entsteht durch Spiegelung.
-- Alle Werte sind Annahmen des Planners, siehe GDD "Arena (erster Wurf)". Distanzen in Studs.

local ArenaLayout = require(script.Parent.ArenaLayout)
local Teams = require(script.Parent.Parent.Teams)

local CRYSTAL_SPACING = 6
local PILLAR_DIAMETER = 16

local layout: ArenaLayout.ArenaLayout = {
	MirrorPlane = "X",
	Teams = Teams,

	-- Ecke horizontal ca. 353, innerhalb der rückdruckfreien Zone (ArenaConfig).
	Bounds = {
		Min = Vector3.new(-320, 40, -150),
		Max = Vector3.new(320, 250, 150),
	},

	-- Spawn zu Spawn 600, Hort zu Hort 500.
	SpawnPosition = Vector3.new(-300, 110, 0),
	VaultOffset = Vector3.new(50, -34, 0),

	CrystalSpacing = CRYSTAL_SPACING,

	-- 4 Reihen (5/6/6/5) + 3 Einzelne = 25 pro Hälfte
	CrystalRows = {
		{ Start = Vector3.new(-24, 130, -12), Direction = Vector3.new(0, 0, 1), Count = 5 }, -- Scheitelreihe
		{ Start = Vector3.new(-190, 160, 110), Direction = Vector3.new(1, 0, 0), Count = 6 }, -- Hochbahn
		{ Start = Vector3.new(-170, 100, -110), Direction = Vector3.new(1, 0, 0), Count = 6 }, -- Tiefbahn
		{ Start = Vector3.new(-120, 215, 40), Direction = Vector3.new(0.6, -0.8, 0), Count = 5 }, -- Steilreihe
	},
	CrystalSingles = {
		Vector3.new(-120, 190, 110), -- Windtor-Kristall (Windtor: Rings)
		Vector3.new(-100, 148, -75), -- Deckungs-Kristall
		Vector3.new(-60, 240, 0), -- Höhenkristall
	},

	Islands = {
		{ Position = Vector3.new(-250, 70, 0), Size = Vector3.new(80, 4, 80) }, -- Hortinsel
		{ Position = Vector3.new(-135, 86, -110), Size = Vector3.new(60, 4, 40) }, -- Tiefbahn-Insel
		{ Position = Vector3.new(-70, 120, 70), Size = Vector3.new(30, 4, 30) }, -- Deckungsinsel Nord
		{ Position = Vector3.new(-100, 140, -75), Size = Vector3.new(30, 4, 30) }, -- Deckungsinsel Süd
	},

	Pillars = {
		{ Name = "Nord", Position = Vector3.new(-180, 50, 65), Height = 140, Diameter = PILLAR_DIAMETER },
		{ Name = "Sued", Position = Vector3.new(-200, 50, -90), Height = 120, Diameter = PILLAR_DIAMETER },
		{ Name = "Mitte", Position = Vector3.new(-60, 60, -20), Height = 110, Diameter = PILLAR_DIAMETER },
		{
			Name = "Hochwarte",
			Position = Vector3.new(-140, 50, 40),
			Height = 174,
			Diameter = PILLAR_DIAMETER,
			TopPlatformSize = Vector3.new(20, 2, 20),
		},
	},

	CenterPieces = {
		{
			Name = "Achsturm",
			Position = Vector3.new(0, 40, 0),
			Height = 188,
			Diameter = 20,
			TopPlatformSize = Vector3.new(36, 4, 36),
			TopPlatformShape = "Cylinder",
		},
	},

	-- Landmarken (T-043), Werte (P). Schaft Y 40-240, Kopf Oberkante 250.
	Beacons = {
		{
			Name = "Leuchtfeuer",
			Position = Vector3.new(-345, 40, 0),
			ShaftDiameter = 6,
			ShaftHeight = 200,
			HeadSize = Vector3.new(10, 10, 10),
		},
	},

	Rings = {
		{
			Name = "Windtor",
			Center = Vector3.new(-120, 190, 110),
			Axis = "X",
			InnerDiameter = 30,
			Thickness = 4,
			Segments = 8,
		},
	},

	-- Bis der Abgrund aktiv ist (T-045).
	SafetyFloor = {
		Enabled = true,
		Y = 20,
		Size = Vector3.new(820, 2, 820),
	},

	Colors = ArenaLayout.DefaultColors,

	-- Platzhalter-Schleier am Beginn der Randzone (T-042), Werte (P)
	BoundaryVisual = {
		Enabled = true,
		Segments = 32,
		Transparency = 0.85,
		Color = Color3.fromRGB(215, 230, 255),
		ShowCeiling = true,
		Thickness = 1,
		SegmentOverlap = 1,
	},

	-- Prüfwerte des ArenaBuilder (ArenaValidator)
	MinObstacleGap = 25, -- Studs -- Tuning (P)
	MinCrystalClearance = 6, -- Studs (Einsammel-Radius 4 + 2) -- Tuning (P)

	SpawnMarkerSize = Vector3.new(20, 1, 20),
	VaultSize = Vector3.new(10, 8, 10),
	CrystalMarkerSize = Vector3.new(1, 1, 1),
}

return table.freeze(layout)
