--!strict
-- Siegbedingung (T-027). Bei Zeitablauf von Running zaehlt der Hort-Bestand (VaultService.getTeamScore),
-- bei CountsCarriedAtEnd = true zusaetzlich das Getragene der Teammitglieder.
-- Ungleich -> Sieger, Match endet. Gleich -> Phase SuddenDeath: die erste Score-Aenderung, die einen
-- Sieger ergibt, beendet das Match sofort; ohne Aenderung bis SuddenDeathMax -> Unentschieden.
-- MatchEnded geht genau einmal pro Match an alle Clients, mit den Spielerwerten des Abpfiffs (players) und dem
-- besten Spieler (best, T-037; nur der Server berechnet ihn: MatchStats.pickBest).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local Remotes = require(Shared.Remotes)
local MatchService = require(script.Parent.Parent.Parent.Match.MatchService)
local MatchStats = require(script.Parent.Parent.Parent.Match.MatchStats)
local VaultService = require(script.Parent.VaultService)

local ATTR_CARRIED = "CarriedCrystals"

local REASON = table.freeze({
	Time = "Time",
	SuddenDeath = "SuddenDeath",
	Draw = "Draw",
})

local CrystalOutcome = {}

local started = false
local connections: { RBXScriptConnection } = {}
local suddenDeathArmed = false -- Gleichstand bei Zeitablauf, Entscheidung steht noch aus
local reported = false -- MatchEnded dieses Matches bereits gesendet

local function getTeams(): { Team }
	local result: { Team } = {}
	for _, child in Teams:GetChildren() do
		if child:IsA("Team") then
			table.insert(result, child)
		end
	end
	return result
end

local function scoreOf(team: Team): number
	local score = VaultService.getTeamScore(team)
	if CrystalData.CountsCarriedAtEnd then
		for _, player in team:GetPlayers() do
			local carried = player:GetAttribute(ATTR_CARRIED)
			if type(carried) == "number" and carried == carried then
				score += math.max(0, math.floor(carried))
			end
		end
	end
	return score
end

-- Ergebnis: Sieger (nil bei Gleichstand) und Scores je Teamname.
local function evaluate(): (Team?, { [string]: number })
	local scores: { [string]: number } = {}
	local best: Team? = nil
	local bestScore = -1
	local tie = false
	for _, team in getTeams() do
		local score = scoreOf(team)
		scores[team.Name] = score
		if score > bestScore then
			best = team
			bestScore = score
			tie = false
		elseif score == bestScore then
			tie = true
		end
	end
	return if tie then nil else best, scores
end

local function report(winner: Team?, scores: { [string]: number }, reason: string)
	if reported then
		return
	end
	reported = true
	suddenDeathArmed = false
	local winnerName = if winner then winner.Name else nil
	local players = MatchStats.snapshot() -- Stand beim Abpfiff (in Ended zaehlt MatchStats nicht mehr)
	Remotes.MatchEnded:FireAllClients({
		winner = winnerName,
		scores = scores,
		reason = reason,
		players = players,
		best = MatchStats.pickBest(winnerName, players),
	})
end

-- Handler fuer MatchService: Zeitablauf von Running.
local function onTimeUp(): MatchService.TimeUpResult
	local winner, scores = evaluate()
	if winner then
		report(winner, scores, REASON.Time)
		return "Ended"
	end
	suddenDeathArmed = true
	return "SuddenDeath"
end

local function onScoreChanged()
	if not suddenDeathArmed or MatchService.getPhase() ~= "SuddenDeath" then
		return
	end
	local winner, scores = evaluate()
	if winner then
		-- Erst Phase auf Ended (sperrt Einlagern sofort), dann MatchEnded. Entwaffnen, damit onPhase(Ended)
		-- das Match nicht als Draw meldet.
		suddenDeathArmed = false
		MatchService.finish()
		report(winner, scores, REASON.SuddenDeath)
	end
end

local function onPhase(phase: MatchService.Phase)
	if phase == "Countdown" then
		reported = false
		suddenDeathArmed = false
	elseif phase == "Ended" and suddenDeathArmed then
		-- SuddenDeath ohne Aenderung abgelaufen (oder abgebrochen)
		local _, scores = evaluate()
		report(nil, scores, REASON.Draw)
	end
end

function CrystalOutcome.start()
	if started then
		return
	end
	started = true
	MatchService.setTimeUpHandler(onTimeUp)
	table.insert(connections, VaultService.ScoreChanged:Connect(onScoreChanged))
	table.insert(connections, MatchService.PhaseChanged:Connect(onPhase))
end

function CrystalOutcome.stop()
	if not started then
		return
	end
	started = false
	MatchService.setTimeUpHandler(nil)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	suddenDeathArmed = false
end

return CrystalOutcome
