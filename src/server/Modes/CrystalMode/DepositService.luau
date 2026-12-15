--!strict
-- Einlagern (T-022): Je Hort ein ProximityPrompt (Halten). Der Server prueft beim Triggered alles
-- erneut: Team, Abstand (+Toleranz), getragene Kristalle, lebend, Match laeuft, Haltezeit, kein
-- Schaden waehrend des Haltens. Die Sichtbarkeit steuert nur der Client (UI/DepositPromptVisibility).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local InputConfig = require(Shared.Data.InputConfig)
local Remotes = require(Shared.Remotes)
local MatchService = require(script.Parent.Parent.Parent.Match.MatchService)
local MatchStats = require(script.Parent.Parent.Parent.Match.MatchStats)
local VaultService = require(script.Parent.VaultService)

local TAG_VAULT = "Vault"
local ATTR_TEAM = "Team"
local ATTR_CARRIED = "CarriedCrystals"
local PROMPT_NAME = "DepositPrompt"
local PROMPT_ACTION_TEXT = "Einlagern"
local PROMPT_OBJECT_TEXT = "Hort – zum Einlagern abbremsen"

type Hold = { vault: BasePart, startTime: number, endTime: number? }

local DepositService = {}

local started = false
local connections: { RBXScriptConnection } = {}
local holds: { [Player]: Hold } = {}
local lastDamage: { [Player]: number } = {} -- os.clock() des letzten HP-Verlusts
local characterConnections: { [Player]: RBXScriptConnection } = {}

local function watchCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local previous = humanoid.Health
	local connection = humanoid.HealthChanged:Connect(function(health: number)
		if health < previous then
			lastDamage[player] = os.clock()
		end
		previous = health
	end)
	local old = characterConnections[player]
	if old then
		old:Disconnect()
	end
	characterConnections[player] = connection
end

local function watchPlayer(player: Player)
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character)
			holds[player] = nil
			watchCharacter(player, character)
		end)
	)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function onHoldBegan(player: Player, vault: BasePart)
	holds[player] = { vault = vault, startTime = os.clock(), endTime = nil }
end

local function onHoldEnded(player: Player, vault: BasePart)
	local hold = holds[player]
	if hold and hold.vault == vault and hold.endTime == nil then
		hold.endTime = os.clock()
	end
end

local function onTriggered(player: Player, vault: BasePart)
	local hold = holds[player]
	holds[player] = nil
	local now = os.clock()
	if not hold or hold.vault ~= vault then
		return -- nie gehalten (gefaelschtes Triggered)
	end
	if (hold.endTime or now) - hold.startTime < CrystalData.DepositHoldTime - CrystalData.DepositHoldTolerance then
		return -- zu kurz gehalten
	end
	if not MatchService.isFightPhase() then
		return
	end
	local team = player.Team
	if not team or vault:GetAttribute(ATTR_TEAM) ~= team.Name then
		return
	end
	local root = getRoot(player)
	if not root then
		return
	end
	if (root.Position - vault.Position).Magnitude > CrystalData.DepositZoneRadius + CrystalData.DepositDistanceTolerance then
		return
	end
	local damagedAt = lastDamage[player]
	if damagedAt and damagedAt >= hold.startTime then
		return -- Schaden waehrend des Haltens
	end
	local carried = player:GetAttribute(ATTR_CARRIED)
	if type(carried) ~= "number" or carried ~= carried or carried < 1 then
		return
	end
	local amount = math.floor(carried)
	player:SetAttribute(ATTR_CARRIED, 0)
	-- Vor addCrystals zaehlen: addCrystals kann ueber ScoreChanged das Match beenden (Sudden Death),
	-- danach ignoriert MatchStats den Zuwachs.
	MatchStats.add(player, "Deposited", amount)
	VaultService.addCrystals(vault, amount)
	Remotes.CrystalFeedback:FireClient(player, CrystalData.FeedbackKind.Deposit, amount, vault.Position)
end

local function registerVault(vault: Instance)
	if not vault:IsA("BasePart") or vault:FindFirstChild(PROMPT_NAME) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ActionText = PROMPT_ACTION_TEXT
	prompt.ObjectText = PROMPT_OBJECT_TEXT
	prompt.KeyboardKeyCode = InputConfig.Keyboard.Interact
	prompt.GamepadKeyCode = InputConfig.Gamepad.Interact
	prompt.HoldDuration = CrystalData.DepositHoldTime
	prompt.MaxActivationDistance = CrystalData.DepositZoneRadius
	prompt.RequiresLineOfSight = false
	prompt.Parent = vault
	table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function(player)
		onHoldBegan(player, vault)
	end))
	table.insert(connections, prompt.PromptButtonHoldEnded:Connect(function(player)
		onHoldEnded(player, vault)
	end))
	table.insert(connections, prompt.Triggered:Connect(function(player)
		onTriggered(player, vault)
	end))
end

function DepositService.start()
	if started then
		return
	end
	started = true
	for _, vault in CollectionService:GetTagged(TAG_VAULT) do
		registerVault(vault)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(TAG_VAULT):Connect(registerVault))
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			holds[player] = nil
			lastDamage[player] = nil
			local connection = characterConnections[player]
			if connection then
				connection:Disconnect()
				characterConnections[player] = nil
			end
		end)
	)
end

return DepositService
