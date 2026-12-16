--!strict
-- Flugkamera (T-003): Schulterkamera, Maus dreht direkt (kein Rechtsklick), CameraType = Scriptable.
-- Ersetzt die Standardkamera inkl. Shift-Lock: Die Kamera setzt Maus-Sperre und Zeiger selbst, LeftShift bleibt frei.
-- Die Blickrichtung steht danach in workspace.CurrentCamera.CFrame (Render-Schritt laeuft vor Heartbeat),
-- der FlightController liest sie von dort. Vorwaerts (W) = LookVector = Fadenkreuz-Richtung.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local CameraConfig = require(game:GetService("ReplicatedStorage").Shared.Data.CameraConfig)
local InputConfig = require(game:GetService("ReplicatedStorage").Shared.Data.InputConfig)
local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local FlightInput = require(script.Parent.Parent.Movement.FlightInput)

local BINDING_NAME = "KickAscendantsFlightCamera"
-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3
-- Kamera laeuft nach dem Standard-CameraModule (gleiche Prioritaet waere undefiniert in der Reihenfolge).
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1
-- Frames, die nach dem Sperren der Maus verworfen werden (Zeigersprung zur Mitte)
local MOUSE_SETTLE_FRAMES = 2

local FlightCamera = {}

local player = Players.LocalPlayer

type Session = {
	character: Model,
	root: BasePart,
	yaw: number, -- Radiant, um die Hochachse
	pitch: number, -- Radiant, positiv = nach oben
	settleFrames: number, -- verbleibende Frames, in denen das Mausdelta verworfen wird
	freeMouse: boolean, -- Alt-Toggle: Zeiger frei, Kamera dreht nicht
	chatInput: ChatInputBarConfiguration?,
	hiddenParts: { BasePart }?, -- lokal ausgeblendete Charakterteile (nil = Charakter sichtbar)
	raycastParams: RaycastParams,
	connections: { RBXScriptConnection },
}

local active: Session? = nil
-- Aktuelles Sichtfeld in Grad (T-013); bewusst ausserhalb von Session (liegt ueber Respawns, cleanup setzt zurueck)
local currentFov: number = CameraConfig.BaseFov

local function maxPitch(): number
	return math.rad(CameraConfig.MaxPitchDegrees)
end

local function addLook(current: Session?, yawDegrees: number, pitchDegrees: number)
	if current == nil then
		return
	end
	-- Positives yawDegrees = Drehung nach rechts, positives pitchDegrees = Blick nach oben.
	current.yaw -= math.rad(yawDegrees)
	current.pitch = math.clamp(current.pitch + math.rad(pitchDegrees), -maxPitch(), maxPitch())
end

local function setMouseFree(free: boolean)
	if free then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	end
end

-- Roblox-Menue (Escape) oder Texteingabe (Chat) offen: Zeiger muss frei sein. Ebenso bei Touch als aktiver Quelle (T-009):
-- Zeiger nicht sperren und kein Mausdelta lesen (sonst sitzt der emulierte Zeiger in der Bildmitte).
local function isMouseNeededByUi(chatInput: ChatInputBarConfiguration?): boolean
	if FlightInput.GetActiveSource() == "Touch" then
		return true
	end
	if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
		return true
	end
	-- Chat-Eingabe des neuen TextChatService (liefert GetFocusedTextBox evtl. nicht).
	return chatInput ~= nil and chatInput.IsFocused
end

-- Blendet den eigenen Charakter lokal aus/ein (LocalTransparencyModifier, nur fuer diesen Client).
local function setCharacterHidden(current: Session, hidden: boolean)
	if hidden then
		if current.hiddenParts == nil then
			local parts: { BasePart } = {}
			for _, descendant in current.character:GetDescendants() do
				if descendant:IsA("BasePart") then
					table.insert(parts, descendant)
				end
			end
			current.hiddenParts = parts
		end
		for _, part in current.hiddenParts :: { BasePart } do
			part.LocalTransparencyModifier = 1
		end
	elseif current.hiddenParts then
		for _, part in current.hiddenParts do
			part.LocalTransparencyModifier = 0
		end
		current.hiddenParts = nil
	end
end

-- FOV (T-013): Ziel = BoostFov waehrend LocalPlayer-Attribut IsBoosting, sonst BaseFov; lineare Annaeherung mit der Rate
-- (BoostFov - BaseFov) / FovTransitionTime, nie ausserhalb [BaseFov, BoostFov]. Unabhaengig von Kollision und Mausfreigabe.
local function updateFov(camera: Camera, dt: number)
	local target = if player:GetAttribute(FlightConfig.Attributes.IsBoosting) == true then CameraConfig.BoostFov else CameraConfig.BaseFov
	local step = (CameraConfig.BoostFov - CameraConfig.BaseFov) / CameraConfig.FovTransitionTime * dt
	if currentFov < target then
		currentFov = math.min(currentFov + step, target)
	else
		currentFov = math.max(currentFov - step, target)
	end
	camera.FieldOfView = currentFov
end

local function update(dt: number)
	local current = active
	local camera = workspace.CurrentCamera
	if current == nil or camera == nil then
		return
	end

	-- Das Standard-Kameraskript setzt den Typ bei Respawn zurueck; hier erzwingen.
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end

	-- Roblox-Menue (Escape) oder Textfeld (Chat) offen: Zeiger freigeben, nicht drehen.
	if current.freeMouse or isMouseNeededByUi(current.chatInput) then
		setMouseFree(true)
		current.settleFrames = MOUSE_SETTLE_FRAMES
	else
		setMouseFree(false)
		-- Nach dem Sperren (Menue/Chat zu): einige Frames Deltas verwerfen (Zeigersprung zur Mitte).
		if current.settleFrames > 0 then
			current.settleFrames -= 1
		else
			local delta = UserInputService:GetMouseDelta()
			-- Mausdelta nach rechts/unten ist positiv; Blick nach unten = negativer Pitch.
			addLook(current, delta.X * CameraConfig.MouseSensitivity, -delta.Y * CameraConfig.MouseSensitivity)
		end
	end
	-- Rechter Stick (T-008): Auslenkung (nach Totzone, Laenge <= 1) x GamepadTurnSpeed x dt; Stick rechts = Yaw +, oben = Pitch +.
	-- Unabhaengig von Mausfreigabe/-sperre (auch bei Alt-Toggle der Maus); GetCameraStick liefert bei Menue/Chat 0, ohne Gamepad als Quelle 0.
	local stick = FlightInput.GetCameraStick()
	if stick ~= Vector2.zero then
		addLook(current, stick.X * CameraConfig.GamepadTurnSpeed * dt, stick.Y * CameraConfig.GamepadTurnSpeed * dt)
	end
	-- Touch-Ziehen (T-009): seit dem letzten Schritt angesammelte Pixel x TouchSensitivity, wie das Mausdelta (rechts = Yaw +,
	-- Finger nach unten = Blick nach unten). ConsumeTouchLook liefert 0 ohne Touch als Quelle oder bei Menue/Chat.
	local drag = FlightInput.ConsumeTouchLook()
	if drag ~= Vector2.zero then
		addLook(current, drag.X * CameraConfig.TouchSensitivity, -drag.Y * CameraConfig.TouchSensitivity)
	end

	local rotation = CFrame.fromEulerAnglesYXZ(current.pitch, current.yaw, 0)
	local origin = current.root.Position
	-- Kamera ueber der rechten Schulter: Kamera sitzt rechts-oberhalb, Charakter erscheint links-unterhalb der Bildmitte, Blick parallel zur Zielrichtung.
	local offset = Vector3.new(CameraConfig.ShoulderOffsetRight, CameraConfig.ShoulderOffsetUp, CameraConfig.Distance)
	local desired = origin + rotation:VectorToWorldSpace(offset)

	-- Hindernis zwischen Charakter und Kamera: Kamera davor setzen, nie weiter als der Treffer.
	local toCamera = desired - origin
	local distance = toCamera.Magnitude
	local position = desired
	if distance > DIRECTION_EPSILON then
		local clearance = distance
		-- Kugel statt Strahl: Bildecken (Near-Plane) ragen so nicht in Waende.
		local sphere = workspace:Spherecast(origin, CameraConfig.CollisionPadding, toCamera, current.raycastParams)
		if sphere then
			clearance = math.min(clearance, sphere.Distance)
		end
		-- Die Kugel meldet Teile nicht, die sie schon am Start schneidet (Rueckenkontakt/Wand am Charakter):
		-- der duenne Strahl faengt das ab; Padding wird hier ebenfalls abgezogen.
		local ray = workspace:Raycast(origin, toCamera, current.raycastParams)
		if ray then
			clearance = math.min(clearance, math.max(ray.Distance - CameraConfig.CollisionPadding, 0))
		end
		position = origin + toCamera.Unit * clearance
		-- Kamera sehr nah am Charakter: eigenen Charakter lokal ausblenden (statt Kamera in die Wand zu schieben).
		setCharacterHidden(current, clearance < CameraConfig.MinDistance)
	end

	camera.CFrame = CFrame.new(position) * rotation
	updateFov(camera, dt)
end

local function cleanup()
	local current = active
	if current == nil then
		return
	end
	active = nil
	setCharacterHidden(current, false)
	RunService:UnbindFromRenderStep(BINDING_NAME)
	for _, connection in current.connections do
		connection:Disconnect()
	end
	setMouseFree(true)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		currentFov = CameraConfig.BaseFov
		camera.FieldOfView = CameraConfig.BaseFov
	end
end

local function setup(character: Model)
	cleanup()

	local timeout = FlightConfig.Setup.CharacterWaitTimeout
	local humanoid = character:WaitForChild("Humanoid", timeout) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", timeout) :: BasePart?
	-- Ersetzter oder entfernter Charakter (schneller Respawn): still abbrechen.
	if player.Character ~= character or not character:IsDescendantOf(workspace) then
		return
	end
	if humanoid == nil or root == nil then
		warn("FlightCamera: Charakter nach bis zu " .. timeout * 2 .. " s unvollstaendig (Humanoid/HumanoidRootPart fehlt), keine Flugkamera")
		return
	end

	-- Waehrend der Wartezeit kann ein ueberlappendes setup() gebunden haben: sauber ersetzen (kein Doppel-Binden).
	cleanup()

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character }
	raycastParams.RespectCanCollide = true

	local look = root.CFrame.LookVector
	local connections: { RBXScriptConnection } = {}
	active = {
		character = character,
		root = root,
		yaw = math.atan2(-look.X, -look.Z),
		pitch = 0,
		settleFrames = MOUSE_SETTLE_FRAMES,
		freeMouse = false, -- Respawn setzt auf gesperrt zurueck (neue Sitzung)
		chatInput = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration"),
		hiddenParts = nil,
		raycastParams = raycastParams,
		connections = connections,
	}

	-- Eindeutiger Name; cleanup() loest die Bindung, setup() ruft zuerst cleanup() auf (keine Doppelbindung).
	RunService:BindToRenderStep(BINDING_NAME, RENDER_PRIORITY, update)
	table.insert(connections, humanoid.Died:Connect(cleanup))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or input.KeyCode ~= InputConfig.Keyboard.FreeMouse then
				return
			end
			local session = active
			if session then
				session.freeMouse = not session.freeMouse
				session.settleFrames = MOUSE_SETTLE_FRAMES
			end
		end)
	)
	table.insert(
		connections,
		character.AncestryChanged:Connect(function()
			if not character:IsDescendantOf(workspace) then
				cleanup()
			end
		end)
	)
end

-- Schnittstelle fuer Folge-Tasks:
-- AddRotation(yawDegrees, pitchDegrees): dreht die Kamera um Winkel (Grad). Yaw positiv = nach rechts,
--   Pitch positiv = nach oben (wird auf +-MaxPitchDegrees begrenzt). Fuer Kehre (T-006) und Stick/Touch-Deltas
--   (T-008/T-009; dort Delta * GamepadTurnSpeed * dt bzw. Pixel * TouchSensitivity vor dem Aufruf umrechnen).
-- Gibt false zurueck, wenn keine Kamera aktiv ist.
function FlightCamera.AddRotation(yawDegrees: number, pitchDegrees: number): boolean
	if active == nil then
		return false
	end
	addLook(active, yawDegrees, pitchDegrees)
	return true
end

function FlightCamera.Start()
	player.CharacterAdded:Connect(setup)
	player.CharacterRemoving:Connect(cleanup)
	if player.Character then
		task.spawn(setup, player.Character)
	end
end

return FlightCamera
