--!strict
-- Arena "Ringmauer" (T-046, Arbeitsname, Code-ID Ringwall). Nur Hälfte A (x < 0, θ 90–270), Hälfte B
-- entsteht durch Spiegelung. Alle Werte sind Annahmen des Planners (P), siehe GDD "Arena 2: Ringmauer".
-- Winkel in Grad (0° = +X, 90° = +Z), Distanzen in Studs, Radien auf der Mauer-Mittellinie.

local ArenaLayout = require(script.Parent.ArenaLayout)
local Teams = require(script.Parent.Parent.Teams)

local CRYSTAL_SPACING = 6
local WALL_THICKNESS = 16
local GATE_WIDTH = 40 -- an der Ring-Innenseite
local WINDOW_Y_MIN = 200
local WINDOW_Y_MAX = 240
local LOW_GATE_Y_MIN = 100 -- Tieftor der Kammerriegel (Unterkante = Boden)
local LOW_GATE_Y_MAX = 140
local SPOKE_THICKNESS = 16
local FLOOR_TOP_Y = 100

-- Höhenschichten (T-050)
local BRIDGE_THICKNESS = 20 -- Heimbrücke, Breite quer zum Gang
local BRIDGE_Y_MIN = 150
local BRIDGE_Y_MAX = 154
local LEDGE_ARC_LENGTH = 40 -- Frontkanzel, Bogenlänge auf der Mittellinie
local LEDGE_RADIUS_FROM = 256
local LEDGE_RADIUS_TO = 268 -- Innenfläche des Aussenrings
local LEDGE_Y_MIN = 166
local LEDGE_Y_MAX = 170

-- Radien (Mittellinie) und Riegel-Abschnitte (Aussenfläche des inneren Rings bis Innenfläche des äusseren)
local RADIUS_INNER_RING = 132
local RADIUS_MIDDLE_RING = 204
local RADIUS_OUTER_RING = 276
local RADIUS_OUTER_WALL = 348

local function gap(name: string, angle: number): ArenaLayout.RingGap
	return { Name = name, Angle = angle, Width = GATE_WIDTH }
end

local function window(name: string, angle: number): ArenaLayout.RingWindow
	return { Name = name, Angle = angle, Width = GATE_WIDTH, YMin = WINDOW_Y_MIN, YMax = WINDOW_Y_MAX }
end

local layout: ArenaLayout.ArenaLayout = {
	MirrorPlane = "X",
	Teams = Teams,

	-- Bounds-Box ist nur das umschliessende Quadrat, gültig ist der Kreis BoundsRadius.
	Bounds = {
		Min = Vector3.new(-340, 102, -340),
		Max = Vector3.new(340, 255, 340),
	},
	BoundsRadius = 334, -- Innenseite der Aussenmauer (340) minus 6

	-- Spawn-Balkon im Heimgang; Hort in der Hortkammer: (-240, 104, 0). Spawn zu Spawn 660.
	SpawnPosition = Vector3.new(-330, 160, 0),
	VaultOffset = Vector3.new(90, -56, 0),

	CrystalSpacing = CRYSTAL_SPACING,

	-- 5 Reihen (4/4/5/5/4) + 3 Einzelne = 25 pro Hälfte
	CrystalRows = {
		{ Start = Vector3.new(-30, 180, -9), Direction = Vector3.new(0, 0, 1), Count = 4 }, -- Kernreihe
		{ Start = Vector3.new(-40, 240, 0), Direction = Vector3.new(-0.6, -0.8, 0), Count = 4 }, -- Kernsturz
		{ Start = Vector3.new(-144.1, 135, -191.9), Direction = Vector3.new(0.829, 0, -0.559), Count = 5 }, -- Tiefbogen
		{ Start = Vector3.new(-124.0, 215, 205.5), Direction = Vector3.new(-0.829, 0, -0.559), Count = 5 }, -- Hochbogen
		{ Start = Vector3.new(-79.1, 150, -148.2), Direction = Vector3.new(0.906, 0, -0.423), Count = 4 }, -- Innenbogen
	},
	CrystalSingles = {
		Vector3.new(-43.4, 120, 309.0), -- Eckkristall Nord
		Vector3.new(-43.4, 120, -309.0), -- Eckkristall Süd
		Vector3.new(-204, 220, 0), -- Fensterkristall (Fensterflucht)
	},

	Islands = {},

	-- Kernsäule auf der Mittelebene: Ø 24, Y 100–230, Plattform Ø 40 × 4 (Oberkante 234)
	CenterPieces = {
		{
			Name = "Kernsaeule",
			Position = Vector3.new(0, FLOOR_TOP_Y, 0),
			Height = 130,
			Diameter = 24,
			TopPlatformSize = Vector3.new(40, 4, 40),
			TopPlatformShape = "Cylinder",
		},
	},

	-- Ringe (Hälfte A). Grautöne: innen dunkler, aussen heller.
	RingWalls = {
		{
			Name = "Innenring",
			Radius = RADIUS_INNER_RING,
			Thickness = WALL_THICKNESS,
			Color = Color3.fromRGB(65, 65, 70),
			Gaps = { gap("Kerntor", 180), gap("SeitentorNord", 110), gap("SeitentorSued", 250) },
			Windows = {},
		},
		{
			Name = "Mittelring",
			Radius = RADIUS_MIDDLE_RING,
			Thickness = WALL_THICKNESS,
			Color = Color3.fromRGB(105, 105, 110),
			Gaps = {
				gap("KammertorNord", 160),
				gap("KammertorSued", 200),
				gap("FronttorNord", 90), -- Mitteltor
				gap("FronttorSued", 270), -- Mitteltor
			},
			Windows = { window("Fensterflucht", 180), window("FlankenfensterNord", 110), window("FlankenfensterSued", 250) },
		},
		{
			Name = "Aussenring",
			Radius = RADIUS_OUTER_RING,
			Thickness = WALL_THICKNESS,
			Color = Color3.fromRGB(150, 150, 155),
			Gaps = { gap("Heimtor", 180), gap("FlankentorNord", 110), gap("FlankentorSued", 250) },
			Windows = {},
		},
		{
			Name = "Aussenmauer",
			Radius = RADIUS_OUTER_WALL,
			Thickness = WALL_THICKNESS,
			Color = Color3.fromRGB(200, 200, 205),
			Gaps = {},
			Windows = {},
		},
	},

	-- Riegel (Hälfte A, gespiegelt). Radien: Aussenfläche des inneren Rings bis Innenfläche des äusseren.
	Spokes = {
		{ -- Mittelgang: Mauer ab Y 140, darunter Tieftor
			Name = "KammerriegelNord",
			Angle = 135,
			RadiusFrom = RADIUS_MIDDLE_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_OUTER_RING - WALL_THICKNESS / 2,
			Thickness = SPOKE_THICKNESS,
			Openings = { { YMin = LOW_GATE_Y_MIN, YMax = LOW_GATE_Y_MAX } },
		},
		{
			Name = "KammerriegelSued",
			Angle = 225,
			RadiusFrom = RADIUS_MIDDLE_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_OUTER_RING - WALL_THICKNESS / 2,
			Thickness = SPOKE_THICKNESS,
			Openings = { { YMin = LOW_GATE_Y_MIN, YMax = LOW_GATE_Y_MAX } },
		},
		{ -- Innengang: Hochtor Y 200–240
			Name = "InnenriegelNord",
			Angle = 135,
			RadiusFrom = RADIUS_INNER_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_MIDDLE_RING - WALL_THICKNESS / 2,
			Thickness = SPOKE_THICKNESS,
			Openings = { { YMin = WINDOW_Y_MIN, YMax = WINDOW_Y_MAX } },
		},
		{
			Name = "InnenriegelSued",
			Angle = 225,
			RadiusFrom = RADIUS_INNER_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_MIDDLE_RING - WALL_THICKNESS / 2,
			Thickness = SPOKE_THICKNESS,
			Openings = { { YMin = WINDOW_Y_MIN, YMax = WINDOW_Y_MAX } },
		},
		{ -- Heimbrücke (T-050): Aussengang von Wand zu Wand, Y 150-154; Riegel ohne Boden-/Deckenkontakt trennt nichts
			Name = "HeimbrueckeNord",
			Angle = 145,
			RadiusFrom = RADIUS_OUTER_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_OUTER_WALL - WALL_THICKNESS / 2,
			Thickness = BRIDGE_THICKNESS,
			YMin = BRIDGE_Y_MIN,
			YMax = BRIDGE_Y_MAX,
		},
		{
			Name = "HeimbrueckeSued",
			Angle = 215,
			RadiusFrom = RADIUS_OUTER_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_OUTER_WALL - WALL_THICKNESS / 2,
			Thickness = BRIDGE_THICKNESS,
			YMin = BRIDGE_Y_MIN,
			YMax = BRIDGE_Y_MAX,
		},
	},

	-- Frontkanzeln (T-050) auf der Mittelebene, Mittelgang an der Innenseite des Aussenrings (Innenfläche 268)
	CenterLedges = {
		{
			Name = "FrontkanzelNord",
			Angle = 90,
			ArcLength = LEDGE_ARC_LENGTH,
			RadiusFrom = LEDGE_RADIUS_FROM,
			RadiusTo = LEDGE_RADIUS_TO,
			YMin = LEDGE_Y_MIN,
			YMax = LEDGE_Y_MAX,
		},
		{
			Name = "FrontkanzelSued",
			Angle = 270,
			ArcLength = LEDGE_ARC_LENGTH,
			RadiusFrom = LEDGE_RADIUS_FROM,
			RadiusTo = LEDGE_RADIUS_TO,
			YMin = LEDGE_Y_MIN,
			YMax = LEDGE_Y_MAX,
		},
	},

	-- Grenzriegel auf der Mittelebene (Aussengang), ganz geschlossen
	CenterSpokes = {
		{
			Name = "GrenzriegelNord",
			Angle = 90,
			RadiusFrom = RADIUS_OUTER_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_OUTER_WALL - WALL_THICKNESS / 2,
			Thickness = SPOKE_THICKNESS,
		},
		{
			Name = "GrenzriegelSued",
			Angle = 270,
			RadiusFrom = RADIUS_OUTER_RING + WALL_THICKNESS / 2,
			RadiusTo = RADIUS_OUTER_WALL - WALL_THICKNESS / 2,
			Thickness = SPOKE_THICKNESS,
		},
	},

	-- Boden (echter Boden, kein Abgrund) und unsichtbarer Deckel auf den Mauerkronen
	Floor = { Radius = 356, TopY = FLOOR_TOP_Y, Thickness = 4, Color = Color3.fromRGB(120, 120, 125) },
	Lid = { Enabled = true, Thickness = 2 },
	CeilingClearance = 20, -- Decke = ArenaConfig.MaxHeight + 20

	SegmentMaxLength = 40,
	SegmentMaxAngle = 10,
	MinGateWidth = 40,
	ContactTolerance = 1.0,
	MaxDeadEndLength = 80, -- Studs, Sackgassen-Grenze (GDD M16, T-048)
	HoardWallMinGap = 15, -- Studs, Hort gegen Mauer (GDD M22)

	Colors = ArenaLayout.DefaultColors,

	-- Nur die Decke (Schleier bei Beginn der Randzone); die Aussenmauer ist die Grenze.
	BoundaryVisual = {
		Enabled = true,
		Segments = 32,
		Transparency = 0.85,
		Color = Color3.fromRGB(215, 230, 255),
		ShowWalls = false,
		ShowCeiling = true,
		Thickness = 1,
		SegmentOverlap = 1,
	},

	-- Orientierungszeichen (T-052): Streifen je Ring 1/2/3, Teamfarbe der Hälfte, Mitteltore neutral
	Markers = {
		Enabled = true,
		StripeWidth = 1,
		StripeSpacing = 1.5,
		StripeStandoff = 0.5,
		StripeDepth = 0.2,
		EdgeMargin = 1,
		StripeBottomOffset = 5,
		StripeTopY = 250,
		StripesPerRing = { Innenring = 1, Mittelring = 2, Aussenring = 3 },
		NeutralColor = Color3.fromRGB(255, 255, 255),
		CoreFire = {
			Diameter = 6,
			YMin = 234, -- Oberkante der Kernsäulen-Plattform
			YMax = 1000,
			Transparency = 0.3,
			Color = Color3.fromRGB(255, 244, 214),
		},
	},

	MinObstacleGap = 25, -- Studs, wie Kreuzwind
	MinCrystalClearance = 6, -- Studs, wie Kreuzwind

	SpawnMarkerSize = Vector3.new(20, 1, 20),
	VaultSize = Vector3.new(10, 8, 10),
	CrystalMarkerSize = Vector3.new(1, 1, 1),
}

return table.freeze(layout)
