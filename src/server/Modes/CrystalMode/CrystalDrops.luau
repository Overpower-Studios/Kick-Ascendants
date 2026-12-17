--!strict
-- Kristall-Drops (T-023, GDD K-1): Stirbt oder geht ein Traeger, fallen seine Kristalle verstreut um den
-- Todesort (DropScatterRadius). Jeder kann sie aufsammeln. Nach DropLifetime ohne Aufnahme kehren sie an
-- einen aktuell freien Fundort zurueck (Kristalle merken sich ihren alten Fundort nicht; Drops bekommen
-- beim Erzeugen und beim Ablaufen je einen freien Fundort als HomeSpawn).
-- Erhaltung: erst CarriedCrystals senken, dann CrystalField.spawnAt (Gesamtzahl bleibt 50).
-- Todesort ausserhalb der Arena-Bounds wird geklemmt (mit BoundsRadius zusaetzlich auf den Kreis um ArenaConfig.Center).
-- T-051: Streu-Mitte und Drops halten DropWallClearance Abstand zu ArenaSolid-Teilen und zum Hort (Tag Vault); eine
-- Mitte in der Geometrie wird bis DropMaxPushDistance verschoben, sonst gehen die Kristalle an Fundorte. Nur bei
-- Abgrund (unter dem Flugraum) oder unbekannter Position gehen die Kristalle ebenfalls direkt an Fundorte.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local ActiveArena = require(Shared.Data.Arenas.Active)
local ArenaConfig = require(Shared.Data.ArenaConfig)
local Remotes = require(Shared.Remotes)
local MatchService = require(script.Parent.Parent.Parent.Match.MatchService)
local RespawnService = require(script.Parent.Parent.Parent.Match.RespawnService)
local FlightValidator = require(script.Parent.Parent.Parent.Movement.FlightValidator)
local CrystalField = require(script.Parent.CrystalField)

local ATTR_CARRIED = "CarriedCrystals"
local ATTR_IS_DROP = "IsDrop"
local ATTR_DROP_ID = "DropId"
local OBSTACLE_TAGS = { "ArenaSolid", "Vault" } -- Hindernisse fuer Drops (Hort traegt kein ArenaSolid)

local CrystalDrops = {}

local started = false
local obstacleParams = OverlapParams.new()
obstacleParams.FilterType = Enum.RaycastFilterType.Include
local nextDropId = 0

local function isFinite(position: Vector3): boolean
	local limit = 1e6
	return math.abs(position.X) < limit and math.abs(position.Y) < limit and math.abs(position.Z) < limit
end

local function clampToBounds(position: Vector3): Vector3
	local min, max = ActiveArena.Bounds.Min, ActiveArena.Bounds.Max
	local clamped = Vector3.new(
		math.clamp(position.X, min.X, max.X),
		math.clamp(position.Y, min.Y, max.Y),
		math.clamp(position.Z, min.Z, max.Z)
	)
	local radius = ActiveArena.BoundsRadius
	if radius then
		-- Kreis um die X/Z-Mitte der Arena (T-051)
		local offset = Vector3.new(clamped.X - ArenaConfig.Center.X, 0, clamped.Z - ArenaConfig.Center.Z)
		if offset.Magnitude > radius then
			local limited = offset.Unit * radius
			clamped = Vector3.new(ArenaConfig.Center.X + limited.X, clamped.Y, ArenaConfig.Center.Z + limited.Z)
		end
	end
	return clamped
end

-- Hindernisliste (Tags ArenaSolid und Vault) neu aufbauen; einmal pro spawnDrops.
local function refreshObstacles()
	local list: { Instance } = {}
	for _, tag in OBSTACLE_TAGS do
		for _, part in CollectionService:GetTagged(tag) do
			table.insert(list, part)
		end
	end
	obstacleParams.FilterDescendantsInstances = list
end

-- Frei = kein Hindernis innerhalb DropWallClearance. Zylinder zaehlen als Box (konservativ).
local function isWallClear(point: Vector3): boolean
	return #Workspace:GetPartBoundsInRadius(point, CrystalData.DropWallClearance, obstacleParams) == 0
end

-- Schiebt eine Streu-Mitte an der Wand in kleinen Schritten zum naechsten freien Punkt (hoechstens
-- DropMaxPushDistance). nil, wenn keiner frei ist.
local function findClearCenter(point: Vector3): Vector3?
	if isWallClear(point) then
		return point
	end
	local step = CrystalData.DropStepDistance
	for distance = step, CrystalData.DropMaxPushDistance, step do
		for x = -1, 1 do
			for y = -1, 1 do
				for z = -1, 1 do
					if x ~= 0 or y ~= 0 or z ~= 0 then
						local candidate = clampToBounds(point + Vector3.new(x, y, z).Unit * distance)
						if isWallClear(candidate) then
							return candidate
						end
					end
				end
			end
		end
	end
	return nil
end

-- Geht von der freien Mitte Richtung Ziel und bleibt vor dem ersten Punkt stehen, der zu dicht an einer Wand
-- liegt. So landet der Drop immer im selben Gang wie die Mitte.
local function pullBackToClear(center: Vector3, target: Vector3): Vector3
	local offset = target - center
	local steps = math.ceil(offset.Magnitude / CrystalData.DropStepDistance)
	local last = center
	for index = 1, steps do
		local candidate = center + offset * (index / steps)
		if not isWallClear(candidate) then
			break
		end
		last = candidate
	end
	return last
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

local function dropPoint(center: Vector3?): Vector3
	if not center then
		return Vector3.zero
	end
	return pullBackToClear(center, clampToBounds(center + scatterOffset()))
end

local function scheduleExpiry(crystal: BasePart, id: number)
	task.delay(CrystalData.DropLifetime, function()
		if not CrystalField.contains(crystal) or crystal:GetAttribute(ATTR_DROP_ID) ~= id then
			return -- eingesammelt, zurueckgesetzt oder Runde vorbei
		end
		crystal:SetAttribute(ATTR_DROP_ID, nil)
		local reserved = crystal:GetAttribute(CrystalField.ATTR_HOME_SPAWN)
		-- Reservierten Fundort behalten, falls noch frei; sonst einen anderen freien waehlen.
		local home = CrystalField.pickFreeSpawn(if type(reserved) == "string" then reserved else nil, crystal)
		if home then
			crystal:SetAttribute(CrystalField.ATTR_HOME_SPAWN, home)
		end
		CrystalField.returnHome(crystal)
	end)
end

-- Erzeugt `amount` Drops um `position`. Die Kristalle muessen vorher aus CarriedCrystals abgezogen sein.
-- position == nil oder Abgrund (unter dem Flugraum) -> Kristalle direkt an freien Fundorten.
-- Sonst wird der Todesort auf die Arena-Bounds geklemmt und die Drops streuen um den geklemmten Punkt.
function CrystalDrops.spawnDrops(position: Vector3?, amount: number)
	local center: Vector3? = nil
	if position and isFinite(position) and position.Y >= ArenaConfig.MinHeight then
		center = clampToBounds(position)
		refreshObstacles()
		center = findClearCenter(center) -- nil: kein freier Punkt, Kristalle gehen an Fundorte
	end
	local dropped = 0
	for _ = 1, amount do
		local home = CrystalField.pickFreeSpawn()
		if not home then
			warn("CrystalDrops: keine Fundorte vorhanden")
			break
		end
		local crystal = CrystalField.spawnAt(dropPoint(center), home)
		if not crystal then
			warn("CrystalDrops: Drop nicht moeglich, alle Kristalle bereits in Umlauf")
			break
		end
		if center then
			dropped += 1
			nextDropId += 1
			crystal:SetAttribute(ATTR_IS_DROP, true)
			crystal:SetAttribute(ATTR_DROP_ID, nextDropId)
			scheduleExpiry(crystal, nextDropId)
		else
			CrystalField.returnHome(crystal)
		end
	end
	if center and dropped > 0 then
		Remotes.CrystalFeedback:FireAllClients(CrystalData.FeedbackKind.Dropped, dropped, center)
	end
end

-- Senkt die getragene Menge des Spielers auf 0 und laesst sie bei `position` fallen.
local function dropCarried(player: Player, position: Vector3?)
	local value = player:GetAttribute(ATTR_CARRIED)
	local carried = if type(value) == "number" then math.floor(value) else 0
	if carried <= 0 then
		player:SetAttribute(CrystalData.LostOnDeathAttribute, 0) -- auch 0, damit kein alter Wert stehen bleibt
		return
	end
	player:SetAttribute(ATTR_CARRIED, 0)
	if not MatchService.isFightPhase() then
		player:SetAttribute(CrystalData.LostOnDeathAttribute, 0)
		return -- ausserhalb der Runde ist das Feld leer, nichts zu verteilen
	end
	player:SetAttribute(CrystalData.LostOnDeathAttribute, carried)
	CrystalDrops.spawnDrops(position, carried)
end

local function onPlayerRemoving(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	dropCarried(player, if root and root:IsA("BasePart") then root.Position else nil)
end

function CrystalDrops.start()
	if started then
		return
	end
	started = true
	RespawnService.Died:Connect(function(player: Player, deathPosition: Vector3)
		dropCarried(player, deathPosition)
	end)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- T-033: Absturz (unter ArenaConfig.MinHeight) laesst die Kristalle wie beim Tod fallen. Die Position liegt per
	-- Definition unter dem Flugraum und wuerde in spawnDrops als Abgrund an Fundorte gehen; deshalb vorher klemmen.
	FlightValidator.FellOut:Connect(function(player: Player, position: Vector3)
		dropCarried(player, if isFinite(position) then clampToBounds(position) else nil)
	end)
end

return CrystalDrops
