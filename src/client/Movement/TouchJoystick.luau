--!strict
-- Touch-Steuerung (T-009): dynamischer Joystick in der linken und Kamera-Ziehen in der rechten Bildschirmhaelfte.
-- Dieses Modul liest nur die Touches und meldet Werte an FlightInput (SetTouchStick / AddTouchLook); ob sie zaehlen,
-- entscheidet FlightInput ueber die aktive Eingabequelle ("Touch" nur nach einem echten Touch-Beginn).
-- * Zuordnung beim Aufsetzen und fest: X < TouchLeftZoneWidth x Bildbreite = Joystick, sonst Kamera. Ein Touch behaelt
--   seine Rolle bis zum Loslassen, auch wenn er die Zone verlaesst. Je Rolle ein Touch (weitere werden ignoriert).
-- * Touches, die Roblox als verarbeitet meldet (gameProcessed, z. B. auf einem Button der T-010), werden ignoriert.
-- * Optik: zwei halbtransparente Kreise (Platzhalter), nur sichtbar, solange der Daumen aufliegt. Die GUI liegt unter
--   allen HUD-Elementen (DisplayOrder), ist nicht Active und faengt keine Eingabe ab.
-- Annahme: InputObject.Position eines Touches liegt im Koordinatenraum einer ScreenGui mit IgnoreGuiInset = false
-- (Ursprung unter der Roblox-Topbar). Die Aufsetzposition wird nach innen geschoben (TouchEdgeMargin), damit der Kreis
-- ganz im Bild liegt.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local InputConfig = require(game:GetService("ReplicatedStorage").Shared.Data.InputConfig)
local FlightInput = require(script.Parent.FlightInput)

local GUI_NAME = "KickAscendantsTouchJoystick"
local BASE_TRANSPARENCY = 0.7
local KNOB_TRANSPARENCY = 0.4
local BASE_COLOR = Color3.fromRGB(255, 255, 255)
local KNOB_COLOR = Color3.fromRGB(230, 230, 230)

local TouchJoystick = {}

type JoystickTouch = {
	input: InputObject,
	origin: Vector2, -- Mittelpunkt des Joysticks in GUI-Pixeln (nach innen geschoben)
}

local player = Players.LocalPlayer

local gui: ScreenGui? = nil
local baseFrame: Frame? = nil
local knobFrame: Frame? = nil
local joystick: JoystickTouch? = nil
local lookInput: InputObject? = nil
local connections: { RBXScriptConnection } = {}
local removeSourceListener: (() -> ())? = nil
local started = false

local function makeCircle(name: string, parent: Instance, radius: number, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(radius * 2, radius * 2)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

-- GUI erst beim ersten Bedarf anlegen: ohne Touch entsteht nichts (kein Joystick am PC).
local function ensureGui(): (Frame, Frame)
	if gui ~= nil and baseFrame ~= nil and knobFrame ~= nil and gui.Parent ~= nil then
		return baseFrame, knobFrame
	end
	if gui ~= nil then
		gui:Destroy()
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = GUI_NAME
	screen.ResetOnSpawn = false
	screen.DisplayOrder = InputConfig.TouchDisplayOrder
	screen.IgnoreGuiInset = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local base = makeCircle("Base", screen, InputConfig.TouchJoystickRadius, BASE_COLOR, BASE_TRANSPARENCY)
	local knob =
		makeCircle("Knob", screen, InputConfig.TouchJoystickRadius * InputConfig.TouchKnobFraction, KNOB_COLOR, KNOB_TRANSPARENCY)
	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	baseFrame = base
	knobFrame = knob
	return base, knob
end

local function hideVisuals()
	if baseFrame then
		baseFrame.Visible = false
	end
	if knobFrame then
		knobFrame.Visible = false
	end
end

-- Alle Touch-Rollen freigeben: Joystick und Kamera-Ziehen enden, Werte an FlightInput auf 0, Optik weg.
local function releaseAll()
	joystick = nil
	lookInput = nil
	hideVisuals()
	FlightInput.SetTouchStick(Vector2.zero)
	FlightInput.ConsumeTouchLook() -- leert angesammelte Pixel
end

local function touchPosition(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

-- Joystick-Mittelpunkt so schieben, dass der ganze Kreis im sichtbaren GUI-Bereich liegt.
local function clampOrigin(position: Vector2, viewport: Vector2): Vector2
	local inset = GuiService:GetGuiInset()
	local margin = InputConfig.TouchJoystickRadius + InputConfig.TouchEdgeMargin
	local maxX = math.max(margin, viewport.X - margin)
	local maxY = math.max(margin, viewport.Y - inset.Y - margin)
	return Vector2.new(math.clamp(position.X, margin, maxX), math.clamp(position.Y, margin, maxY))
end

local function beginJoystick(input: InputObject, position: Vector2, viewport: Vector2)
	local origin = clampOrigin(position, viewport)
	joystick = { input = input, origin = origin }
	local base, knob = ensureGui()
	base.Position = UDim2.fromOffset(origin.X, origin.Y)
	knob.Position = UDim2.fromOffset(origin.X, origin.Y)
	base.Visible = true
	knob.Visible = true
	-- Auslenkung bei Aufsetzen: 0 (Finger liegt im Mittelpunkt, falls nicht nach innen geschoben).
	local offset = (position - origin) / InputConfig.TouchJoystickRadius
	local length = offset.Magnitude
	if length > 1 then
		offset /= length
	end
	FlightInput.SetTouchStick(Vector2.new(offset.X, -offset.Y))
	knob.Position = UDim2.fromOffset(origin.X + offset.X * InputConfig.TouchJoystickRadius, origin.Y + offset.Y * InputConfig.TouchJoystickRadius)
end

local function updateJoystick(current: JoystickTouch, position: Vector2)
	local radius = InputConfig.TouchJoystickRadius
	local offset = (position - current.origin) / radius
	local length = offset.Magnitude
	if length > 1 then
		offset /= length
	end
	-- Bildschirm-Y zeigt nach unten, der Bewegungsvektor nach oben (vorwaerts).
	FlightInput.SetTouchStick(Vector2.new(offset.X, -offset.Y))
	if knobFrame then
		knobFrame.Position = UDim2.fromOffset(current.origin.X + offset.X * radius, current.origin.Y + offset.Y * radius)
	end
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if input.UserInputType ~= Enum.UserInputType.Touch or gameProcessed then
		return
	end
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local viewport = camera.ViewportSize
	local position = touchPosition(input)
	if position.X < viewport.X * InputConfig.TouchLeftZoneWidth then
		if joystick == nil then
			beginJoystick(input, position, viewport)
		end
	elseif lookInput == nil then
		lookInput = input
	end
end

local function onInputChanged(input: InputObject, _gameProcessed: boolean)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local current = joystick
	if current ~= nil and current.input == input then
		updateJoystick(current, touchPosition(input))
	elseif lookInput == input then
		FlightInput.AddTouchLook(Vector2.new(input.Delta.X, input.Delta.Y))
	end
end

local function onInputEnded(input: InputObject, _gameProcessed: boolean)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local current = joystick
	if current ~= nil and current.input == input then
		joystick = nil
		hideVisuals()
		FlightInput.SetTouchStick(Vector2.zero)
	elseif lookInput == input then
		lookInput = nil
	end
end

-- Raeumt alles auf (Verbindungen, GUI, Werte). Start() kann danach erneut aufgerufen werden.
function TouchJoystick.Stop()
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
	releaseAll()
	if gui then
		gui:Destroy()
	end
	gui = nil
	baseFrame = nil
	knobFrame = nil
end

function TouchJoystick.Start()
	if started then
		return
	end
	started = true
	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputChanged:Connect(onInputChanged))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	-- Tod/Respawn, Roblox-Menue und Fensterfokus-Verlust: keine haengenden Touch-Rollen.
	table.insert(connections, player.CharacterRemoving:Connect(releaseAll))
	table.insert(connections, GuiService.MenuOpened:Connect(releaseAll))
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(releaseAll))
	-- Quelle wechselt zu Tastatur/Gamepad: Joystick weg, Touch-Rollen verwerfen (der Finger kann noch aufliegen).
	removeSourceListener = FlightInput.OnSourceChanged(function(source: FlightInput.Source)
		if source ~= "Touch" then
			releaseAll()
		end
	end)
end

return TouchJoystick
