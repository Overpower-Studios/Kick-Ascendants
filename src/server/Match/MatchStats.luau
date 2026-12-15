--!strict
-- Spieler-Statistik pro Match (T-035). Server-autoritativ: kein Remote, nur Aufrufe aus Servercode.
-- Jeder Zaehler wird als Player-Attribut gespiegelt (Namen in Match.Stats.Attributes), damit Clients lesen koennen.
-- Zaehlen nur in Kampfphasen. Reset bei Wechsel nach Countdown; in Ended bleiben die Werte stehen.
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
local ATTRIBUTES: { [string]: string } = MatchData.Stats.Attributes

local function resetPlayer(player: Player)
	local own: { [string]: number } = {}
	for _, statId in MatchData.Stats.Order do
		own[statId] = 0
		player:SetAttribute(ATTRIBUTES[statId], 0)
	end
	counters[player] = own
end

local function resetAll()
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

function MatchStats.snapshot(): { PlayerStatsEntry }
	local result: { PlayerStatsEntry } = {}
	for _, player in Players:GetPlayers() do
		local values: { [string]: number } = {}
		for _, statId in MatchData.Stats.Order do
			values[statId] = MatchStats.get(player, statId)
		end
		table.insert(result, {
			UserId = player.UserId,
			Name = player.Name,
			DisplayName = player.DisplayName,
			TeamName = if player.Team then player.Team.Name else nil,
			Stats = values,
		})
	end
	return result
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
			counters[player] = nil
		end)
	)
	table.insert(
		connections,
		MatchService.PhaseChanged:Connect(function(newPhase)
			if newPhase == "Countdown" then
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
