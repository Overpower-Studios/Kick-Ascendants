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
-- (Ursprung unter der Roblox-Topbar). Die Auslenkung wird immer vom echten Aufsetzpunkt aus gerechnet; nur die
-- Optik (Kreis) wird nach innen geschoben (TouchEdgeMargin), damit sie ganz im Bild liegt. Seitliche/untere Safe-Area-Insets
-- (Notch, Home-Indikator) sind nicht gesondert beruecksichtigt: das kann nur die Optik versetzen, nicht die Auslenkung
-- (Pruefschritt 3/3b im Task).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local InputConfig = require(Shared.Data.InputConfig)
local FlightInput = require(script.Parent.FlightInput)

local GUI_NAME = "KickAscendantsTouchJoystick"
local BASE_TRANSPARENCY = 0.7
local KNOB_TRANSPARENCY = 0.4
local BASE_COLOR = Color3.fromRGB(255, 255, 255)
local KNOB_COLOR = Color3.fromRGB(230, 230, 230)

local TouchJoystick = {}

type JoystickTouch = {
	input: InputObject,
	touchOrigin: Vector2, -- echter Aufsetzpunkt (Bezug der Auslenkung)
	visualOrigin: Vector2, -- Mittelpunkt des Kreises (nach innen geschoben, nur Optik)
}

local player = Players.LocalPlayer

local gui: ScreenGui? = nil
local baseFrame: Frame? = nil
local knobFrame: Frame? = nil
local joystick: JoystickTouch? = nil
local lookInput: InputObject? = nil
local connections: { RBXScriptConnection } = {}
local removeSourceListener: (() -> ())? = nil
local diedConnection: RBXScriptConnection? = nil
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
	local knobRadius = InputConfig.TouchJoystickRadius * InputConfig.TouchKnobFraction
	local knob = makeCircle("Knob", screen, knobRadius, KNOB_COLOR, KNOB_TRANSPARENCY)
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

-- Auslenkung (X rechts, Y oben, Laenge <= 1) relativ zum echten Aufsetzpunkt; setzt Wert und Griff-Optik.
local function updateJoystick(current: JoystickTouch, position: Vector2)
	local radius = InputConfig.TouchJoystickRadius
	local offset = (position - current.touchOrigin) / radius
	local length = offset.Magnitude
	if length > 1 then
		offset /= length
	end
	-- Bildschirm-Y zeigt nach unten, der Bewegungsvektor nach oben (vorwaerts).
	FlightInput.SetTouchStick(Vector2.new(offset.X, -offset.Y))
	if knobFrame then
		local knob = current.visualOrigin + offset * radius
		knobFrame.Position = UDim2.fromOffset(knob.X, knob.Y)
	end
end

local function beginJoystick(input: InputObject, position: Vector2, viewport: Vector2)
	local visualOrigin = clampOrigin(position, viewport)
	local current: JoystickTouch = { input = input, touchOrigin = position, visualOrigin = visualOrigin }
	joystick = current
	local base = ensureGui()
	base.Position = UDim2.fromOffset(visualOrigin.X, visualOrigin.Y)
	base.Visible = true
	if knobFrame then
		knobFrame.Visible = true
	end
	updateJoystick(current, position) -- Auslenkung 0 beim Aufsetzen (Bezug = Aufsetzpunkt)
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

-- Tod: Joystick sofort weg (nicht erst beim Entfernen des Charakters nach der Respawn-Wartezeit). Alte Verbindung wird ersetzt.
local function watchDeath(character: Model)
	if diedConnection then
		diedConnection:Disconnect()
		diedConnection = nil
	end
	local timeout = FlightConfig.Setup.CharacterWaitTimeout
	local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", timeout)
	if humanoid and humanoid:IsA("Humanoid") and started and player.Character == character then
		diedConnection = humanoid.Died:Connect(releaseAll)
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
	if diedConnection then
		diedConnection:Disconnect()
		diedConnection = nil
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
	table.insert(connections, player.CharacterAdded:Connect(watchDeath))
	if player.Character then
		task.spawn(watchDeath, player.Character)
	end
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
