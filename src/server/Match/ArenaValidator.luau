--!strict
-- Prüft ein Arena-Layout vor dem Bauen (T-041, T-047). Beim ersten Fehler: error mit Objektname und Messwert.
-- Feste Teile werden genau gerechnet: Quader, die nur um die Hochachse gedreht sind (gedrehte Rechtecke im
-- Grundriss), und senkrechte Zylinder (Kreise). Abstand d = √(d_xz² + d_y²). Einzige Ausnahme: Segmente des
-- Windtors (um eine waagrechte Achse gedreht) zählen als achsen-ausgerichtete Hüllbox, wie seit T-041.
-- ArenaConfig wird nur gelesen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared.Data.ArenaConfig)
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)
local RingGeometry = require(Shared.Arena.RingGeometry)
local MazeGraph = require(script.Parent.MazeGraph)

local CENTER_PIECE_TOLERANCE = 0.01 -- Studs; Mittelstück muss so genau auf der Mittelebene stehen
local SYMMETRY_TOLERANCE = 0.001 -- Studs; Bounds-Symmetrie
local ANGLE_CHECK_TOLERANCE = 0.01 -- Grad; Mitteltore und Mittelriegel müssen so genau auf der Ebene liegen
-- Studs; Ringsegmente an der Mittelebene stossen mit der Aussenkante, ihre Innenecke reicht bis ca. 1,4 Studs
-- über die Ebene (Stossfuge, Review T-046). Das ist keine Verletzung der Ebene.
local PLANE_JOINT_TOLERANCE = 1.5
local CEILING_EPSILON = 0.001 -- Studs; Vergleich "reicht bis zur Decke"
local FULL_TURN = 360 -- Grad
local HALF_TURN = 180 -- Grad

export type CrystalSpawnInfo = {
	Id: string, -- z. B. "Row1_1" oder "Single_2" (ohne Hälften-Suffix)
	Position: Vector3, -- Position in Hälfte A
	Row: number, -- Reihen-Nummer, 0 bei Einzelnen
}

type Kind = "Old" | "Wall" | "Vault"

-- Festes Teil: gedrehtes Rechteck bzw. Kreis im Grundriss plus Y-Intervall.
type Solid = {
	Name: string,
	Group: string, -- Teile derselben Gruppe (Ring, Riegel, Pfeiler + Plattform) werden nicht gegeneinander geprüft
	Kind: Kind, -- "Wall": Ringsegment, Riegel, Boden (Spalt-Regel); "Old": alte Bauteile; "Vault": Hort
	IsCenterPiece: boolean,
	IsCeilingPiece: boolean, -- reicht bis zur Decke (kein eigenes YMax), unterliegt nicht der Obergrenze
	PlaneTolerance: number, -- erlaubtes Überragen der Mittelebene
	IsCircle: boolean,
	Center: Vector2, -- X/Z
	AxisU: Vector2, -- Einheitsvektor der ersten Rechteckachse
	AxisV: Vector2, -- dazu senkrecht
	HalfU: number, -- Halbmasse; beim Kreis beide = Radius
	HalfV: number,
	YMin: number,
	YMax: number,
	HullMin: Vector2, -- achsen-ausgerichtete Hülle im Grundriss
	HullMax: Vector2,
	Corners: { Vector2 }, -- nur Rechtecke
}

type Passage = { Name: string, Center: number, Half: number } -- Grad

local ArenaValidator = {}

local function fail(message: string, ...: any)
	error("Arena-Prüfung: " .. string.format(message, ...), 0)
end

local function mirrorPoint(layout: ArenaLayout.ArenaLayout, v: Vector3): Vector3
	if layout.MirrorPlane == "X" then
		return Vector3.new(-v.X, v.Y, v.Z)
	end
	return Vector3.new(v.X, v.Y, -v.Z)
end

local function planeCoordinate(layout: ArenaLayout.ArenaLayout, v: Vector3): number
	return if layout.MirrorPlane == "X" then v.X else v.Z
end

local function identityPoint(_: ArenaLayout.ArenaLayout, v: Vector3): Vector3
	return v
end

-- ---------------------------------------------------------------------------------------------
-- Feste Teile
-- ---------------------------------------------------------------------------------------------

local function newSolid(
	name: string,
	group: string,
	kind: Kind,
	isCircle: boolean,
	center: Vector2,
	axisU: Vector2,
	halfU: number,
	halfV: number,
	yMin: number,
	yMax: number
): Solid
	local axisV = Vector2.new(-axisU.Y, axisU.X)
	local corners: { Vector2 } = {}
	local hullMin, hullMax
	if isCircle then
		hullMin = center - Vector2.new(halfU, halfU)
		hullMax = center + Vector2.new(halfU, halfU)
	else
		local u, v = axisU * halfU, axisV * halfV
		corners = { center + u + v, center + u - v, center - u - v, center - u + v }
		hullMin, hullMax = corners[1], corners[1]
		for _, corner in corners do
			hullMin = Vector2.new(math.min(hullMin.X, corner.X), math.min(hullMin.Y, corner.Y))
			hullMax = Vector2.new(math.max(hullMax.X, corner.X), math.max(hullMax.Y, corner.Y))
		end
	end
	return {
		Name = name,
		Group = group,
		Kind = kind,
		IsCenterPiece = false,
		IsCeilingPiece = false,
		PlaneTolerance = CENTER_PIECE_TOLERANCE,
		IsCircle = isCircle,
		Center = center,
		AxisU = axisU,
		AxisV = axisV,
		HalfU = halfU,
		HalfV = halfV,
		YMin = yMin,
		YMax = yMax,
		HullMin = hullMin,
		HullMax = hullMax,
		Corners = corners,
	}
end

-- Achsen-ausgerichteter Quader aus Mitte und Grösse.
local function newBox(name: string, group: string, kind: Kind, center: Vector3, size: Vector3): Solid
	return newSolid(
		name,
		group,
		kind,
		false,
		Vector2.new(center.X, center.Z),
		Vector2.xAxis,
		size.X / 2,
		size.Z / 2,
		center.Y - size.Y / 2,
		center.Y + size.Y / 2
	)
end

-- Senkrechter Zylinder; `base` ist die Mitte des Fusspunkts.
local function newCylinder(name: string, group: string, kind: Kind, base: Vector3, height: number, diameter: number): Solid
	return newSolid(
		name,
		group,
		kind,
		true,
		Vector2.new(base.X, base.Z),
		Vector2.xAxis,
		diameter / 2,
		diameter / 2,
		base.Y,
		base.Y + height
	)
end

-- Gedrehter Quader aus einem Ring- oder Riegel-Segment (CFrame + Grösse, X = tangential, Z = radial).
local function newSegmentSolid(
	layout: ArenaLayout.ArenaLayout,
	name: string,
	group: string,
	segment: RingGeometry.Segment,
	mirrored: boolean
): Solid
	local position = segment.CFrame.Position
	local right = segment.CFrame.RightVector
	if mirrored then
		position = mirrorPoint(layout, position)
		right = mirrorPoint(layout, right)
	end
	return newSolid(
		name,
		group,
		"Wall",
		false,
		Vector2.new(position.X, position.Z),
		Vector2.new(right.X, right.Z).Unit,
		segment.Size.X / 2,
		segment.Size.Z / 2,
		position.Y - segment.Size.Y / 2,
		position.Y + segment.Size.Y / 2
	)
end

-- Pfeiler bzw. Mittelstück: ein Zylinder für den Schaft, optional eine Plattform (Quader oder Zylinder).
local function addPillarSolids(solids: { Solid }, name: string, base: Vector3, pillar: ArenaLayout.Pillar, isCenter: boolean)
	local shaft = newCylinder(name, name, "Old", base, pillar.Height, pillar.Diameter)
	shaft.IsCenterPiece = isCenter
	table.insert(solids, shaft)
	local platformSize = pillar.TopPlatformSize
	if platformSize then
		local platformBase = base + Vector3.new(0, pillar.Height, 0)
		local platform
		if pillar.TopPlatformShape == "Cylinder" then
			platform = newCylinder(name .. "_Platform", name, "Old", platformBase, platformSize.Y, platformSize.X)
		else
			platform = newBox(name .. "_Platform", name, "Old", platformBase + Vector3.new(0, platformSize.Y / 2, 0), platformSize)
		end
		platform.IsCenterPiece = isCenter
		table.insert(solids, platform)
	end
end

local function hasWalls(layout: ArenaLayout.ArenaLayout): boolean
	return (layout.RingWalls ~= nil and #layout.RingWalls > 0)
		or (layout.Spokes ~= nil and #layout.Spokes > 0)
		or (layout.CenterSpokes ~= nil and #layout.CenterSpokes > 0)
		or (layout.Ledges ~= nil and #layout.Ledges > 0)
		or (layout.CenterLedges ~= nil and #layout.CenterLedges > 0)
end

local function ceilingHeight(layout: ArenaLayout.ArenaLayout): number
	local clearance = layout.CeilingClearance
	if not clearance then
		fail("CeilingClearance fehlt (nötig für Ringe, Riegel und Deckel)")
	end
	return ArenaConfig.MaxHeight + (clearance :: number)
end

local function floorTopY(layout: ArenaLayout.ArenaLayout): number
	local floor = layout.Floor
	if not floor then
		fail("Floor fehlt (nötig für Ringe und Riegel)")
	end
	return (floor :: ArenaLayout.FloorDisc).TopY
end

local function collectWallSolids(layout: ArenaLayout.ArenaLayout, solids: { Solid })
	local ceiling = ceilingHeight(layout)
	local bottomY = floorTopY(layout)
	local maxLength = layout.SegmentMaxLength or ArenaLayout.DefaultSegmentMaxLength
	local maxAngle = layout.SegmentMaxAngle or ArenaLayout.DefaultSegmentMaxAngle

	local function add(solid: Solid, isCeilingCandidate: boolean, isJoint: boolean)
		solid.IsCeilingPiece = isCeilingCandidate and solid.YMax >= ceiling - CEILING_EPSILON
		if isJoint then
			solid.PlaneTolerance = PLANE_JOINT_TOLERANCE
		end
		table.insert(solids, solid)
	end

	local floor = layout.Floor
	if floor then
		local base = Vector3.new(ArenaConfig.Center.X, floor.TopY - floor.Thickness, ArenaConfig.Center.Z)
		local disc = newCylinder("Floor", "Floor", "Wall", base, floor.Thickness, floor.Radius * 2)
		disc.IsCenterPiece = true
		table.insert(solids, disc)
	end

	-- Ringe: gleiche Zerlegung und gleiche Namen wie ArenaBuilder (Seg_A_nn / Seg_B_nn).
	for _, ring in layout.RingWalls or {} do
		local group = "Ring_" .. ring.Name
		local index = 0
		for _, arc in RingGeometry.planRingArcs(ring, layout.MirrorPlane, bottomY, ceiling) do
			local segments = RingGeometry.arcSegments({
				Center = ArenaConfig.Center,
				Radius = ring.Radius,
				Thickness = ring.Thickness,
				AngleFrom = arc.From,
				AngleTo = arc.To,
				YMin = arc.YMin,
				YMax = arc.YMax,
				MaxLength = maxLength,
				MaxAngle = maxAngle,
				CutStart = arc.CutStart,
				CutEnd = arc.CutEnd,
			})
			for _, segment in segments do
				index += 1
				add(newSegmentSolid(layout, string.format("%s/Seg_A_%02d", group, index), group, segment, false), true, true)
				add(newSegmentSolid(layout, string.format("%s/Seg_B_%02d", group, index), group, segment, true), true, true)
			end
		end
	end

	-- Riegel: wie ArenaBuilder.buildSpoke, 1 Stud in die Ringe hinein.
	local function addSpoke(spoke: ArenaLayout.Spoke, onPlane: boolean)
		for k, piece in RingGeometry.spokeHeightPieces(spoke, bottomY, ceiling) do
			local box = RingGeometry.spokeBox(
				ArenaConfig.Center,
				spoke.Angle,
				spoke.RadiusFrom - RingGeometry.SpokeRingOverlap,
				spoke.RadiusTo + RingGeometry.SpokeRingOverlap,
				spoke.Thickness,
				piece.YMin,
				piece.YMax
			)
			if onPlane then
				local group = "CenterSpoke_" .. spoke.Name
				local solid = newSegmentSolid(layout, string.format("%s_%d", group, k), group, box, false)
				solid.IsCenterPiece = true
				add(solid, spoke.YMax == nil, false)
			else
				for _, suffix in { "A", "B" } do
					local group = string.format("Spoke_%s_%s", suffix, spoke.Name)
					local solid = newSegmentSolid(layout, string.format("%s_%d", group, k), group, box, suffix == "B")
					add(solid, spoke.YMax == nil, false)
				end
			end
		end
	end
	for _, spoke in layout.Spokes or {} do
		addSpoke(spoke, false)
	end
	for _, spoke in layout.CenterSpokes or {} do
		addSpoke(spoke, true)
	end

	-- Bogen-Plattformen (T-050): wie ArenaBuilder.buildLedge. Sie zählen als Mauer-Bauteile (Spalt-Regel) und
	-- tragen nie die Decke.
	local function addLedge(ledge: ArenaLayout.Ledge, onPlane: boolean)
		local segments = RingGeometry.ledgeSegments(ledge, { Center = ArenaConfig.Center, MaxLength = maxLength, MaxAngle = maxAngle })
		for k, segment in segments do
			if onPlane then
				local group = "CenterLedge_" .. ledge.Name
				local solid = newSegmentSolid(layout, string.format("%s_%d", group, k), group, segment, false)
				solid.IsCenterPiece = true
				add(solid, false, false)
			else
				for _, suffix in { "A", "B" } do
					local group = string.format("Ledge_%s_%s", suffix, ledge.Name)
					add(newSegmentSolid(layout, string.format("%s_%d", group, k), group, segment, suffix == "B"), false, false)
				end
			end
		end
	end
	for _, ledge in layout.Ledges or {} do
		addLedge(ledge, false)
	end
	for _, ledge in layout.CenterLedges or {} do
		addLedge(ledge, true)
	end
end

local function collectSolids(layout: ArenaLayout.ArenaLayout): { Solid }
	local solids: { Solid } = {}
	local halves = {
		{ suffix = "A", team = layout.Teams.A, transform = identityPoint },
		{ suffix = "B", team = layout.Teams.B, transform = mirrorPoint },
	}
	for _, half in halves do
		for index, island in layout.Islands do
			local name = string.format("Island_%s_%d", half.suffix, index)
			table.insert(solids, newBox(name, name, "Old", half.transform(layout, island.Position), island.Size))
		end
		for _, pillar in layout.Pillars or {} do
			local name = string.format("Pillar_%s_%s", half.suffix, pillar.Name)
			addPillarSolids(solids, name, half.transform(layout, pillar.Position), pillar, false)
		end
		for index, beacon in layout.Beacons or {} do
			local name = string.format("%s_%s_%d", beacon.Name, half.suffix, index)
			local base = half.transform(layout, beacon.Position)
			table.insert(solids, newCylinder(name .. "_Shaft", name, "Old", base, beacon.ShaftHeight, beacon.ShaftDiameter))
			local headCenter = base + Vector3.new(0, beacon.ShaftHeight + beacon.HeadSize.Y / 2, 0)
			table.insert(solids, newBox(name .. "_Head", name, "Old", headCenter, beacon.HeadSize))
		end
		-- Windtor: eine Gruppe, jedes Segment die Hüllbox des gedrehten Segments.
		for index, ring in layout.Rings or {} do
			local name = string.format("%s_%s_%d", ring.Name, half.suffix, index)
			for _, segment in RingGeometry.segments(ring, half.transform(layout, ring.Center)) do
				local center, size = RingGeometry.boundingBox(segment)
				table.insert(solids, newBox(string.format("%s_Segment_%02d", name, segment.Index), name, "Old", center, size))
			end
		end
		local spawnName = "Spawn_" .. half.team.Name
		table.insert(
			solids,
			newBox(spawnName, spawnName, "Old", half.transform(layout, layout.SpawnPosition), layout.SpawnMarkerSize)
		)
		local vaultName = "Vault_" .. half.team.Name
		local vaultCenter = half.transform(layout, layout.SpawnPosition + layout.VaultOffset)
		table.insert(solids, newBox(vaultName, vaultName, "Vault", vaultCenter, layout.VaultSize))
	end
	for _, piece in layout.CenterPieces or {} do
		addPillarSolids(solids, "CenterPiece_" .. piece.Name, piece.Position, piece, true)
	end
	if hasWalls(layout) then
		collectWallSolids(layout, solids)
	end
	return solids
end

-- ---------------------------------------------------------------------------------------------
-- Abstände (genau)
-- ---------------------------------------------------------------------------------------------

-- Vorzeichenbehafteter Abstand eines Punkts zum Rechteck: negativ = innen (Tiefe bis zur nächsten Kante).
local function signedBoxDistance(solid: Solid, point: Vector2): number
	local delta = point - solid.Center
	local qu = math.abs(delta:Dot(solid.AxisU)) - solid.HalfU
	local qv = math.abs(delta:Dot(solid.AxisV)) - solid.HalfV
	local outside = Vector2.new(math.max(qu, 0), math.max(qv, 0)).Magnitude
	return outside + math.min(math.max(qu, qv), 0)
end

local function pointSeparationXZ(solid: Solid, point: Vector2): number
	if solid.IsCircle then
		return (point - solid.Center).Magnitude - solid.HalfU
	end
	return signedBoxDistance(solid, point)
end

-- Abstand der Grundrisse: > 0 getrennt, <= 0 überlappend (Betrag = Eindringtiefe).
local function separationXZ(a: Solid, b: Solid): number
	if a.IsCircle and b.IsCircle then
		return (a.Center - b.Center).Magnitude - a.HalfU - b.HalfU
	elseif a.IsCircle then
		return signedBoxDistance(b, a.Center) - a.HalfU
	elseif b.IsCircle then
		return signedBoxDistance(a, b.Center) - b.HalfU
	end

	-- Rechteck gegen Rechteck: Trennachsen-Test; bei Trennung exakter Eckenabstand.
	local delta = b.Center - a.Center
	local best = -math.huge
	for _, axis in { a.AxisU, a.AxisV, b.AxisU, b.AxisV } do
		local ra = a.HalfU * math.abs(a.AxisU:Dot(axis)) + a.HalfV * math.abs(a.AxisV:Dot(axis))
		local rb = b.HalfU * math.abs(b.AxisU:Dot(axis)) + b.HalfV * math.abs(b.AxisV:Dot(axis))
		best = math.max(best, math.abs(delta:Dot(axis)) - ra - rb)
	end
	if best <= 0 then
		return best
	end
	local nearest = math.huge
	for _, corner in a.Corners do
		nearest = math.min(nearest, signedBoxDistance(b, corner))
	end
	for _, corner in b.Corners do
		nearest = math.min(nearest, signedBoxDistance(a, corner))
	end
	return math.max(nearest, best)
end

-- Abstand d (>= 0) und Eindringtiefe (> 0 nur bei Überlappung in allen Richtungen).
local function separation(a: Solid, b: Solid): (number, number)
	local sepXZ = separationXZ(a, b)
	local sepY = math.max(a.YMin - b.YMax, b.YMin - a.YMax)
	if sepXZ <= 0 and sepY <= 0 then
		return 0, math.min(-sepXZ, -sepY)
	end
	local dx, dy = math.max(sepXZ, 0), math.max(sepY, 0)
	return math.sqrt(dx * dx + dy * dy), 0
end

-- Untere Schranke des Abstands über die Hüllboxen (Vorfilter).
local function hullDistance(a: Solid, b: Solid): number
	local dx = math.max(0, a.HullMin.X - b.HullMax.X, b.HullMin.X - a.HullMax.X)
	local dz = math.max(0, a.HullMin.Y - b.HullMax.Y, b.HullMin.Y - a.HullMax.Y)
	local dy = math.max(0, a.YMin - b.YMax, b.YMin - a.YMax)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function distanceToSolid(point: Vector3, solid: Solid): number
	local sepXZ = pointSeparationXZ(solid, Vector2.new(point.X, point.Z))
	local sepY = math.max(solid.YMin - point.Y, point.Y - solid.YMax)
	local dx, dy = math.max(sepXZ, 0), math.max(sepY, 0)
	return math.sqrt(dx * dx + dy * dy)
end

local function closestOnBox(solid: Solid, point: Vector2): Vector2
	local delta = point - solid.Center
	local u = math.clamp(delta:Dot(solid.AxisU), -solid.HalfU, solid.HalfU)
	local v = math.clamp(delta:Dot(solid.AxisV), -solid.HalfV, solid.HalfV)
	return solid.Center + solid.AxisU * u + solid.AxisV * v
end

local function directionOrDefault(vector: Vector2): Vector2
	if vector.Magnitude < 1e-9 then
		return Vector2.xAxis
	end
	return vector.Unit
end

-- Nächste Punkte der Grundrisse (nur für die Brücken-Prüfung der Spalt-Regel, selten gebraucht).
local function closestPointsXZ(a: Solid, b: Solid): (Vector2, Vector2)
	if a.IsCircle and b.IsCircle then
		local direction = directionOrDefault(b.Center - a.Center)
		return a.Center + direction * a.HalfU, b.Center - direction * b.HalfU
	elseif a.IsCircle then
		local onBox = closestOnBox(b, a.Center)
		return a.Center + directionOrDefault(onBox - a.Center) * a.HalfU, onBox
	elseif b.IsCircle then
		local onBox = closestOnBox(a, b.Center)
		return onBox, b.Center + directionOrDefault(onBox - b.Center) * b.HalfU
	end
	local bestA, bestB, bestDistance = a.Center, b.Center, math.huge
	for _, corner in a.Corners do
		local other = closestOnBox(b, corner)
		if (other - corner).Magnitude < bestDistance then
			bestA, bestB, bestDistance = corner, other, (other - corner).Magnitude
		end
	end
	for _, corner in b.Corners do
		local other = closestOnBox(a, corner)
		if (other - corner).Magnitude < bestDistance then
			bestA, bestB, bestDistance = other, corner, (other - corner).Magnitude
		end
	end
	return bestA, bestB
end

-- Liegt der schmale Zwischenraum zweier Teile in einem dritten festen Teil (z. B. zwei Riegel auf den
-- Seiten desselben Rings)? Dann ist es kein offener Spalt.
local function isBridged(a: Solid, b: Solid, solids: { Solid }): boolean
	local pointA, pointB = closestPointsXZ(a, b)
	local middle = (pointA + pointB) / 2
	local y
	if math.max(a.YMin, b.YMin) <= math.min(a.YMax, b.YMax) then
		y = (math.max(a.YMin, b.YMin) + math.min(a.YMax, b.YMax)) / 2
	elseif a.YMax < b.YMin then
		y = (a.YMax + b.YMin) / 2
	else
		y = (b.YMax + a.YMin) / 2
	end
	for _, other in solids do
		if other ~= a and other ~= b and other.Kind ~= "Vault" and y >= other.YMin and y <= other.YMax then
			if pointSeparationXZ(other, middle) <= 0 then
				return true
			end
		end
	end
	return false
end

-- Ist das Teil ein Riegel (Gruppe "Spoke_..." bzw. "CenterSpoke_...", Kind "Wall"), dessen Gruppe (alle
-- Höhenstücke) irgendein Teil der Gruppe `group` berührt (Abstand <= contact)? Ein Riegel trifft unter 90 Grad auf
-- die Ringwand; die paarweise Rechnung misst sonst die offene Innenecke zu weiter entfernten Segmenten (gemessen
-- 1,8 bis 23,4 Studs), obwohl die Ringwand dort durchgeht. Pfeiler und Inseln sind nicht befreit.
-- Ebenso Bogen-Plattformen (Gruppe "Ledge_..." bzw. "CenterLedge_...", T-050): Eine Kanzel, die an der Ringwand
-- anliegt, misst sonst die Ringsegmente neben dem Berührpunkt als Spalt (gemessen 15,2 Studs).
local function isAttachedTo(solid: Solid, group: string, solids: { Solid }, contact: number): boolean
	local isAttachable = string.find(solid.Group, "^Spoke_")
		or string.find(solid.Group, "^CenterSpoke_")
		or string.find(solid.Group, "^Ledge_")
		or string.find(solid.Group, "^CenterLedge_")
	if solid.Kind ~= "Wall" or not isAttachable then
		return false
	end
	for _, mine in solids do
		if mine.Group == solid.Group then
			for _, other in solids do
				if other.Group == group and hullDistance(mine, other) <= contact then
					if separation(mine, other) <= contact then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Horizontaler Abstand (X/Z) des am weitesten entfernten Punkts des Teils zur Arena-Mitte.
local function farthestHorizontal(solid: Solid, center: Vector2): number
	if solid.IsCircle then
		return (solid.Center - center).Magnitude + solid.HalfU
	end
	local farthest = 0
	for _, corner in solid.Corners do
		farthest = math.max(farthest, (corner - center).Magnitude)
	end
	return farthest
end

-- Kleinste und grösste Koordinate des Teils senkrecht zur Spiegelebene.
local function planeExtent(layout: ArenaLayout.ArenaLayout, solid: Solid): (number, number)
	local alongX = layout.MirrorPlane == "X"
	if solid.IsCircle then
		local c = if alongX then solid.Center.X else solid.Center.Y
		return c - solid.HalfU, c + solid.HalfU
	end
	if alongX then
		return solid.HullMin.X, solid.HullMax.X
	end
	return solid.HullMin.Y, solid.HullMax.Y
end

local function horizontalDistance(point: Vector3, center: Vector3): number
	return Vector2.new(point.X - center.X, point.Z - center.Z).Magnitude
end

-- Winkelabstand in Grad (0 bis 180).
local function angleDistance(a: number, b: number): number
	local d = math.abs(a - b) % FULL_TURN
	return if d > HALF_TURN then FULL_TURN - d else d
end

-- ---------------------------------------------------------------------------------------------
-- Prüfungen
-- ---------------------------------------------------------------------------------------------

local function checkBoundsSymmetry(layout: ArenaLayout.ArenaLayout)
	local min = planeCoordinate(layout, layout.Bounds.Min)
	local max = planeCoordinate(layout, layout.Bounds.Max)
	if math.abs(min + max) > SYMMETRY_TOLERANCE then
		fail("Bounds sind nicht symmetrisch zur Ebene %s: Min %.2f, Max %.2f", layout.MirrorPlane, min, max)
	end
end

-- Spiegelung und Ringe müssen dieselbe Achse haben (ArenaBuilder spiegelt an x = 0 bzw. z = 0, die Ringe
-- werden um ArenaConfig.Center gebaut; Review T-046).
local function checkMirrorCenter(layout: ArenaLayout.ArenaLayout)
	if not hasWalls(layout) then
		return
	end
	local offset = if layout.MirrorPlane == "X" then ArenaConfig.Center.X else ArenaConfig.Center.Z
	if math.abs(offset) > CENTER_PIECE_TOLERANCE then
		fail(
			"ArenaConfig.Center.%s ist %.2f: Ringe werden um die Mitte gebaut, gespiegelt wird an %s = 0",
			if layout.MirrorPlane == "X" then "X" else "Z",
			offset,
			if layout.MirrorPlane == "X" then "x" else "z"
		)
	end
end

-- Tore, Fenster, Riegel aus den Daten (nicht aus Parts). Liefert pro Ring die Durchgänge samt gespiegelten.
local function checkPassages(layout: ArenaLayout.ArenaLayout): { [ArenaLayout.RingWall]: { Passage } }
	local minGate = layout.MinGateWidth
	local minGap = layout.MinObstacleGap or ArenaLayout.DefaultMinObstacleGap
	local low, high = RingGeometry.halfRange(layout.MirrorPlane)
	local result: { [ArenaLayout.RingWall]: { Passage } } = {}

	for _, ring in layout.RingWalls or {} do
		local innerRadius = ring.Radius - ring.Thickness / 2
		local passages: { Passage } = {}

		-- Breite = Sehne an der Ring-Innenseite, die schmalste Stelle (RingGeometry.gateHalfAngle).
		local function addPassage(kind: string, name: string, angle: number, width: number)
			local label = string.format("%s %s/%s", kind, ring.Name, name)
			if minGate and width < minGate then
				fail("%s: Breite %.1f unter MinGateWidth %.1f", label, width, minGate)
			end
			if width / 2 >= innerRadius then
				fail("%s: Breite %.1f passt nicht in den Ring (Innenradius %.1f)", label, width, innerRadius)
			end
			local half = RingGeometry.gateHalfAngle(width, innerRadius)
			local onPlane = math.abs(angle - low) <= ANGLE_CHECK_TOLERANCE or math.abs(angle - high) <= ANGLE_CHECK_TOLERANCE
			if onPlane then
				-- Mitteltor: Hälfte A baut ihre Hälfte, die Spiegelung ergänzt den Rest. Ein Eintrag genügt.
				table.insert(passages, { Name = label, Center = angle, Half = half })
				return
			end
			if angle - half < low or angle + half > high then
				fail(
					"%s: Winkel %.2f ± %.2f ragt über Hälfte A (%d bis %d) hinaus, Mitteltore nur genau auf %d oder %d",
					label,
					angle,
					half,
					low,
					high,
					low,
					high
				)
			end
			table.insert(passages, { Name = label, Center = angle, Half = half })
			table.insert(passages, {
				Name = label .. " (gespiegelt)",
				Center = RingGeometry.mirrorAngle(layout.MirrorPlane, angle),
				Half = half,
			})
		end

		for _, gap in ring.Gaps do
			addPassage("Tor", gap.Name, gap.Angle, gap.Width)
		end
		for _, window in ring.Windows do
			local label = string.format("Fenster %s/%s", ring.Name, window.Name)
			local height = window.YMax - window.YMin
			if minGate and height < minGate then
				fail("%s: Höhe %.1f (Y %.1f bis %.1f) unter MinGateWidth %.1f", label, height, window.YMin, window.YMax, minGate)
			end
			addPassage("Fenster", window.Name, window.Angle, window.Width)
		end

		-- Abstände zwischen Durchgängen desselben Rings: gemessen als Sehne an der Innenseite (schmalste Mauer).
		for i = 1, #passages do
			for j = i + 1, #passages do
				local a, b = passages[i], passages[j]
				local gapAngle = angleDistance(a.Center, b.Center) - a.Half - b.Half
				if gapAngle < 0 then
					fail("%s und %s überlappen (um %.2f Grad)", a.Name, b.Name, -gapAngle)
				end
				local wall = 2 * innerRadius * math.sin(math.rad(gapAngle) / 2)
				if wall < minGap then
					fail("%s und %s: Mauer dazwischen %.1f breit, nötig %.1f", a.Name, b.Name, wall, minGap)
				end
			end
		end
		result[ring] = passages
	end

	for _, spoke in layout.Spokes or {} do
		if spoke.Angle < low - ANGLE_CHECK_TOLERANCE or spoke.Angle > high + ANGLE_CHECK_TOLERANCE then
			fail("Riegel %s: Winkel %.2f liegt nicht in Hälfte A (%d bis %d)", spoke.Name, spoke.Angle, low, high)
		end
	end
	for _, spoke in layout.CenterSpokes or {} do
		if angleDistance(spoke.Angle, low) > ANGLE_CHECK_TOLERANCE and angleDistance(spoke.Angle, high) > ANGLE_CHECK_TOLERANCE then
			fail("Mittelriegel %s: Winkel %.2f liegt nicht auf der Mittelebene (%d oder %d)", spoke.Name, spoke.Angle, low, high)
		end
	end
	for _, list in { layout.Spokes or {}, layout.CenterSpokes or {} } do
		for _, spoke in list do
			for index, opening in spoke.Openings or {} do
				local height = opening.YMax - opening.YMin
				if minGate and height < minGate then
					fail("Riegel %s Durchlass %d: Höhe %.1f unter MinGateWidth %.1f", spoke.Name, index, height, minGate)
				end
			end
		end
	end
	return result
end

-- Höhenschichten (T-050): Riegel mit eigener Höhe und Bogen-Plattformen.
-- Riegel: entweder ganz geschlossen (Boden bis Decke, nur Durchlässe offen) oder eine Plattform mit passierbarem
-- Raum darunter bzw. darüber (RingGeometry.spokeClosure). Ein Riegel dazwischen ist ein Fehler.
-- Plattformen: gültige Masse, Hälfte A (Ledges) bzw. genau auf der Mittelebene (CenterLedges, Toleranz 0,01 Grad).
local function checkHeightLayers(layout: ArenaLayout.ArenaLayout)
	local low, high = RingGeometry.halfRange(layout.MirrorPlane)
	local contact = layout.ContactTolerance or ArenaLayout.DefaultContactTolerance
	local passable = layout.MinGateWidth or contact
	if layout.Spokes or layout.CenterSpokes then
		local bottomY, topY = floorTopY(layout), ceilingHeight(layout)
		for _, list in { layout.Spokes or {}, layout.CenterSpokes or {} } do
			for _, spoke in list do
				local closure, free = RingGeometry.spokeClosure(spoke, bottomY, topY, contact, passable)
				if closure == "Gap" then
					fail(
						"Riegel %s: %.1f Studs frei zu Boden oder Decke, weder geschlossen (≤ %.1f) noch passierbar (≥ %.1f)",
						spoke.Name,
						free,
						contact,
						passable
					)
				end
			end
		end
	end

	local function checkLedge(ledge: ArenaLayout.Ledge, onPlane: boolean)
		local kind = if onPlane then "Mittelplattform" else "Plattform"
		if ledge.RadiusFrom <= 0 or ledge.RadiusTo <= ledge.RadiusFrom then
			fail("%s %s: Radien %.1f bis %.1f ungültig", kind, ledge.Name, ledge.RadiusFrom, ledge.RadiusTo)
		end
		if ledge.ArcLength <= 0 or ledge.YMax <= ledge.YMin then
			fail("%s %s: Bogenlänge %.1f oder Höhe Y %.1f bis %.1f ungültig", kind, ledge.Name, ledge.ArcLength, ledge.YMin, ledge.YMax)
		end
		local half = RingGeometry.ledgeHalfSpan(ledge)
		if onPlane then
			if angleDistance(ledge.Angle, low) > ANGLE_CHECK_TOLERANCE and angleDistance(ledge.Angle, high) > ANGLE_CHECK_TOLERANCE then
				fail("%s %s: Winkel %.2f liegt nicht auf der Mittelebene (%d oder %d)", kind, ledge.Name, ledge.Angle, low, high)
			end
		elseif ledge.Angle - half < low or ledge.Angle + half > high then
			fail("%s %s: Winkel %.2f ± %.2f ragt über Hälfte A (%d bis %d) hinaus", kind, ledge.Name, ledge.Angle, half, low, high)
		end
	end
	for _, ledge in layout.Ledges or {} do
		checkLedge(ledge, false)
	end
	for _, ledge in layout.CenterLedges or {} do
		checkLedge(ledge, true)
	end
end

-- Ringe und Riegel ohne eigene Obergrenze reichen bis zur Decke: dann muss der Deckel aktiv sein.
local function checkCeiling(layout: ArenaLayout.ArenaLayout)
	local reachesCeiling: string? = nil
	if layout.RingWalls and #layout.RingWalls > 0 then
		reachesCeiling = "Ring " .. layout.RingWalls[1].Name
	end
	for _, list in { layout.Spokes or {}, layout.CenterSpokes or {} } do
		for _, spoke in list do
			if spoke.YMax == nil and not reachesCeiling then
				reachesCeiling = "Riegel " .. spoke.Name
			end
		end
	end
	if reachesCeiling and not (layout.Lid and layout.Lid.Enabled) then
		fail(
			"Lid.Enabled muss true sein: %s reicht bis zur Decke %.1f (MaxHeight + CeilingClearance)",
			reachesCeiling,
			ceilingHeight(layout)
		)
	end
end

local function checkFlightZone(layout: ArenaLayout.ArenaLayout, solids: { Solid }, crystals: { CrystalSpawnInfo })
	local maxHorizontal = ArenaConfig.Radius - ArenaConfig.SoftZoneWidth
	local maxTop = ArenaConfig.MaxHeight - ArenaConfig.SoftZoneWidth
	local bounds = layout.Bounds
	local center = Vector2.new(ArenaConfig.Center.X, ArenaConfig.Center.Z)

	if layout.BoundsRadius then
		-- Kreisförmiger Modus-Bereich (T-046): die Bounds-Box ist nur das umschliessende Quadrat, ihre Ecken zählen nicht.
		if layout.BoundsRadius > maxHorizontal then
			fail("BoundsRadius %.1f grösser als erlaubt %.1f", layout.BoundsRadius, maxHorizontal)
		end
		-- Der Modus-Bereich muss vor der äussersten geschlossenen Mauer enden.
		local outermost: ArenaLayout.RingWall? = nil
		for _, ring in layout.RingWalls or {} do
			if #ring.Gaps == 0 and #ring.Windows == 0 and (not outermost or ring.Radius > outermost.Radius) then
				outermost = ring
			end
		end
		if outermost then
			local clearance = layout.MinCrystalClearance or ArenaLayout.DefaultMinCrystalClearance
			local allowed = outermost.Radius - outermost.Thickness / 2 - clearance
			if layout.BoundsRadius > allowed then
				fail("BoundsRadius %.1f ragt in die Mauer %s: erlaubt höchstens %.1f", layout.BoundsRadius, outermost.Name, allowed)
			end
		end
	else
		for _, x in { bounds.Min.X, bounds.Max.X } do
			for _, z in { bounds.Min.Z, bounds.Max.Z } do
				local distance = horizontalDistance(Vector3.new(x, 0, z), ArenaConfig.Center)
				if distance > maxHorizontal then
					fail("Bounds-Ecke (%.1f, %.1f) liegt %.1f von der Mitte, erlaubt %.1f", x, z, distance, maxHorizontal)
				end
			end
		end
	end
	if bounds.Max.Y > maxTop then
		fail("Bounds.Max.Y %.1f über Obergrenze %.1f", bounds.Max.Y, maxTop)
	end

	for _, solid in solids do
		local distance = farthestHorizontal(solid, center)
		if distance > maxHorizontal then
			fail("%s liegt %.1f von der Mitte, erlaubt %.1f", solid.Name, distance, maxHorizontal)
		end
		if not solid.IsCeilingPiece and solid.YMax > maxTop then
			fail("%s Oberkante %.1f über Obergrenze %.1f", solid.Name, solid.YMax, maxTop)
		end
		if solid.YMin <= ArenaConfig.MinHeight then
			fail("%s Unterkante %.1f nicht über Untergrenze %.1f", solid.Name, solid.YMin, ArenaConfig.MinHeight)
		end
	end

	local floor = layout.SafetyFloor
	if floor and floor.Enabled and floor.Y - floor.Size.Y / 2 <= ArenaConfig.MinHeight then
		fail("SafetyFloor Unterkante %.1f nicht über Untergrenze %.1f", floor.Y - floor.Size.Y / 2, ArenaConfig.MinHeight)
	end

	for _, crystal in crystals do
		local position = crystal.Position
		local distance = horizontalDistance(position, ArenaConfig.Center)
		if distance > maxHorizontal then
			fail("CrystalSpawn_A_%s liegt %.1f von der Mitte, erlaubt %.1f", crystal.Id, distance, maxHorizontal)
		end
		if position.Y > maxTop then
			fail("CrystalSpawn_A_%s Y %.1f über Obergrenze %.1f", crystal.Id, position.Y, maxTop)
		end
		if position.Y <= ArenaConfig.MinHeight then
			fail("CrystalSpawn_A_%s Y %.1f nicht über Untergrenze %.1f", crystal.Id, position.Y, ArenaConfig.MinHeight)
		end
	end
end

local function checkMirrorPlane(layout: ArenaLayout.ArenaLayout, solids: { Solid }, crystals: { CrystalSpawnInfo })
	local minDistance = layout.CrystalMarkerSize.X
	for _, crystal in crystals do
		local distance = math.abs(planeCoordinate(layout, crystal.Position))
		if distance <= minDistance then
			fail("CrystalSpawn_A_%s Abstand zur Mittelebene %.2f, nötig > %.2f", crystal.Id, distance, minDistance)
		end
	end

	for _, solid in solids do
		local min, max = planeExtent(layout, solid)
		if solid.IsCenterPiece then
			local middle = (min + max) / 2
			if math.abs(middle) > CENTER_PIECE_TOLERANCE then
				fail("%s Mittelpunkt %.2f liegt nicht auf der Mittelebene (Toleranz %.2f)", solid.Name, middle, CENTER_PIECE_TOLERANCE)
			end
		elseif min < -solid.PlaneTolerance and max > solid.PlaneTolerance then
			fail("%s schneidet die Mittelebene (Kanten %.2f bis %.2f)", solid.Name, min, max)
		end
	end
end

-- Riegel müssen an beiden Enden einen Ring berühren und mit den Seitenflächen genug Abstand zu Toren und
-- Fenstern dieses Rings halten (gemessen an der berührten Ringfläche).
local function checkSpokes(layout: ArenaLayout.ArenaLayout, passages: { [ArenaLayout.RingWall]: { Passage } })
	local rings = layout.RingWalls or {}
	local contact = layout.ContactTolerance or ArenaLayout.DefaultContactTolerance
	local minGap = layout.MinObstacleGap or ArenaLayout.DefaultMinObstacleGap

	-- `face`: Ringfläche, an der der Riegel endet: +1 Aussenseite des inneren Rings, -1 Innenseite des äusseren.
	local function checkEnd(spoke: ArenaLayout.Spoke, endName: string, radius: number, face: number)
		local touched: ArenaLayout.RingWall? = nil
		local nearest = math.huge
		for _, ring in rings do
			local distance = math.abs(ring.Radius + face * ring.Thickness / 2 - radius)
			nearest = math.min(nearest, distance)
			if distance <= contact and not touched then
				touched = ring
			end
		end
		if not touched then
			fail("Riegel %s: Ende %s bei Radius %.1f berührt keinen Ring (nächste Ringfläche %.1f entfernt, erlaubt %.1f)", spoke.Name, endName, radius, nearest, contact)
		end
		local ring = touched :: ArenaLayout.RingWall
		local sideHalf = math.deg(math.asin(spoke.Thickness / 2 / radius))
		for _, passage in passages[ring] or {} do
			local gapAngle = angleDistance(spoke.Angle, passage.Center) - passage.Half - sideHalf
			local arc = 2 * radius * math.sin(math.rad(gapAngle) / 2)
			if gapAngle < 0 then
				fail("Riegel %s: Seite an Ring %s liegt in %s (überlappt um %.2f Grad)", spoke.Name, ring.Name, passage.Name, -gapAngle)
			elseif arc < minGap then
				fail("Riegel %s: Abstand zu %s an der Fläche von Ring %s (Radius %.1f) %.1f, nötig %.1f", spoke.Name, passage.Name, ring.Name, radius, arc, minGap)
			end
		end
	end

	for _, list in { layout.Spokes or {}, layout.CenterSpokes or {} } do
		for _, spoke in list do
			checkEnd(spoke, "RadiusFrom", spoke.RadiusFrom, 1)
			checkEnd(spoke, "RadiusTo", spoke.RadiusTo, -1)
		end
	end
end

-- Spalt-Regel: Ist ein Teil ein Mauer-Bauteil, muss der Abstand ≤ ContactTolerance (verbunden) oder
-- ≥ MinObstacleGap sein, ausser ein drittes festes Teil füllt den Zwischenraum. Alte Bauteile unter sich: ≥ MinObstacleGap.
-- Hort gegen Mauer-Bauteil: ≤ ContactTolerance oder ≥ HoardWallMinGap (eigener Wert, GDD M22).
local function checkObstacleGap(layout: ArenaLayout.ArenaLayout, solids: { Solid })
	local minGap = layout.MinObstacleGap or ArenaLayout.DefaultMinObstacleGap
	local hoardGap = layout.HoardWallMinGap or ArenaLayout.DefaultHoardWallMinGap
	local contact = layout.ContactTolerance or ArenaLayout.DefaultContactTolerance
	for i = 1, #solids do
		local a = solids[i]
		for j = i + 1, #solids do
			local b = solids[j]
			local isVaultPair = a.Kind == "Vault" or b.Kind == "Vault"
			local relevant = if isVaultPair then (a.Kind == "Wall" or b.Kind == "Wall") else true
			local required = if isVaultPair then hoardGap else minGap
			if a.Group ~= b.Group and relevant and hullDistance(a, b) < required then
				local gap = separation(a, b)
				if isVaultPair then
					if gap > contact and gap < required then
						fail("%s und %s: Spalt %.1f, nötig ≤ %.1f (verbunden) oder ≥ %.1f (HoardWallMinGap)", a.Name, b.Name, gap, contact, required)
					end
				elseif a.Kind == "Wall" or b.Kind == "Wall" then
					if
						gap > contact
						and gap < minGap
						and not isAttachedTo(a, b.Group, solids, contact)
						and not isAttachedTo(b, a.Group, solids, contact)
						and not isBridged(a, b, solids)
					then
						fail("%s und %s: Spalt %.1f, nötig ≤ %.1f (verbunden) oder ≥ %.1f", a.Name, b.Name, gap, contact, minGap)
					end
				elseif gap < minGap then
					fail("%s und %s: Abstand %.1f, nötig %.1f", a.Name, b.Name, gap, minGap)
				end
			end
		end
	end
end

local function insideBounds(layout: ArenaLayout.ArenaLayout, position: Vector3): boolean
	local min, max = layout.Bounds.Min, layout.Bounds.Max
	if position.Y < min.Y or position.Y > max.Y then
		return false
	end
	if layout.BoundsRadius then
		return horizontalDistance(position, ArenaConfig.Center) <= layout.BoundsRadius
	end
	return position.X >= min.X and position.X <= max.X and position.Z >= min.Z and position.Z <= max.Z
end

-- Horte zählen als feste Teile (Kontakt mit dem Boden erlaubt), liegen in den Bounds und dringen nicht ein.
local function checkVaults(layout: ArenaLayout.ArenaLayout, solids: { Solid })
	local contact = layout.ContactTolerance or ArenaLayout.DefaultContactTolerance
	for _, vault in solids do
		if vault.Kind == "Vault" then
			for _, other in solids do
				if other.Kind ~= "Vault" and hullDistance(vault, other) <= 0 then
					local _, penetration = separation(vault, other)
					if penetration > contact then
						fail("%s dringt %.1f in %s ein, erlaubt %.1f", vault.Name, penetration, other.Name, contact)
					end
				end
			end
		end
	end
	-- Alle Ecken beider Horte horizontal, nicht nur die Mitte. Höhe: Mitte des Horts in den Bounds und
	-- Oberkante ≤ Bounds.Max.Y (der Hort steht auf dem Boden, seine Unterkante liegt unter Bounds.Min.Y).
	for _, vault in solids do
		if vault.Kind == "Vault" then
			local middleY = (vault.YMin + vault.YMax) / 2
			if vault.YMax > layout.Bounds.Max.Y then
				fail("%s: Oberkante %.1f über Bounds.Max.Y %.1f", vault.Name, vault.YMax, layout.Bounds.Max.Y)
			end
			for _, corner in vault.Corners do
				if not insideBounds(layout, Vector3.new(corner.X, middleY, corner.Y)) then
					fail("%s: Ecke bei (%.1f, %.1f) liegt ausserhalb der Bounds", vault.Name, corner.X, corner.Y)
				end
			end
		end
	end
end

local function checkCrystalClearance(layout: ArenaLayout.ArenaLayout, solids: { Solid }, crystals: { CrystalSpawnInfo })
	local minClearance = layout.MinCrystalClearance or ArenaLayout.DefaultMinCrystalClearance
	for _, crystal in crystals do
		for _, solid in solids do
			local distance = distanceToSolid(crystal.Position, solid)
			if distance < minClearance then
				fail("CrystalSpawn_A_%s und %s: Abstand %.1f, nötig %.1f", crystal.Id, solid.Name, distance, minClearance)
			end
		end
	end
end

-- `crystals`: Fundorte der Hälfte A. Hälfte B ist gespiegelt und braucht keine eigene Prüfung.
function ArenaValidator.validate(layout: ArenaLayout.ArenaLayout, crystals: { CrystalSpawnInfo })
	local startTime = os.clock()
	checkBoundsSymmetry(layout)
	checkMirrorCenter(layout)
	local passages = checkPassages(layout)
	checkCeiling(layout)
	checkHeightLayers(layout)
	local solids = collectSolids(layout)
	checkFlightZone(layout, solids, crystals)
	checkMirrorPlane(layout, solids, crystals)
	checkSpokes(layout, passages)
	checkObstacleGap(layout, solids)
	checkVaults(layout, solids)
	checkCrystalClearance(layout, solids, crystals)
	if layout.RingWalls and #layout.RingWalls > 0 then
		MazeGraph.check(layout)
	end
	print(string.format("ArenaValidator: Layout geprüft in %.1f ms (%d feste Teile)", (os.clock() - startTime) * 1000, #solids))
end

return ArenaValidator
