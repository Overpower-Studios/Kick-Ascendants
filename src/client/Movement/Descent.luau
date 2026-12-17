--!strict
-- Segelabstieg (T-102, Sturzflug/Anbremsen T-103): Ziel-Provider, Bodenabstand und Ausklink-Sperre. Das Modul schreibt NIE auf die
-- LinearVelocity; es gibt dem FlightController nur Zielgeschwindigkeit, Rate und Blickrichtung vor. Die Zustandswechsel
-- (Einklappen, Ausklinken, Aufsetzen, Auffangen) steuert MovementState.

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightController = require(script.Parent.FlightController)
local FlightInput = require(script.Parent.FlightInput)
local Momentum = require(script.Parent.Momentum)
local SpeedScale = require(script.Parent.SpeedScale)

-- Numerische Schwelle (kein Balancing-Wert)
local DIRECTION_EPSILON = 1e-3
local STATE_SAIL = "Segeln"
local STATE_DIVE = "Sturzflug"
local STATE_BRAKE = "Anbremsen"
local SPEED_EPSILON = 0.5 -- Studs/s; Toleranz "Tempo liegt ueber dem Segel-Tempo" / "Ziel erreicht"

local Descent = {}

local enteredAt: number? = nil
local lastForward = -Vector3.zAxis -- letzte gueltige horizontale Kamerarichtung (Blick senkrecht nach unten)
-- true, solange nach dem Anbremsen (S) das Tempo noch mit SlowRampTime auf die Segel-Werte zurueckkehrt
local releasingBrake = false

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
	releasingBrake = false
end

function Descent.Reset()
	enteredAt = nil
	releasingBrake = false
end

-- true, solange der Ausklink-Tipp noch gesperrt ist.
function Descent.IsExitLocked(): boolean
	local at = enteredAt
	return at ~= nil and os.clock() - at < FlightConfig.Descent.ExitLockTime
end

-- Ziel-Provider fuer den Zustand "Descent". Horizontal immer in Kamerarichtung (plus seitlicher Versatz durch A/D, Betrag 1,
-- Blick nach vorn). Je nach Vorwaerts-Achse (W/S, Stick mit Totzone Descent.InputThreshold; W + S heben sich auf):
--  * Segeln (T-102): Segel-Werte, Rate HorizontalSpeed / BlendTime. Liegt das Tempo ueber dem Segel-Tempo (Rest eines Sturzes,
--    W losgelassen), baut es sich mit Dive.RecoverRate ab (Schwung geht verloren; wer ihn behalten will, klinkt aus).
--  * Sturzflug (W): fester Winkel Dive.Angle, Tempo waechst aus echtem Hoehenverlust (Momentum.DiveSpeed, gleiche Logik wie
--    im Flug) bis MaxDiveSpeed. Das Ziel liegt nur einen Schritt voraus; die Rate (seitliche Beschleunigung + Hoehe -> Tempo)
--    begrenzt Richtungswechsel, daher stetig.
--  * Anbremsen (S): Minimum-Werte (MinHorizontalSpeed / MinSinkSpeed) mit Rate aus SlowRampTime. Ueber dem Segel-Tempo
--    zuerst Dive.RecoverRate bis zu den Segel-Werten. Nach S-Loslassen kehrt das Tempo mit derselben Rate zurueck.
-- Die Rate gilt nur ohne laufenden Blend (Einklappen/Auffangen, Ausklinken haben Vorrang, T-102).
function Descent.Provider(dt: number, _inputTarget: Vector3, _inputMaxRate: number): FlightController.TargetSpec?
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
	local move = FlightInput.GetMove()
	local direction = forward + right * move.X
	if direction.Magnitude > 1 then
		direction = direction.Unit
	end

	local scale = SpeedScale.Get() -- T-014: waagrechte Tempi skaliert, Sinkraten (SinkSpeed, MinSinkSpeed) nicht
	local horizontalSpeed = config.HorizontalSpeed * scale
	local minHorizontalSpeed = config.MinHorizontalSpeed * scale
	local sailTarget = direction * horizontalSpeed - Vector3.yAxis * config.SinkSpeed
	local sailSpeed = Vector2.new(horizontalSpeed, config.SinkSpeed).Magnitude
	local velocity = FlightController.GetVelocity()
	local speed = velocity.Magnitude
	-- Haken (T-007): Waehrend eines Hakens und seines Auslaufs zaehlt nur das Tempo ohne Haken (Grundtempo + gehaltener Schwung),
	-- sonst waere das Haken-Tempo der Ausgangswert fuer den Sturzflug (Momentum.DiveSpeed) und der Haken wuerde Sturz-Tempo erzeugen.
	local dashHeldSpeed = FlightController.GetDashHeldSpeed()
	if dashHeldSpeed ~= nil then
		speed = math.min(speed, dashHeldSpeed)
	end
	local aboveSail = speed > sailSpeed + SPEED_EPSILON
	local diving = move.Z >= config.InputThreshold
	local braking = move.Z <= -config.InputThreshold

	local target = sailTarget
	local rate = horizontalSpeed / config.BlendTime
	local state = STATE_SAIL
	if diving then
		releasingBrake = false
		local angle = math.rad(FlightConfig.Dive.Angle)
		local newSpeed = Momentum.DiveSpeed(speed, math.sin(angle), FlightController.GetActualDownSpeed(), dt)
		target = (direction * math.cos(angle) - Vector3.yAxis * math.sin(angle)) * newSpeed
		rate = FlightConfig.Momentum.MaxLateralAccel + FlightConfig.Momentum.HeightToSpeed
		state = STATE_DIVE
	elseif braking then
		state = STATE_BRAKE
		if aboveSail then
			rate = FlightConfig.Dive.RecoverRate
		else
			releasingBrake = true
			target = direction * minHorizontalSpeed - Vector3.yAxis * config.MinSinkSpeed
			rate = (sailTarget - target).Magnitude / config.SlowRampTime
		end
	elseif aboveSail then
		rate = FlightConfig.Dive.RecoverRate
	elseif releasingBrake then
		rate = (sailTarget - (direction * minHorizontalSpeed - Vector3.yAxis * config.MinSinkSpeed)).Magnitude
			/ config.SlowRampTime
		if (sailTarget - velocity).Magnitude < SPEED_EPSILON then
			releasingBrake = false
		end
	end

	return {
		target = target,
		maxRate = rate,
		facing = forward,
		state = state,
	}
end

return Descent
