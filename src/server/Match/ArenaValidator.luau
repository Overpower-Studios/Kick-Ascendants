--!strict
-- Prüft ein Arena-Layout vor dem Bauen (T-041). Beim ersten Fehler: error mit Objektname und Messwert.
-- Feste Objekte werden als achsen-ausgerichtete Quader (AABB) betrachtet; Zylinder sind dadurch leicht
-- konservativ. ArenaConfig wird nur gelesen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared.Data.ArenaConfig)
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)
local RingGeometry = require(script.Parent.RingGeometry)

local CENTER_PIECE_TOLERANCE = 0.01 -- Studs; Mittelstück muss so genau auf der Mittelebene stehen
local SYMMETRY_TOLERANCE = 0.001 -- Studs; Bounds-Symmetrie

export type CrystalSpawnInfo = {
	Id: string, -- z. B. "Row1_1" oder "Single_2" (ohne Hälften-Suffix)
	Position: Vector3, -- Position in Hälfte A
	Row: number, -- Reihen-Nummer, 0 bei Einzelnen
}

type Box = {
	Name: string,
	Group: string, -- Teile derselben Gruppe (Pfeiler + Plattform) werden nicht gegeneinander geprüft
	Min: Vector3,
	Max: Vector3,
	IsCenterPiece: boolean,
}

local ArenaValidator = {}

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

local function newBox(name: string, group: string, center: Vector3, size: Vector3, isCenterPiece: boolean): Box
	local half = size / 2
	return { Name = name, Group = group, Min = center - half, Max = center + half, IsCenterPiece = isCenterPiece }
end

-- Pfeiler bzw. Mittelstück: ein Quader für den Schaft, optional einer für die Plattform.
local function addPillarBoxes(boxes: { Box }, name: string, base: Vector3, pillar: ArenaLayout.Pillar, isCenter: boolean)
	table.insert(
		boxes,
		newBox(
			name,
			name,
			base + Vector3.new(0, pillar.Height / 2, 0),
			Vector3.new(pillar.Diameter, pillar.Height, pillar.Diameter),
			isCenter
		)
	)
	local platformSize = pillar.TopPlatformSize
	if platformSize then
		local depth = if pillar.TopPlatformShape == "Cylinder" then platformSize.X else platformSize.Z
		table.insert(
			boxes,
			newBox(
				name .. "_Platform",
				name,
				base + Vector3.new(0, pillar.Height + platformSize.Y / 2, 0),
				Vector3.new(platformSize.X, platformSize.Y, depth),
				isCenter
			)
		)
	end
end

local function collectSolids(layout: ArenaLayout.ArenaLayout): { Box }
	local boxes: { Box } = {}
	local halves = {
		{ suffix = "A", team = layout.Teams.A, transform = identityPoint },
		{ suffix = "B", team = layout.Teams.B, transform = mirrorPoint },
	}
	for _, half in halves do
		for index, island in layout.Islands do
			local name = string.format("Island_%s_%d", half.suffix, index)
			table.insert(boxes, newBox(name, name, half.transform(layout, island.Position), island.Size, false))
		end
		for _, pillar in layout.Pillars or {} do
			local name = string.format("Pillar_%s_%s", half.suffix, pillar.Name)
			addPillarBoxes(boxes, name, half.transform(layout, pillar.Position), pillar, false)
		end
		for index, beacon in layout.Beacons or {} do
			local name = string.format("%s_%s_%d", beacon.Name, half.suffix, index)
			local base = half.transform(layout, beacon.Position)
			table.insert(
				boxes,
				newBox(
					name .. "_Shaft",
					name,
					base + Vector3.new(0, beacon.ShaftHeight / 2, 0),
					Vector3.new(beacon.ShaftDiameter, beacon.ShaftHeight, beacon.ShaftDiameter),
					false
				)
			)
			table.insert(
				boxes,
				newBox(
					name .. "_Head",
					name,
					base + Vector3.new(0, beacon.ShaftHeight + beacon.HeadSize.Y / 2, 0),
					beacon.HeadSize,
					false
				)
			)
		end
		-- Windtor: eine Gruppe, jedes Segment ein eigener Quader (Hüllbox des gedrehten Segments).
		for index, ring in layout.Rings or {} do
			local name = string.format("%s_%s_%d", ring.Name, half.suffix, index)
			for _, segment in RingGeometry.segments(ring, half.transform(layout, ring.Center)) do
				local center, size = RingGeometry.boundingBox(segment)
				table.insert(boxes, newBox(string.format("%s_Segment_%02d", name, segment.Index), name, center, size, false))
			end
		end
		local spawnName = "Spawn_" .. half.team.Name
		table.insert(
			boxes,
			newBox(spawnName, spawnName, half.transform(layout, layout.SpawnPosition), layout.SpawnMarkerSize, false)
		)
	end
	for _, piece in layout.CenterPieces or {} do
		addPillarBoxes(boxes, "CenterPiece_" .. piece.Name, piece.Position, piece, true)
	end
	return boxes
end

local function fail(message: string, ...: any)
	error("Arena-Prüfung: " .. string.format(message, ...), 0)
end

-- Horizontaler Abstand (X/Z) des am weitesten entfernten Punkts der Box zur Arena-Mitte.
local function farthestHorizontal(box: Box, center: Vector3): number
	local dx = math.max(math.abs(box.Min.X - center.X), math.abs(box.Max.X - center.X))
	local dz = math.max(math.abs(box.Min.Z - center.Z), math.abs(box.Max.Z - center.Z))
	return math.sqrt(dx * dx + dz * dz)
end

local function horizontalDistance(point: Vector3, center: Vector3): number
	return Vector2.new(point.X - center.X, point.Z - center.Z).Magnitude
end

local function distanceBetweenBoxes(a: Box, b: Box): number
	local dx = math.max(0, a.Min.X - b.Max.X, b.Min.X - a.Max.X)
	local dy = math.max(0, a.Min.Y - b.Max.Y, b.Min.Y - a.Max.Y)
	local dz = math.max(0, a.Min.Z - b.Max.Z, b.Min.Z - a.Max.Z)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function distanceToBox(point: Vector3, box: Box): number
	local dx = math.max(0, box.Min.X - point.X, point.X - box.Max.X)
	local dy = math.max(0, box.Min.Y - point.Y, point.Y - box.Max.Y)
	local dz = math.max(0, box.Min.Z - point.Z, point.Z - box.Max.Z)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function checkBoundsSymmetry(layout: ArenaLayout.ArenaLayout)
	local min = planeCoordinate(layout, layout.Bounds.Min)
	local max = planeCoordinate(layout, layout.Bounds.Max)
	if math.abs(min + max) > SYMMETRY_TOLERANCE then
		fail("Bounds sind nicht symmetrisch zur Ebene %s: Min %.2f, Max %.2f", layout.MirrorPlane, min, max)
	end
end

local function checkFlightZone(layout: ArenaLayout.ArenaLayout, solids: { Box }, crystals: { CrystalSpawnInfo })
	local maxHorizontal = ArenaConfig.Radius - ArenaConfig.SoftZoneWidth
	local maxTop = ArenaConfig.MaxHeight - ArenaConfig.SoftZoneWidth
	local bounds = layout.Bounds

	if layout.BoundsRadius then
		-- Kreisförmiger Modus-Bereich (T-046): die Bounds-Box ist nur das umschliessende Quadrat, ihre Ecken zählen nicht.
		if layout.BoundsRadius > maxHorizontal then
			fail("BoundsRadius %.1f grösser als erlaubt %.1f", layout.BoundsRadius, maxHorizontal)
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

	for _, box in solids do
		local distance = farthestHorizontal(box, ArenaConfig.Center)
		if distance > maxHorizontal then
			fail("%s liegt %.1f von der Mitte, erlaubt %.1f", box.Name, distance, maxHorizontal)
		end
		if box.Max.Y > maxTop then
			fail("%s Oberkante %.1f über Obergrenze %.1f", box.Name, box.Max.Y, maxTop)
		end
		if box.Min.Y <= ArenaConfig.MinHeight then
			fail("%s Unterkante %.1f nicht über Untergrenze %.1f", box.Name, box.Min.Y, ArenaConfig.MinHeight)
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

local function checkMirrorPlane(layout: ArenaLayout.ArenaLayout, solids: { Box }, crystals: { CrystalSpawnInfo })
	local minDistance = layout.CrystalMarkerSize.X
	for _, crystal in crystals do
		local distance = math.abs(planeCoordinate(layout, crystal.Position))
		if distance <= minDistance then
			fail("CrystalSpawn_A_%s Abstand zur Mittelebene %.2f, nötig > %.2f", crystal.Id, distance, minDistance)
		end
	end

	for _, box in solids do
		local min = planeCoordinate(layout, box.Min)
		local max = planeCoordinate(layout, box.Max)
		if box.IsCenterPiece then
			local middle = (min + max) / 2
			if math.abs(middle) > CENTER_PIECE_TOLERANCE then
				fail("%s Mittelpunkt %.2f liegt nicht auf der Mittelebene (Toleranz %.2f)", box.Name, middle, CENTER_PIECE_TOLERANCE)
			end
		elseif min < 0 and max > 0 then
			fail("%s schneidet die Mittelebene (Kanten %.2f bis %.2f)", box.Name, min, max)
		end
	end
end

local function checkObstacleGap(layout: ArenaLayout.ArenaLayout, solids: { Box })
	local minGap = layout.MinObstacleGap or ArenaLayout.DefaultMinObstacleGap
	for i = 1, #solids do
		for j = i + 1, #solids do
			local a, b = solids[i], solids[j]
			if a.Group ~= b.Group then
				local gap = distanceBetweenBoxes(a, b)
				if gap < minGap then
					fail("%s und %s: Abstand %.1f, nötig %.1f", a.Name, b.Name, gap, minGap)
				end
			end
		end
	end
end

local function checkCrystalClearance(layout: ArenaLayout.ArenaLayout, solids: { Box }, crystals: { CrystalSpawnInfo })
	local minClearance = layout.MinCrystalClearance or ArenaLayout.DefaultMinCrystalClearance
	for _, crystal in crystals do
		for _, box in solids do
			local distance = distanceToBox(crystal.Position, box)
			if distance < minClearance then
				fail("CrystalSpawn_A_%s und %s: Abstand %.1f, nötig %.1f", crystal.Id, box.Name, distance, minClearance)
			end
		end
	end
end

-- `crystals`: Fundorte der Hälfte A. Hälfte B ist gespiegelt und braucht keine eigene Prüfung.
function ArenaValidator.validate(layout: ArenaLayout.ArenaLayout, crystals: { CrystalSpawnInfo })
	local solids = collectSolids(layout)
	checkBoundsSymmetry(layout)
	checkFlightZone(layout, solids, crystals)
	checkMirrorPlane(layout, solids, crystals)
	checkObstacleGap(layout, solids)
	checkCrystalClearance(layout, solids, crystals)
end

return ArenaValidator
