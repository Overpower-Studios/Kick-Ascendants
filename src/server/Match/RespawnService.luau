--!strict
-- Respawn (T-018): Charaktere werden hier geladen (CharacterAutoLoads = false).
-- Tod -> RespawnDelay -> LoadCharacter (Platzierung am Team-Spawn macht MatchService per CharacterAdded),
-- danach Spawnschutz per ForceField. Attribut RespawnAt (Server-Zeit) am Player waehrend der Wartezeit.
-- Respawn nur in Waiting/Countdown/Running; in Ended nicht. Beim Wechsel in Countdown werden alle Spieler neu gespawnt.
-- Schadensquellen muessen Humanoid:TakeDamage nutzen, damit das ForceField wirkt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MatchData = require(Shared.Data.Match)
local MatchService = require(script.Parent.MatchService)

local ATTR_RESPAWN_AT = "RespawnAt"
local ROOT_WAIT_TIMEOUT = 10 -- Sekunden, bis auf Humanoid/HumanoidRootPart gewartet wird

local RespawnService = {}

local diedEvent = Instance.new("BindableEvent")
-- Feuert (player: Player, deathPosition: Vector3)
RespawnService.Died = diedEvent.Event

local started = false
local connections: { RBXScriptConnection } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local diedConnections: { [Player]: RBXScriptConnection } = {}
local respawnTokens: { [Player]: number } = {} -- erhoeht bei jedem Tod/Spawn; entwertet ausstehende Respawns

local function invalidate(player: Player): number
	local token = (respawnTokens[player] or 0) + 1
	respawnTokens[player] = token
	return token
end

local function applyProtection(character: Model)
	local forceField = Instance.new("ForceField")
	forceField.Name = "SpawnProtection"
	forceField.Parent = character
	task.delay(MatchData.SpawnProtection, function()
		if forceField.Parent then
			forceField:Destroy()
		end
	end)
end

local function loadCharacter(player: Player)
	if not started or player.Parent ~= Players then
		return
	end
	invalidate(player)
	player:SetAttribute(ATTR_RESPAWN_AT, nil)
	player:LoadCharacter() -- yieldet bis zum Spawn
end

local function canRespawnNow(): boolean
	return MatchService.getPhase() ~= "Ended"
end

local function onDied(player: Player, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local position = if root and root:IsA("BasePart") then root.Position else character:GetPivot().Position
	diedEvent:Fire(player, position)

	if not canRespawnNow() then
		return -- naechster Zyklus (Countdown) spawnt alle neu
	end
	local token = invalidate(player)
	player:SetAttribute(ATTR_RESPAWN_AT, workspace:GetServerTimeNow() + MatchData.RespawnDelay)
	task.delay(MatchData.RespawnDelay, function()
		if respawnTokens[player] ~= token then
			return
		end
		if canRespawnNow() then
			loadCharacter(player)
		else
			player:SetAttribute(ATTR_RESPAWN_AT, nil)
		end
	end)
end

local function onCharacterAdded(player: Player, character: Model)
	local previous = diedConnections[player]
	if previous then
		previous:Disconnect()
		diedConnections[player] = nil
	end
	local humanoid = character:WaitForChild("Humanoid", ROOT_WAIT_TIMEOUT)
	if not humanoid or not humanoid:IsA("Humanoid") or not character:IsDescendantOf(workspace) then
		return
	end
	applyProtection(character)
	diedConnections[player] = humanoid.Died:Once(function()
		diedConnections[player] = nil
		onDied(player, character)
	end)
end

local function onPlayerAdded(player: Player)
	playerConnections[player] = {
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end),
	}
	-- Erster Charakter fuer jeden Spieler (auch Zuschauer, auch mitten im Match).
	task.spawn(loadCharacter, player)
end

local function onPlayerRemoving(player: Player)
	invalidate(player)
	respawnTokens[player] = nil
	local list = playerConnections[player]
	if list then
		for _, connection in list do
			connection:Disconnect()
		end
		playerConnections[player] = nil
	end
	local diedConnection = diedConnections[player]
	if diedConnection then
		diedConnection:Disconnect()
		diedConnections[player] = nil
	end
end

-- Neuer Zyklus: alle Spieler (mit Team) neu spawnen. Zuschauer behalten ihren Charakter,
-- ausser sie sind tot und warten (dann gilt der normale Respawn).
local function respawnAll()
	for _, player in Players:GetPlayers() do
		if player.Team ~= nil then
			task.spawn(loadCharacter, player)
		end
	end
end

function RespawnService.start()
	if started then
		return
	end
	started = true
	Players.CharacterAutoLoads = false
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	table.insert(
		connections,
		MatchService.PhaseChanged:Connect(function(newPhase)
			if newPhase == "Countdown" then
				respawnAll()
			elseif newPhase == "Ended" then
				-- ausstehende Respawns verfallen lassen
				for _, player in Players:GetPlayers() do
					invalidate(player)
					player:SetAttribute(ATTR_RESPAWN_AT, nil)
				end
			end
		end)
	)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

function RespawnService.stop()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in playerConnections do
		onPlayerRemoving(player)
	end
	Players.CharacterAutoLoads = true
end

return RespawnService
