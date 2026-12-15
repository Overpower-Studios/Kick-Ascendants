--!strict
-- Zeigt den Einlager-Prompt (T-022) nur Spielern des Hort-Teams mit getragenen Kristallen.
-- Rein clientseitige Sichtbarkeit; die Pruefung passiert serverseitig im DepositService.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local TAG_VAULT = "Vault"
local ATTR_TEAM = "Team"
local ATTR_CARRIED = "CarriedCrystals"
local PROMPT_NAME = "DepositPrompt"

local DepositPromptVisibility = {}

local started = false
local prompts: { [BasePart]: ProximityPrompt } = {}

local function refresh()
	local player = Players.LocalPlayer
	local carried = player:GetAttribute(ATTR_CARRIED)
	local hasCarried = type(carried) == "number" and carried > 0
	local teamName = if player.Team then player.Team.Name else nil
	for vault, prompt in prompts do
		prompt.Enabled = hasCarried and teamName ~= nil and vault:GetAttribute(ATTR_TEAM) == teamName
	end
end

local function track(vault: Instance)
	if not vault:IsA("BasePart") then
		return
	end
	task.spawn(function()
		local prompt = vault:WaitForChild(PROMPT_NAME, 30)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompts[vault] = prompt
			vault:GetAttributeChangedSignal(ATTR_TEAM):Connect(refresh)
			refresh()
		end
	end)
end

function DepositPromptVisibility.Start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal(ATTR_CARRIED):Connect(refresh)
	player:GetPropertyChangedSignal("Team"):Connect(refresh)
	for _, vault in CollectionService:GetTagged(TAG_VAULT) do
		track(vault)
	end
	CollectionService:GetInstanceAddedSignal(TAG_VAULT):Connect(track)
end

return DepositPromptVisibility
