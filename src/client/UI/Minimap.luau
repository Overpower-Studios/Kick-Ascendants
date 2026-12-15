--!strict
-- Minimap (T-030): 2D-Draufsicht (X/Z, Y wird ignoriert) in der oberen rechten Ecke.
-- Nordfest (keine Rotation nach Blickrichtung), aber fuer das eigene Team so gedreht, dass der eigene
-- Hort immer links liegt. Marker kommen aus Pools und werden mit fester Rate (MinimapUpdateRate) gesetzt.
-- Platzhalter-Formen (Quadrate/Kreise/Raute), keine Assets.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local TestArena = require(Shared.Data.Arenas.TestArena)

local TAG_CRYSTAL = "Crystal"
local TAG_VAULT = "Vault"
local ATTR_TEAM = "Team"
local ATTR_STORED = "Stored"
local ATTR_CARRIED = "CarriedCrystals"
local ATTR_IS_DROP = "IsDrop"

-- Layout. Oben rechts: T-028 (Timer/Scores) liegt mittig oben, Trage-Anzeige/Hinweise unten bzw. mittig;
-- Mobile-Sprung-/Aktionsknoepfe liegen unten rechts.
local GUI_NAME = "Minimap"
local GUI_DISPLAY_ORDER = 5
local ANCHOR_MARGIN = 8 -- px zum Bildschirmrand
local WIDTH_SCALE = 0.17 -- Anteil der Bildschirmbreite
local MAX_WIDTH = 300 -- px
local MIN_WIDTH = 130 -- px
local MAP_PADDING = 20 -- Studs Rand um die Arena-Bounds

local PANEL_COLOR = Color3.fromRGB(15, 18, 25)
local PANEL_TRANSPARENCY = 0.35
local PANEL_STROKE_COLOR = Color3.fromRGB(200, 200, 210)
local DIVIDER_COLOR = Color3.fromRGB(120, 120, 135)
local CRYSTAL_COLOR = Color3.fromRGB(150, 235, 255)
local DROP_COLOR = Color3.fromRGB(255, 255, 255)
local SELF_COLOR = Color3.fromRGB(255, 255, 255)
local CARRIER_OUTLINE = Color3.fromRGB(255, 220, 60)
local FALLBACK_TEAM_COLOR = Color3.fromRGB(170, 170, 170)

local CRYSTAL_SIZE = 4 -- px
local MATE_SIZE = 8
local SELF_SIZE = 11
local VAULT_SIZE = 20
local CARRIER_SIZE = 22
local EMPTY_VAULT_TRANSPARENCY = 0.7
local EMPTY_VAULT_TEXT_TRANSPARENCY = 0.5

local Minimap = {}

type Pool = {
	items: { Frame },
	used: number,
	shown: number,
	create: () -> Frame,
}

local started = false
local connections: { RBXScriptConnection } = {}
local gui: ScreenGui? = nil
local mapFrame: Frame? = nil

local bounds = TestArena.Bounds
local minX = bounds.Min.X - MAP_PADDING
local maxX = bounds.Max.X + MAP_PADDING
local minZ = bounds.Min.Z - MAP_PADDING
local maxZ = bounds.Max.Z + MAP_PADDING
local centerX = (bounds.Min.X + bounds.Max.X) / 2

local flipped = false -- 180 Grad gedreht (eigener Hort lag rechts)

local crystalPool: Pool
local matePool: Pool
local vaultPool: Pool
local selfMarker: Frame
local carrierMarker: Frame
local carrierLabel: TextLabel
local carrierHolder: Player? = nil

local function newPool(create: () -> Frame): Pool
	return { items = {}, used = 0, shown = 0, create = create }
end

local function acquire(pool: Pool): Frame
	pool.used += 1
	local item = pool.items[pool.used]
	if not item then
		item = pool.create()
		pool.items[pool.used] = item
	end
	item.Visible = true
	return item
end

-- Blendet alle in diesem Durchlauf nicht benutzten Eintraege aus.
local function finish(pool: Pool)
	for i = pool.used + 1, pool.shown do
		pool.items[i].Visible = false
	end
	pool.shown = pool.used
	pool.used = 0
end

-- Welt (X/Z) -> Position im Kartenrahmen (0..1). Oben = -Z, rechts = +X; bei `flipped` um 180 Grad gedreht.
local function toScale(position: Vector3): UDim2
	local u = math.clamp((position.X - minX) / (maxX - minX), 0, 1)
	local v = math.clamp((position.Z - minZ) / (maxZ - minZ), 0, 1)
	if flipped then
		u = 1 - u
		v = 1 - v
	end
	return UDim2.fromScale(u, v)
end

local function makeFrame(size: number, color: Color3, round: boolean): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Visible = false
	if round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
	frame.Parent = mapFrame
	return frame
end

local function addStroke(frame: Frame, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = frame
end

local function addLabel(parent: Frame, name: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.ZIndex = parent.ZIndex + 1
	label.Text = ""
	label.Parent = parent
	return label
end

local function createVaultMarker(): Frame
	local frame = makeFrame(VAULT_SIZE, FALLBACK_TEAM_COLOR, false)
	frame.ZIndex = 2
	addStroke(frame, Color3.new(1, 1, 1), 1)
	addLabel(frame, "Count")
	return frame
end

local function createCarrierMarker(): Frame
	local holder = makeFrame(CARRIER_SIZE, Color3.new(1, 1, 1), false)
	holder.BackgroundTransparency = 1
	holder.ZIndex = 6
	-- Raute (45 Grad gedrehtes Quadrat) mit auffaelligem Rand; Zahl bleibt ungedreht darueber.
	local diamond = Instance.new("Frame")
	diamond.Name = "Diamond"
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Position = UDim2.fromScale(0.5, 0.5)
	diamond.Size = UDim2.fromScale(0.75, 0.75)
	diamond.Rotation = 45
	diamond.BorderSizePixel = 0
	diamond.ZIndex = 6
	diamond.Parent = holder
	addStroke(diamond :: any, CARRIER_OUTLINE, 2)
	carrierLabel = addLabel(holder, "Count")
	carrierLabel.ZIndex = 7
	return holder
end

local function teamColor(teamName: unknown, fallback: Color3?): Color3
	if type(teamName) == "string" then
		local team = Teams:FindFirstChild(teamName)
		if team and team:IsA("Team") then
			return team.TeamColor.Color
		end
	end
	return fallback or FALLBACK_TEAM_COLOR
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function carriedOf(player: Player): number
	local value = player:GetAttribute(ATTR_CARRIED)
	return if type(value) == "number" then value else 0
end

local function updateVaults(localTeam: Team?)
	local ownVaultX: number? = nil
	for _, instance in CollectionService:GetTagged(TAG_VAULT) do
		if not instance:IsA("BasePart") then
			continue
		end
		local teamName = instance:GetAttribute(ATTR_TEAM)
		if localTeam and teamName == localTeam.Name then
			ownVaultX = instance.Position.X
		end
	end
	-- Drehung nur anhand des eigenen Horts; ohne Team bleibt die Ausrichtung unveraendert.
	if ownVaultX ~= nil then
		flipped = ownVaultX > centerX
	end

	for _, instance in CollectionService:GetTagged(TAG_VAULT) do
		if not instance:IsA("BasePart") then
			continue
		end
		local marker = acquire(vaultPool)
		local stored = instance:GetAttribute(ATTR_STORED)
		local count = if type(stored) == "number" then stored else 0
		local label = marker:FindFirstChild("Count") :: TextLabel
		marker.BackgroundColor3 = teamColor(instance:GetAttribute(ATTR_TEAM), instance.Color)
		marker.Position = toScale(instance.Position)
		label.Text = tostring(count)
		-- Leerer Hort: blasser
		marker.BackgroundTransparency = if count > 0 then 0 else EMPTY_VAULT_TRANSPARENCY
		label.TextTransparency = if count > 0 then 0 else EMPTY_VAULT_TEXT_TRANSPARENCY
	end
	finish(vaultPool)
end

local function updateCrystals()
	for _, instance in CollectionService:GetTagged(TAG_CRYSTAL) do
		if not instance:IsA("BasePart") then
			continue
		end
		local marker = acquire(crystalPool)
		marker.Position = toScale(instance.Position)
		marker.BackgroundColor3 = if instance:GetAttribute(ATTR_IS_DROP) == true then DROP_COLOR else CRYSTAL_COLOR
	end
	finish(crystalPool)
end

local function updatePlayers(localPlayer: Player, localTeam: Team?)
	local bestPlayer: Player? = nil
	local bestCarried = 0
	for _, player in Players:GetPlayers() do
		if player == localPlayer then
			continue
		end
		local team = player.Team
		if team == nil then
			continue
		end
		if team == localTeam then
			local root = getRoot(player)
			if root then
				local marker = acquire(matePool)
				marker.BackgroundColor3 = team.TeamColor.Color
				marker.Position = toScale(root.Position)
			end
		else
			local carried = carriedOf(player)
			-- Bei Gleichstand bleibt der bisherige Traeger markiert (kein Flackern).
			if carried > bestCarried or (carried == bestCarried and carried > 0 and player == carrierHolder) then
				if getRoot(player) then
					bestPlayer = player
					bestCarried = carried
				end
			end
		end
	end
	finish(matePool)

	carrierHolder = bestPlayer
	if bestPlayer then
		local root = getRoot(bestPlayer)
		if root then
			carrierMarker.Visible = true
			carrierMarker.Position = toScale(root.Position)
			carrierLabel.Text = tostring(bestCarried)
			local diamond = carrierMarker:FindFirstChild("Diamond") :: Frame
			diamond.BackgroundColor3 = if bestPlayer.Team then bestPlayer.Team.TeamColor.Color else FALLBACK_TEAM_COLOR
		else
			carrierMarker.Visible = false
		end
	else
		carrierMarker.Visible = false
	end

	local ownRoot = getRoot(localPlayer)
	if ownRoot then
		selfMarker.Visible = true
		selfMarker.Position = toScale(ownRoot.Position)
	else
		selfMarker.Visible = false
	end
end

local function update()
	local localPlayer = Players.LocalPlayer
	local localTeam = localPlayer.Team
	updateVaults(localTeam) -- zuerst: setzt `flipped`
	updateCrystals()
	updatePlayers(localPlayer, localTeam)
end

local function buildGui()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.ResetOnSpawn = false
	screen.DisplayOrder = GUI_DISPLAY_ORDER
	screen.IgnoreGuiInset = false -- unterhalb der Roblox-Topbar

	local frame = Instance.new("Frame")
	frame.Name = "Map"
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Position = UDim2.new(1, -ANCHOR_MARGIN, 0, ANCHOR_MARGIN)
	frame.Size = UDim2.fromScale(WIDTH_SCALE, WIDTH_SCALE)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = (maxX - minX) / (maxZ - minZ)
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = frame

	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MinSize = Vector2.new(MIN_WIDTH, 0)
	sizeLimit.MaxSize = Vector2.new(MAX_WIDTH, math.huge)
	sizeLimit.Parent = frame

	addStroke(frame, PANEL_STROKE_COLOR, 1)

	-- Mittellinie als Orientierung fuer die gespiegelte Karte
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.AnchorPoint = Vector2.new(0.5, 0)
	divider.Position = UDim2.fromScale(0.5, 0)
	divider.Size = UDim2.new(0, 1, 1, 0)
	divider.BackgroundColor3 = DIVIDER_COLOR
	divider.BackgroundTransparency = 0.5
	divider.BorderSizePixel = 0
	divider.Parent = frame

	frame.Parent = screen
	screen.Parent = playerGui
	gui = screen
	mapFrame = frame
end

function Minimap.Start()
	if started then
		return
	end
	started = true
	buildGui()

	crystalPool = newPool(function()
		return makeFrame(CRYSTAL_SIZE, CRYSTAL_COLOR, false)
	end)
	matePool = newPool(function()
		local marker = makeFrame(MATE_SIZE, FALLBACK_TEAM_COLOR, true)
		marker.ZIndex = 3
		return marker
	end)
	vaultPool = newPool(createVaultMarker)

	selfMarker = makeFrame(SELF_SIZE, SELF_COLOR, true)
	selfMarker.ZIndex = 4
	addStroke(selfMarker, Color3.fromRGB(20, 20, 20), 2)
	carrierMarker = createCarrierMarker()

	local interval = 1 / CrystalData.MinimapUpdateRate
	local elapsed = interval -- erster Durchlauf sofort
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			elapsed += dt
			if elapsed >= interval then
				elapsed %= interval
				update()
			end
		end)
	)
end

function Minimap.Stop()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if gui then
		gui:Destroy()
		gui = nil
	end
	mapFrame = nil
end

return Minimap
