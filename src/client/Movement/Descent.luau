--!strict
-- Segelabstieg (T-102): Ziel-Provider, Bodenabstand und Ausklink-Sperre. Das Modul schreibt NIE auf die
-- LinearVelocity; es gibt dem FlightController nur Zielgeschwindigkeit, Rate und Blickrichtung vor. Die Zustandswechsel
-- (Einklappen, Ausklinken, Aufsetzen, Auffangen) steuert MovementState.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightController = require(script.Parent.FlightController)
local FlightInput = require(script.Parent.FlightInput)

-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3
local STATE_NAME = "Segeln"

local Descent = {}

local enteredAt: number? = nil
local lastForward = -Vector3.zAxis -- letzte gueltige horizontale Kamerarichtung (Blick senkrecht nach unten)

local function horizontal(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return flat.Unit
end

-- Beinlaenge R6 (Studs): HipHeight ist dort 0, die Beine reichen aber 2 Studs unter den HumanoidRootPart-Mittelpunkt
-- (Rig-Geometrie, kein Balancing-Wert).
local R6_LEG_LENGTH = 2

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local filterList: { Instance } = {}

-- Abstand von den Fuessen bis zum Boden unter dem Charakter (Studs), nil = kein Treffer innerhalb
-- Descent.GroundProbeLength ("sehr hoch"). ALLE Spielercharaktere (eigener und fremde) sind ausgeschlossen, damit man
-- nicht auf Gegnern in der Luft aufsetzt; nicht kollidierbare Teile zaehlen nicht. RaycastParams wird wiederverwendet.
-- Fussoffset: halbe Hoehe des HumanoidRootPart + HipHeight (R15) bzw. Beinlaenge (R6).
function Descent.GetGroundDistance(character: Model, root: BasePart, humanoid: Humanoid): number?
	table.clear(filterList)
	table.insert(filterList, character)
	for _, other in Players:GetPlayers() do
		local otherCharacter = other.Character
		if otherCharacter and otherCharacter ~= character then
			table.insert(filterList, otherCharacter)
		end
	end
	rayParams.FilterDescendantsInstances = filterList
	local result = workspace:Raycast(root.Position, Vector3.new(0, -FlightConfig.Descent.GroundProbeLength, 0), rayParams)
	if result == nil then
		return nil
	end
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then R6_LEG_LENGTH else humanoid.HipHeight
	return math.max(result.Distance - (root.Size.Y / 2 + legs), 0)
end

-- true, wenn die Hoehe zum Segeln/Auffangen reicht (kein Boden = sehr hoch).
function Descent.IsHighEnough(distance: number?): boolean
	return distance == nil or distance >= FlightConfig.Descent.MinHeight
end

-- true, wenn der Boden beruehrt ist: kleiner Fussabstand, oder der Humanoid meldet Boden. FloorMaterial wird nur gewertet,
-- wenn der Humanoid nicht PlatformStand ist (dort ist der Wert unzuverlaessig, im Segeln ist PlatformStand immer an).
function Descent.IsGroundContact(distance: number?, humanoid: Humanoid): boolean
	if distance ~= nil and distance <= FlightConfig.Descent.ContactDistance then
		return true
	end
	return distance ~= nil
		and distance < FlightConfig.Descent.MinHeight
		and not humanoid.PlatformStand
		and humanoid.FloorMaterial ~= Enum.Material.Air
end

-- Merkt den Eintrittszeitpunkt (Einklappen und Auffangen); startet die Ausklink-Sperre.
function Descent.NotifyEntered()
	enteredAt = os.clock()
end

function Descent.Reset()
	enteredAt = nil
end

-- true, solange der Ausklink-Tipp noch gesperrt ist.
function Descent.IsExitLocked(): boolean
	local at = enteredAt
	return at ~= nil and os.clock() - at < FlightConfig.Descent.ExitLockTime
end

-- Ziel-Provider fuer den Zustand "Descent": horizontal in Kamerarichtung (plus seitlicher Versatz durch A/D, Summe
-- <= HorizontalSpeed), vertikal -SinkSpeed. W/S/Leertaste/Strg wirken nicht (W/S kommen in T-103).
-- Rate = HorizontalSpeed / BlendTime: Richtungswechsel folgen ohne Sprung.
function Descent.Provider(_dt: number, _inputTarget: Vector3, _inputMaxRate: number): FlightController.TargetSpec?
	local camera = workspace.CurrentCamera
	if camera == nil then
		return nil
	end
	local config = FlightConfig.Descent
	local forward = horizontal(camera.CFrame.LookVector)
	if forward == Vector3.zero then
		forward = lastForward
	else
		lastForward = forward
	end
	local right = horizontal(camera.CFrame.RightVector)
	local side = FlightInput.GetMove().X
	local direction = forward + right * side
	if direction.Magnitude > 1 then
		direction = direction.Unit
	end
	return {
		target = direction * config.HorizontalSpeed - Vector3.yAxis * config.SinkSpeed,
		maxRate = config.HorizontalSpeed / config.BlendTime,
		facing = forward,
		state = STATE_NAME,
	}
end

return Descent
