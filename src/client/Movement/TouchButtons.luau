--!strict
-- Touch-Aktions-Buttons (T-010): Cluster rechts unten fuer Schub, Haken, Kehre, "hoch" (Sprung/Steigen/Ausklinken),
-- "runter" (Sinken) und Vollbremsung. Ohne eigene Manoever-Logik: ein Druck geht ueber FlightInput.SetTouchAction, also genau
-- denselben Weg wie Tastatur und Controller (NotifyActionPressed fuer Ascend/Boost/Dash/Turn, Halten fuer Ascend/Descend/Brake
-- ueber IsActionDown). Doppeltipp (Flug an/aus, T-101) und Einzeltipp-Ausklinken (T-102/T-103) laufen deshalb unveraendert.
-- * Sichtbar nur auf Touch: aktive Quelle "Touch", oder ein Geraet ohne Maus/Tastatur, solange kein Controller aktiv ist
--   (damit der erste Druck moeglich ist, bevor ein Touch registriert wurde). Am PC/Controller entsteht keine GUI.
-- * Jeder Button ist ein TextButton (Active, nicht Selectable): Roblox meldet seine Touches mit gameProcessed = true, der
--   TouchJoystick ignoriert sie, die Kamera dreht nicht. Je Button wird der Touch (InputObject) gemerkt und beim globalen
--   InputEnded desselben Objekts losgelassen (auch wenn der Finger den Button verlaesst). Multitouch: jeder Button hat seinen Finger.
-- * Verfuegbarkeit: Bremse und "runter" nur im Flug (sonst abgedunkelt, Druck wird ignoriert). Abklingzeit/Energie dunkeln
--   Haken, Kehre und Schub ab; ihr Druck wird trotzdem gemeldet, die Module lehnen ihn selbst ab (keine zweite Regel hier).
-- * Layout: Masse in InputConfig.TouchButtons (Einheit u = TouchButtonSizeFraction x kuerzere Seite, begrenzt). Die Gui liegt
--   mit DisplayOrder unter dem HUD (3-6); der Cluster belegt nur die rechte untere Ecke, die Plaetze der Kampf-Buttons
--   (InputConfig.TouchReservedSlots) und ein Randstreifen (TouchButtonEdgeInset) bleiben frei.
-- Annahme: wie TouchJoystick, ScreenGui mit IgnoreGuiInset = false. Voraussichtlich sparen die ScreenInsets (CoreUISafeInsets) Notch und
-- Home-Indikator schon aus; das ist im Geraetetest (Pruefanleitung B1) zu bestaetigen. Das Spiel laeuft nur im Querformat
-- (default.project.json: StarterGui.ScreenOrientation = LandscapeSensor), das Layout ist dafuer ausgelegt.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local InputConfig = require(Shared.Data.InputConfig)
local Boost = require(script.Parent.Boost)
local BrakeAndTurn = require(script.Parent.BrakeAndTurn)
local Dash = require(script.Parent.Dash)
local FlightController = require(script.Parent.FlightController)
local FlightInput = require(script.Parent.FlightInput)
local MovementState = require(script.Parent.MovementState)

local GUI_NAME = "KickAscendantsTouchButtons"
local NORMAL_TRANSPARENCY = 0.45
local PRESSED_TRANSPARENCY = 0.1
local DIMMED_TRANSPARENCY = 0.85
local TEXT_TRANSPARENCY = 0.05
local TEXT_DIMMED_TRANSPARENCY = 0.7
local BUTTON_COLOR = Color3.fromRGB(30, 34, 46)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local STROKE_THICKNESS = 2

-- Nur im Zustand "Flight" wirksam (GDD "Manoever je Zustand").
local FLIGHT_ONLY: { [string]: boolean } = { Brake = true, Descend = true }
local VALID_ACTIONS: { [string]: FlightInput.Action } = {
	Ascend = "Ascend",
	Descend = "Descend",
	Boost = "Boost",
	Dash = "Dash",
	Brake = "Brake",
	Turn = "Turn",
}

local TouchButtons = {}

type Entry = {
	action: FlightInput.Action,
	button: TextButton,
	stroke: UIStroke,
	touch: InputObject?, -- der Finger, der den Button haelt
	dimmed: boolean,
}

local player = Players.LocalPlayer

local gui: ScreenGui? = nil
local entries: { Entry } = {}
local alive = false
local started = false
local connections: { RBXScriptConnection } = {} -- Start/Stop
local guiConnections: { RBXScriptConnection } = {} -- nur solange die Gui sichtbar ist
local removeSourceListener: (() -> ())? = nil
local removeSessionListener: (() -> ())? = nil

-- Soll die Gui gezeigt werden? Aktive Quelle Touch, oder reines Touch-Geraet ohne aktiven Controller.
local function shouldShow(): boolean
	if not UserInputService.TouchEnabled then
		return false
	end
	local source = FlightInput.GetActiveSource()
	if source == "Touch" then
		return true
	end
	return source ~= "Gamepad" and not UserInputService.MouseEnabled and not UserInputService.KeyboardEnabled
end

local function isAvailable(entry: Entry): boolean
	if not alive then
		return false
	end
	if FLIGHT_ONLY[entry.action] then
		return MovementState.Is("Flight")
	end
	return true
end

-- Nur Anzeige: Abklingzeit bzw. zu wenig Energie dunkeln ab. Die Entscheidung ueber die Wirkung bleibt in den Modulen.
local function isDimmed(entry: Entry): boolean
	if not isAvailable(entry) then
		return true
	end
	local action = entry.action
	if action == "Boost" then
		return Boost.GetEnergy() < FlightConfig.Boost.Cost
	elseif action == "Dash" then
		return Dash.GetCooldownLeft() > 0 or Boost.GetEnergy() < FlightConfig.Dash.EnergyCost
	elseif action == "Turn" then
		return BrakeAndTurn.GetTurnCooldownLeft() > 0
	end
	return false
end

local function applyVisual(entry: Entry)
	local button = entry.button
	if entry.dimmed then
		button.BackgroundTransparency = DIMMED_TRANSPARENCY
		button.TextTransparency = TEXT_DIMMED_TRANSPARENCY
		entry.stroke.Transparency = TEXT_DIMMED_TRANSPARENCY
	else
		button.BackgroundTransparency = if entry.touch ~= nil then PRESSED_TRANSPARENCY else NORMAL_TRANSPARENCY
		button.TextTransparency = TEXT_TRANSPARENCY
		entry.stroke.Transparency = TEXT_TRANSPARENCY
	end
end

local function releaseEntry(entry: Entry)
	if entry.touch == nil then
		return
	end
	entry.touch = nil
	FlightInput.SetTouchAction(entry.action, false)
	applyVisual(entry)
end

local function releaseAll()
	for _, entry in entries do
		entry.touch = nil
		applyVisual(entry)
	end
	FlightInput.ClearTouchActions()
end

local function onButtonBegan(entry: Entry, input: InputObject)
	if input.UserInputType ~= Enum.UserInputType.Touch or entry.touch ~= nil then
		return
	end
	if not isAvailable(entry) then
		return -- abgedunkelt: ohne Wirkung (kein Halten, keine Meldung)
	end
	entry.touch = input
	applyVisual(entry)
	FlightInput.SetTouchAction(entry.action, true)
end

local function onInputEnded(input: InputObject, _gameProcessed: boolean)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	for _, entry in entries do
		if entry.touch == input then
			releaseEntry(entry)
		end
	end
end

-- Pro Frame (nur solange sichtbar): Anzeige abdunkeln/aufhellen; Flug-Buttons loslassen, wenn der Zustand sie sperrt.
local function updateEntries()
	for _, entry in entries do
		if entry.touch ~= nil and not isAvailable(entry) then
			releaseEntry(entry)
		end
		local dimmed = isDimmed(entry)
		if dimmed ~= entry.dimmed then
			entry.dimmed = dimmed
			applyVisual(entry)
		end
	end
end

-- Cluster aus der Bildschirmgroesse: 1 u = Anteil der kuerzeren Seite (min/max). Das Spiel laeuft nur im Querformat; die Begrenzung
-- auf die rechte Haelfte (rechts von TouchLeftZoneWidth) ist nur eine Absicherung fuer sehr schmale Fenster.
local function layout()
	local screen = gui
	if screen == nil then
		return
	end
	local size = screen.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local inset = InputConfig.TouchButtonEdgeInset
	local widthUnits = 0
	for _, slot in InputConfig.TouchButtons do
		widthUnits = math.max(widthUnits, slot.X + slot.Size / 2)
	end
	for _, slot in InputConfig.TouchReservedSlots do
		widthUnits = math.max(widthUnits, slot.X + slot.Size / 2)
	end
	widthUnits += inset
	local unit = math.min(size.X, size.Y) * InputConfig.TouchButtonSizeFraction
	unit = math.min(unit, size.X * (1 - InputConfig.TouchLeftZoneWidth) / widthUnits)
	unit = math.clamp(unit, InputConfig.TouchButtonMinSize, InputConfig.TouchButtonMaxSize)
	for index, slot in InputConfig.TouchButtons do
		local entry = entries[index]
		if entry then
			local button = entry.button
			button.Size = UDim2.fromOffset(slot.Size * unit, slot.Size * unit)
			button.Position = UDim2.fromOffset(size.X - (slot.X + inset) * unit, size.Y - (slot.Y + inset) * unit)
			button.TextSize = math.floor(slot.Size * unit * InputConfig.TouchButtonTextFraction)
		end
	end
end

local function makeButton(slot: InputConfig.TouchButtonSlot, action: FlightInput.Action): Entry
	local button = Instance.new("TextButton")
	button.Name = action
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.AutoButtonColor = false
	button.Active = true -- Touches darauf gelten als verarbeitet (TouchJoystick ignoriert sie)
	button.Selectable = false -- sonst setzt Gamepad-Auswahl GuiService.SelectedObject und blockiert die Flug-Eingabe
	button.BackgroundColor3 = BUTTON_COLOR
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.Text = slot.Label or ""
	button.TextColor3 = TEXT_COLOR
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0) -- Kreis
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = TEXT_COLOR
	stroke.Thickness = STROKE_THICKNESS
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local entry: Entry = { action = action, button = button, stroke = stroke, touch = nil, dimmed = false }
	table.insert(guiConnections, button.InputBegan:Connect(function(input: InputObject)
		onButtonBegan(entry, input)
	end))
	return entry
end

-- Gui erst beim ersten Bedarf anlegen (am PC entsteht nichts).
local function buildGui()
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.ResetOnSpawn = false
	screen.DisplayOrder = InputConfig.TouchButtonDisplayOrder
	screen.IgnoreGuiInset = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	for _, slot in InputConfig.TouchButtons do
		local name = slot.Action
		local action = if name ~= nil then VALID_ACTIONS[name] else nil
		assert(action ~= nil, "TouchButtons: unbekannte Aktion in InputConfig.TouchButtons")
		local entry = makeButton(slot, action)
		entry.dimmed = true
		applyVisual(entry)
		entry.button.Parent = screen
		table.insert(entries, entry)
	end
	gui = screen
	table.insert(guiConnections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	screen.Parent = player:WaitForChild("PlayerGui")
	layout()
end

-- Gui und Verbindungen entfernen, alle gehaltenen Buttons loslassen.
local function destroyGui()
	releaseAll()
	for _, connection in guiConnections do
		connection:Disconnect()
	end
	table.clear(guiConnections)
	table.clear(entries)
	if gui then
		gui:Destroy()
		gui = nil
	end
end

-- Zeigt oder entfernt die Gui je nach Quelle/Geraet. Sichtbar: Frame-Update fuer die Abdunklung laeuft.
local function refresh()
	if not started then
		return
	end
	if shouldShow() then
		if gui == nil then
			buildGui()
			table.insert(guiConnections, RunService.Heartbeat:Connect(updateEntries))
			updateEntries()
		end
	elseif gui ~= nil then
		destroyGui()
	end
end

function TouchButtons.Stop()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	if removeSourceListener then
		removeSourceListener()
		removeSourceListener = nil
	end
	if removeSessionListener then
		removeSessionListener()
		removeSessionListener = nil
	end
	destroyGui()
	alive = false
end

-- Einmal starten (init.client, VOR FlightController.Start, damit der Session-Rueckruf die erste Session sieht).
function TouchButtons.Start()
	if started then
		return
	end
	started = true
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	-- Roblox-Menue und Fokusverlust: keine haengenden Buttons.
	table.insert(connections, GuiService.MenuOpened:Connect(releaseAll))
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(releaseAll))
	-- Tod/Respawn: die Session endet (alive = false), gehaltene Buttons werden losgelassen.
	removeSessionListener = FlightController.OnSession(function(active: boolean)
		alive = active
		if not active then
			releaseAll()
		end
	end)
	removeSourceListener = FlightInput.OnSourceChanged(function(source: FlightInput.Source)
		if source ~= "Touch" then
			releaseAll() -- die GUI kann bleiben (reines Touch-Geraet): kein optisch gedrueckter Button
		end
		refresh()
	end)
	refresh()
end

return TouchButtons
