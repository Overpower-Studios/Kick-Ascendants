--!strict
-- Spieler-Statistik pro Match (T-035). Server-autoritativ: kein Remote, nur Aufrufe aus Servercode.
-- Jeder Zaehler wird als Player-Attribut gespiegelt (Namen in Match.Stats.Attributes), damit Clients lesen koennen.
-- Zaehlen nur in Kampfphasen. Reset bei Wechsel nach Countdown; in Ended bleiben die Werte stehen.
-- Verlaesst ein Spieler waehrend Running/SuddenDeath/Ended das Spiel, bleiben seine Werte (mit Name und Team) bis zum
-- naechsten Countdown in "departed" und gehen in snapshot()/pickBest ein: sein Beitrag zaehlt fuers Team und das
-- Ergebnis. Kommt dieselbe UserId im selben Match zurueck, uebernimmt sie diese Werte (kein Doppeleintrag).
-- Schnittstelle fuers Kampf-Feature: MatchStats.add(player, "Knockouts", 1) bzw. "Kicks".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MatchData = require(Shared.Data.Match)
local MatchService = require(script.Parent.MatchService)
local RespawnService = require(script.Parent.RespawnService)

export type PlayerStatsEntry = {
	UserId: number,
	Name: string,
	DisplayName: string,
	TeamName: string?,
	Stats: { [string]: number },
}

local MatchStats = {}

local started = false
local connections: { RBXScriptConnection } = {}
local counters: { [Player]: { [string]: number } } = {}
local departed: { PlayerStatsEntry } = {} -- waehrend des Matches gegangene Spieler (bis zum naechsten Countdown)
local ATTRIBUTES: { [string]: string } = MatchData.Stats.Attributes
local PHASE_ENDED: MatchService.Phase = "Ended"
local PHASE_COUNTDOWN: MatchService.Phase = "Countdown"

local function resetPlayer(player: Player)
	-- Kommt ein gegangener Spieler im selben Match zurueck, uebernimmt er seine Werte (kein Doppeleintrag, kein
	-- verlorener Beitrag). resetAll leert departed vorher, dort starten alle bei 0.
	local previous: { [string]: number }? = nil
	for index = #departed, 1, -1 do
		if departed[index].UserId == player.UserId then
			previous = departed[index].Stats
			table.remove(departed, index)
		end
	end
	local own: { [string]: number } = {}
	for _, statId in MatchData.Stats.Order do
		local value = if previous then previous[statId] or 0 else 0
		own[statId] = value
		player:SetAttribute(ATTRIBUTES[statId], value)
	end
	counters[player] = own
end

local function resetAll()
	table.clear(departed)
	for _, player in Players:GetPlayers() do
		resetPlayer(player)
	end
end

function MatchStats.add(player: Player, statId: string, amount: number)
	local attribute = ATTRIBUTES[statId]
	if attribute == nil then
		return
	end
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	if not MatchService.isFightPhase() or player.Parent ~= Players then
		return
	end
	if not counters[player] then
		resetPlayer(player)
	end
	local own = counters[player]
	if not own then
		return
	end
	local value = own[statId] + amount
	own[statId] = value
	player:SetAttribute(attribute, value)
end

function MatchStats.get(player: Player, statId: string): number
	local own = counters[player]
	if not own then
		return 0
	end
	return own[statId] or 0
end

local function entryOf(player: Player): PlayerStatsEntry
	local values: { [string]: number } = {}
	for _, statId in MatchData.Stats.Order do
		values[statId] = MatchStats.get(player, statId)
	end
	return {
		UserId = player.UserId,
		Name = player.Name,
		DisplayName = player.DisplayName,
		TeamName = if player.Team then player.Team.Name else nil,
		Stats = values,
	}
end

-- Aktuelle Spieler plus die waehrend des Matches gegangenen (Werte beim Verlassen eingefroren).
function MatchStats.snapshot(): { PlayerStatsEntry }
	local result: { PlayerStatsEntry } = {}
	for _, player in Players:GetPlayers() do
		table.insert(result, entryOf(player))
	end
	for _, entry in departed do
		table.insert(result, entry)
	end
	return result
end

local function pointsOf(entry: PlayerStatsEntry): number
	local total = 0
	for statId, weight in MatchData.Stats.BestWeights do
		total += (entry.Stats[statId] or 0) * weight
	end
	return total
end

-- true, wenn a vor b liegt: mehr Punkte, dann mehr Eingelagert, dann weniger Tode, dann kleinere UserId.
local function isBetter(a: PlayerStatsEntry, aPoints: number, b: PlayerStatsEntry, bPoints: number): boolean
	if aPoints ~= bPoints then
		return aPoints > bPoints
	end
	local aDeposited, bDeposited = a.Stats.Deposited or 0, b.Stats.Deposited or 0
	if aDeposited ~= bDeposited then
		return aDeposited > bDeposited
	end
	local aDeaths, bDeaths = a.Stats.Deaths or 0, b.Stats.Deaths or 0
	if aDeaths ~= bDeaths then
		return aDeaths < bDeaths
	end
	return a.UserId < b.UserId
end

-- Bester Spieler (UserId) oder nil. Kandidaten: Spieler des Siegerteams, bei winnerTeamName == nil
-- (Unentschieden) alle. Gewichte nur aus Match.Stats.BestWeights. Hat der Beste 0 Punkte, gibt es keinen.
-- entries = Snapshot des Abpfiffs (Standard: aktueller snapshot()).
function MatchStats.pickBest(winnerTeamName: string?, entries: { PlayerStatsEntry }?): number?
	local list = entries or MatchStats.snapshot()
	local best: PlayerStatsEntry? = nil
	local bestPoints = 0
	for _, entry in list do
		if winnerTeamName ~= nil and entry.TeamName ~= winnerTeamName then
			continue
		end
		if entry.TeamName == nil then
			continue -- ohne Team (z. B. Zuschauer) nie Bester, auch nicht bei Unentschieden
		end
		local points = pointsOf(entry)
		if best == nil or isBetter(entry, points, best, bestPoints) then
			best = entry
			bestPoints = points
		end
	end
	if best == nil or bestPoints <= 0 then
		return nil
	end
	return best.UserId
end

function MatchStats.start()
	if started then
		return
	end
	started = true
	resetAll()
	table.insert(connections, Players.PlayerAdded:Connect(resetPlayer))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			if counters[player] and (MatchService.isFightPhase() or MatchService.getPhase() == PHASE_ENDED) then
				table.insert(departed, entryOf(player))
			end
			counters[player] = nil
		end)
	)
	table.insert(
		connections,
		MatchService.PhaseChanged:Connect(function(newPhase)
			if newPhase == PHASE_COUNTDOWN then
				resetAll()
			end
		end)
	)
	table.insert(
		connections,
		RespawnService.Died:Connect(function(player: Player)
			MatchStats.add(player, "Deaths", 1)
		end)
	)
end

function MatchStats.stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	started = false
end

return MatchStats
