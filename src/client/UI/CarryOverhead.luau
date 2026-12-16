--!strict
-- Overhead ueber anderen Spielern: clientseitiges BillboardGui am Kopf (T-029, T-039).
-- Trage-Zaehler: sichtbar nur bei CarriedCrystals > 0, Rahmenfarbe = Teamfarbe des Traegers.
-- Lebensleiste (T-039): unter dem Zaehler (fester Platz), nur fuer Teammitglieder (Gegner nur mit
-- HudConfig.Overhead.ShowEnemyHealth). Die Roblox-Standard-Lebensanzeige ist lokal aus.
-- Kristall-Symbol ist ein Platzhalter (gedrehtes Frame), bis das Asset A-005 freigegeben ist.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrystalMode = require(ReplicatedStorage.Shared.Data.CrystalMode)
local HudConfig = require(ReplicatedStorage.Shared.Data.HudConfig)

local ATTR_CARRIED = "CarriedCrystals"
local GUI_NAME = "CarryOverhead"
local NORMAL_SIZE = UDim2.fromOffset(64, 30)
local HEAVY_SIZE = UDim2.fromOffset(96, 44)
local NORMAL_TEXT = Color3.fromRGB(255, 255, 255)
local HEAVY_TEXT = Color3.fromRGB(255, 214, 64)
local BACKGROUND = Color3.fromRGB(20, 20, 28)
local FALLBACK_TEAM_COLOR = Color3.fromRGB(200, 200, 200)
local CRYSTAL_COLOR = Color3.fromRGB(120, 220, 255)
local HEAD_OFFSET = 3 -- Studs ueber dem Kopf
local STROKE_THICKNESS = 3
local CORNER_RADIUS = 8
local FRAME_TRANSPARENCY = 0.2
local HUMANOID_WAIT_TIMEOUT = 10 -- s; max. Wartezeit auf Head/Humanoid eines neuen Charakters
local BAR_GAP = 4 -- px zwischen Zaehler und Lebensleiste
local BAR_BACK_COLOR = Color3.fromRGB(35, 38, 48)
local BAR_NORMAL_COLOR = Color3.fromRGB(95, 215, 120)
local BAR_LOW_COLOR = Color3.fromRGB(255, 90, 70)
local BAR_CORNER_RADIUS = 3

local Config = HudConfig.Overhead
-- Fester Platz: Zaehler (hoechstens HEAVY_SIZE) oben, Lebensleiste darunter
local GUI_SIZE = UDim2.fromOffset(
	math.max(HEAVY_SIZE.X.Offset, Config.HealthBarWidth),
	HEAVY_SIZE.Y.Offset + BAR_GAP + Config.HealthBarHeight
)

local CarryOverhead = {}

type Entry = {
	gui: BillboardGui,
	frame: Frame,
	bar: Frame,
	barFill: Frame,
	humanoid: Humanoid?,
	humanoidConns: { RBXScriptConnection },
	stroke: UIStroke,
	label: TextLabel,
	gem: Frame,
}

local entries: { [Player]: Entry } = {}
local playerConns: { [Player]: { RBXScriptConnection } } = {}
local started = false
local refresh: (Player) -> ()

local function destroyEntry(player: Player)
	local entry = entries[player]
	if entry then
		entries[player] = nil
		for _, c in entry.humanoidConns do
			c:Disconnect()
		end
		table.clear(entry.humanoidConns)
		entry.gui:Destroy()
	end
end

local function createGui(): Entry
	local gui = Instance.new("BillboardGui")
	gui.Name = GUI_NAME
	gui.AlwaysOnTop = true
	gui.MaxDistance = CrystalMode.OverheadMaxDistance
	gui.StudsOffsetWorldSpace = Vector3.new(0, HEAD_OFFSET, 0)
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Size = GUI_SIZE

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.fromScale(0.5, 0)
	frame.Size = NORMAL_SIZE
	frame.BackgroundColor3 = BACKGROUND
	frame.BackgroundTransparency = FRAME_TRANSPARENCY
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = STROKE_THICKNESS
	stroke.Parent = frame

	-- Platzhalter-Symbol: um 45 Grad gedrehtes Quadrat
	local gem = Instance.new("Frame")
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.fromScale(0.2, 0.5)
	gem.Size = UDim2.fromScale(0.28, 0.28)
	gem.SizeConstraint = Enum.SizeConstraint.RelativeYY
	gem.Rotation = 45
	gem.BackgroundColor3 = CRYSTAL_COLOR
	gem.BorderSizePixel = 0
	gem.Parent = frame

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(1, 0.5)
	label.Position = UDim2.fromScale(0.95, 0.5)
	label.Size = UDim2.fromScale(0.6, 0.9)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.TextColor3 = NORMAL_TEXT
	label.Text = ""
	label.Parent = frame

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromOffset(Config.HealthBarWidth, Config.HealthBarHeight)
	bar.BackgroundColor3 = BAR_BACK_COLOR
	bar.BackgroundTransparency = FRAME_TRANSPARENCY
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar.Parent = gui
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, BAR_CORNER_RADIUS)
	barCorner.Parent = bar
	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(1, 1)
	barFill.BackgroundColor3 = BAR_NORMAL_COLOR
	barFill.BorderSizePixel = 0
	barFill.Parent = bar
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, BAR_CORNER_RADIUS)
	fillCorner.Parent = barFill

	return {
		gui = gui,
		frame = frame,
		bar = bar,
		barFill = barFill,
		humanoid = nil,
		humanoidConns = {},
		stroke = stroke,
		label = label,
		gem = gem,
	}
end

local function isTeammate(player: Player): boolean
	local own = Players.LocalPlayer
	return player.Team ~= nil and own ~= nil and player.Team == own.Team
end

local function updateBar(player: Player, entry: Entry): boolean
	local humanoid = entry.humanoid
	local show = humanoid ~= nil and humanoid.MaxHealth > 0 and humanoid.Health > 0
	if show and not isTeammate(player) and not Config.ShowEnemyHealth then
		show = false
	end
	if not show or not humanoid then
		entry.bar.Visible = false
		return false
	end
	local fraction = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
	if Config.HideAtFullHealth and fraction >= 1 then
		entry.bar.Visible = false
		return false
	end
	entry.barFill.Size = UDim2.fromScale(fraction, 1)
	entry.barFill.BackgroundColor3 = if fraction < HudConfig.Health.LowHealthFraction
		then BAR_LOW_COLOR
		else BAR_NORMAL_COLOR
	entry.bar.Visible = true
	return true
end

refresh = function(player: Player)
	local entry = entries[player]
	if not entry then
		return
	end
	local barShown = updateBar(player, entry)
	local carried: any = player:GetAttribute(ATTR_CARRIED)
	local count = if typeof(carried) == "number" then math.floor(carried) else 0
	if count > 0 then
		local heavy = count >= CrystalMode.HeavyCarryThreshold
		entry.label.Text = tostring(count)
		entry.label.TextColor3 = if heavy then HEAVY_TEXT else NORMAL_TEXT
		entry.frame.Size = if heavy then HEAVY_SIZE else NORMAL_SIZE
		entry.stroke.Color = if player.Team then player.Team.TeamColor.Color else FALLBACK_TEAM_COLOR
	end
	entry.frame.Visible = count > 0
	entry.gui.Enabled = count > 0 or barShown
end

local function attach(player: Player, character: Model)
	destroyEntry(player)
	local head = character:WaitForChild("Head", HUMANOID_WAIT_TIMEOUT)
	if not head or not head:IsA("BasePart") or not character:IsDescendantOf(game) then
		return
	end
	if player.Character ~= character or not playerConns[player] then -- ersetzt oder Spieler inzwischen gegangen
		return
	end
	local entry = createGui()
	entry.gui.Adornee = head
	entry.gui.Parent = head
	entries[player] = entry

	local humanoid = character:WaitForChild("Humanoid", HUMANOID_WAIT_TIMEOUT)
	if entries[player] == entry and humanoid and humanoid:IsA("Humanoid") then
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		entry.humanoid = humanoid
		table.insert(entry.humanoidConns, humanoid.HealthChanged:Connect(function()
			refresh(player)
		end))
		table.insert(entry.humanoidConns, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
			refresh(player)
		end))
	end
	if entries[player] == entry then
		refresh(player)
	end
end

local function track(player: Player)
	if player == Players.LocalPlayer or playerConns[player] then
		return
	end
	local conns: { RBXScriptConnection } = {}
	playerConns[player] = conns
	table.insert(conns, player:GetAttributeChangedSignal(ATTR_CARRIED):Connect(function()
		refresh(player)
	end))
	table.insert(conns, player:GetPropertyChangedSignal("Team"):Connect(function()
		refresh(player)
	end))
	table.insert(conns, player.CharacterAdded:Connect(function(character)
		attach(player, character)
	end))
	table.insert(conns, player.CharacterRemoving:Connect(function(character)
		-- Nur den Eintrag dieses Charakters entfernen: kommt das Signal erst nach CharacterAdded, bleibt die neue Anzeige.
		local entry = entries[player]
		local adornee = entry and entry.gui.Adornee
		if entry and (adornee == nil or adornee:IsDescendantOf(character)) then
			destroyEntry(player)
		end
	end))
	if player.Character then
		task.spawn(attach, player, player.Character)
	end
end

local function untrack(player: Player)
	destroyEntry(player)
	local conns = playerConns[player]
	if conns then
		playerConns[player] = nil
		for _, c in conns do
			c:Disconnect()
		end
	end
end

function CarryOverhead.Start()
	if started then
		return
	end
	started = true
	local own = Players.LocalPlayer
	if own then
		own:GetPropertyChangedSignal("Team"):Connect(function()
			for other in entries do
				refresh(other)
			end
		end)
	end
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(untrack)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

return CarryOverhead
