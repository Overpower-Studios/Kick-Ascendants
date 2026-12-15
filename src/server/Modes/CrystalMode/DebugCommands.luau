--!strict
-- Debug-Chatbefehle (T-025), nur in Studio (RunService:IsStudio()); auf Live-Servern ist start() ein No-op.
--   /vaultdmg <n>   n Schaden auf den gegnerischen Hort des Spielers (ohne Angreifer-Zuordnung).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local VaultService = require(script.Parent.VaultService)

local DebugCommands = {}

local started = false

local function onChatted(player: Player, message: string)
	local arg = string.match(message, "^/vaultdmg%s+(%-?%d+%.?%d*)$")
	local amount = if arg then tonumber(arg) else nil
	local team = player.Team
	if not amount or not team then
		return
	end
	for _, other in game:GetService("Teams"):GetTeams() do
		if other ~= team then
			local vault = VaultService.getVaultForTeam(other)
			if vault then
				VaultService.applyDamage(vault, amount, player)
			end
		end
	end
end

function DebugCommands.start()
	if started or not RunService:IsStudio() then
		return
	end
	started = true
	local function hook(player: Player)
		player.Chatted:Connect(function(message: string)
			onChatted(player, message)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return DebugCommands
