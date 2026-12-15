--!strict
-- Spielerwerte-Tabelle eines Teams (T-036): Kopfzeile (Teamname + Teamscore), Spaltenkoepfe, eine Zeile pro Spieler.
-- Wiederverwendbar: die Punktetafel (Scoreboard) nutzt sie jetzt, der Ergebnis-Bildschirm (T-037) spaeter ebenfalls.
-- Spalten: Lebenszustand (HP-Mini-Leiste bzw. Respawn-Sekunden), Getragen, Eingelagert, Tode, optional K.O./Kicks.
-- Werte kommen aus Player-Attributen (CarriedCrystals, Stat*, RespawnAt) und dem Humanoid; reine Anzeige.
-- Rebuild() = Spielerliste/Werte/Sortierung neu (bei Ereignissen), Tick() = nur HP/Respawn (periodisch).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local HudConfig = require(Shared.Data.HudConfig)
local MatchData = require(Shared.Data.Match)
local TestArena = require(Shared.Data.Arenas.TestArena)

local ATTR_SCORE = "CrystalScore"
local ATTR_CARRIED = "CarriedCrystals"
local ATTR_RESPAWN_AT = "RespawnAt"

local TEXT = {
	Respawn = "Respawn %d",
	Carried = "Getragen",
	Deposited = "Eingelagert",
	Deaths = "Tode",
	Knockouts = "K.O.",
	Kicks = "Kicks",
	NoValue = "-",
	Ellipsis = "…",
	DebugName = "Platzhalter %d",
	DebugLongName = "Platzhalter mit sehr langem Namen",
}

local CORNER_RADIUS = 4
local ROW_PADDING = 6 -- virtuelle px, links/rechts in Zeilen
local ROW_GAP = 2
local TEXT_SIZE = 14
local HEADING_TEXT_SIZE = 12
local HEADER_TEXT_SIZE = 18
local COLUMN_HEADING_HEIGHT = 18
local BAR_HEIGHT = 10
local ROW_TRANSPARENCY = 0.55
local HEADER_TRANSPARENCY = 0.25
local OWN_STROKE_THICKNESS = 2
local MIN_NAME_WIDTH = 88 -- virtuelle px, schmalste sinnvolle Namensspalte
local DEBUG_LONG_NAME_EVERY = 3 -- jede n-te Platzhalterzeile bekommt den langen Namen

local COLUMN_WIDTH = {
	State = 80,
	Carried = 56,
	Deposited = 68,
	Deaths = 40,
	Knockouts = 40,
	Kicks = 40,
}

local ROW_COLOR = Color3.fromRGB(15, 18, 25)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local MUTED_COLOR = Color3.fromRGB(170, 176, 190)
local HEAVY_COLOR = Color3.fromRGB(255, 214, 64)
local BAR_BACK_COLOR = Color3.fromRGB(50, 55, 68)
local BAR_NORMAL_COLOR = Color3.fromRGB(95, 215, 120)
local BAR_LOW_COLOR = Color3.fromRGB(255, 90, 70)
local DEAD_COLOR = Color3.fromRGB(255, 130, 110)
local OWN_STROKE_COLOR = Color3.fromRGB(255, 255, 255)
local FALLBACK_TEAM_COLOR = Color3.fromRGB(120, 120, 130)

local Config = HudConfig.Scoreboard

local PlayerStatsTable = {}

export type TeamTable = {
	Frame: Frame,
	SetTeam: (team: Team?, ownTeam: Team?) -> (),
	Rebuild: () -> (),
	Tick: () -> (),
	Destroy: () -> (),
}

type Entry = {
	key: string,
	player: Player?,
	name: string,
	carried: number,
	deposited: number,
	deaths: number,
	knockouts: number,
	kicks: number,
}

type RowGui = {
	frame: Frame,
	stroke: UIStroke,
	name: TextLabel,
	barBack: Frame,
	barFill: Frame,
	stateText: TextLabel,
	carried: TextLabel,
	deposited: TextLabel,
	deaths: TextLabel,
	knockouts: TextLabel,
	kicks: TextLabel,
	player: Player?,
}

type Column = { id: string, width: number, heading: string }

local function columns(showCombat: boolean): { Column }
	local list: { Column } = {
		{ id = "State", width = COLUMN_WIDTH.State, heading = "" },
		{ id = "Carried", width = COLUMN_WIDTH.Carried, heading = TEXT.Carried },
		{ id = "Deposited", width = COLUMN_WIDTH.Deposited, heading = TEXT.Deposited },
		{ id = "Deaths", width = COLUMN_WIDTH.Deaths, heading = TEXT.Deaths },
	}
	if showCombat then
		table.insert(list, { id = "Knockouts", width = COLUMN_WIDTH.Knockouts, heading = TEXT.Knockouts })
		table.insert(list, { id = "Kicks", width = COLUMN_WIDTH.Kicks, heading = TEXT.Kicks })
	end
	return list
end

-- Breite, die ein Teamblock mindestens braucht (Spalten + Namensspalte).
function PlayerStatsTable.minWidth(showCombat: boolean): number
	local total = MIN_NAME_WIDTH + ROW_PADDING * 2
	for _, column in columns(showCombat) do
		total += column.width
	end
	return total
end

-- Teamfarbe aus den Arena-Daten (Roblox rundet TeamColor auf BrickColor), Rueckfall auf TeamColor.
function PlayerStatsTable.teamColor(team: Team?): Color3
	if not team then
		return FALLBACK_TEAM_COLOR
	end
	for _, info in { TestArena.Teams.A, TestArena.Teams.B } do
		if info.Name == team.Name then
			return info.Color
		end
	end
	return team.TeamColor.Color
end

local function readNumber(instance: Instance, attribute: string): number
	local value = instance:GetAttribute(attribute)
	if type(value) == "number" and value == value then
		return value
	end
	return 0
end

-- Kuerzt nach maxChars Zeichen (UTF-8-sicher) und haengt "..." an.
local function truncateName(name: string, maxChars: number): string
	local length = utf8.len(name)
	if not length then
		return string.sub(name, 1, maxChars)
	end
	if length <= maxChars then
		return name
	end
	local cut = utf8.offset(name, maxChars + 1)
	if not cut then
		return name
	end
	return string.sub(name, 1, cut - 1) .. TEXT.Ellipsis
end

local function newLabel(name: string, parent: Instance, size: number, align: Enum.TextXAlignment): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = TEXT_COLOR
	label.TextSize = size
	label.TextXAlignment = align
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = ""
	label.Parent = parent
	return label
end

local function newRound(parent: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
	corner.Parent = parent
end

-- Spaltenposition von rechts: Position der linken Kante als Abstand zum rechten Zeilenrand.
local function columnRightOffsets(list: { Column }): { [string]: number }
	local offsets: { [string]: number } = {}
	local fromRight = ROW_PADDING
	for index = #list, 1, -1 do
		local column = list[index]
		fromRight += column.width
		offsets[column.id] = fromRight
	end
	return offsets
end

local function placeColumn(label: GuiObject, offsets: { [string]: number }, column: Column)
	label.AnchorPoint = Vector2.new(0, 0)
	label.Position = UDim2.new(1, -(offsets[column.id] :: number), 0, 0)
	label.Size = UDim2.new(0, column.width, 1, 0)
end

local function debugEntries(team: Team, existing: number): { Entry }
	local list: { Entry } = {}
	if not RunService:IsStudio() then
		return list
	end
	for index = existing + 1, Config.DebugFillRows do
		local long = index % DEBUG_LONG_NAME_EVERY == 0
		table.insert(list, {
			key = "debug:" .. team.Name .. index,
			player = nil,
			name = if long then TEXT.DebugLongName else string.format(TEXT.DebugName, index),
			carried = (index * 4) % (CrystalData.HeavyCarryThreshold + 3),
			deposited = index * 3,
			deaths = index % 3,
			knockouts = 0,
			kicks = 0,
		})
	end
	return list
end

function PlayerStatsTable.new(parent: Instance, showCombat: boolean): TeamTable
	local list = columns(showCombat)
	local offsets = columnRightOffsets(list)
	local rowHeight = Config.RowHeight

	local team: Team? = nil
	local ownTeam: Team? = nil
	local rows: { [string]: RowGui } = {}

	local frame = Instance.new("Frame")
	frame.Name = "TeamTable"
	frame.BackgroundTransparency = 1
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Size = UDim2.fromScale(1, 0)
	frame.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, ROW_GAP)
	layout.Parent = frame

	-- Kopfzeile
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.LayoutOrder = 1
	header.BackgroundColor3 = FALLBACK_TEAM_COLOR
	header.BackgroundTransparency = HEADER_TRANSPARENCY
	header.BorderSizePixel = 0
	header.Size = UDim2.new(1, 0, 0, Config.HeaderHeight)
	header.Parent = frame
	newRound(header)
	local headerStroke = Instance.new("UIStroke")
	headerStroke.Color = OWN_STROKE_COLOR
	headerStroke.Thickness = OWN_STROKE_THICKNESS
	headerStroke.Enabled = false
	headerStroke.Parent = header
	local teamName = newLabel("TeamName", header, HEADER_TEXT_SIZE, Enum.TextXAlignment.Left)
	teamName.Position = UDim2.fromOffset(ROW_PADDING, 0)
	teamName.Size = UDim2.new(1, -(ROW_PADDING * 2 + COLUMN_WIDTH.Carried), 1, 0)
	local teamScore = newLabel("TeamScore", header, HEADER_TEXT_SIZE, Enum.TextXAlignment.Right)
	teamScore.AnchorPoint = Vector2.new(1, 0)
	teamScore.Position = UDim2.new(1, -ROW_PADDING, 0, 0)
	teamScore.Size = UDim2.new(0, COLUMN_WIDTH.Carried, 1, 0)

	-- Spaltenkoepfe
	local headings = Instance.new("Frame")
	headings.Name = "Headings"
	headings.LayoutOrder = 2
	headings.BackgroundTransparency = 1
	headings.Size = UDim2.new(1, 0, 0, COLUMN_HEADING_HEIGHT)
	headings.Parent = frame
	for _, column in list do
		if column.heading ~= "" then
			local label = newLabel("Heading" .. column.id, headings, HEADING_TEXT_SIZE, Enum.TextXAlignment.Center)
			label.Text = column.heading
			label.TextColor3 = MUTED_COLOR
			label.TextScaled = true
			local constraint = Instance.new("UITextSizeConstraint")
			constraint.MaxTextSize = HEADING_TEXT_SIZE
			constraint.Parent = label
			placeColumn(label, offsets, column)
		end
	end

	local function newRow(key: string): RowGui
		local row = Instance.new("Frame")
		row.Name = "Row"
		row.BackgroundColor3 = ROW_COLOR
		row.BackgroundTransparency = ROW_TRANSPARENCY
		row.BorderSizePixel = 0
		row.Size = UDim2.new(1, 0, 0, rowHeight)
		row.Parent = frame
		newRound(row)
		local stroke = Instance.new("UIStroke")
		stroke.Color = OWN_STROKE_COLOR
		stroke.Thickness = OWN_STROKE_THICKNESS
		stroke.Enabled = false
		stroke.Parent = row

		local name = newLabel("Name", row, TEXT_SIZE, Enum.TextXAlignment.Left)
		name.Position = UDim2.fromOffset(ROW_PADDING, 0)
		name.Size = UDim2.new(1, -(offsets.State :: number) - ROW_PADDING * 2, 1, 0)

		local stateColumn = list[1]
		local barBack = Instance.new("Frame")
		barBack.Name = "BarBack"
		barBack.BackgroundColor3 = BAR_BACK_COLOR
		barBack.BorderSizePixel = 0
		barBack.AnchorPoint = Vector2.new(0, 0.5)
		barBack.Position = UDim2.new(1, -(offsets.State :: number) + ROW_PADDING / 2, 0.5, 0)
		barBack.Size = UDim2.new(0, stateColumn.width - ROW_PADDING, 0, BAR_HEIGHT)
		barBack.Parent = row
		newRound(barBack)
		local barFill = Instance.new("Frame")
		barFill.Name = "Fill"
		barFill.BackgroundColor3 = BAR_NORMAL_COLOR
		barFill.BorderSizePixel = 0
		barFill.Size = UDim2.fromScale(1, 1)
		barFill.Parent = barBack
		newRound(barFill)
		local stateText = newLabel("Respawn", row, TEXT_SIZE, Enum.TextXAlignment.Center)
		stateText.TextColor3 = DEAD_COLOR
		stateText.Visible = false
		placeColumn(stateText, offsets, stateColumn)

		local function value(id: string): TextLabel
			local label = newLabel(id, row, TEXT_SIZE, Enum.TextXAlignment.Center)
			for _, column in list do
				if column.id == id then
					placeColumn(label, offsets, column)
				end
			end
			return label
		end
		local gui: RowGui = {
			frame = row,
			stroke = stroke,
			name = name,
			barBack = barBack,
			barFill = barFill,
			stateText = stateText,
			carried = value("Carried"),
			deposited = value("Deposited"),
			deaths = value("Deaths"),
			knockouts = value("Knockouts"),
			kicks = value("Kicks"),
			player = nil,
		}
		rows[key] = gui
		return gui
	end

	-- HP bzw. Respawn-Sekunden einer Zeile.
	local function updateState(gui: RowGui, entry: Entry)
		local player = entry.player
		local respawnAt = if player then player:GetAttribute(ATTR_RESPAWN_AT) else nil
		if type(respawnAt) == "number" then
			local seconds = math.max(0, math.ceil(respawnAt - workspace:GetServerTimeNow()))
			gui.stateText.Text = string.format(TEXT.Respawn, seconds)
			gui.stateText.Visible = true
			gui.barBack.Visible = false
			return
		end
		gui.stateText.Visible = false
		gui.barBack.Visible = true
		local fraction = 1
		if player then
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			if humanoid and humanoid.MaxHealth > 0 then
				fraction = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
			else
				fraction = 0
			end
		end
		gui.barFill.Size = UDim2.fromScale(fraction, 1)
		gui.barFill.BackgroundColor3 = if fraction < HudConfig.Health.LowHealthFraction
			then BAR_LOW_COLOR
			else BAR_NORMAL_COLOR
	end

	local currentEntries: { Entry } = {}

	local function collect(): { Entry }
		local entries: { Entry } = {}
		if not team then
			return entries
		end
		for _, player in Players:GetPlayers() do
			if player.Team == team then
				table.insert(entries, {
					key = "player:" .. player.UserId,
					player = player,
					name = player.DisplayName,
					carried = math.max(0, math.floor(readNumber(player, ATTR_CARRIED))),
					deposited = math.floor(readNumber(player, MatchData.Stats.Attributes.Deposited)),
					deaths = math.floor(readNumber(player, MatchData.Stats.Attributes.Deaths)),
					knockouts = math.floor(readNumber(player, MatchData.Stats.Attributes.Knockouts)),
					kicks = math.floor(readNumber(player, MatchData.Stats.Attributes.Kicks)),
				})
			end
		end
		for _, entry in debugEntries(team, #entries) do
			table.insert(entries, entry)
		end
		table.sort(entries, function(a: Entry, b: Entry)
			if a.deposited ~= b.deposited then
				return a.deposited > b.deposited
			end
			if a.carried ~= b.carried then
				return a.carried > b.carried
			end
			if a.name ~= b.name then
				return a.name < b.name
			end
			return a.key < b.key
		end)
		return entries
	end

	local function rebuild()
		-- Kopfzeile
		local color = PlayerStatsTable.teamColor(team)
		header.BackgroundColor3 = color
		headerStroke.Enabled = team ~= nil and team == ownTeam
		teamName.Text = if team then team.Name else TEXT.NoValue
		teamScore.Text = if team then tostring(math.floor(readNumber(team, ATTR_SCORE))) else TEXT.NoValue

		local entries = collect()
		currentEntries = entries
		local seen: { [string]: boolean } = {}
		for index, entry in entries do
			seen[entry.key] = true
			local gui = rows[entry.key] or newRow(entry.key)
			gui.player = entry.player
			gui.frame.LayoutOrder = index + 2
			gui.name.Text = truncateName(entry.name, Config.NameMaxChars)
			gui.stroke.Enabled = entry.player == Players.LocalPlayer
			gui.carried.Text = tostring(entry.carried)
			gui.carried.TextColor3 = if entry.carried >= CrystalData.HeavyCarryThreshold then HEAVY_COLOR else TEXT_COLOR
			gui.deposited.Text = tostring(entry.deposited)
			gui.deaths.Text = tostring(entry.deaths)
			gui.knockouts.Visible = showCombat
			gui.kicks.Visible = showCombat
			gui.knockouts.Text = tostring(entry.knockouts)
			gui.kicks.Text = tostring(entry.kicks)
			updateState(gui, entry)
		end
		for key, gui in rows do
			if not seen[key] then
				gui.frame:Destroy()
				rows[key] = nil
			end
		end
	end

	local function tick()
		for _, entry in currentEntries do
			local gui = rows[entry.key]
			if gui then
				updateState(gui, entry)
			end
		end
		if team then
			teamScore.Text = tostring(math.floor(readNumber(team, ATTR_SCORE)))
		end
	end

	local object: TeamTable = {
		Frame = frame,
		SetTeam = function(newTeam: Team?, newOwnTeam: Team?)
			team = newTeam
			ownTeam = newOwnTeam
			rebuild()
		end,
		Rebuild = rebuild,
		Tick = tick,
		Destroy = function()
			frame:Destroy()
			table.clear(rows)
		end,
	}
	return object
end

return PlayerStatsTable
