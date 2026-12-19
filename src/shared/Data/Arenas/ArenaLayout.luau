--!strict
-- Gemeinsamer Typ für alle Arena-Layouts (TestArena, Crosswind, ...) plus Rückfallfarben.
-- Nur Hälfte A wird beschrieben, Hälfte B entsteht durch Spiegelung (GDD K-11).
-- Neue Felder sind optional, damit ältere Layouts unverändert bleiben. Distanzen in Studs.

local Teams = require(script.Parent.Parent.Teams)

export type TeamInfo = Teams.TeamInfo

export type Row = {
	Start: Vector3,
	Direction: Vector3, -- Einheitsvektor entlang der Reihe
	Count: number,
}

export type Island = {
	Position: Vector3, -- Mitte des Quaders
	Size: Vector3,
}

-- Pfeiler (Zylinder). Position = Mitte des Fusspunkts, Höhe nach oben.
export type Pillar = {
	Name: string,
	Position: Vector3,
	Height: number,
	Diameter: number,
	TopPlatformSize: Vector3?, -- Plattform obenauf; bei TopPlatformShape "Cylinder" gilt X als Durchmesser, Y als Dicke
	TopPlatformShape: ("Block" | "Cylinder")?, -- Standard "Block"
}

-- Leuchtfeuer (T-043): Schaft (Zylinder) mit Kopf (Quader, Neon in Teamfarbe) obenauf. Wird gespiegelt.
export type Beacon = {
	Name: string,
	Position: Vector3, -- Mitte des Schaft-Fusspunkts
	ShaftDiameter: number,
	ShaftHeight: number,
	HeadSize: Vector3, -- Kopf sitzt direkt auf dem Schaft
}

-- Windtor (T-043): Ring aus Quader-Segmenten, Ebene senkrecht zur Durchflugachse. Wird gespiegelt.
export type Ring = {
	Name: string,
	Center: Vector3,
	Axis: "X" | "Z", -- Durchflugrichtung
	InnerDiameter: number, -- freier Durchmesser
	Thickness: number, -- radiale Dicke und Tiefe entlang der Achse
	Segments: number,
}

-- Ringmauer (T-046). Winkel-Konvention für alle Ring-Typen: Grad, X/Z-Ebene, 0° = +X, 90° = +Z.
-- Position = Center + (r·cos θ, y, r·sin θ), Center = X/Z von ArenaConfig.Center.
-- Hälfte A bei MirrorPlane "X": θ 90–270 (Spiegelung θ -> 180 - θ), bei "Z": θ 180–360 (Spiegelung θ -> -θ).
-- Radien beziehen sich auf die Mittellinie der Mauer. Ohne YMin/YMax: Boden (Floor.TopY) bis Decke.

-- Durchgang in einem Ring: Breite gilt an der Ring-Innenseite, Kanten radial. Angle auf der Mittelebene
-- (90/270 bei "X") ist ein Mitteltor: Hälfte A baut nur ihre Hälfte, die Spiegelung ergänzt den Rest.
export type RingGap = {
	Name: string,
	Angle: number,
	Width: number,
}

-- Fenster: wie RingGap, aber nur zwischen YMin und YMax offen.
export type RingWindow = {
	Name: string,
	Angle: number,
	Width: number,
	YMin: number,
	YMax: number,
}

export type RingWall = {
	Name: string,
	Radius: number, -- Mittellinie
	Thickness: number,
	Gaps: { RingGap },
	Windows: { RingWindow },
	Color: Color3?, -- Rückfall Colors.Geometry
}

-- Offener Bereich eines Riegels in der Höhe (z. B. Tieftor, Hochtor).
export type SpokeOpening = {
	YMin: number,
	YMax: number,
}

-- Riegel: radiales Mauerstück (gedrehter Quader) zwischen zwei Ringen, 1 Stud in die Ringe hinein.
-- Ohne YMin/YMax reicht er von Boden bis Decke und teilt den Gang. Mit YMin/YMax teilt er den Gang nur, wenn zu Boden
-- und Decke höchstens ContactTolerance frei bleibt; bleibt mindestens MinGateWidth frei, ist er eine Plattform (Brücke,
-- trennt nichts); dazwischen meldet ArenaValidator einen Fehler (RingGeometry.spokeClosure).
export type Spoke = {
	Name: string,
	Angle: number,
	RadiusFrom: number, -- Innenseite (Aussenfläche des inneren Rings)
	RadiusTo: number,
	Thickness: number,
	YMin: number?,
	YMax: number?,
	Openings: { SpokeOpening }?,
}

-- Bogen-Plattform (T-050): waagrechter Bogen zwischen RadiusFrom und RadiusTo (Aussenflächen), Mitte bei Angle,
-- ArcLength = Bogenlänge auf der Mittellinie (RadiusFrom + RadiusTo) / 2. Ledges werden gespiegelt, CenterLedges
-- (Angle genau auf der Mittelebene) einmal gebaut. Ledges trennen keine Gänge (siehe MazeGraph).
export type Ledge = {
	Name: string,
	Angle: number,
	ArcLength: number,
	RadiusFrom: number,
	RadiusTo: number,
	YMin: number,
	YMax: number,
}

export type FloorDisc = {
	Radius: number,
	TopY: number,
	Thickness: number,
	Color: Color3?, -- Rückfall Colors.Platform
}

-- Unsichtbarer Deckel auf den Mauerkronen (Teil der Karte, kein Tag ArenaSolid).
export type Lid = {
	Enabled: boolean,
	Thickness: number,
}

export type SafetyFloor = {
	Enabled: boolean,
	Y: number, -- Mitte des Bodens
	Size: Vector3,
}

export type Colors = {
	Geometry: Color3,
	Platform: Color3,
	SafetyFloor: Color3,
}

-- Sichtbarer Randschleier (T-042, Platzhalter). Lage kommt aus ArenaConfig, hier nur Optik.
export type BoundaryVisual = {
	Enabled: boolean,
	Segments: number, -- Anzahl senkrechter Wandsegmente (regelmässiges Vieleck)
	Transparency: number,
	Color: Color3,
	ShowCeiling: boolean,
	Thickness: number, -- Dicke von Wand und Decke in Studs
	SegmentOverlap: number, -- Studs, die Segmente breiter sind als die Fuge, damit keine Lücke bleibt
	ShowWalls: boolean?, -- Rückfall true; false: nur die Decke (Ringmauer: Aussenmauer ist die Grenze)
}

-- Orientierungszeichen (T-052): nicht kollidierende Leuchtstreifen an Toren, Fenstern und Riegel-Durchlässen plus
-- Kernfeuer. Alle Teile liegen in Workspace.Arena.Markers, ohne Tag ArenaSolid.
export type CoreFire = {
	Diameter: number,
	YMin: number,
	YMax: number,
	Transparency: number,
	Color: Color3, -- neutral
}

export type Markers = {
	Enabled: boolean,
	StripeWidth: number, -- Studs, Breite eines Streifens (senkrecht: quer; waagrecht: Höhe)
	StripeSpacing: number, -- Studs, Lücke zwischen zwei Streifen
	StripeStandoff: number, -- Studs, Abstand zur Mauerfläche
	StripeDepth: number, -- Studs, Dicke des Streifens (senkrecht zur Mauerfläche)
	EdgeMargin: number, -- Studs, Abstand des ersten Streifens zur Öffnungskante
	StripeBottomOffset: number, -- Studs über dem Boden (Floor.TopY), wo senkrechte Torstreifen beginnen
	StripeTopY: number, -- Y, wo senkrechte Torstreifen enden
	StripesPerRing: { [string]: number }, -- Anzahl senkrechter Streifen je Ring (Schlüssel = RingWall.Name)
	NeutralColor: Color3, -- Mitteltore
	CoreFire: CoreFire?,
}

export type ArenaLayout = {
	MirrorPlane: "X" | "Z", -- "X": x -> -x, "Z": z -> -z
	Teams: { A: TeamInfo, B: TeamInfo },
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
	Pillars: { Pillar }?, -- werden gespiegelt
	CenterPieces: { Pillar }?, -- liegen auf der Mittelebene, werden nicht gespiegelt
	Beacons: { Beacon }?, -- werden gespiegelt, Kopf in Teamfarbe
	Rings: { Ring }?, -- werden gespiegelt, neutral
	SafetyFloor: SafetyFloor?,
	Colors: Colors?,
	BoundaryVisual: BoundaryVisual?, -- fehlt oder Enabled = false: kein Schleier
	MinObstacleGap: number?, -- Mindestabstand feste Objekte (Quader); Rückfall DefaultMinObstacleGap
	MinCrystalClearance: number?, -- Mindestabstand Fundort zu festen Objekten; Rückfall DefaultMinCrystalClearance
	-- Ringmauer (T-046), alle optional
	RingWalls: { RingWall }?, -- Hälfte A, werden gespiegelt
	Spokes: { Spoke }?, -- Hälfte A, werden gespiegelt
	CenterSpokes: { Spoke }?, -- liegen auf der Mittelebene, werden einmal gebaut
	Ledges: { Ledge }?, -- Hälfte A, werden gespiegelt (T-050)
	CenterLedges: { Ledge }?, -- liegen auf der Mittelebene, werden einmal gebaut (T-050)
	Floor: FloorDisc?, -- Bodenscheibe, nötig für RingWalls/Spokes/Lid
	Lid: Lid?,
	CeilingClearance: number?, -- Decke = ArenaConfig.MaxHeight + CeilingClearance; nötig für RingWalls/Spokes/Lid
	BoundsRadius: number?, -- horizontaler Radius des Modus-Bereichs; Bounds ist dann nur das umschliessende Quadrat
	SegmentMaxLength: number?, -- Rückfall DefaultSegmentMaxLength (Bogenlänge auf der Mittellinie)
	SegmentMaxAngle: number?, -- Grad; Rückfall DefaultSegmentMaxAngle
	MinGateWidth: number?, -- kleinste erlaubte Breite von Toren und Fenstern (Builder prüft, Validator ab T-047)
	ContactTolerance: number?, -- Studs, bis zu der Teile als verbunden gelten (Validator ab T-047)
	MaxDeadEndLength: number?, -- Studs; längste Sackgasse im Labyrinth (T-048); Rückfall DefaultMaxDeadEndLength
	Markers: Markers?, -- Orientierungszeichen (T-052); fehlt oder Enabled = false: keine Marker
	HoardWallMinGap: number?, -- Studs; Hort gegen Mauer: Kontakt oder mindestens dieser Abstand; Rückfall DefaultHoardWallMinGap (M22)
}

local DEFAULT_COLORS: Colors = {
	Geometry = Color3.fromRGB(110, 110, 115),
	Platform = Color3.fromRGB(150, 150, 155),
	SafetyFloor = Color3.fromRGB(245, 245, 245),
}

return {
	DefaultColors = DEFAULT_COLORS,
	DefaultMinObstacleGap = 25, -- Studs -- Tuning (P)
	DefaultMinCrystalClearance = 6, -- Studs (Einsammel-Radius 4 + 2) -- Tuning (P)
	DefaultSegmentMaxLength = 40, -- Studs -- Tuning (P)
	DefaultSegmentMaxAngle = 10, -- Grad -- Tuning (P)
	DefaultHoardWallMinGap = 15, -- Studs; Rückfall für HoardWallMinGap (M22) -- Tuning (P)
	DefaultMaxDeadEndLength = 80, -- Studs; Rückfall für MaxDeadEndLength (T-048, M16) -- Tuning (P)
	DefaultContactTolerance = 1, -- Studs; Rückfall für ContactTolerance (T-047) -- Tuning (P)
}
