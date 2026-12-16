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
}
