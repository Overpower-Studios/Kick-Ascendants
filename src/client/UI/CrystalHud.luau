--!strict
-- HUD des Kristall-Modus (T-028): Restzeit, Teamscores, eigene Trage-Menge, Respawn-Countdown,
-- und Hort-Warnbanner (das Ergebnis-Overlay liegt seit T-037 in ResultScreen). Alles per Code, Platzhalter-Optik ohne Texturen.
-- Layout: Zeit/Scores oben mittig, aber nur im freien Streifen zwischen Debug-Overlay (oben links) und
-- Minimap (oben rechts); Trage-Anzeige unten mittig (Mobile-Knoepfe liegen unten links/rechts).
-- Alle Layout-Masse sind "virtuelle Pixel" und werden ueber ein UIScale an die Bildschirmhoehe angepasst.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local HudConfig = require(Shared.Data.HudConfig)
local MatchData = require(Shared.Data.Match)
local ActiveArena = require(Shared.Data.Arenas.Active)
local Remotes = require(Shared.Remotes)

local ATTR_TIME_LEFT = "MatchTimeLeft"
local ATTR_PHASE = "MatchPhase"
local ATTR_SCORE = "CrystalScore"
local ATTR_CARRIED = "CarriedCrystals"
local ATTR_RESPAWN_AT = "RespawnAt"
local RespawnConfig = HudConfig.Respawn

local PHASE = {
	Waiting = "Waiting",
	Countdown = "Countdown",
	Running = "Running",
	SuddenDeath = "SuddenDeath",
	Ended = "Ended",
}

-- Alle sichtbaren Texte (spaeter lokalisierbar).
local TEXT = {
	TimerIdle = "-:--",
	StatusWaiting = "Warte auf Spieler",
	StatusCountdown = "Match startet",
	StatusSuddenDeath = "Sudden Death",
	HeavyHint = "Schwer beladen – einlagern!",
	RespawnTitle = "Ausgeschaltet",
	Respawn = "Wiedereinstieg in %d",
	RespawnSoon = "Gleich geht’s weiter",
	LostOne = "%d Kristall verloren",
	LostMany = "%d Kristalle verloren",
	VaultAlertTitle = "Hort wird angegriffen",
	VaultAlertHealth = "Hort-HP: %d",
}

-- Layout (virtuelle Pixel, soweit nicht anders angegeben)
local GUI_NAME = "CrystalHud"
local GUI_DISPLAY_ORDER = 6 -- ueber Minimap (5); das Ergebnis (ResultScreen) liegt darueber
local REFERENCE_HEIGHT = 720 -- Bildschirmhoehe (px), bei der der Skalierungsfaktor 1 ist
local MIN_SCALE = 0.7
local MAX_SCALE = 1.25
local EDGE_MARGIN = 8
local STRIP_GAP = 8 -- Bildschirm-px Abstand zu Debug-Overlay und Minimap
local LAYOUT_INTERVAL = 0.25 -- s, Nachfuehren der Nachbar-Elemente (Overlay/Minimap entstehen spaeter)
local OVERLAY_GUI_NAME = "FlightDebugOverlay" -- Patricks Debug-Overlay (oben links)
local MINIMAP_GUI_NAME = "Minimap"
local MINIMAP_FRAME_NAME = "Map"

local TOP_WIDTH = 260
local MIN_TOP_WIDTH = 100 -- Bildschirm-px; schmaler Streifen -> Stapel wandert unter Overlay/Minimap
local TIMER_HEIGHT = 34
local TIMER_TEXT_SIZE = 30
local SCORE_HEIGHT = 28
local SCORE_TEXT_SIZE = 22
local STATUS_HEIGHT = 18
local STATUS_TEXT_SIZE = 14
local STACK_PADDING = 4
local BANNER_HEIGHT = 46
local BANNER_TITLE_SIZE = 16
local BANNER_SUB_SIZE = 13

local CARRY_SIZE = Vector2.new(140, 44)
local CARRY_BOTTOM_MARGIN = 16
local CARRY_TEXT_SIZE = 28
local CARRY_GEM_SIZE = 20
local HEAVY_HINT_HEIGHT = 22
local HEAVY_HINT_SIZE = 16

local RESPAWN_POSITION_Y = 0.42
local RESPAWN_TITLE_SIZE = 40
local RESPAWN_COUNT_SIZE = 28
local RESPAWN_LOST_SIZE = 20
local RESPAWN_TITLE_HEIGHT = 48
local RESPAWN_COUNT_HEIGHT = 34
local RESPAWN_LOST_HEIGHT = 26
local RESPAWN_DIM_GUI_NAME = "RespawnDim"
local RESPAWN_DIM_ORDER = 2 -- eindeutig unter allen HUD-Teilen (Lebensleiste 3, Schubleiste 4, Minimap 5, HUD 6)

local CORNER_RADIUS = 8
local PANEL_TRANSPARENCY = 0.3
local STROKE_THICKNESS = 2
local SCORE_BOX_TRANSPARENCY = 0.1
local ALERT_TRANSPARENCY = 0.1
local ALERT_TITLE_HEIGHT = 0.55 -- Anteil der Bannerhoehe
local ALERT_SUB_HEIGHT = 0.4
local CARRY_GEM_X = 0.2 -- Anteil der Breite
local CARRY_GEM_ROTATION = 45
local CARRY_LABEL_X = 0.36
local CARRY_LABEL_WIDTH = 0.58
local HEAVY_HINT_WIDTH_FACTOR = 2.4 -- Vielfaches der Carry-Breite
local HEAVY_HINT_STROKE = 0.5
local RESPAWN_STROKE = 0.4

-- Farben
local PANEL_COLOR = Color3.fromRGB(15, 18, 25)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local WARN_COLOR = Color3.fromRGB(255, 70, 70)
local HEAVY_COLOR = Color3.fromRGB(255, 214, 64)
local SUDDEN_DEATH_COLOR = Color3.fromRGB(255, 150, 50)
local STATUS_COLOR = Color3.fromRGB(200, 200, 210)
local CRYSTAL_COLOR = Color3.fromRGB(150, 235, 255)
local OWN_TEAM_STROKE = Color3.fromRGB(255, 255, 255)
local ALERT_COLOR = Color3.fromRGB(190, 40, 40)

local CrystalHud = {}

-- Schnittstelle fuer die Punktetafel (T-036): feuert, wenn der Spieler die Teamscore-Anzeige antippt/anklickt.
local scoresTappedEvent = Instance.new("BindableEvent")
CrystalHud.ScoresTapped = scoresTappedEvent.Event :: RBXScriptSignal

-- Abgestimmtes Layout fuer andere Bottom-Center-HUDs (T-005 Schubleiste): Hoehe des Stapels aus
-- Trage-Anzeige + Einlager-Hinweis (virtuelle Pixel, ab Bildschirmunterkante) und Skalierungsregel.
CrystalHud.Layout = table.freeze({
	BottomStackHeight = CARRY_BOTTOM_MARGIN + CARRY_SIZE.Y + STACK_PADDING + HEAVY_HINT_HEIGHT,
	ReferenceHeight = REFERENCE_HEIGHT,
	MinScale = MIN_SCALE,
	MaxScale = MAX_SCALE,
	Gap = STACK_PADDING,
	CarryWidth = CARRY_SIZE.X,
})

type ScoreBox = {
	frame: Frame,
	label: TextLabel,
	stroke: UIStroke,
}

local started = false
local connections: { RBXScriptConnection } = {}
local teamConnections: { [Team]: RBXScriptConnection } = {}
local respawnConnection: RBXScriptConnection? = nil

local gui: ScreenGui? = nil
local root: Frame? = nil
local uiScale: UIScale? = nil
local topStack: Frame? = nil
local timerLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local scoreBoxes: { ScoreBox } = {}
local banner: Frame? = nil
local carryFrame: Frame? = nil
local carryStroke: UIStroke? = nil
local carryLabel: TextLabel? = nil
local heavyHint: TextLabel? = nil
local respawnPanel: Frame? = nil
local respawnCountdown: TextLabel? = nil
local respawnBarFill: Frame? = nil
local lostLabel: TextLabel? = nil
local dimGui: ScreenGui? = nil
local respawnActive = false
local respawnHolding = false -- RespawnAt abgelaufen/geloescht, Charakter noch nicht da
local respawnEndsAt = 0 -- Server-Zeit
local respawnHoldUntil = 0 -- Server-Zeit
local deathCharacter: Model? = nil -- Charakter beim Tod; ein anderer Charakter beendet die Anzeige
local resultProbe: (() -> boolean)? = nil -- ResultScreen.IsVisible (T-037), ueber SetResultProbe gesetzt

local bannerToken = 0
local layoutAccumulator = 0

local function localPlayer(): Player
	return Players.LocalPlayer
end

-- Teamfarbe aus den Arena-Daten (Roblox rundet TeamColor auf BrickColor), Rueckfall auf TeamColor.
local function teamColor(team: Team): Color3
	for _, info in { ActiveArena.Teams.A, ActiveArena.Teams.B } do
		if info.Name == team.Name then
			return info.Color
		end
	end
	return team.TeamColor.Color
end

CrystalHud.teamColor = teamColor -- gemeinsame Quelle fuer andere UI (Punktetafel T-036, Ergebnis T-037)

-- Schnittstelle fuer ResultScreen (T-037): solange das Ergebnis sichtbar ist, bleibt der Respawn-Text aus.
function CrystalHud.SetResultProbe(probe: (() -> boolean)?)
	resultProbe = probe
end

local function round(parent: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
	corner.Parent = parent
end

local function newFrame(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

local function newLabel(name: string, parent: Instance, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = TEXT_COLOR
	label.TextSize = textSize
	label.Text = ""
	label.Parent = parent
	return label
end

-- Text verkleinert sich selbst, wenn er nicht passt (z. B. dreistellige Trage-Menge).
local function fitText(label: TextLabel, maxSize: number)
	label.TextScaled = true
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = maxSize
	constraint.Parent = label
end

local function ownTeam(): Team?
	return localPlayer().Team
end

local function formatTime(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

local function readNumber(instance: Instance, attribute: string): number?
	local value = instance:GetAttribute(attribute)
	if type(value) == "number" and value == value then
		return value
	end
	return nil
end

local function currentPhase(): string
	local phase = ReplicatedStorage:GetAttribute(ATTR_PHASE)
	if type(phase) == "string" then
		return phase
	end
	return PHASE.Waiting
end

-- Zeit und Statuszeile
local function refreshTimer()
	local label, status = timerLabel, statusLabel
	if not label or not status then
		return
	end
	local phase = currentPhase()
	local timeLeft = readNumber(ReplicatedStorage, ATTR_TIME_LEFT) or 0
	local color = TEXT_COLOR
	local text = TEXT.TimerIdle
	local statusText = ""
	local statusColor = STATUS_COLOR

	if phase == PHASE.Running then
		text = formatTime(timeLeft)
		if timeLeft <= MatchData.FinalCountdownWarning then
			color = WARN_COLOR
		end
	elseif phase == PHASE.SuddenDeath then
		text = formatTime(timeLeft)
		statusText = TEXT.StatusSuddenDeath
		statusColor = SUDDEN_DEATH_COLOR
	elseif phase == PHASE.Countdown then
		text = formatTime(timeLeft)
		statusText = TEXT.StatusCountdown
	elseif phase == PHASE.Ended then
		text = formatTime(0)
	else
		statusText = TEXT.StatusWaiting
	end

	label.Text = text
	label.TextColor3 = color
	status.Text = statusText
	status.TextColor3 = statusColor
	status.Visible = statusText ~= ""
end

-- Teams: eigenes links, sonst alphabetisch.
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
	local mine = ownTeam()
	if mine then
		local index = table.find(list, mine)
		if index then
			table.remove(list, index)
			table.insert(list, 1, mine)
		end
	end
	return list
end

local function refreshScores()
	local list = orderedTeams()
	local mine = ownTeam()
	for index, box in scoreBoxes do
		local team = list[index]
		box.frame.Visible = team ~= nil
		if team then
			box.frame.BackgroundColor3 = teamColor(team)
			box.frame.BackgroundTransparency = SCORE_BOX_TRANSPARENCY
			box.label.Text = tostring(math.floor(readNumber(team, ATTR_SCORE) or 0))
			box.stroke.Enabled = team == mine
		end
	end
end

local function trackTeam(team: Team)
	if teamConnections[team] then
		return
	end
	teamConnections[team] = team:GetAttributeChangedSignal(ATTR_SCORE):Connect(refreshScores)
end

-- Trage-Menge (reine Zahl, kein Maximum)
local function refreshCarry()
	local label, stroke, hint = carryLabel, carryStroke, heavyHint
	if not label or not stroke or not hint then
		return
	end
	local carried = math.max(0, math.floor(readNumber(localPlayer(), ATTR_CARRIED) or 0))
	local heavy = carried >= CrystalData.HeavyCarryThreshold
	label.Text = tostring(carried)
	label.TextColor3 = if heavy then HEAVY_COLOR else TEXT_COLOR
	stroke.Color = if heavy then HEAVY_COLOR else CRYSTAL_COLOR
	hint.Visible = heavy
end

-- Respawn-Anzeige (T-038): Abdunkelung, Titel, Countdown, Fortschrittsbalken, Kristall-Verlust.
-- Bleibt bis der eigene neue Charakter da ist (CharacterAdded), hoechstens MaxHoldAfterRespawn nach Ablauf.
local function setRespawnVisible(show: boolean)
	local panel, dim = respawnPanel, dimGui
	if panel then
		panel.Visible = show
	end
	if dim then
		dim.Enabled = show
	end
end

local function hideRespawn()
	respawnActive = false
	respawnHolding = false
	deathCharacter = nil
	if respawnConnection then
		respawnConnection:Disconnect()
		respawnConnection = nil
	end
	setRespawnVisible(false)
end

local function refreshLost()
	local label = lostLabel
	if not label then
		return
	end
	local lost = math.max(0, math.floor(readNumber(localPlayer(), CrystalData.LostOnDeathAttribute) or 0))
	label.Visible = lost > 0
	if lost > 0 then
		label.Text = string.format(if lost == 1 then TEXT.LostOne else TEXT.LostMany, lost)
	end
end

local function updateRespawn()
	local countdown, fill = respawnCountdown, respawnBarFill
	if not countdown or not fill then
		return
	end
	local now = workspace:GetServerTimeNow()
	if respawnHolding or now >= respawnEndsAt then
		if not respawnHolding then
			respawnHolding = true
			respawnHoldUntil = respawnEndsAt + RespawnConfig.MaxHoldAfterRespawn
		end
		if now > respawnHoldUntil then
			hideRespawn() -- Sicherheitsnetz: Charakter kam nicht
			return
		end
		countdown.Text = TEXT.RespawnSoon
		fill.Size = UDim2.fromScale(1, 1)
		return
	end
	countdown.Text = string.format(TEXT.Respawn, math.ceil(respawnEndsAt - now))
	fill.Size = UDim2.fromScale(math.clamp((now - (respawnEndsAt - MatchData.RespawnDelay)) / MatchData.RespawnDelay, 0, 1), 1)
end

local function refreshRespawn()
	local respawnAt = readNumber(localPlayer(), ATTR_RESPAWN_AT)
	if currentPhase() == PHASE.Ended or (resultProbe and resultProbe()) then
		hideRespawn() -- Ergebnis hat Vorrang, in Ended gibt es keinen Respawn
		return
	end
	if respawnAt then
		if not respawnActive then
			respawnActive = true
			deathCharacter = localPlayer().Character
			setRespawnVisible(true)
		end
		respawnHolding = false
		respawnEndsAt = respawnAt
		refreshLost()
		if not respawnConnection then
			respawnConnection = RunService.Heartbeat:Connect(updateRespawn)
		end
		updateRespawn()
	elseif respawnActive then
		-- RespawnAt ist weg: ist der neue Charakter schon da, sofort ausblenden, sonst bis CharacterAdded halten.
		local character = localPlayer().Character
		if character and character ~= deathCharacter and character.Parent ~= nil then
			hideRespawn()
		elseif not respawnHolding then
			respawnHolding = true
			respawnHoldUntil = workspace:GetServerTimeNow() + RespawnConfig.MaxHoldAfterRespawn
			updateRespawn()
		end
	end
end

local function onCharacterAdded(character: Model)
	if respawnActive and character ~= deathCharacter then
		hideRespawn()
	end
end

-- Hort-Warnbanner
local function showBanner(health: any)
	local frame = banner
	if not frame then
		return
	end
	local sub = frame:FindFirstChild("Health")
	if sub and sub:IsA("TextLabel") then
		if type(health) == "number" and health == health then
			sub.Text = string.format(TEXT.VaultAlertHealth, math.max(0, math.ceil(health)))
			sub.Visible = true
		else
			sub.Visible = false
		end
	end
	frame.Visible = true
	bannerToken += 1
	local token = bannerToken
	task.delay(CrystalData.VaultAlertBannerDuration, function()
		if bannerToken == token then
			frame.Visible = false
		end
	end)
end

local function onPhaseChanged()
	refreshRespawn()
	refreshTimer()
end

-- Platz fuer die Top-Anzeige: zwischen Debug-Overlay (links) und Minimap (rechts), in Bildschirm-px.
-- Rueckgabe: linke und rechte Grenze sowie die Unterkante beider Nachbarn (fuer den Rueckfall unterhalb).
local function freeStrip(playerGui: PlayerGui, width: number): (number, number, number)
	local left, right, bottom = EDGE_MARGIN, width - EDGE_MARGIN, EDGE_MARGIN
	local overlay = playerGui:FindFirstChild(OVERLAY_GUI_NAME)
	if overlay and overlay:IsA("ScreenGui") and overlay.Enabled then
		local label = overlay:FindFirstChildWhichIsA("TextLabel")
		if label and label.Visible then
			left = math.max(left, label.AbsolutePosition.X + label.AbsoluteSize.X + STRIP_GAP)
			bottom = math.max(bottom, label.AbsolutePosition.Y + label.AbsoluteSize.Y + STRIP_GAP)
		end
	end
	local minimap = playerGui:FindFirstChild(MINIMAP_GUI_NAME)
	if minimap and minimap:IsA("ScreenGui") and minimap.Enabled then
		local map = minimap:FindFirstChild(MINIMAP_FRAME_NAME)
		if map and map:IsA("GuiObject") and map.Visible then
			right = math.min(right, map.AbsolutePosition.X - STRIP_GAP)
			bottom = math.max(bottom, map.AbsolutePosition.Y + map.AbsoluteSize.Y + STRIP_GAP)
		end
	end
	return left, right, bottom
end

local function layout()
	local screen, rootFrame, scale, stack = gui, root, uiScale, topStack
	if not screen or not rootFrame or not scale or not stack then
		return
	end
	local size = screen.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local factor = math.clamp(size.Y / REFERENCE_HEIGHT, MIN_SCALE, MAX_SCALE)
	scale.Scale = factor
	rootFrame.Size = UDim2.fromOffset(size.X / factor, size.Y / factor)

	local left, right, bottom = freeStrip(screen.Parent :: PlayerGui, size.X)
	local top = EDGE_MARGIN
	if right - left < MIN_TOP_WIDTH then
		-- Streifen zu schmal (z. B. Phone hochkant): ganze Breite nutzen, aber unter Overlay und Minimap.
		left, right = EDGE_MARGIN, size.X - EDGE_MARGIN
		top = bottom
	end
	local width = math.max(math.min(TOP_WIDTH * factor, right - left), 1)
	local centerX = math.clamp(size.X / 2, left + width / 2, math.max(right - width / 2, left + width / 2))
	stack.Size = UDim2.fromOffset(width / factor, 0)
	stack.Position = UDim2.fromOffset(centerX / factor, top / factor)
end

local function buildTop(rootFrame: Frame)
	local stack = Instance.new("Frame")
	stack.Name = "TopStack"
	stack.BackgroundTransparency = 1
	stack.AnchorPoint = Vector2.new(0.5, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.Size = UDim2.fromOffset(TOP_WIDTH, 0)
	stack.Position = UDim2.fromOffset(0, EDGE_MARGIN)
	stack.Parent = rootFrame
	topStack = stack

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, STACK_PADDING)
	list.Parent = stack

	-- Zeit
	local timerFrame = newFrame("Timer", stack)
	timerFrame.LayoutOrder = 1
	timerFrame.Size = UDim2.new(1, 0, 0, TIMER_HEIGHT)
	round(timerFrame)
	local timer = newLabel("Time", timerFrame, TIMER_TEXT_SIZE)
	timer.Size = UDim2.fromScale(1, 1)
	fitText(timer, TIMER_TEXT_SIZE)
	timer.Text = TEXT.TimerIdle
	timerLabel = timer

	-- Scores: eigenes Team links
	local scoreRow = Instance.new("Frame")
	scoreRow.Name = "Scores"
	scoreRow.LayoutOrder = 2
	scoreRow.BackgroundTransparency = 1
	scoreRow.Size = UDim2.new(1, 0, 0, SCORE_HEIGHT)
	scoreRow.Parent = stack
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, STACK_PADDING)
	rowLayout.Parent = scoreRow
	for index = 1, 2 do
		local frame = newFrame("Score" .. index, scoreRow)
		frame.LayoutOrder = index
		frame.Size = UDim2.new(0.5, -STACK_PADDING / 2, 1, 0)
		round(frame)
		local stroke = Instance.new("UIStroke")
		stroke.Color = OWN_TEAM_STROKE
		stroke.Thickness = STROKE_THICKNESS
		stroke.Enabled = false
		stroke.Parent = frame
		local label = newLabel("Value", frame, SCORE_TEXT_SIZE)
		label.Size = UDim2.fromScale(1, 1)
		fitText(label, SCORE_TEXT_SIZE)
		label.Text = "0"
		-- Unsichtbarer Knopf ueber dem Score-Feld (Touch: Punktetafel umschalten)
		local scoresButton = Instance.new("TextButton")
		scoresButton.Name = "ScoresButton"
		scoresButton.BackgroundTransparency = 1
		scoresButton.Text = ""
		scoresButton.AutoButtonColor = false
		scoresButton.Size = UDim2.fromScale(1, 1)
		scoresButton.ZIndex = 2
		scoresButton.Parent = frame
		scoresButton.Activated:Connect(function()
			scoresTappedEvent:Fire()
		end)
		scoreBoxes[index] = { frame = frame, label = label, stroke = stroke }
	end

	-- Statuszeile (Sudden Death / Countdown / Warten)
	local status = newLabel("Status", stack, STATUS_TEXT_SIZE)
	status.LayoutOrder = 3
	status.Size = UDim2.new(1, 0, 0, STATUS_HEIGHT)
	fitText(status, STATUS_TEXT_SIZE)
	status.Visible = false
	statusLabel = status

	-- Warnbanner
	local alert = newFrame("VaultAlert", stack)
	alert.LayoutOrder = 4
	alert.BackgroundColor3 = ALERT_COLOR
	alert.BackgroundTransparency = ALERT_TRANSPARENCY
	alert.Size = UDim2.new(1, 0, 0, BANNER_HEIGHT)
	alert.Visible = false
	round(alert)
	local title = newLabel("Title", alert, BANNER_TITLE_SIZE)
	title.Size = UDim2.fromScale(1, ALERT_TITLE_HEIGHT)
	fitText(title, BANNER_TITLE_SIZE)
	title.Text = TEXT.VaultAlertTitle
	local health = newLabel("Health", alert, BANNER_SUB_SIZE)
	health.Position = UDim2.fromScale(0, ALERT_TITLE_HEIGHT)
	health.Size = UDim2.fromScale(1, ALERT_SUB_HEIGHT)
	fitText(health, BANNER_SUB_SIZE)
	banner = alert
end

local function buildCarry(rootFrame: Frame)
	local frame = newFrame("Carry", rootFrame)
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -CARRY_BOTTOM_MARGIN)
	frame.Size = UDim2.fromOffset(CARRY_SIZE.X, CARRY_SIZE.Y)
	round(frame)
	local stroke = Instance.new("UIStroke")
	stroke.Color = CRYSTAL_COLOR
	stroke.Thickness = STROKE_THICKNESS
	stroke.Parent = frame
	carryFrame = frame
	carryStroke = stroke

	-- Platzhalter-Symbol (gedrehtes Quadrat) bis A-005 freigegeben ist
	local gem = Instance.new("Frame")
	gem.Name = "Gem"
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.Position = UDim2.new(0, CARRY_SIZE.X * CARRY_GEM_X, 0.5, 0)
	gem.Size = UDim2.fromOffset(CARRY_GEM_SIZE, CARRY_GEM_SIZE)
	gem.Rotation = CARRY_GEM_ROTATION
	gem.BackgroundColor3 = CRYSTAL_COLOR
	gem.BorderSizePixel = 0
	gem.Parent = frame

	local label = newLabel("Count", frame, CARRY_TEXT_SIZE)
	label.Position = UDim2.fromScale(CARRY_LABEL_X, 0)
	label.Size = UDim2.fromScale(CARRY_LABEL_WIDTH, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	fitText(label, CARRY_TEXT_SIZE)
	label.Text = "0"
	carryLabel = label

	local hint = newLabel("HeavyHint", rootFrame, HEAVY_HINT_SIZE)
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -(CARRY_BOTTOM_MARGIN + CARRY_SIZE.Y + STACK_PADDING))
	hint.Size = UDim2.fromOffset(CARRY_SIZE.X * HEAVY_HINT_WIDTH_FACTOR, HEAVY_HINT_HEIGHT)
	hint.TextColor3 = HEAVY_COLOR
	hint.TextStrokeTransparency = HEAVY_HINT_STROKE
	fitText(hint, HEAVY_HINT_SIZE)
	hint.Text = TEXT.HeavyHint
	hint.Visible = false
	heavyHint = hint
end

local function buildCenter(rootFrame: Frame, playerGui: PlayerGui)
	-- Abdunkelung in eigenem ScreenGui (ueber die ganze Flaeche inkl. Topbar); Active = false, schluckt keine Klicks.
	local dim = Instance.new("ScreenGui")
	dim.Name = RESPAWN_DIM_GUI_NAME
	dim.ResetOnSpawn = false
	dim.IgnoreGuiInset = true
	dim.DisplayOrder = RESPAWN_DIM_ORDER
	dim.Enabled = false
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = RespawnConfig.DimTransparency
	shade.BorderSizePixel = 0
	shade.Active = false
	shade.Size = UDim2.fromScale(1, 1)
	shade.Parent = dim
	dim.Parent = playerGui
	dimGui = dim

	local panel = Instance.new("Frame")
	panel.Name = "Respawn"
	panel.BackgroundTransparency = 1
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, RESPAWN_POSITION_Y)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Size = UDim2.fromOffset(RespawnConfig.BarWidth, 0)
	panel.Visible = false
	panel.Parent = rootFrame
	respawnPanel = panel
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, STACK_PADDING)
	list.Parent = panel

	local title = newLabel("Title", panel, RESPAWN_TITLE_SIZE)
	title.LayoutOrder = 1
	title.Size = UDim2.new(1, 0, 0, RESPAWN_TITLE_HEIGHT)
	title.TextStrokeTransparency = RESPAWN_STROKE
	fitText(title, RESPAWN_TITLE_SIZE)
	title.Text = TEXT.RespawnTitle

	local countdown = newLabel("Countdown", panel, RESPAWN_COUNT_SIZE)
	countdown.LayoutOrder = 2
	countdown.Size = UDim2.new(1, 0, 0, RESPAWN_COUNT_HEIGHT)
	countdown.TextStrokeTransparency = RESPAWN_STROKE
	fitText(countdown, RESPAWN_COUNT_SIZE)
	respawnCountdown = countdown

	local track = newFrame("BarTrack", panel)
	track.LayoutOrder = 3
	track.Size = UDim2.new(1, 0, 0, RespawnConfig.BarHeight)
	round(track)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = CRYSTAL_COLOR
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	round(fill)
	respawnBarFill = fill

	local lost = newLabel("Lost", panel, RESPAWN_LOST_SIZE)
	lost.LayoutOrder = 4
	lost.Size = UDim2.new(1, 0, 0, RESPAWN_LOST_HEIGHT)
	lost.TextColor3 = WARN_COLOR
	lost.TextStrokeTransparency = RESPAWN_STROKE
	fitText(lost, RESPAWN_LOST_SIZE)
	lost.Visible = false
	lostLabel = lost
end

local function build()
	local playerGui = localPlayer():WaitForChild("PlayerGui") :: PlayerGui
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.ResetOnSpawn = false
	screen.DisplayOrder = GUI_DISPLAY_ORDER
	screen.IgnoreGuiInset = false -- unterhalb der Roblox-Topbar

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "Root"
	rootFrame.BackgroundTransparency = 1
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.Parent = screen
	local scale = Instance.new("UIScale")
	scale.Parent = rootFrame

	buildTop(rootFrame)
	buildCarry(rootFrame)
	buildCenter(rootFrame, playerGui)

	screen.Parent = playerGui
	gui = screen
	root = rootFrame
	uiScale = scale
end

-- Respawn-Text neu bewerten (ResultScreen ruft dies beim Ein-/Ausblenden).
function CrystalHud.RefreshRespawn()
	if not started then
		return -- nach Stop keine neue Heartbeat-Verbindung auf zerstoerten Labels
	end
	refreshRespawn()
end

function CrystalHud.Start()
	if started then
		return
	end
	started = true
	build()
	local screen = gui :: ScreenGui
	local player = localPlayer()

	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	table.insert(
		connections,
		RunService.Heartbeat:Connect(function(dt: number)
			layoutAccumulator += dt
			if layoutAccumulator >= LAYOUT_INTERVAL then
				layoutAccumulator = 0
				layout()
			end
		end)
	)
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal(ATTR_TIME_LEFT):Connect(refreshTimer))
	table.insert(connections, ReplicatedStorage:GetAttributeChangedSignal(ATTR_PHASE):Connect(onPhaseChanged))
	table.insert(connections, player:GetAttributeChangedSignal(ATTR_CARRIED):Connect(refreshCarry))
	table.insert(connections, player:GetAttributeChangedSignal(ATTR_RESPAWN_AT):Connect(refreshRespawn))
	table.insert(connections, player:GetAttributeChangedSignal(CrystalData.LostOnDeathAttribute):Connect(refreshLost))
	table.insert(connections, player.CharacterAdded:Connect(onCharacterAdded))
	table.insert(connections, player:GetPropertyChangedSignal("Team"):Connect(refreshScores))
	table.insert(
		connections,
		Teams.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Team") then
				trackTeam(child)
			end
			refreshScores()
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
			refreshScores()
		end)
	)
	table.insert(connections, Remotes.VaultAlert.OnClientEvent:Connect(showBanner))

	for _, child in Teams:GetChildren() do
		if child:IsA("Team") then
			trackTeam(child)
		end
	end
	refreshTimer()
	refreshScores()
	refreshCarry()
	refreshRespawn()
	layout()
end

function CrystalHud.Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, connection in teamConnections do
		connection:Disconnect()
	end
	table.clear(teamConnections)
	respawnActive = false
	respawnHolding = false
	deathCharacter = nil
	if respawnConnection then
		respawnConnection:Disconnect()
		respawnConnection = nil
	end
	if dimGui then
		dimGui:Destroy()
		dimGui = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	started = false
end

return CrystalHud
