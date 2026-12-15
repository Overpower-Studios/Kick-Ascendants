--!strict
-- Punktetafel (T-036): beide Teams mit Teamscore und Spielerwerten (HP bzw. Respawn, Getragen, Eingelagert, Tode).
-- Bedienung: Tab halten (Tastatur), Steuerkreuz unten halten (Controller), Tipp auf die Teamscores umschaltet (Touch).
-- Eingaben laufen ueber ContextActionService mit hoher Prioritaet und werden verschluckt (kein Flug-/Kampfeingriff).
-- Aktualisierung ereignisgesteuert (Attribut-/Team-/Spieler-Signale), HP/Respawn mit HudConfig.Scoreboard.RefreshRate;
-- beides nur, solange die Tafel offen ist. Waehrend des Ergebnis-Overlays (Phase Ended) bleibt sie zu.
-- Die Roblox-Spielerliste (ebenfalls auf Tab) wird abgeschaltet.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Teams = game:GetService("Teams")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudConfig = require(Shared.Data.HudConfig)
local InputConfig = require(Shared.Data.InputConfig)
local MatchData = require(Shared.Data.Match)
local CrystalHud = require(script.Parent.CrystalHud)
local PlayerStatsTable = require(script.Parent.PlayerStatsTable)

local ATTR_PHASE = "MatchPhase"
local ATTR_SCORE = "CrystalScore"
local ATTR_CARRIED = "CarriedCrystals"
local ATTR_RESPAWN_AT = "RespawnAt"
local PHASE_ENDED = "Ended"

local ACTION_NAME = "KickAscendantsScoreboard"
local GUI_NAME = "Scoreboard"
local GUI_DISPLAY_ORDER = 7 -- ueber HUD (CrystalHud = 6); das Ergebnis-Overlay (Phase Ended) ersetzt die Tafel
local EDGE_MARGIN = 8 -- virtuelle px
local PANEL_PADDING = 8
local HEIGHT_ROUNDING_MARGIN = 1 -- virtuelle px Reserve gegen Rundung, damit keine Scrollleiste entsteht
local TEAM_GAP = 12
local CORNER_RADIUS = 8
local PANEL_TRANSPARENCY = 0.3
local SCROLLBAR_THICKNESS = 4
local CORE_GUI_RETRIES = 10 -- SetCoreGuiEnabled schlaegt kurz nach dem Start manchmal fehl
local CORE_GUI_RETRY_INTERVAL = 0.5 -- s
local PANEL_COLOR = Color3.fromRGB(15, 18, 25)

local Config = HudConfig.Scoreboard

local Scoreboard = {}

local started = false
local isOpen = false
local dirty = false
local connections: { RBXScriptConnection } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local teamConnections: { [Team]: RBXScriptConnection } = {}
local openConnection: RBXScriptConnection? = nil
local gui: ScreenGui? = nil
local root: Frame? = nil
local uiScale: UIScale? = nil
local panel: Frame? = nil
local closeButton: TextButton? = nil
local scrolls = false -- Inhalt hoeher als die Tafel: Scrollflaeche hat Vorrang vor der Schliessflaeche
local updateCloseButton: () -> ()
local openedByTap = false -- per ScoresTapped geoeffnet: Schliessflaeche aktiv
local scroll: ScrollingFrame? = nil
local content: Frame? = nil
local contentLayout: UIListLayout? = nil
local tables: { PlayerStatsTable.TeamTable } = {}
local tableTeams: { Team? } = {}
local tickAccumulator = 0

local function currentPhase(): string?
	local phase = ReplicatedStorage:GetAttribute(ATTR_PHASE)
	if type(phase) == "string" then
		return phase
	end
	return nil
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

local function layout()
	local screen, rootFrame, scale, panelFrame = gui, root, uiScale, panel
	local scrollFrame, contentFrame, list = scroll, content, contentLayout
	if not screen or not rootFrame or not scale or not panelFrame or not scrollFrame or not contentFrame or not list then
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

	local panelWidth = math.min(Config.PanelMaxWidth, virtualWidth - EDGE_MARGIN * 2)
	local innerWidth = panelWidth - PANEL_PADDING * 2 - SCROLLBAR_THICKNESS -- Platz fuer die Scrollleiste
	local sideBySide = size.X / size.Y >= Config.StackBelowAspect
		and (innerWidth - TEAM_GAP) / 2 >= PlayerStatsTable.minWidth(Config.ShowCombatColumns)
	local tableWidth = if sideBySide then (innerWidth - TEAM_GAP) / 2 else innerWidth
	list.FillDirection = if sideBySide then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	for _, teamTable in tables do
		teamTable.Frame.Size = UDim2.new(0, tableWidth, 0, 0)
	end

	local contentHeight = list.AbsoluteContentSize.Y / factor
	local maxHeight = virtualHeight - EDGE_MARGIN * 2
	local panelHeight = math.min(math.ceil(contentHeight) + PANEL_PADDING * 2 + HEIGHT_ROUNDING_MARGIN, maxHeight)
	panelFrame.Size = UDim2.fromOffset(panelWidth, panelHeight)
	scrolls = math.ceil(contentHeight) + PANEL_PADDING * 2 + HEIGHT_ROUNDING_MARGIN > maxHeight
	updateCloseButton()
	panelFrame.Position = UDim2.fromOffset(virtualWidth / 2, virtualHeight / 2)
	contentFrame.Size = UDim2.new(0, innerWidth, 0, 0)
end

-- Weist den beiden Tabellen die Teams zu (eigenes zuerst) und baut sie neu auf.
local function rebuildAll()
	local list = orderedTeams()
	local mine = Players.LocalPlayer.Team
	for index, teamTable in tables do
		local team = list[index]
		tableTeams[index] = team
		teamTable.Frame.Visible = team ~= nil
		teamTable.SetTeam(team, mine)
	end
	layout()
end

local function tickAll()
	for _, teamTable in tables do
		teamTable.Tick()
	end
end

local function requestRebuild()
	if isOpen then
		dirty = true
	end
end

local function stopOpenLoop()
	if openConnection then
		openConnection:Disconnect()
		openConnection = nil
	end
end

-- Schliessflaeche (Tipp auf die Tafel) nur bei Touch bzw. wenn per Tipp geoeffnet; bei Maus/Tastatur keine Klickflaeche.
function updateCloseButton()
	local button = closeButton
	if button then
		button.Visible = isOpen and not scrolls and (openedByTap or UserInputService.PreferredInput == Enum.PreferredInput.Touch)
	end
end

local function setOpen(open: boolean)
	local screen = gui
	if not screen or open == isOpen then
		return
	end
	if open and currentPhase() == PHASE_ENDED then
		return
	end
	isOpen = open
	screen.Enabled = open
	if not open then
		openedByTap = false
	end
	updateCloseButton()
	stopOpenLoop()
	if not open then
		return
	end
	dirty = false
	tickAccumulator = 0
	rebuildAll()
	local interval = 1 / math.max(Config.RefreshRate, 1)
	openConnection = RunService.Heartbeat:Connect(function(dt: number)
		if dirty then
			dirty = false
			rebuildAll()
		end
		tickAccumulator += dt
		if tickAccumulator >= interval then
			tickAccumulator = 0
			tickAll()
		end
	end)
end

local function onPhaseChanged()
	if currentPhase() == PHASE_ENDED then
		setOpen(false)
	end
end

local function onAction(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		setOpen(true)
	else
		setOpen(false)
	end
	return Enum.ContextActionResult.Sink
end

local function trackPlayer(player: Player)
	if playerConnections[player] then
		return
	end
	local list: { RBXScriptConnection } = {}
	table.insert(list, player:GetPropertyChangedSignal("Team"):Connect(requestRebuild))
	table.insert(list, player:GetAttributeChangedSignal(ATTR_CARRIED):Connect(requestRebuild))
	table.insert(list, player:GetAttributeChangedSignal(ATTR_RESPAWN_AT):Connect(requestRebuild))
	for _, attribute in MatchData.Stats.Attributes do
		table.insert(list, player:GetAttributeChangedSignal(attribute):Connect(requestRebuild))
	end
	playerConnections[player] = list
end

local function untrackPlayer(player: Player)
	local list = playerConnections[player]
	if list then
		for _, connection in list do
			connection:Disconnect()
		end
		playerConnections[player] = nil
	end
end

local function trackTeam(team: Team)
	if teamConnections[team] then
		return
	end
	teamConnections[team] = team:GetAttributeChangedSignal(ATTR_SCORE):Connect(requestRebuild)
end

local function disableCorePlayerList()
	task.spawn(function()
		for _ = 1, CORE_GUI_RETRIES do
			if not started then
				return
			end
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			end)
			if ok then
				return
			end
			task.wait(CORE_GUI_RETRY_INTERVAL)
		end
		warn("Scoreboard: Roblox-Spielerliste liess sich nicht abschalten")
	end)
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
	rootFrame.BackgroundTransparency = 1
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Parent = rootFrame

	-- Tipp (nur Touch) auf die offene Tafel schliesst sie; Maus-Klicks werden nicht verbraucht (Kampf-Reserve).
	local panelButton = Instance.new("Frame")
	panelButton.Name = "Panel"
	panelButton.BackgroundColor3 = PANEL_COLOR
	panelButton.BackgroundTransparency = PANEL_TRANSPARENCY
	panelButton.BorderSizePixel = 0
	panelButton.AnchorPoint = Vector2.new(0.5, 0.5)
	panelButton.Parent = rootFrame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
	corner.Parent = panelButton

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Name = "Scroll"
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.Position = UDim2.fromOffset(PANEL_PADDING, PANEL_PADDING)
	scrollFrame.Size = UDim2.new(1, -PANEL_PADDING * 2, 1, -PANEL_PADDING * 2)
	scrollFrame.ScrollBarThickness = SCROLLBAR_THICKNESS
	scrollFrame.VerticalScrollBarInset = Enum.ScrollBarInset.Always
	scrollFrame.ScrollingDirection = Enum.ScrollingDirection.Y
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.CanvasSize = UDim2.new()
	scrollFrame.Parent = panelButton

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

	for index = 1, 2 do
		local teamTable = PlayerStatsTable.new(contentFrame, Config.ShowCombatColumns)
		teamTable.Frame.LayoutOrder = index
		tables[index] = teamTable
		tableTeams[index] = nil
	end

	screen.Parent = playerGui
	gui = screen
	root = rootFrame
	uiScale = scale
	panel = panelButton
	scroll = scrollFrame
	content = contentFrame
	contentLayout = list

	local closer = Instance.new("TextButton")
	closer.Name = "CloseButton"
	closer.Text = ""
	closer.AutoButtonColor = false
	closer.BackgroundTransparency = 1
	closer.Active = true
	closer.ZIndex = 3 -- ueber der Scrollflaeche, die Touch sonst verschluckt
	closer.Size = UDim2.fromScale(1, 1)
	closer.Visible = false
	closer.Parent = panelButton
	closeButton = closer
	table.insert(
		connections,
		closer.Activated:Connect(function()
			setOpen(false)
		end)
	)
	table.insert(connections, UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateCloseButton))
	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	table.insert(connections, list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layout))
end

function Scoreboard.Start()
	if started then
		return
	end
	started = true
	build()
	local localPlayer = Players.LocalPlayer

	ContextActionService:BindActionAtPriority(
		ACTION_NAME,
		onAction,
		false,
		Enum.ContextActionPriority.High.Value,
		InputConfig.Keyboard.Scoreboard,
		InputConfig.Gamepad.Scoreboard
	)
	table.insert(connections, CrystalHud.ScoresTapped:Connect(function()
		if not isOpen then
			setOpen(true)
			openedByTap = isOpen
			updateCloseButton()
		else
			setOpen(false)
		end
	end))
	-- Fensterwechsel bei gehaltener Taste: Loslassen kommt nicht an -> Tafel schliessen.
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(function()
		setOpen(false)
	end))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal(ATTR_PHASE):Connect(onPhaseChanged))
	table.insert(connections, localPlayer:GetPropertyChangedSignal("Team"):Connect(requestRebuild))
	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player: Player)
			trackPlayer(player)
			requestRebuild()
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			untrackPlayer(player)
			requestRebuild()
		end)
	)
	table.insert(
		connections,
		Teams.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Team") then
				trackTeam(child)
			end
			requestRebuild()
		end)
	)
	table.insert(
		connections,
		Teams.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("Team") then
				local connection = teamConnections[child]
				if connection then
					connection:Disconnect()
					teamConnections[child] = nil
				end
			end
			requestRebuild()
		end)
	)
	for _, player in Players:GetPlayers() do
		trackPlayer(player)
	end
	for _, child in Teams:GetChildren() do
		if child:IsA("Team") then
			trackTeam(child)
		end
	end
	disableCorePlayerList()
	layout()
end

function Scoreboard.Stop()
	setOpen(false)
	ContextActionService:UnbindAction(ACTION_NAME)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in playerConnections do
		untrackPlayer(player)
	end
	for _, connection in teamConnections do
		connection:Disconnect()
	end
	table.clear(teamConnections)
	for _, teamTable in tables do
		teamTable.Destroy()
	end
	table.clear(tables)
	if gui then
		gui:Destroy()
		gui = nil
		closeButton = nil
	end
	started = false
end

return Scoreboard
