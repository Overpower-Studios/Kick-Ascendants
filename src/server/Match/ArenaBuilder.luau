--!strict
-- Baut die aktive Arena (Data/Arenas/Active.luau) aus Daten unter Workspace.Arena.
-- Hälfte A kommt aus den Daten, Hälfte B wird an der Mittelebene gespiegelt (GDD K-11).
-- Feste Teile liegen in Workspace.Arena.Geometry und tragen den Tag ArenaSolid.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaConfig = require(Shared.Data.ArenaConfig)
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)
local ActiveArena: ArenaLayout.ArenaLayout = require(Shared.Data.Arenas.Active)
local CrystalMode = require(Shared.Data.CrystalMode)
local ArenaValidator = require(script.Parent.ArenaValidator)
local BoundaryVisual = require(script.Parent.BoundaryVisual)
local ArenaMarkers = require(script.Parent.ArenaMarkers)
local RingGeometry = require(Shared.Arena.RingGeometry)

local ARENA_FOLDER_NAME = "Arena"
local TAG_CRYSTAL_SPAWN = "CrystalSpawn"
local TAG_VAULT = "Vault"
local TAG_SOLID = "ArenaSolid"
local ATTR_TEAM = "Team"
local ATTR_ROW = "Row"
local ROW_NONE = 0 -- Row-Attribut der Einzelnen
local MARKER_TRANSPARENCY_HIDDEN = 1
local BEACON_HEAD_MATERIAL = Enum.Material.Neon -- leuchtet auf Distanz
local CYLINDER_UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- Roblox-Zylinder liegt auf der X-Achse
local ANGLE_TOLERANCE = 1e-6 -- Grad; Vergleich von Winkeln
local FULL_TURN = 360 -- Grad
local LID_TRANSPARENCY = 1 -- Deckel ist unsichtbar

local ArenaBuilder = {}

local function mirror(position: Vector3): Vector3
	if ActiveArena.MirrorPlane == "X" then
		return Vector3.new(-position.X, position.Y, position.Z)
	end
	return Vector3.new(position.X, position.Y, -position.Z)
end

local function identity(position: Vector3): Vector3
	return position
end

local function newPart(name: string, position: Vector3, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function markSolid(part: Part): Part
	CollectionService:AddTag(part, TAG_SOLID)
	return part
end

-- Senkrecht stehender Zylinder; `center` ist die Mitte, `height` die Höhe, `diameter` der Durchmesser.
local function newUprightCylinder(
	name: string,
	center: Vector3,
	height: number,
	diameter: number,
	color: Color3,
	parent: Instance
): Part
	local part = newPart(name, center, Vector3.new(height, diameter, diameter), color, parent)
	part.Shape = Enum.PartType.Cylinder
	part.CFrame = CFrame.new(center) * CYLINDER_UPRIGHT
	return part
end

-- Pfeiler bzw. Mittelstück samt optionaler Plattform obenauf. `base` ist die Fusspunkt-Mitte.
local function buildPillar(
	name: string,
	base: Vector3,
	pillar: ArenaLayout.Pillar,
	colors: ArenaLayout.Colors,
	parent: Instance
)
	local center = base + Vector3.new(0, pillar.Height / 2, 0)
	markSolid(newUprightCylinder(name, center, pillar.Height, pillar.Diameter, colors.Geometry, parent))

	local platformSize = pillar.TopPlatformSize
	if platformSize then
		local platformCenter = base + Vector3.new(0, pillar.Height + platformSize.Y / 2, 0)
		local platformName = name .. "_Platform"
		if pillar.TopPlatformShape == "Cylinder" then
			markSolid(newUprightCylinder(platformName, platformCenter, platformSize.Y, platformSize.X, colors.Platform, parent))
		else
			markSolid(newPart(platformName, platformCenter, platformSize, colors.Platform, parent))
		end
	end
end

-- Leuchtfeuer: Modell mit Schaft und Kopf (Teamfarbe, Neon), Attribut Team am Modell.
local function buildBeacon(
	name: string,
	base: Vector3,
	beacon: ArenaLayout.Beacon,
	team: ArenaLayout.TeamInfo,
	colors: ArenaLayout.Colors,
	parent: Instance
)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute(ATTR_TEAM, team.Name)

	local shaftCenter = base + Vector3.new(0, beacon.ShaftHeight / 2, 0)
	markSolid(newUprightCylinder("Shaft", shaftCenter, beacon.ShaftHeight, beacon.ShaftDiameter, colors.Geometry, model))

	local headCenter = base + Vector3.new(0, beacon.ShaftHeight + beacon.HeadSize.Y / 2, 0)
	local head = markSolid(newPart("Head", headCenter, beacon.HeadSize, team.Color, model))
	head.Material = BEACON_HEAD_MATERIAL

	model.PrimaryPart = head
	model.Parent = parent
end

-- Windtor: alle Segmente in einem Modell, neutrale Farbe.
local function buildRing(name: string, center: Vector3, ring: ArenaLayout.Ring, colors: ArenaLayout.Colors, parent: Instance)
	local model = Instance.new("Model")
	model.Name = name
	for _, segment in RingGeometry.segments(ring, center) do
		local part = newPart(
			string.format("Segment_%02d", segment.Index),
			center,
			segment.Size,
			colors.Platform,
			model
		)
		part.CFrame = segment.CFrame
		markSolid(part)
	end
	model.Parent = parent
end

-- ---------------------------------------------------------------------------------------------
-- Ringmauer (T-046): Mauerringe mit Toren/Fenstern, Riegel, Boden, Deckel. Hälfte A wird gebaut,
-- Hälfte B ist die exakte Spiegelung der Teile von A (gleicher Index, gleiche Grösse).
-- ---------------------------------------------------------------------------------------------

local function ceilingHeight(): number
	local clearance = ActiveArena.CeilingClearance
	assert(clearance, "Arena: CeilingClearance fehlt (nötig für Ringmauern, Riegel und Deckel)")
	return ArenaConfig.MaxHeight + clearance
end

local function floorTopY(): number
	local floor = ActiveArena.Floor
	assert(floor, "Arena: Floor fehlt (nötig für Ringmauern und Riegel)")
	return floor.TopY
end

local function mirrorCFrame(cframe: CFrame): CFrame
	return CFrame.fromMatrix(mirror(cframe.Position), mirror(cframe.RightVector), mirror(cframe.UpVector))
end

local function newSolidBox(name: string, segment: RingGeometry.Segment, color: Color3, parent: Instance): Part
	local part = newPart(name, segment.CFrame.Position, segment.Size, color, parent)
	part.CFrame = segment.CFrame
	return markSolid(part)
end

local function checkGateWidth(kind: string, ring: ArenaLayout.RingWall, name: string, width: number)
	local minWidth = ActiveArena.MinGateWidth
	assert(not minWidth or width >= minWidth, string.format("Arena: %s %s/%s Breite %.1f unter MinGateWidth", kind, ring.Name, name, width))
end

local function buildRingWall(ring: ArenaLayout.RingWall, colors: ArenaLayout.Colors, parent: Instance)
	local bottomY, topY = floorTopY(), ceilingHeight()
	local maxLength = ActiveArena.SegmentMaxLength or ArenaLayout.DefaultSegmentMaxLength
	local maxAngle = ActiveArena.SegmentMaxAngle or ArenaLayout.DefaultSegmentMaxAngle
	local color = ring.Color or colors.Geometry

	for _, gap in ring.Gaps do
		checkGateWidth("Tor", ring, gap.Name, gap.Width)
	end
	for _, window in ring.Windows do
		checkGateWidth("Fenster", ring, window.Name, window.Width)
	end

	local model = Instance.new("Model")
	model.Name = "Ring_" .. ring.Name

	local index = 0
	local pieces = RingGeometry.ringWallPieces(
		ring,
		ActiveArena.MirrorPlane,
		ArenaConfig.Center,
		bottomY,
		topY,
		maxLength,
		maxAngle
	)
	for _, piece in pieces do
		local segment = piece.Segment
		index += 1
		newSolidBox(string.format("Seg_A_%02d", index), segment, color, model)
		newSolidBox(
			string.format("Seg_B_%02d", index),
			{ Index = segment.Index, CFrame = mirrorCFrame(segment.CFrame), Size = segment.Size },
			color,
			model
		)
	end
	model.Parent = parent
end

-- Riegel stehen 1 Stud tief in den Ringen (keine Lichtspalte).
local function buildSpoke(spoke: ArenaLayout.Spoke, onPlane: boolean, color: Color3, parent: Instance)
	if onPlane then
		local delta = (RingGeometry.mirrorAngle(ActiveArena.MirrorPlane, spoke.Angle) - spoke.Angle) % FULL_TURN
		assert(
			delta < ANGLE_TOLERANCE or FULL_TURN - delta < ANGLE_TOLERANCE,
			"Arena: Mittelriegel " .. spoke.Name .. " liegt nicht auf der Mittelebene"
		)
	end
	local bottomY, topY = floorTopY(), ceilingHeight()
	for k, piece in RingGeometry.spokeHeightPieces(spoke, bottomY, topY) do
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
			newSolidBox(string.format("CenterSpoke_%s_%d", spoke.Name, k), box, color, parent)
		else
			newSolidBox(string.format("Spoke_A_%s_%d", spoke.Name, k), box, color, parent)
			newSolidBox(
				string.format("Spoke_B_%s_%d", spoke.Name, k),
				{ Index = box.Index, CFrame = mirrorCFrame(box.CFrame), Size = box.Size },
				color,
				parent
			)
		end
	end
end

-- Bogen-Plattform (T-050). Mittelebene: einmal gebaut (Lage prüft ArenaValidator), sonst Hälfte A und Spiegelbild B.
local function buildLedge(ledge: ArenaLayout.Ledge, onPlane: boolean, color: Color3, parent: Instance)
	local segments = RingGeometry.ledgeSegments(ledge, {
		Center = ArenaConfig.Center,
		MaxLength = ActiveArena.SegmentMaxLength or ArenaLayout.DefaultSegmentMaxLength,
		MaxAngle = ActiveArena.SegmentMaxAngle or ArenaLayout.DefaultSegmentMaxAngle,
	})
	for k, segment in segments do
		if onPlane then
			newSolidBox(string.format("CenterLedge_%s_%d", ledge.Name, k), segment, color, parent)
		else
			newSolidBox(string.format("Ledge_A_%s_%d", ledge.Name, k), segment, color, parent)
			newSolidBox(
				string.format("Ledge_B_%s_%d", ledge.Name, k),
				{ Index = segment.Index, CFrame = mirrorCFrame(segment.CFrame), Size = segment.Size },
				color,
				parent
			)
		end
	end
end

local function buildFloor(colors: ArenaLayout.Colors, parent: Instance)
	local floor = ActiveArena.Floor
	if not floor then
		return
	end
	local center = Vector3.new(ArenaConfig.Center.X, floor.TopY - floor.Thickness / 2, ArenaConfig.Center.Z)
	markSolid(newUprightCylinder("Floor", center, floor.Thickness, floor.Radius * 2, floor.Color or colors.Platform, parent))
end

-- Unsichtbarer Deckel auf den Mauerkronen: kollidiert, ist aber nicht abfragbar und wirft keinen Schatten.
local function buildLid(colors: ArenaLayout.Colors, parent: Instance)
	local lid, floor = ActiveArena.Lid, ActiveArena.Floor
	if not lid or not lid.Enabled then
		return
	end
	assert(floor, "Arena: Lid braucht Floor (Radius)")
	local center = Vector3.new(ArenaConfig.Center.X, ceilingHeight() + lid.Thickness / 2, ArenaConfig.Center.Z)
	local part = newUprightCylinder("Lid", center, lid.Thickness, floor.Radius * 2, colors.Geometry, parent)
	part.Transparency = LID_TRANSPARENCY
	part.CanCollide = true
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
end

type CrystalEntry = ArenaValidator.CrystalSpawnInfo

-- Alle Fundorte der Hälfte A (Reihen + Einzelne).
local function collectCrystals(): { CrystalEntry }
	local entries: { CrystalEntry } = {}
	for rowIndex, row in ActiveArena.CrystalRows do
		for i = 0, row.Count - 1 do
			table.insert(entries, {
				Id = string.format("Row%d_%d", rowIndex, i + 1),
				Position = row.Start + row.Direction * (ActiveArena.CrystalSpacing * i),
				Row = rowIndex,
			})
		end
	end
	for index, single in ActiveArena.CrystalSingles do
		table.insert(entries, { Id = string.format("Single_%d", index), Position = single, Row = ROW_NONE })
	end
	return entries
end

-- Liegt die Position im Modus-Bereich? Mit BoundsRadius: Kreis um ArenaConfig.Center (nur Y aus der Box),
-- sonst die Bounds-Box.
function ArenaBuilder.inBounds(position: Vector3): boolean
	local min, max = ActiveArena.Bounds.Min, ActiveArena.Bounds.Max
	if position.Y < min.Y or position.Y > max.Y then
		return false
	end
	local radius = ActiveArena.BoundsRadius
	if radius then
		local dx, dz = position.X - ArenaConfig.Center.X, position.Z - ArenaConfig.Center.Z
		return dx * dx + dz * dz <= radius * radius
	end
	return position.X >= min.X and position.X <= max.X and position.Z >= min.Z and position.Z <= max.Z
end

local function validate(crystalEntries: { CrystalEntry }, vaultPosition: Vector3)
	local crystals: { Vector3 } = {}
	for _, entry in crystalEntries do
		table.insert(crystals, entry.Position)
	end
	assert(
		#crystals * 2 == CrystalMode.CrystalsInCirculation,
		string.format("Arena: %d Fundorte pro Hälfte, erwartet %d", #crystals, CrystalMode.CrystalsInCirculation // 2)
	)
	assert(
		ActiveArena.VaultOffset.Magnitude > CrystalMode.DepositZoneRadius,
		"Arena: Hort-Abstand muss grösser als DepositZoneRadius sein"
	)
	assert(
		mirror(ActiveArena.SpawnPosition) ~= ActiveArena.SpawnPosition,
		"Arena: Spawn darf nicht auf der Mittelebene liegen"
	)
	local all = { ActiveArena.SpawnPosition, vaultPosition }
	for _, c in crystals do
		table.insert(all, c)
	end
	for _, p in all do
		assert(ArenaBuilder.inBounds(p) and ArenaBuilder.inBounds(mirror(p)), "Arena: Position ausserhalb Bounds: " .. tostring(p))
	end
	for _, c in crystals do
		assert(mirror(c) ~= c, "Arena: Fundort liegt auf der Mittelebene: " .. tostring(c))
	end
end

local function newFolder(name: string, parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function ArenaBuilder.build(): Folder
	local crystals = collectCrystals()
	-- Layout-Prüfung vor allem anderen: bei einem Fehler wird nichts gebaut (und nichts zerstört).
	ArenaValidator.validate(ActiveArena, crystals)

	local existing = Workspace:FindFirstChild(ARENA_FOLDER_NAME)
	if existing then
		existing:Destroy()
	end

	local vaultPositionA = ActiveArena.SpawnPosition + ActiveArena.VaultOffset
	validate(crystals, vaultPositionA)

	local colors = ActiveArena.Colors or ArenaLayout.DefaultColors

	local arena = Instance.new("Folder")
	arena.Name = ARENA_FOLDER_NAME

	local geometry = newFolder("Geometry", arena)
	local spawns = newFolder("Spawns", arena)
	local vaults = newFolder("Vaults", arena)
	local crystalFolder = newFolder("CrystalSpawns", arena)

	local halves = {
		{ team = ActiveArena.Teams.A, transform = identity, suffix = "A" },
		{ team = ActiveArena.Teams.B, transform = mirror, suffix = "B" },
	}

	for _, half in halves do
		local transform = half.transform
		local team = half.team

		for index, island in ActiveArena.Islands do
			markSolid(
				newPart(
					string.format("Island_%s_%d", half.suffix, index),
					transform(island.Position),
					island.Size,
					colors.Geometry,
					geometry
				)
			)
		end

		for _, pillar in ActiveArena.Pillars or {} do
			buildPillar(
				string.format("Pillar_%s_%s", half.suffix, pillar.Name),
				transform(pillar.Position),
				pillar,
				colors,
				geometry
			)
		end

		for index, beacon in ActiveArena.Beacons or {} do
			buildBeacon(
				string.format("%s_%s_%d", beacon.Name, half.suffix, index),
				transform(beacon.Position),
				beacon,
				team,
				colors,
				geometry
			)
		end

		for index, ring in ActiveArena.Rings or {} do
			buildRing(string.format("%s_%s_%d", ring.Name, half.suffix, index), transform(ring.Center), ring, colors, geometry)
		end

		-- Spawn-Plattform bleibt in Spawns (MatchService sucht dort) und trägt zusätzlich den Tag ArenaSolid.
		local spawn = newPart(
			"Spawn_" .. team.Name,
			transform(ActiveArena.SpawnPosition),
			ActiveArena.SpawnMarkerSize,
			team.Color,
			spawns
		)
		spawn:SetAttribute(ATTR_TEAM, team.Name)
		markSolid(spawn)

		local vault =
			newPart("Vault_" .. team.Name, transform(vaultPositionA), ActiveArena.VaultSize, team.Color, vaults)
		vault:SetAttribute(ATTR_TEAM, team.Name)
		CollectionService:AddTag(vault, TAG_VAULT)

		for _, entry in crystals do
			local marker = newPart(
				string.format("CrystalSpawn_%s_%s", half.suffix, entry.Id),
				transform(entry.Position),
				ActiveArena.CrystalMarkerSize,
				team.Color,
				crystalFolder
			)
			marker:SetAttribute(ATTR_ROW, entry.Row)
			marker.Transparency = MARKER_TRANSPARENCY_HIDDEN
			marker.CanCollide = false
			marker.CanQuery = false
			marker.CanTouch = false
			CollectionService:AddTag(marker, TAG_CRYSTAL_SPAWN)
		end
	end

	-- Mittelstücke liegen auf der Mittelebene und werden einmal gebaut.
	-- Lage auf der Ebene prüft ArenaValidator (T-040 K4).
	for _, piece in ActiveArena.CenterPieces or {} do
		buildPillar("CenterPiece_" .. piece.Name, piece.Position, piece, colors, geometry)
	end

	local floor = ActiveArena.SafetyFloor
	if floor and floor.Enabled then
		-- X/Z: Mitte der Bounds (T-040 K3)
		local bounds = ActiveArena.Bounds
		local floorPosition = Vector3.new((bounds.Min.X + bounds.Max.X) / 2, floor.Y, (bounds.Min.Z + bounds.Max.Z) / 2)
		markSolid(newPart("SafetyFloor", floorPosition, floor.Size, colors.SafetyFloor, geometry))
	end

	-- Ringmauer (T-046): Boden, Ringe, Riegel, Deckel (alles optional).
	buildFloor(colors, geometry)
	for _, ring in ActiveArena.RingWalls or {} do
		buildRingWall(ring, colors, geometry)
	end
	for _, spoke in ActiveArena.Spokes or {} do
		buildSpoke(spoke, false, colors.Geometry, geometry)
	end
	for _, spoke in ActiveArena.CenterSpokes or {} do
		buildSpoke(spoke, true, colors.Geometry, geometry)
	end
	for _, ledge in ActiveArena.Ledges or {} do
		buildLedge(ledge, false, colors.Platform, geometry)
	end
	for _, ledge in ActiveArena.CenterLedges or {} do
		buildLedge(ledge, true, colors.Platform, geometry)
	end
	buildLid(colors, geometry)

	BoundaryVisual.build(ActiveArena, arena)
	ArenaMarkers.build(ActiveArena, arena)

	arena.Parent = Workspace
	return arena
end

return ArenaBuilder
