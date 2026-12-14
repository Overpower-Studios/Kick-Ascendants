--!strict
-- Respawn (T-018): Charaktere werden hier geladen (CharacterAutoLoads = false).
-- Tod -> RespawnDelay -> Charakter laden (Platzierung am Team-Spawn macht MatchService per CharacterAdded),
-- danach Spawnschutz per ForceField. Attribut RespawnAt (Server-Zeit) am Player waehrend der Wartezeit.
-- Respawn nur in Waiting/Countdown/Running; in Ended nicht.
-- Zyklusstart (Countdown): lebende Spieler mit Team werden nur an den Spawn versetzt (Health max, neuer Spawnschutz),
-- tote Spieler / Spieler ohne Charakter (auch Zuschauer) werden geladen. Ein laufender Ladevorgang wird nie doppelt ausgeloest.
-- Respawn-Dauer: LoadCharacter yieldet ca. 0,3 s (Avatar-Laden; ein HumanoidDescription-Cache brachte im Test keinen Gewinn).
-- Daher startet der Ladevorgang um die zuletzt gemessene Ladedauer frueher, damit der Charakter genau nach RespawnDelay erscheint.
-- Schadensquellen muessen Humanoid:TakeDamage nutzen, damit das ForceField wirkt.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MatchData = require(Shared.Data.Match)
local MatchService = require(script.Parent.MatchService)

local ATTR_RESPAWN_AT = "RespawnAt"
local ROOT_WAIT_TIMEOUT = 10 -- Sekunden, bis auf Humanoid/HumanoidRootPart gewartet wird
local PROTECTION_NAME = "SpawnProtection"
local ASSUMED_LOAD_TIME = 0.3 -- Sekunden, Ladedauer-Annahme bis zur ersten Messung
local MAX_LOAD_LEAD = 1 -- Sekunden, hoechstens so frueh wird der Ladevorgang vorgezogen

local RespawnService = {}

local diedEvent = Instance.new("BindableEvent")
-- Feuert (player: Player, deathPosition: Vector3)
RespawnService.Died = diedEvent.Event

local started = false
local connections: { RBXScriptConnection } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local diedConnections: { [Player]: RBXScriptConnection } = {}
local respawnTokens: { [Player]: number } = {} -- erhoeht bei jedem Tod/Spawn; entwertet ausstehende Respawns
local loading: { [Player]: boolean } = {} -- true, solange ein Ladevorgang laeuft
local loadDurations: { [Player]: number } = {} -- zuletzt gemessene Ladedauer in Sekunden
local hasLoaded: { [Player]: boolean } = {} -- Spieler hatte bereits mindestens einen Ladevorgang

local function invalidate(player: Player): number
	local token = (respawnTokens[player] or 0) + 1
	respawnTokens[player] = token
	return token
end

local function applyProtection(character: Model)
	local old = character:FindFirstChild(PROTECTION_NAME)
	if old then
		old:Destroy()
	end
	local forceField = Instance.new("ForceField")
	forceField.Name = PROTECTION_NAME
	forceField.Parent = character
	task.delay(MatchData.SpawnProtection, function()
		if forceField.Parent then
			forceField:Destroy()
		end
	end)
end

local function loadCharacter(player: Player)
	if not started or player.Parent ~= Players or loading[player] then
		return
	end
	invalidate(player)
	player:SetAttribute(ATTR_RESPAWN_AT, nil)
	loading[player] = true
	local startTime = os.clock()
	pcall(function()
		player:LoadCharacter() -- yieldet bis zum Spawn (ca. 0,3 s Avatar-Laden)
	end)
	loading[player] = nil
	-- Erste Ladung (kalt, kein Respawn) zaehlt nicht fuer die Vorlaufzeit.
	if hasLoaded[player] then
		loadDurations[player] = os.clock() - startTime
	end
	hasLoaded[player] = true
end

local function isAlive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and character ~= nil and character:IsDescendantOf(workspace)
end

local function canRespawnNow(): boolean
	return MatchService.getPhase() ~= "Ended"
end

local function onDied(player: Player, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local position = if root and root:IsA("BasePart") then root.Position else character:GetPivot().Position
	diedEvent:Fire(player, position)

	if not canRespawnNow() then
		return -- naechster Zyklus (Countdown) spawnt neu
	end
	local token = invalidate(player)
	player:SetAttribute(ATTR_RESPAWN_AT, workspace:GetServerTimeNow() + MatchData.RespawnDelay)
	-- Ladevorgang um die gemessene Ladedauer vorziehen, damit der Charakter nach RespawnDelay erscheint.
	local lead = math.clamp(loadDurations[player] or ASSUMED_LOAD_TIME, 0, MAX_LOAD_LEAD)
	task.delay(math.max(0, MatchData.RespawnDelay - lead), function()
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
	loading[player] = nil
	loadDurations[player] = nil
	hasLoaded[player] = nil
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

-- Neuer Zyklus: lebende Spieler mit Team werden nicht neu geladen, sondern an den Spawn versetzt
-- (Health max, neuer Spawnschutz). Tote Spieler und Spieler ohne Charakter (auch Zuschauer) werden geladen.
-- Spieler, deren Ladevorgang gerade laeuft, werden uebersprungen.
local function respawnAll()
	for _, player in Players:GetPlayers() do
		if loading[player] then
			continue
		end
		local character = player.Character
		if character and isAlive(player) then
			if player.Team ~= nil then
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.Health = humanoid.MaxHealth
				end
				applyProtection(character)
				task.spawn(MatchService.moveToSpawn, player, character)
			end
		else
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
