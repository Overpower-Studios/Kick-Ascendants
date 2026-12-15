--!strict
-- Schubenergie-Leiste (T-005): Segmente a Boost.Cost, Segmentanzahl = MaxEnergy / Cost.
-- Liest nur das LocalPlayer-Attribut FlightConfig.Attributes.BoostEnergy (setzt T-004). Fehlt es, gilt die
-- Energie als voll (Spielstart-Zustand; Ausblenden wuerde beim spaeten Setzen aufblitzen).
-- Layout: unten mittig, ueber dem Stapel aus Trage-Anzeige + Einlager-Hinweis von CrystalHud (feste Masse
-- ueber CrystalHud.Layout, kein Polling). Mobile-Knoepfe/Joystick liegen links/rechts ausserhalb der Mitte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FlightConfig = require(Shared.Data.FlightConfig)
local CrystalHud = require(script.Parent.CrystalHud)

local GUI_NAME = "BoostEnergyBar"
local GUI_DISPLAY_ORDER = 4 -- unter Minimap (5) und CrystalHud (6)
-- Hoehe in virtuellen Pixeln; Breite = Breite der Trage-Anzeige (CrystalHud.Layout.CarryWidth), damit die
-- Leiste hochkant auf kleinen Phones weder Sprungknopf noch Thumbstick-Ring beruehrt.
local BAR_HEIGHT = 16
local SEGMENT_GAP = 4
local CORNER_RADIUS = 4
local PANEL_TRANSPARENCY = 0.35
local FRAME_PADDING = 3
local MIN_ENERGY = 0

local PANEL_COLOR = Color3.fromRGB(15, 18, 25)
local SEGMENT_BACK_COLOR = Color3.fromRGB(50, 55, 68)
local READY_COLOR = Color3.fromRGB(90, 200, 255)
local LOW_COLOR = Color3.fromRGB(255, 90, 70) -- zu wenig Energie fuer einen Schub

local BoostEnergyBar = {}

-- Fuer den Stapel der unteren Mittelspalte (T-034): Hoehe der Leiste in virtuellen Pixeln.
BoostEnergyBar.Layout = table.freeze({
	Height = BAR_HEIGHT,
})

local started = false
local connections: { RBXScriptConnection } = {}
local gui: ScreenGui? = nil
local uiScale: UIScale? = nil
local root: Frame? = nil
local fills: { Frame } = {}

local function segmentCount(): number
	return math.max(1, math.floor(FlightConfig.Boost.MaxEnergy / FlightConfig.Boost.Cost + 0.5))
end

local function currentEnergy(): number
	local value = Players.LocalPlayer:GetAttribute(FlightConfig.Attributes.BoostEnergy)
	if type(value) == "number" and value == value then
		return math.clamp(value, MIN_ENERGY, FlightConfig.Boost.MaxEnergy)
	end
	return FlightConfig.Boost.MaxEnergy
end

local function refresh()
	local energy = currentEnergy()
	local color = if energy < FlightConfig.Boost.Cost then LOW_COLOR else READY_COLOR
	for index, fill in fills do
		local filled = math.clamp((energy - (index - 1) * FlightConfig.Boost.Cost) / FlightConfig.Boost.Cost, 0, 1)
		fill.Size = UDim2.fromScale(filled, 1)
		fill.BackgroundColor3 = color
		fill.Visible = filled > 0
	end
end

local function layout()
	local screen, scale, rootFrame = gui, uiScale, root
	if not screen or not scale or not rootFrame then
		return
	end
	local height = screen.AbsoluteSize.Y
	if height <= 0 then
		return
	end
	local info = CrystalHud.Layout
	local factor = math.clamp(height / info.ReferenceHeight, info.MinScale, info.MaxScale)
	scale.Scale = factor
	rootFrame.Size = UDim2.fromOffset(screen.AbsoluteSize.X / factor, height / factor)
end

local function build()
	local info = CrystalHud.Layout
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.ResetOnSpawn = false
	screen.DisplayOrder = GUI_DISPLAY_ORDER
	screen.IgnoreGuiInset = false

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "Root"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Parent = rootFrame

	local frame = Instance.new("Frame")
	frame.Name = "Bar"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -(info.BottomStackHeight + info.Gap))
	frame.Size = UDim2.fromOffset(info.CarryWidth, BAR_HEIGHT)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	frame.Parent = rootFrame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
	corner.Parent = frame
	local count = segmentCount()
	local inner = Instance.new("Frame")
	inner.Name = "Segments"
	inner.BackgroundTransparency = 1
	inner.Position = UDim2.fromOffset(FRAME_PADDING, FRAME_PADDING)
	inner.Size = UDim2.new(1, -FRAME_PADDING * 2, 1, -FRAME_PADDING * 2)
	inner.Parent = frame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, SEGMENT_GAP)
	list.Parent = inner
	for index = 1, count do
		local back = Instance.new("Frame")
		back.Name = "Segment" .. index
		back.LayoutOrder = index
		back.BackgroundColor3 = SEGMENT_BACK_COLOR
		back.BorderSizePixel = 0
		back.Size = UDim2.new(1 / count, -SEGMENT_GAP * (count - 1) / count, 1, 0)
		back.Parent = inner
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(1, 1)
		fill.Parent = back
		fills[index] = fill
	end

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
	uiScale = scale
	root = rootFrame
end

function BoostEnergyBar.Start()
	if started then
		return
	end
	started = true
	build()
	local screen = gui :: ScreenGui
	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	table.insert(
		connections,
		Players.LocalPlayer:GetAttributeChangedSignal(FlightConfig.Attributes.BoostEnergy):Connect(refresh)
	)
	layout()
	refresh()
end

function BoostEnergyBar.Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(fills)
	uiScale = nil
	root = nil
	if gui then
		gui:Destroy()
		gui = nil
	end
	started = false
end

return BoostEnergyBar
