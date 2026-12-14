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

local BINDING_NAME = "KickAscendantsFlightCamera"
-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3
-- Kamera laeuft nach dem Standard-CameraModule (gleiche Prioritaet waere undefiniert in der Reihenfolge).
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 1
-- Frames, die nach dem Sperren der Maus verworfen werden (Zeigersprung zur Mitte)
local MOUSE_SETTLE_FRAMES = 2

local FlightCamera = {}

local player = Players.LocalPlayer

local active: {
	character: Model,
	root: BasePart,
	yaw: number, -- Radiant, um die Hochachse
	pitch: number, -- Radiant, positiv = nach oben
	settleFrames: number, -- verbleibende Frames, in denen das Mausdelta verworfen wird
	raycastParams: RaycastParams,
	connections: { RBXScriptConnection },
}? = nil

local function maxPitch(): number
	return math.rad(CameraConfig.MaxPitchDegrees)
end

local function addLook(current: typeof(active), yawDegrees: number, pitchDegrees: number)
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

-- Roblox-Menue (Escape) oder Texteingabe (Chat) offen: Zeiger muss frei sein.
local function isMouseNeededByUi(): boolean
	if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() ~= nil then
		return true
	end
	-- Chat-Eingabe des neuen TextChatService (liefert GetFocusedTextBox evtl. nicht).
	local chatInput = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	return chatInput ~= nil and chatInput.IsFocused
end

local function update(_dt: number)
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
	if isMouseNeededByUi() then
		setMouseFree(true)
		current.settleFrames = MOUSE_SETTLE_FRAMES
	else
		setMouseFree(false)
		-- Nach dem Sperren: Deltas verwerfen, bis die Maus wirklich LockCenter ist plus einige Frames (Zeigersprung).
		if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
			current.settleFrames = MOUSE_SETTLE_FRAMES
		elseif current.settleFrames > 0 then
			current.settleFrames -= 1
		else
			local delta = UserInputService:GetMouseDelta()
			-- Mausdelta nach rechts/unten ist positiv; Blick nach unten = negativer Pitch.
			addLook(current, delta.X * CameraConfig.MouseSensitivity, -delta.Y * CameraConfig.MouseSensitivity)
		end
	end

	local rotation = CFrame.fromEulerAnglesYXZ(current.pitch, current.yaw, 0)
	local origin = current.root.Position
	-- Charakter erscheint rechts-unterhalb der Bildmitte: Kamera sitzt links-oberhalb, Blick parallel zur Zielrichtung.
	local offset = Vector3.new(-CameraConfig.ShoulderOffsetRight, CameraConfig.ShoulderOffsetUp, CameraConfig.Distance)
	local desired = origin + rotation:VectorToWorldSpace(offset)

	-- Hindernis zwischen Charakter und Kamera: Kamera davor setzen.
	local toCamera = desired - origin
	local distance = toCamera.Magnitude
	local position = desired
	if distance > DIRECTION_EPSILON then
		-- Kugel statt Strahl: Bildecken (Near-Plane) ragen so nicht in Waende.
		local result = workspace:Spherecast(origin, CameraConfig.CollisionPadding, toCamera, current.raycastParams)
		if result then
			-- Mindestabstand: Kamera nie im eigenen Koerper.
			local clearance = math.max(result.Distance, CameraConfig.MinDistance)
			position = origin + toCamera.Unit * clearance
		end
	end

	camera.CFrame = CFrame.new(position) * rotation
end

local function cleanup()
	local current = active
	if current == nil then
		return
	end
	active = nil
	RunService:UnbindFromRenderStep(BINDING_NAME)
	for _, connection in current.connections do
		connection:Disconnect()
	end
	setMouseFree(true)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function setup(character: Model)
	cleanup()

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	if not character:IsDescendantOf(workspace) then
		return
	end

	-- Waehrend der WaitForChild kann ein neuer Charakter gesetzt worden sein: dann abbrechen (kein Doppel-Binden).
	if player.Character ~= character then
		return
	end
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
		raycastParams = raycastParams,
		connections = connections,
	}

	-- Eindeutiger Name; cleanup() loest die Bindung, setup() ruft zuerst cleanup() auf (keine Doppelbindung).
	RunService:BindToRenderStep(BINDING_NAME, RENDER_PRIORITY, update)
	table.insert(connections, humanoid.Died:Connect(cleanup))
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
