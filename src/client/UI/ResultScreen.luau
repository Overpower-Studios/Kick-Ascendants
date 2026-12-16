--!strict
-- Ergebnis-Bildschirm (T-037, vorher Teil von CrystalHud/T-028): Sieg/Niederlage/Unentschieden, Endstand,
-- "Bester Spieler" und je Team eine Statistik-Tabelle (PlayerStatsTable, Variante "Result").
-- Alle Werte kommen aus dem MatchEnded-Payload (Stand beim Abpfiff, vom Server berechnet), nicht aus Live-Attributen.
-- Erscheint mit MatchEnded, verschwindet beim naechsten Countdown/Waiting. Keine Klickflaechen: Mausklicks bleiben frei
-- (Kampf-Reserve); die Scrollflaeche ist nur aktiv, wenn der Inhalt nicht ins Bild passt (Touch-Scrollen im Hochformat).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudConfig = require(Shared.Data.HudConfig)
local Remotes = require(Shared.Remotes)
local CrystalHud = require(script.Parent.CrystalHud)
local PlayerStatsTable = require(script.Parent.PlayerStatsTable)

local ATTR_PHASE = "MatchPhase"
local PHASE_COUNTDOWN = "Countdown"
local PHASE_WAITING = "Waiting"

local TEXT = {
	Win = "Sieg",
	Loss = "Niederlage",
	Draw = "Unentschieden",
	WinnerOther = "%s gewinnt",
	ScoreSeparator = " : ",
	ScoreFormat = "%s %d%s%d %s", -- Team, Score, Trenner, Score, Team
	BestPlayer = "Bester Spieler: %s",
}

local GUI_NAME = "ResultScreen"
local GUI_DISPLAY_ORDER = 8 -- ueber HUD (6) und Punktetafel (7)
local EDGE_MARGIN = 8 -- virtuelle px
local BLOCK_GAP = 6
local TEAM_GAP = 12
local TITLE_HEIGHT = 52
local TITLE_TEXT_SIZE = 48
local SCORE_HEIGHT = 28
local SCORE_TEXT_SIZE = 24
local BEST_HEIGHT = 24
local BEST_TEXT_SIZE = 20
local SCROLLBAR_THICKNESS = 4
local HEIGHT_ROUNDING_MARGIN = 1 -- virtuelle px Reserve gegen Rundung, damit keine Scrollleiste entsteht
local DIM_TRANSPARENCY = 0.45
local TEAM_COUNT = 2

local DIM_COLOR = Color3.fromRGB(15, 18, 25)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local WIN_COLOR = Color3.fromRGB(120, 235, 140)
local LOSS_COLOR = Color3.fromRGB(255, 100, 100)
local DRAW_COLOR = Color3.fromRGB(230, 230, 240)
local BEST_COLOR = Color3.fromRGB(255, 205, 60)

local Config = HudConfig.Result
local ScoreboardConfig = HudConfig.Scoreboard

local ResultScreen = {}

type MatchEndedPayload = {
	winner: string?,
	scores: { [string]: number }?,
	reason: string?,
	players: { any }?,
	best: number?,
}

local started = false
local visible = false
local connections: { RBXScriptConnection } = {}
local gui: ScreenGui? = nil
local root: Frame? = nil
local uiScale: UIScale? = nil
local container: Frame? = nil
local titleLabel: TextLabel? = nil
local scoreLabel: TextLabel? = nil
local bestLabel: TextLabel? = nil
local scroll: ScrollingFrame? = nil
local content: Frame? = nil
local contentLayout: UIListLayout? = nil
local tables: { PlayerStatsTable.TeamTable } = {}

function ResultScreen.IsVisible(): boolean
	return visible
end

local function newLabel(name: string, parent: Instance, textSize: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = TEXT_COLOR
	label.TextSize = textSize
	label.Text = ""
	label.Size = UDim2.new(1, 0, 0, height)
	-- Text verkleinert sich selbst, wenn er nicht passt (Hochformat, lange Namen)
	label.TextScaled = true
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = textSize
	constraint.Parent = label
	label.Parent = parent
	return label
end

-- Teams: eigenes zuerst, sonst alphabetisch.
local function orderedTeams(): { Team }
	local list: { Team } = {}
	for _, child in Teams:GetChildren() do
		if child:IsA("Team") then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a: Team, b: Team)
		return a.Name < b.Name
	end)
	local mine = Players.LocalPlayer.Team
	if mine then
		local index = table.find(list, mine)
		if index then
			table.remove(list, index)
			table.insert(list, 1, mine)
		end
	end
	return list
end

-- Uebernimmt nur wohlgeformte Spielereintraege aus dem Payload.
local function readPlayers(raw: { any }?): { PlayerStatsTable.ResultPlayer }
	local result: { PlayerStatsTable.ResultPlayer } = {}
	if type(raw) ~= "table" then
		return result
	end
	for _, item in raw do
		if type(item) == "table" and type(item.UserId) == "number" and type(item.Stats) == "table" then
			local stats: { [string]: number } = {}
			for id, number in item.Stats do
				if type(id) == "string" and type(number) == "number" and number == number then
					stats[id] = number
				end
			end
			local name = if type(item.Name) == "string" then item.Name else tostring(item.UserId)
			table.insert(result, {
				UserId = item.UserId,
				Name = name,
				DisplayName = if type(item.DisplayName) == "string" then item.DisplayName else name,
				TeamName = if type(item.TeamName) == "string" then item.TeamName else nil,
				Stats = stats,
			})
		end
	end
	return result
end

local function layout()
	local screen, rootFrame, scale, box = gui, root, uiScale, container
	local scrollFrame, contentFrame, list = scroll, content, contentLayout
	if not screen or not rootFrame or not scale or not box or not scrollFrame or not contentFrame or not list then
		return
	end
	local size = screen.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local info = CrystalHud.Layout
	local factor = math.clamp(size.Y / info.ReferenceHeight, info.MinScale, info.MaxScale)
	scale.Scale = factor
	local virtualWidth = size.X / factor
	local virtualHeight = size.Y / factor
	rootFrame.Size = UDim2.fromOffset(virtualWidth, virtualHeight)

	local width = math.min(Config.TableMaxWidth, virtualWidth - EDGE_MARGIN * 2)
	local innerWidth = width - SCROLLBAR_THICKNESS
	local sideBySide = size.X / size.Y >= ScoreboardConfig.StackBelowAspect
		and (innerWidth - TEAM_GAP) / 2 >= PlayerStatsTable.minWidth(ScoreboardConfig.ShowCombatColumns, "Result")
	local tableWidth = if sideBySide then (innerWidth - TEAM_GAP) / 2 else innerWidth
	list.FillDirection = if sideBySide then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	for _, teamTable in tables do
		teamTable.Frame.Size = UDim2.new(0, tableWidth, 0, 0)
	end
	contentFrame.Size = UDim2.new(0, innerWidth, 0, 0)

	local headerHeight = TITLE_HEIGHT + BLOCK_GAP + SCORE_HEIGHT + BLOCK_GAP
	if bestLabel and bestLabel.Visible then
		headerHeight += BEST_HEIGHT + BLOCK_GAP
	end
	local contentHeight = math.ceil(list.AbsoluteContentSize.Y / factor) + HEIGHT_ROUNDING_MARGIN
	local available = virtualHeight - EDGE_MARGIN * 2 - headerHeight
	local scrollHeight = math.max(math.min(contentHeight, available), 0)
	local scrolls = contentHeight > available
	scrollFrame.Active = scrolls
	scrollFrame.ScrollingEnabled = scrolls
	scrollFrame.Size = UDim2.new(1, 0, 0, scrollHeight)
	box.Size = UDim2.fromOffset(width, headerHeight + scrollHeight)
	box.Position = UDim2.fromOffset(virtualWidth / 2, virtualHeight / 2)
end

local function setVisible(show: boolean)
	visible = show
	if gui then
		gui.Enabled = show
	end
	CrystalHud.RefreshRespawn() -- Respawn-Text haengt am Ergebnis (IsVisible)
end

function ResultScreen.Hide()
	if visible then
		setVisible(false)
	end
end

function ResultScreen.Show(payload: MatchEndedPayload)
	local title, score, best = titleLabel, scoreLabel, bestLabel
	if not started or not title or not score or not best then
		return
	end
	local mine = Players.LocalPlayer.Team
	local winner = payload.winner
	local scores = payload.scores or {}

	if winner == nil then
		title.Text = TEXT.Draw
		title.TextColor3 = DRAW_COLOR
	elseif mine and mine.Name == winner then
		title.Text = TEXT.Win
		title.TextColor3 = WIN_COLOR
	elseif mine then
		title.Text = TEXT.Loss
		title.TextColor3 = LOSS_COLOR
	else
		title.Text = string.format(TEXT.WinnerOther, winner)
		title.TextColor3 = DRAW_COLOR
	end

	-- Endstand: eigenes Team zuerst, sonst alphabetisch
	local teams = orderedTeams()
	if #teams >= TEAM_COUNT then
		local first, second = teams[1], teams[2]
		score.Text = string.format(
			TEXT.ScoreFormat,
			first.Name,
			math.floor(scores[first.Name] or 0),
			TEXT.ScoreSeparator,
			math.floor(scores[second.Name] or 0),
			second.Name
		)
	else
		score.Text = ""
	end

	local players = readPlayers(payload.players)
	local bestId = payload.best
	local bestName: string? = nil
	if type(bestId) == "number" then
		for _, entry in players do
			if entry.UserId == bestId then
				bestName = entry.DisplayName
			end
		end
	end
	best.Visible = bestName ~= nil
	if bestName then
		best.Text = string.format(TEXT.BestPlayer, bestName)
	end

	for index, teamTable in tables do
		local team = teams[index]
		teamTable.Frame.Visible = team ~= nil
		if team then
			teamTable.SetResult(team, mine, math.floor(scores[team.Name] or 0), players, if bestName then bestId else nil)
		end
	end
	setVisible(true)
	layout()
end

local function onPhaseChanged()
	local phase = ReplicatedStorage:GetAttribute(ATTR_PHASE)
	if phase == PHASE_COUNTDOWN or phase == PHASE_WAITING then
		ResultScreen.Hide()
	end
end

local function build()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.ResetOnSpawn = false
	screen.DisplayOrder = GUI_DISPLAY_ORDER
	screen.IgnoreGuiInset = false
	screen.Enabled = false

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "Root"
	rootFrame.BackgroundColor3 = DIM_COLOR
	rootFrame.BackgroundTransparency = DIM_TRANSPARENCY
	rootFrame.BorderSizePixel = 0
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Parent = rootFrame

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.BackgroundTransparency = 1
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Parent = rootFrame
	local boxList = Instance.new("UIListLayout")
	boxList.FillDirection = Enum.FillDirection.Vertical
	boxList.SortOrder = Enum.SortOrder.LayoutOrder
	boxList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	boxList.Padding = UDim.new(0, BLOCK_GAP)
	boxList.Parent = box

	local title = newLabel("Title", box, TITLE_TEXT_SIZE, TITLE_HEIGHT)
	title.LayoutOrder = 1
	local score = newLabel("Score", box, SCORE_TEXT_SIZE, SCORE_HEIGHT)
	score.LayoutOrder = 2
	local best = newLabel("BestPlayer", box, BEST_TEXT_SIZE, BEST_HEIGHT)
	best.LayoutOrder = 3
	best.TextColor3 = BEST_COLOR
	best.Visible = false

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "Scroll"
	scrollFrame.LayoutOrder = 4
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.Active = false
	scrollFrame.ScrollingEnabled = false
	scrollFrame.ScrollBarThickness = SCROLLBAR_THICKNESS
	scrollFrame.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	scrollFrame.ScrollingDirection = Enum.ScrollingDirection.Y
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.CanvasSize = UDim2.new()
	scrollFrame.Size = UDim2.fromScale(1, 0)
	scrollFrame.Parent = box

	local contentFrame = Instance.new("Frame")
	contentFrame.Name = "Content"
	contentFrame.BackgroundTransparency = 1
	contentFrame.AutomaticSize = Enum.AutomaticSize.Y
	contentFrame.Parent = scrollFrame
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	list.Padding = UDim.new(0, TEAM_GAP)
	list.Parent = contentFrame

	for index = 1, TEAM_COUNT do
		local teamTable = PlayerStatsTable.new(contentFrame, ScoreboardConfig.ShowCombatColumns, "Result")
		teamTable.Frame.LayoutOrder = index
		tables[index] = teamTable
	end

	screen.Parent = playerGui
	gui = screen
	root = rootFrame
	uiScale = scale
	container = box
	titleLabel = title
	scoreLabel = score
	bestLabel = best
	scroll = scrollFrame
	content = contentFrame
	contentLayout = list

	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	table.insert(connections, list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layout))
end

function ResultScreen.Start()
	if started then
		return
	end
	started = true
	build()
	CrystalHud.SetResultProbe(ResultScreen.IsVisible)
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal(ATTR_PHASE):Connect(onPhaseChanged))
	table.insert(
		connections,
		Remotes.MatchEnded.OnClientEvent:Connect(function(payload: MatchEndedPayload)
			ResultScreen.Show(payload)
		end)
	)
end

function ResultScreen.Stop()
	if not started then
		return
	end
	started = false
	visible = false
	CrystalHud.SetResultProbe(nil)
	CrystalHud.RefreshRespawn() -- Respawn-Text wieder freigeben, falls das Ergebnis gerade sichtbar war
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, teamTable in tables do
		teamTable.Destroy()
	end
	table.clear(tables)
	if gui then
		gui:Destroy()
		gui = nil
	end
end

return ResultScreen
