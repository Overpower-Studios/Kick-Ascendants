--!strict
-- Gleitflug (T-002): LinearVelocity + AlignOrientation am HumanoidRootPart, kamerarelativ, Schweben ohne Eingabe.
-- Laeuft komplett clientseitig (Network Ownership beim Spieler). Server-Pruefung kommt in einem eigenen Task.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightInput = require(script.Parent.FlightInput)
local FlightDebugOverlay = require(script.Parent.FlightDebugOverlay)

local ATTACHMENT_NAME = "FlightAttachment"
local VELOCITY_NAME = "FlightLinearVelocity"
local ALIGN_NAME = "FlightAlignOrientation"
-- Numerische Schwellen (keine Balancing-Werte)
local DIRECTION_EPSILON = 1e-3
local HIDDEN_SPEED_EPSILON = 1e-3

local FlightController = {}

export type State = "Schweben" | "Flug" | "Override"

local player = Players.LocalPlayer

-- Laufzeitzustand des aktuell gesteuerten Charakters (nil = kein Charakter aktiv)
local session: {
	root: BasePart,
	linearVelocity: LinearVelocity,
	align: AlignOrientation,
	attachment: Attachment,
	overlay: FlightDebugOverlay.Overlay?,
	currentVelocity: Vector3,
	facing: Vector3, -- horizontale, normierte Blickrichtung
	override: { velocity: Vector3, expiresAt: number }?,
	state: State,
	connections: { RBXScriptConnection },
}? = nil

local function cleanup()
	local current = session
	if current == nil then
		return
	end
	session = nil
	for _, connection in current.connections do
		connection:Disconnect()
	end
	if current.overlay then
		current.overlay:Destroy()
	end
	current.linearVelocity:Destroy()
	current.align:Destroy()
	current.attachment:Destroy()
end

local function horizontal(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return flat.Unit
end

-- Zielgeschwindigkeit + gewuenschte Blickrichtung aus Eingabe und Kamera.
local function computeTarget(camera: Camera, move: Vector3): (Vector3, Vector3)
	local cameraLook = camera.CFrame.LookVector
	local forward = cameraLook
	if not FlightConfig.Move.FollowCameraPitch then
		forward = horizontal(cameraLook)
	end
	local right = horizontal(camera.CFrame.RightVector)

	-- Horizontale Eingabe (X/Z) wird auf Laenge <= 1 begrenzt, damit Diagonalen nicht schneller sind.
	local planar = Vector3.new(move.X, 0, move.Z)
	if planar.Magnitude > 1 then
		planar = planar.Unit
	end
	local planarDir = right * planar.X + forward * planar.Z
	local velocity = planarDir * FlightConfig.Move.BaseSpeed + Vector3.yAxis * (move.Y * FlightConfig.Move.VerticalSpeed)

	-- Blickrichtung: horizontale Flugrichtung, sonst horizontale Kamerarichtung.
	local facing = horizontal(planarDir)
	if facing == Vector3.zero then
		facing = horizontal(cameraLook)
	end
	return velocity, facing
end

local function step(dt: number)
	local current = session
	local camera = workspace.CurrentCamera
	if current == nil or camera == nil then
		return
	end

	local target, facing = computeTarget(camera, FlightInput.GetMove())
	local state: State = if target == Vector3.zero then "Schweben" else "Flug"

	local override = current.override
	if override then
		if os.clock() >= override.expiresAt then
			current.override = nil
		else
			-- Override setzt das Tempo sofort (keine Beschleunigungsrampe).
			current.currentVelocity = override.velocity
			state = "Override"
		end
	end

	if current.override == nil then
		-- Rampe: Beschleunigen in AccelTime auf Grundtempo, Abbremsen ohne Eingabe in DecelTime.
		local rate = if target == Vector3.zero
			then FlightConfig.Move.BaseSpeed / FlightConfig.Move.DecelTime
			else FlightConfig.Move.BaseSpeed / FlightConfig.Move.AccelTime
		local delta = target - current.currentVelocity
		local maxStep = rate * dt
		if delta.Magnitude <= maxStep then
			current.currentVelocity = target
		else
			current.currentVelocity += delta.Unit * maxStep
		end
	end

	current.state = state
	current.linearVelocity.VectorVelocity = current.currentVelocity

	if facing ~= Vector3.zero then
		current.facing = facing
		current.align.CFrame = CFrame.lookAt(Vector3.zero, facing)
	end

	if current.overlay then
		local actual = current.root.AssemblyLinearVelocity
		current.overlay:Update(actual.Magnitude, current.root.Position.Y, state)
	end
end

local function setup(character: Model)
	cleanup()

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	if not character:IsDescendantOf(workspace) then
		return
	end

	-- Schwerkraft/Laufen: PlatformStand schaltet die Humanoid-Bewegung und das Aufrichten ab (kein Laufen,
	-- kein Springen, kein Bodenkontakt-Zustand); die Gravitation wird vom LinearVelocity (hohe MaxForce,
	-- Soll-Geschwindigkeit 0 im Schweben) kompensiert. Das Character-Rig bleibt dabei intakt.
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false

	local attachment = Instance.new("Attachment")
	attachment.Name = ATTACHMENT_NAME
	attachment.Parent = root

	local linearVelocity = Instance.new("LinearVelocity")
	linearVelocity.Name = VELOCITY_NAME
	linearVelocity.Attachment0 = attachment
	linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVelocity.MaxForce = FlightConfig.Physics.LinearMaxForce
	linearVelocity.VectorVelocity = Vector3.zero
	linearVelocity.Parent = root

	local initialFacing = horizontal(root.CFrame.LookVector)
	if initialFacing == Vector3.zero then
		initialFacing = -Vector3.zAxis
	end

	local align = Instance.new("AlignOrientation")
	align.Name = ALIGN_NAME
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.RigidityEnabled = false
	align.MaxTorque = FlightConfig.Physics.AlignMaxTorque
	align.Responsiveness = FlightConfig.Physics.AlignResponsiveness
	align.CFrame = CFrame.lookAt(Vector3.zero, initialFacing)
	align.Parent = root

	local connections: { RBXScriptConnection } = {}
	session = {
		root = root,
		linearVelocity = linearVelocity,
		align = align,
		attachment = attachment,
		overlay = FlightDebugOverlay.new(),
		currentVelocity = Vector3.zero,
		facing = initialFacing,
		override = nil,
		state = "Schweben",
		connections = connections,
	}

	table.insert(connections, RunService.Heartbeat:Connect(step))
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

-- Oeffentliche Schnittstelle fuer Folge-Tasks (Schub, Haken, Bremse):
-- SetSpeedOverride(speed, duration, direction?) ueberschreibt das Flugtempo fuer `duration` Sekunden.
-- Das Tempo gilt sofort (ohne Rampe) in `direction` (Welt, Default: aktuelle horizontale Blickrichtung).
-- speed = 0 ergibt eine Vollbremsung/Halten. Danach laeuft die normale Rampe vom Override-Tempo zum Eingabeziel.
-- Ein neuer Aufruf ersetzt einen laufenden Override. Gibt false zurueck, wenn kein Charakter aktiv ist.
function FlightController.SetSpeedOverride(speed: number, duration: number, direction: Vector3?): boolean
	local current = session
	if current == nil then
		return false
	end
	local dir = if direction and direction.Magnitude > DIRECTION_EPSILON then direction.Unit else current.facing
	current.override = { velocity = dir * speed, expiresAt = os.clock() + duration }
	return true
end

-- Hebt einen laufenden Tempo-Override vorzeitig auf.
function FlightController.ClearSpeedOverride()
	if session then
		session.override = nil
	end
end

-- Aktuelles Soll-Tempo (Studs/s) fuer andere Module.
function FlightController.GetSpeed(): number
	if session == nil then
		return 0
	end
	local speed = session.currentVelocity.Magnitude
	return if speed < HIDDEN_SPEED_EPSILON then 0 else speed
end

function FlightController.Start()
	player.CharacterAdded:Connect(setup)
	player.CharacterRemoving:Connect(cleanup)
	if player.Character then
		task.spawn(setup, player.Character)
	end
end

return FlightController
