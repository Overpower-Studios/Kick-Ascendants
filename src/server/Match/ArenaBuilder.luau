--!strict
-- Baut die aktive Arena (Data/Arenas/Active.luau) aus Daten unter Workspace.Arena.
-- Hälfte A kommt aus den Daten, Hälfte B wird an der Mittelebene gespiegelt (GDD K-11).
-- Feste Teile liegen in Workspace.Arena.Geometry und tragen den Tag ArenaSolid.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArenaLayout = require(Shared.Data.Arenas.ArenaLayout)
local ActiveArena: ArenaLayout.ArenaLayout = require(Shared.Data.Arenas.Active)
local CrystalMode = require(Shared.Data.CrystalMode)
local ArenaValidator = require(script.Parent.ArenaValidator)
local BoundaryVisual = require(script.Parent.BoundaryVisual)
local RingGeometry = require(script.Parent.RingGeometry)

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

local function inBounds(position: Vector3): boolean
	local min, max = ActiveArena.Bounds.Min, ActiveArena.Bounds.Max
	return position.X >= min.X
		and position.X <= max.X
		and position.Y >= min.Y
		and position.Y <= max.Y
		and position.Z >= min.Z
		and position.Z <= max.Z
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
		assert(inBounds(p) and inBounds(mirror(p)), "Arena: Position ausserhalb Bounds: " .. tostring(p))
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

	BoundaryVisual.build(ActiveArena, arena)

	arena.Parent = Workspace
	return arena
end

return ArenaBuilder
