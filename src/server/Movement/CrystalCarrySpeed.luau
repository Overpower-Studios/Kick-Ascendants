--!strict
-- Trage-Slowdown (T-020): uebersetzt das Player-Attribut `CarriedCrystals` in den Tempo-Modifikator "CrystalCarry".
-- Liest nur das Attribut (setzt es Fabians Kristall-Code); die Formel steckt allein in CrystalMode.getSpeedMultiplier.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrystalMode = require(ReplicatedStorage.Shared.Data.CrystalMode)
local SpeedModifiers = require(script.Parent.SpeedModifiers)

local ATTR_CARRIED = "CarriedCrystals"
local SOURCE_ID = "CrystalCarry"

local CrystalCarrySpeed = {}

local connections: { [Player]: { RBXScriptConnection } } = {}
local started = false

local function apply(player: Player)
	local value = player:GetAttribute(ATTR_CARRIED)
	local carried = if type(value) == "number" then value else 0
	SpeedModifiers.SetModifier(player, SOURCE_ID, CrystalMode.getSpeedMultiplier(carried))
end

local function track(player: Player)
	if connections[player] then
		return
	end
	connections[player] = { player:GetAttributeChangedSignal(ATTR_CARRIED):Connect(function()
		apply(player)
	end) }
	apply(player)
end

local function untrack(player: Player)
	local list = connections[player]
	if list then
		for _, connection in list do
			connection:Disconnect()
		end
		connections[player] = nil
	end
end

function CrystalCarrySpeed.start()
	if started then
		return
	end
	started = true
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(untrack)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

return CrystalCarrySpeed
