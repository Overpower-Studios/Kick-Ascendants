--!strict
-- Match-Grundgeruest (T-017): Phasen Waiting -> Countdown -> Running -> Ended (-> Waiting ...),
-- Teamzuteilung ueber Roblox-Teams, Spawn am Team-Spawn der Arena.
-- Phase/Restzeit werden als Attribute an ReplicatedStorage gespiegelt (MatchPhase, MatchTimeLeft).
-- Siegermittlung (T-027) und Respawn (T-018) sind nicht Teil dieses Moduls.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MatchData = require(Shared.Data.Match)
local TestArena = require(Shared.Data.Arenas.TestArena)

export type Phase = "Waiting" | "Countdown" | "Running" | "Ended"

local ATTR_PHASE = "MatchPhase"
local ATTR_TIME_LEFT = "MatchTimeLeft"
local ATTR_TEAM = "Team"
local ARENA_FOLDER_NAME = "Arena"
local SPAWNS_FOLDER_NAME = "Spawns"
local ROOT_WAIT_TIMEOUT = 10 -- Sekunden, bis auf den HumanoidRootPart gewartet wird
local SPAWN_HEIGHT_OFFSET = 3 -- Studs ueber der Spawn-Markierung (Mitte des Parts + Hoehe)
local TICK = 1 -- Sekunden zwischen Timer-Aktualisierungen
local WAIT_POLL = 0.25 -- Sekunden, Abfrage-Intervall in Waiting

local MatchService = {}

local phaseEvent = Instance.new("BindableEvent")
-- Feuert (neuePhase: Phase, altePhase: Phase)
MatchService.PhaseChanged = phaseEvent.Event

local phase: Phase = "Waiting"
local started = false
local runId = 0 -- erhoeht bei stop(); beendet die Phasenschleife
local teams: { Team } = {}
local connections: { RBXScriptConnection } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

local function setPhase(newPhase: Phase, timeLeft: number)
	local old = phase
	phase = newPhase
	ReplicatedStorage:SetAttribute(ATTR_TIME_LEFT, timeLeft)
	ReplicatedStorage:SetAttribute(ATTR_PHASE, newPhase)
	if old ~= newPhase then
		phaseEvent:Fire(newPhase, old)
	end
end

function MatchService.getPhase(): Phase
	return phase
end

-- Team-Objekte aus den Arena-Daten (einzige Definition von Name/Farbe).
local function createTeams()
	for _, info in { TestArena.Teams.A, TestArena.Teams.B } do
		local team = Instance.new("Team")
		team.Name = info.Name
		team.TeamColor = BrickColor.new(info.Color)
		team.AutoAssignable = false
		team.Parent = Teams
		table.insert(teams, team)
	end
end

local function findSpawn(team: Team): BasePart?
	local arena = Workspace:FindFirstChild(ARENA_FOLDER_NAME)
	local spawns = arena and arena:FindFirstChild(SPAWNS_FOLDER_NAME)
	if not spawns then
		return nil
	end
	for _, child in spawns:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute(ATTR_TEAM) == team.Name then
			return child
		end
	end
	return nil
end

-- Setzt den Charakter an den Team-Spawn (Spawns sind Parts in der Luft, daher PivotTo statt SpawnLocation:
-- unabhaengig von TeamColor-Abgleich und Roblox-Spawnlogik, und von T-018 wiederverwendbar).
function MatchService.moveToSpawn(player: Player, character: Model)
	local team = player.Team
	if not team then
		return
	end
	local spawn = findSpawn(team)
	if not spawn then
		warn("MatchService: kein Spawn fuer Team " .. team.Name)
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", ROOT_WAIT_TIMEOUT)
	if not root or not character:IsDescendantOf(Workspace) or player.Team ~= team then
		return
	end
	local position = spawn.Position + Vector3.new(0, SPAWN_HEIGHT_OFFSET, 0)
	-- Blick zur Arena-Mitte (Mittelebene), auf gleicher Hoehe
	local center = Vector3.new(0, position.Y, 0)
	character:PivotTo(CFrame.lookAt(position, center))
end

local function countTeam(team: Team): number
	return #team:GetPlayers()
end

-- Kleineres Team mit freiem Platz; nil = beide voll (Zuschauer).
local function pickTeam(): Team?
	local best: Team? = nil
	for _, team in teams do
		local count = countTeam(team)
		if count < MatchData.TeamSize and (best == nil or count < countTeam(best)) then
			best = team
		end
	end
	return best
end

local function assignTeam(player: Player)
	if player.Team ~= nil then
		return
	end
	local team = pickTeam()
	if team then
		player.Team = team
		local character = player.Character
		if character then
			task.spawn(MatchService.moveToSpawn, player, character)
		end
	end
end

-- Freie Plaetze an wartende Zuschauer vergeben (nach Abgang eines Spielers).
local function fillFreeSlots()
	for _, player in Players:GetPlayers() do
		assignTeam(player)
	end
end

local function onPlayerAdded(player: Player)
	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		task.spawn(MatchService.moveToSpawn, player, character)
	end)
	assignTeam(player)
end

local function onPlayerRemoving(player: Player)
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
		characterConnections[player] = nil
	end
	-- Team ist beim Entfernen noch gesetzt; Platz erst nach dem Abgang neu vergeben.
	task.defer(fillFreeSlots)
end

-- Wartet Sekunde fuer Sekunde auf eine Phase. Gibt false zurueck, wenn abgebrochen
-- (stop() oder Abbruchbedingung). Zeit wird aus os.clock abgeleitet, damit kein Drift entsteht.
local function runTimedPhase(myRun: number, newPhase: Phase, duration: number, keepGoing: (() -> boolean)?): boolean
	local endTime = os.clock() + duration
	setPhase(newPhase, duration)
	while runId == myRun do
		local remaining = endTime - os.clock()
		if remaining <= 0 then
			ReplicatedStorage:SetAttribute(ATTR_TIME_LEFT, 0)
			return true
		end
		if keepGoing and not keepGoing() then
			return false
		end
		ReplicatedStorage:SetAttribute(ATTR_TIME_LEFT, math.ceil(remaining))
		-- bis zur naechsten ganzen Restsekunde warten
		local untilNextSecond = remaining - math.floor(remaining)
		task.wait(if untilNextSecond > 0 then untilNextSecond else TICK)
	end
	return false
end

local function enoughPlayers(): boolean
	return #Players:GetPlayers() >= MatchData.MinPlayersToStart
end

local function loop(myRun: number)
	while runId == myRun do
		setPhase("Waiting", 0)
		while runId == myRun and not enoughPlayers() do
			task.wait(WAIT_POLL)
		end
		if runId ~= myRun then
			return
		end

		if runTimedPhase(myRun, "Countdown", MatchData.PreMatchCountdown, enoughPlayers) then
			if runTimedPhase(myRun, "Running", MatchData.MatchDuration, nil) then
				if runTimedPhase(myRun, "Ended", MatchData.EndScreenDuration, nil) then
					-- naechster Zyklus
					continue
				end
			end
		end
	end
end

function MatchService.start()
	if started then
		return
	end
	started = true
	createTeams()
	table.insert(connections, Players.PlayerAdded:Connect(onPlayerAdded))
	table.insert(connections, Players.PlayerRemoving:Connect(onPlayerRemoving))
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	runId += 1
	local myRun = runId
	task.spawn(loop, myRun)
end

function MatchService.stop()
	if not started then
		return
	end
	started = false
	runId += 1
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player, connection in characterConnections do
		connection:Disconnect()
		characterConnections[player] = nil
	end
	for _, team in teams do
		team:Destroy()
	end
	table.clear(teams)
	setPhase("Waiting", 0)
end

return MatchService
