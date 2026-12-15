--!strict
-- Eigene Lebensleiste (T-034): Leiste + Zahl "aktuell / max" in der unteren Bildmitte, ueber der Schubenergie.
-- Liest Humanoid.Health/MaxHealth des eigenen Charakters. Schaden: Aufblitzen + Nachlauf-Balken.
-- Waehrend der Spieler tot ist oder keinen Charakter hat, ist die Leiste ausgeblendet.
-- Layout: Skalierung und Breite ueber CrystalHud.Layout, Hoehe der Schubleiste ueber BoostEnergyBar.Layout.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HudConfig = require(Shared.Data.HudConfig)
local BoostEnergyBar = require(script.Parent.BoostEnergyBar)
local CrystalHud = require(script.Parent.CrystalHud)

local GUI_NAME = "HealthBar"
local GUI_DISPLAY_ORDER = 3 -- unter Schubleiste (4), Minimap (5) und CrystalHud (6)
local CORNER_RADIUS = 4
local PANEL_TRANSPARENCY = 0.35
local FRAME_PADDING = 3
local TRAIL_TRANSPARENCY = 0.15
local CORE_GUI_RETRIES = 10 -- SetCoreGuiEnabled schlaegt kurz nach dem Start manchmal fehl
local CORE_GUI_RETRY_INTERVAL = 0.5 -- s
local MIN_DISPLAY_HEALTH = 1 -- lebende Spieler mit Restleben zeigen nie "0"
local HUMANOID_WAIT_TIMEOUT = 10 -- s; max. Wartezeit auf den Humanoid nach CharacterAdded

local PANEL_COLOR = Color3.fromRGB(15, 18, 25)
local BACK_COLOR = Color3.fromRGB(50, 55, 68)
local NORMAL_COLOR = Color3.fromRGB(95, 215, 120)
local LOW_COLOR = Color3.fromRGB(255, 90, 70)
local FLASH_COLOR = Color3.fromRGB(255, 255, 255)
local TRAIL_COLOR = Color3.fromRGB(255, 235, 170)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local TEXT_STROKE_COLOR = Color3.fromRGB(0, 0, 0)
local TEXT_STROKE_TRANSPARENCY = 0.4

local Config = HudConfig.Health

local HealthBar = {}

local started = false
local connections: { RBXScriptConnection } = {}
local humanoidConnections: { RBXScriptConnection } = {}
local gui: ScreenGui? = nil
local uiScale: UIScale? = nil
local root: Frame? = nil
local panel: Frame? = nil
local fill: Frame? = nil
local trail: Frame? = nil
local label: TextLabel? = nil

local shownFraction = 1
local animationId = 0 -- erhoeht bei jeder neuen Animation; alte Verzoegerungen/Tweens werden ungueltig
local fillTween: Tween? = nil
local trailTween: Tween? = nil

local function cancelTweens()
	animationId += 1
	if fillTween then
		fillTween:Cancel()
		fillTween = nil
	end
	if trailTween then
		trailTween:Cancel()
		trailTween = nil
	end
end

local function fractionOf(target: Humanoid): number
	if target.MaxHealth <= 0 then
		return 0
	end
	return math.clamp(target.Health / target.MaxHealth, 0, 1)
end

local function baseColor(fraction: number): Color3
	return if fraction < Config.LowHealthFraction then LOW_COLOR else NORMAL_COLOR
end

local function setVisible(visible: boolean)
	if panel then
		panel.Visible = visible
	end
end

local function updateText(target: Humanoid)
	if label then
		local current = math.max(math.ceil(target.Health), MIN_DISPLAY_HEALTH)
		label.Text = string.format("%d / %d", current, math.floor(target.MaxHealth + 0.5))
	end
end

-- Setzt alle Elemente ohne Animation auf den aktuellen Wert (Spawn, Heilung, MaxHealth-Aenderung).
local function snap(target: Humanoid)
	cancelTweens()
	local fraction = fractionOf(target)
	shownFraction = fraction
	if fill and trail then
		fill.Size = UDim2.fromScale(fraction, 1)
		fill.BackgroundColor3 = baseColor(fraction)
		trail.Size = UDim2.fromScale(fraction, 1)
	end
	updateText(target)
end

local function onDamage(target: Humanoid, fraction: number)
	local fillFrame, trailFrame = fill, trail
	if not fillFrame or not trailFrame then
		return
	end
	cancelTweens()
	local id = animationId
	-- Fuellung sofort auf neuen Wert, Nachlauf bleibt auf dem alten.
	fillFrame.Size = UDim2.fromScale(fraction, 1)
	fillFrame.BackgroundColor3 = FLASH_COLOR
	local flash = TweenService:Create(
		fillFrame,
		TweenInfo.new(Config.DamageFlashDuration),
		{ BackgroundColor3 = baseColor(fraction) }
	)
	fillTween = flash
	flash:Play()
	-- Laufender Nachlauf bleibt stehen (Treffer-Serien summieren sich), sonst ab dem zuletzt gezeigten Stand.
	trailFrame.Size = UDim2.fromScale(math.max(trailFrame.Size.X.Scale, shownFraction), 1)
	task.delay(Config.TrailDelay, function()
		if id ~= animationId then
			return
		end
		local drain = TweenService:Create(
			trailFrame,
			TweenInfo.new(Config.TrailDrainTime, Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(fraction, 1) }
		)
		trailTween = drain
		drain:Play()
	end)
	shownFraction = fraction
	updateText(target)
end

local function onHealthChanged(target: Humanoid)
	if target.Health <= 0 then
		cancelTweens()
		setVisible(false)
		return
	end
	setVisible(true)
	local fraction = fractionOf(target)
	if fraction < shownFraction then
		onDamage(target, fraction)
	else
		snap(target)
	end
end

local function disconnectHumanoid()
	for _, connection in humanoidConnections do
		connection:Disconnect()
	end
	table.clear(humanoidConnections)
	cancelTweens()
end

local function attachHumanoid(target: Humanoid)
	disconnectHumanoid()
	table.insert(
		humanoidConnections,
		target:GetPropertyChangedSignal("Health"):Connect(function()
			onHealthChanged(target)
		end)
	)
	table.insert(
		humanoidConnections,
		target:GetPropertyChangedSignal("MaxHealth"):Connect(function()
			if target.Health > 0 then
				snap(target)
			end
		end)
	)
	table.insert(
		humanoidConnections,
		target.Died:Connect(function()
			cancelTweens()
			setVisible(false)
		end)
	)
	if target.Health > 0 then
		snap(target)
		setVisible(true)
	else
		setVisible(false)
	end
end

local function onCharacter(character: Model?)
	disconnectHumanoid()
	setVisible(false)
	if not character then
		return
	end
	local found = character:WaitForChild("Humanoid", HUMANOID_WAIT_TIMEOUT)
	-- Charakter kann waehrend des Wartens ersetzt worden sein.
	if found and found:IsA("Humanoid") and Players.LocalPlayer.Character == character then
		attachHumanoid(found)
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

	-- Stapel von unten: Trage-Anzeige + Einlager-Hinweis, Schubenergie, dann Lebensleiste.
	local bottomOffset = info.BottomStackHeight + info.Gap + BoostEnergyBar.Layout.Height + info.Gap
	local frame = Instance.new("Frame")
	frame.Name = "Bar"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -bottomOffset)
	frame.Size = UDim2.fromOffset(info.CarryWidth, Config.BarHeight)
	frame.BackgroundColor3 = PANEL_COLOR
	frame.BackgroundTransparency = PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = rootFrame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, CORNER_RADIUS)
	corner.Parent = frame

	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.BackgroundColor3 = BACK_COLOR
	inner.BorderSizePixel = 0
	inner.Position = UDim2.fromOffset(FRAME_PADDING, FRAME_PADDING)
	inner.Size = UDim2.new(1, -FRAME_PADDING * 2, 1, -FRAME_PADDING * 2)
	inner.ClipsDescendants = true
	inner.Parent = frame

	local trailFrame = Instance.new("Frame")
	trailFrame.Name = "Trail"
	trailFrame.BackgroundColor3 = TRAIL_COLOR
	trailFrame.BackgroundTransparency = TRAIL_TRANSPARENCY
	trailFrame.BorderSizePixel = 0
	trailFrame.Size = UDim2.fromScale(1, 1)
	trailFrame.Parent = inner

	local fillFrame = Instance.new("Frame")
	fillFrame.Name = "Fill"
	fillFrame.BackgroundColor3 = NORMAL_COLOR
	fillFrame.BorderSizePixel = 0
	fillFrame.Size = UDim2.fromScale(1, 1)
	fillFrame.ZIndex = 2
	fillFrame.Parent = inner

	local text = Instance.new("TextLabel")
	text.Name = "Value"
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.ZIndex = 3
	text.Font = Enum.Font.GothamBold
	text.TextSize = Config.TextSize
	text.TextColor3 = TEXT_COLOR
	text.TextStrokeColor3 = TEXT_STROKE_COLOR
	text.TextStrokeTransparency = TEXT_STROKE_TRANSPARENCY
	text.Text = ""
	text.Parent = inner

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
	uiScale = scale
	root = rootFrame
	panel = frame
	fill = fillFrame
	trail = trailFrame
	label = text
end

local function disableCoreHealth()
	task.spawn(function()
		for _ = 1, CORE_GUI_RETRIES do
			if not started then
				return
			end
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			end)
			if ok then
				return
			end
			task.wait(CORE_GUI_RETRY_INTERVAL)
		end
		warn("HealthBar: Roblox-Lebensanzeige liess sich nicht abschalten")
	end)
end

function HealthBar.Start()
	if started then
		return
	end
	started = true
	build()
	disableCoreHealth()
	local screen = gui :: ScreenGui
	local player = Players.LocalPlayer
	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character)
			onCharacter(character)
		end)
	)
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			onCharacter(nil)
		end)
	)
	layout()
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function HealthBar.Stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	disconnectHumanoid()
	uiScale = nil
	root = nil
	panel = nil
	fill = nil
	trail = nil
	label = nil
	if gui then
		gui:Destroy()
		gui = nil
	end
	started = false
end

return HealthBar
