--!strict
-- Kristall-Drops (T-023, GDD K-1): Stirbt oder geht ein Traeger, fallen seine Kristalle verstreut um den
-- Todesort (DropScatterRadius). Jeder kann sie aufsammeln. Nach DropLifetime ohne Aufnahme kehren sie an
-- einen aktuell freien Fundort zurueck (Kristalle merken sich ihren alten Fundort nicht; Drops bekommen
-- beim Erzeugen und beim Ablaufen je einen freien Fundort als HomeSpawn).
-- Erhaltung: erst CarriedCrystals senken, dann CrystalField.spawnAt (Gesamtzahl bleibt 50).
-- Liegt der Todesort ausserhalb der Arena-Bounds, werden die Kristalle direkt an Fundorten erzeugt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local TestArena = require(Shared.Data.Arenas.TestArena)
local Remotes = require(Shared.Remotes)
local MatchService = require(script.Parent.Parent.Parent.Match.MatchService)
local RespawnService = require(script.Parent.Parent.Parent.Match.RespawnService)
local CrystalField = require(script.Parent.CrystalField)

local ATTR_CARRIED = "CarriedCrystals"
local ATTR_IS_DROP = "IsDrop"
local ATTR_DROP_ID = "DropId"

local CrystalDrops = {}

local started = false
local connections: { RBXScriptConnection } = {}
local nextDropId = 0

local function inBounds(position: Vector3): boolean
	local min, max = TestArena.Bounds.Min, TestArena.Bounds.Max
	return position.X >= min.X
		and position.X <= max.X
		and position.Y >= min.Y
		and position.Y <= max.Y
		and position.Z >= min.Z
		and position.Z <= max.Z
end

local function clampToBounds(position: Vector3): Vector3
	local min, max = TestArena.Bounds.Min, TestArena.Bounds.Max
	return Vector3.new(
		math.clamp(position.X, min.X, max.X),
		math.clamp(position.Y, min.Y, max.Y),
		math.clamp(position.Z, min.Z, max.Z)
	)
end

local function scatterOffset(): Vector3
	local direction = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
	if direction.Magnitude < 1e-3 then
		direction = Vector3.yAxis
	end
	-- Kubikwurzel: gleichmaessig in der Kugel
	local radius = CrystalData.DropScatterRadius * math.pow(math.random(), 1 / 3)
	return direction.Unit * radius
end

local function scheduleExpiry(crystal: BasePart, id: number)
	task.delay(CrystalData.DropLifetime, function()
		if not CrystalField.contains(crystal) or crystal:GetAttribute(ATTR_DROP_ID) ~= id then
			return -- eingesammelt, zurueckgesetzt oder Runde vorbei
		end
		crystal:SetAttribute(ATTR_DROP_ID, nil)
		local home = CrystalField.pickFreeSpawn()
		if home then
			crystal:SetAttribute("HomeSpawn", home)
		end
		CrystalField.returnHome(crystal)
	end)
end

-- Erzeugt `amount` Drops um `position`. Die Kristalle muessen vorher aus CarriedCrystals abgezogen sein.
function CrystalDrops.spawnDrops(position: Vector3, amount: number)
	local direct = not inBounds(position)
	for _ = 1, amount do
		local home = CrystalField.pickFreeSpawn()
		if not home then
			warn("CrystalDrops: keine Fundorte vorhanden")
			return
		end
		local crystal = CrystalField.spawnAt(if direct then position else clampToBounds(position + scatterOffset()), home)
		if not crystal then
			warn("CrystalDrops: Drop nicht moeglich, alle Kristalle bereits in Umlauf")
			return
		end
		if direct then
			CrystalField.returnHome(crystal)
		else
			nextDropId += 1
			crystal:SetAttribute(ATTR_IS_DROP, true)
			crystal:SetAttribute(ATTR_DROP_ID, nextDropId)
			scheduleExpiry(crystal, nextDropId)
		end
	end
	if not direct then
		Remotes.CrystalFeedback:FireAllClients(CrystalData.FeedbackKind.Dropped, amount, position)
	end
end

-- Senkt die getragene Menge des Spielers auf 0 und laesst sie bei `position` fallen.
local function dropCarried(player: Player, position: Vector3)
	local value = player:GetAttribute(ATTR_CARRIED)
	local carried = if type(value) == "number" then math.floor(value) else 0
	if carried <= 0 then
		return
	end
	player:SetAttribute(ATTR_CARRIED, 0)
	if MatchService.getPhase() ~= "Running" then
		return -- ausserhalb der Runde ist das Feld leer, nichts zu verteilen
	end
	CrystalDrops.spawnDrops(position, carried)
end

local function onPlayerRemoving(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		dropCarried(player, root.Position)
	else
		dropCarried(player, Vector3.new(math.huge, math.huge, math.huge)) -- ausserhalb Bounds -> Fundorte
	end
end

function CrystalDrops.start()
	if started then
		return
	end
	started = true
	table.insert(
		connections,
		RespawnService.Died:Connect(function(player: Player, deathPosition: Vector3)
			dropCarried(player, deathPosition)
		end)
	)
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
end

function CrystalDrops.stop()
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

return CrystalDrops
