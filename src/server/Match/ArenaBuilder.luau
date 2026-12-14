--!strict
-- Baut die Graybox-Testarena aus Daten (TestArena.luau) unter Workspace.Arena.
-- Hälfte A kommt aus den Daten, Hälfte B wird an der Mittelebene gespiegelt (GDD K-11).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TestArena = require(Shared.Data.Arenas.TestArena)
local CrystalMode = require(Shared.Data.CrystalMode)

local ARENA_FOLDER_NAME = "Arena"
local TAG_CRYSTAL_SPAWN = "CrystalSpawn"
local TAG_VAULT = "Vault"
local ATTR_TEAM = "Team"
local ISLAND_COLOR = Color3.fromRGB(110, 110, 115)
local MARKER_TRANSPARENCY_HIDDEN = 1

local ArenaBuilder = {}

local function mirror(position: Vector3): Vector3
	if TestArena.MirrorPlane == "X" then
		return Vector3.new(-position.X, position.Y, position.Z)
	elseif TestArena.MirrorPlane == "Z" then
		return Vector3.new(position.X, position.Y, -position.Z)
	end
	error("Unbekannte MirrorPlane: " .. TestArena.MirrorPlane)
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

-- Alle Fundort-Positionen der Hälfte A (Reihen + Einzelne).
local function collectCrystalPositions(): { Vector3 }
	local positions: { Vector3 } = {}
	for _, row in TestArena.CrystalRows do
		for i = 0, row.Count - 1 do
			table.insert(positions, row.Start + row.Direction * (TestArena.CrystalSpacing * i))
		end
	end
	for _, single in TestArena.CrystalSingles do
		table.insert(positions, single)
	end
	return positions
end

local function inBounds(position: Vector3): boolean
	local min, max = TestArena.Bounds.Min, TestArena.Bounds.Max
	return position.X >= min.X
		and position.X <= max.X
		and position.Y >= min.Y
		and position.Y <= max.Y
		and position.Z >= min.Z
		and position.Z <= max.Z
end

local function validate(crystals: { Vector3 }, vaultPosition: Vector3)
	assert(
		#crystals * 2 == CrystalMode.CrystalsInCirculation,
		string.format("TestArena: %d Fundorte pro Hälfte, erwartet %d", #crystals, CrystalMode.CrystalsInCirculation // 2)
	)
	assert(
		TestArena.VaultOffset.Magnitude > CrystalMode.DepositZoneRadius,
		"TestArena: Hort-Abstand muss grösser als DepositZoneRadius sein"
	)
	assert(
		mirror(TestArena.SpawnPosition) ~= TestArena.SpawnPosition,
		"TestArena: Spawn darf nicht auf der Mittelebene liegen"
	)
	local all = { TestArena.SpawnPosition, vaultPosition }
	for _, c in crystals do
		table.insert(all, c)
	end
	for _, p in all do
		assert(inBounds(p) and inBounds(mirror(p)), "TestArena: Position ausserhalb Bounds: " .. tostring(p))
	end
	for _, c in crystals do
		assert(mirror(c) ~= c, "TestArena: Fundort liegt auf der Mittelebene: " .. tostring(c))
	end
end

function ArenaBuilder.build(): Folder
	local existing = Workspace:FindFirstChild(ARENA_FOLDER_NAME)
	if existing then
		existing:Destroy()
	end

	local crystals = collectCrystalPositions()
	local vaultPositionA = TestArena.SpawnPosition + TestArena.VaultOffset
	validate(crystals, vaultPositionA)

	local arena = Instance.new("Folder")
	arena.Name = ARENA_FOLDER_NAME

	local islands = Instance.new("Folder")
	islands.Name = "Islands"
	islands.Parent = arena
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	spawns.Parent = arena
	local vaults = Instance.new("Folder")
	vaults.Name = "Vaults"
	vaults.Parent = arena
	local crystalFolder = Instance.new("Folder")
	crystalFolder.Name = "CrystalSpawns"
	crystalFolder.Parent = arena

	local halves = {
		{ team = TestArena.Teams.A, transform = function(p: Vector3): Vector3 return p end, suffix = "A" },
		{ team = TestArena.Teams.B, transform = mirror, suffix = "B" },
	}

	for _, half in halves do
		local transform = half.transform
		local team = half.team

		for index, island in TestArena.Islands do
			newPart(
				string.format("Island_%s_%d", half.suffix, index),
				transform(island.Position),
				island.Size,
				ISLAND_COLOR,
				islands
			)
		end

		newPart(
			"Spawn_" .. team.Name,
			transform(TestArena.SpawnPosition),
			TestArena.SpawnMarkerSize,
			team.Color,
			spawns
		):SetAttribute(ATTR_TEAM, team.Name)

		local vault = newPart("Vault_" .. team.Name, transform(vaultPositionA), TestArena.VaultSize, team.Color, vaults)
		vault:SetAttribute(ATTR_TEAM, team.Name)
		CollectionService:AddTag(vault, TAG_VAULT)

		for index, position in crystals do
			local marker = newPart(
				string.format("CrystalSpawn_%s_%d", half.suffix, index),
				transform(position),
				TestArena.CrystalMarkerSize,
				team.Color,
				crystalFolder
			)
			marker.Transparency = MARKER_TRANSPARENCY_HIDDEN
			marker.CanCollide = false
			marker.CanQuery = false
			marker.CanTouch = false
			CollectionService:AddTag(marker, TAG_CRYSTAL_SPAWN)
		end
	end

	arena.Parent = Workspace
	return arena
end

return ArenaBuilder
