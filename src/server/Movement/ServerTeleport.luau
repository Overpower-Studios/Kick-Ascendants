--!strict
-- Server-Versetzung von Spielern (T-012). EINZIGER Weg, wie Server-Code einen Spieler versetzen soll
-- (MatchService.moveToSpawn, Absturz-Ruecksetzung, Korrektur des FlightValidator). Bewusst ohne Abhaengigkeit auf
-- Match-Code, damit kein Require-Kreis entsteht.
--
-- teleport(player, cframe, reason?) setzt den Charakter, nullt die Geschwindigkeit, schickt dem Client
-- MovementCorrection(cframe, reason) und feuert das Signal Teleported(player, fromPosition, toPosition, reason).
-- reason "Teleport" (Standard): Client geht in den Zustand Ground, Tempo 0. reason "Correction": Zustand bleibt, Tempo 0.
-- Teleported nutzen: FlightValidator (neue gueltige Position, Schonfrist) und Kristall-Pickup (Segment-Start neu setzen,
-- sonst sammelt die gedachte Linie von alter zu neuer Position Kristalle ein; Fabian, T-033).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlightConfig = require(ReplicatedStorage.Shared.Data.FlightConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COORDINATE_LIMIT = FlightConfig.Validation.CoordinateLimit

export type Reason = "Teleport" | "Correction"

local ServerTeleport = {}

local teleportedEvent = Instance.new("BindableEvent")
-- (player: Player, fromPosition: Vector3, toPosition: Vector3, reason: Reason)
ServerTeleport.Teleported = teleportedEvent.Event

-- Gibt false zurueck, wenn der Spieler keinen lebenden Charakter mit HumanoidRootPart hat oder der CFrame ungueltig ist.
function ServerTeleport.teleport(player: Player, cframe: CFrame, reason: Reason?): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if character == nil or root == nil or not root:IsA("BasePart") then
		return false
	end
	local position = cframe.Position
	if
		position ~= position
		or math.abs(position.X) > COORDINATE_LIMIT
		or math.abs(position.Y) > COORDINATE_LIMIT
		or math.abs(position.Z) > COORDINATE_LIMIT
	then
		return false
	end
	local kind: Reason = reason or "Teleport"
	local from = root.Position
	character:PivotTo(cframe)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	Remotes.MovementCorrection:FireClient(player, cframe, kind)
	teleportedEvent:Fire(player, from, position, kind)
	return true
end

return ServerTeleport
