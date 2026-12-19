--!strict
-- Bewegungs-Praesenz (T-108): fuer JEDEN Charakter (eigener und fremde) ein einheitlicher Blick auf Zustand, letztes Manoever und
-- aus der Physik abgeleitete Werte. Posen- und Effekt-Tasks (T-109ff) lesen NUR hier, damit sie fuer alle Spieler gleich arbeiten.
--
--   MovementPresence.Get(character) -> Info?   (nil, wenn der Charakter nicht verfolgt wird)
--     state          "Ground" | "Flight" | "Descent"
--     subState       "Dive" | "Slow" im Segelabstieg (fremde: aus FxState), sonst nil
--     lastEvent / lastEventTime   letztes Ereignis (inkl. Teleport) und seine Serverzeit (0 = keins)
--     velocity, horizontalSpeed, verticalSpeed (mit Vorzeichen)
--     turnRate       Gierrate in rad/s (nach Teleport 0)
--     grounded, groundDistance   Bodenkontakt per kurzem Strahl im Pose-Takt (AnimationConfig.GroundProbeLength)
--     speedMultiplier   Attribut FlightSpeedMultiplier am Spieler, Standard 1 (T-014 liefert es; kein require darauf)
--     excessSpeed    max(0, Tempo - Move.BaseSpeed * speedMultiplier)
--     lastTeleportTime  Serverzeit des letzten Teleports/der letzten Korrektur (0 = keine)
--
-- Eigener Charakter: Zustand aus MovementState, Tempo aus dem FlightController (Flug/Segelabstieg) -- ohne Netz-Umweg.
-- Fremde: Zustand aus FxState (MovementSignals), Tempo aus der replizierten AssemblyLinearVelocity, NIE aus der
-- Positions-Differenz (sonst entsteht beim Teleport eine riesige Tempo-Spitze).
-- Dazu: fuer jeden fremden Charakter ein PosePlayer (nur wenn AnimationConfig.PosesEnabled), Pose vorerst Neutral.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightController = require(script.Parent.Parent.Movement.FlightController)
local MovementSignals = require(script.Parent.Parent.Movement.MovementSignals)
local MovementState = require(script.Parent.Parent.Movement.MovementState)
local PoseClock = require(script.Parent.PoseClock)
local PosePlayer = require(script.Parent.PosePlayer)

local MovementPresence = {}

export type Info = {
	state: string,
	subState: string?,
	lastEvent: string?,
	lastEventTime: number,
	velocity: Vector3,
	horizontalSpeed: number,
	verticalSpeed: number,
	turnRate: number,
	grounded: boolean,
	groundDistance: number?,
	speedMultiplier: number,
	excessSpeed: number,
	lastTeleportTime: number,
}

type Record = {
	character: Model,
	player: Player,
	isLocal: boolean,
	alive: boolean,
	velocity: Vector3,
	turnRate: number,
	grounded: boolean,
	groundDistance: number?,
	lastYaw: number?,
	lastTime: number,
	seenTeleport: number,
	posePlayer: PosePlayer.PosePlayer?,
	animatorConnection: RBXScriptConnection?,
}

local records: { [Model]: Record } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local filterList: { Instance } = {}
local started = false
local warnedR6 = false

local STATE_SUFFIX: { [string]: { state: string, sub: string? } } = {
	Ground = { state = "Ground", sub = nil },
	Flight = { state = "Flight", sub = nil },
	Descent = { state = "Descent", sub = nil },
	DescentDive = { state = "Descent", sub = "Dive" },
	DescentSlow = { state = "Descent", sub = "Slow" },
}

local function getTeleportTime(character: Model): number
	local last = MovementSignals.GetLast(character, FlightConfig.Effects.Net.KindTeleport)
	return if last then last.time else 0
end

-- Pro Pose-Takt: Tempo, Gierrate, Bodenkontakt.
local function sample(record: Record, now: number)
	local character = record.character
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		return
	end

	local velocity = root.AssemblyLinearVelocity
	if record.isLocal and MovementState.Get() ~= "Ground" then
		velocity = FlightController.GetVelocity()
	end
	record.velocity = velocity

	-- Gierrate; nach einem Teleport/einer Korrektur neu ansetzen (kein Sprung im Winkel)
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local teleportTime = getTeleportTime(character)
	local previous = record.lastYaw
	local dt = now - record.lastTime
	if previous == nil or teleportTime ~= record.seenTeleport or dt <= 0 then
		record.turnRate = 0
	else
		local delta = yaw - previous
		delta = (delta + math.pi) % (2 * math.pi) - math.pi
		record.turnRate = delta / dt
	end
	record.seenTeleport = teleportTime
	record.lastYaw = yaw
	record.lastTime = now

	-- Bodenkontakt: kurzer Strahl unter den Fuessen; Filterliste (alle Spielercharaktere) baut tick() einmal pro Takt
	local footOffset = humanoid.HipHeight + root.Size.Y / 2
	local result = workspace:Raycast(root.Position, Vector3.new(0, -(footOffset + AnimationConfig.GroundProbeLength), 0), rayParams)
	if result then
		local distance = math.max(0, result.Distance - footOffset)
		record.groundDistance = distance
		record.grounded = distance <= AnimationConfig.GroundContactDistance
	else
		record.groundDistance = nil
		record.grounded = false
	end
end

local function tick()
	table.clear(filterList)
	for _, other in Players:GetPlayers() do
		local otherCharacter = other.Character
		if otherCharacter then
			table.insert(filterList, otherCharacter)
		end
	end
	rayParams.FilterDescendantsInstances = filterList
	local now = os.clock()
	for _, record in records do
		sample(record, now)
	end
end

-- Fremder Charakter: PosePlayer (nur bei PosesEnabled). Standardanimationen der Figur werden gestoppt, damit sie die Posen nicht ueberschreiben.
local function setupPosePlayer(record: Record)
	if not AnimationConfig.PosesEnabled or record.isLocal then
		return
	end
	local character = record.character
	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", AnimationConfig.RigWaitTimeout)
		if humanoid == nil or not record.alive or not humanoid:IsA("Humanoid") then
			return
		end
		if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
			if not warnedR6 then
				warnedR6 = true
				warn("[MovementPresence] R6-Figur erkannt: keine Posen (R15 wird vorausgesetzt, GDD AV-1)")
			end
			return
		end
		character:WaitForChild("RightFoot", AnimationConfig.RigWaitTimeout)
		character:WaitForChild("LeftFoot", AnimationConfig.RigWaitTimeout)
		if not record.alive then
			return
		end
		local created = PosePlayer.new(character)
		if created == nil then
			return
		end
		if not record.alive then
			created:Destroy()
			return
		end
		record.posePlayer = created

		local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", AnimationConfig.AnimatorWaitTimeout)
		if animator and animator:IsA("Animator") and record.alive then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0)
			end
			record.animatorConnection = animator.AnimationPlayed:Connect(function(track)
				track:Stop(0)
			end)
		end
	end)
end

local function release(record: Record)
	record.alive = false
	records[record.character] = nil
	local connection = record.animatorConnection
	if connection then
		connection:Disconnect()
		record.animatorConnection = nil
	end
	local posePlayer = record.posePlayer
	if posePlayer then
		record.posePlayer = nil
		posePlayer:Destroy()
	end
end

local function onAttach(character: Model, player: Player, isLocal: boolean): () -> ()
	local record: Record = {
		character = character,
		player = player,
		isLocal = isLocal,
		alive = true,
		velocity = Vector3.zero,
		turnRate = 0,
		grounded = false,
		groundDistance = nil,
		lastYaw = nil,
		lastTime = os.clock(),
		seenTeleport = getTeleportTime(character),
		posePlayer = nil,
		animatorConnection = nil,
	}
	records[character] = record
	setupPosePlayer(record)
	return function()
		release(record)
	end
end

function MovementPresence.Get(character: Model): Info?
	local record = records[character]
	if record == nil then
		return nil
	end
	local net = FlightConfig.Effects.Net

	local state: string
	local subState: string? = nil
	if record.isLocal then
		state = MovementState.Get()
	else
		local mapped = STATE_SUFFIX[MovementSignals.GetState(character) or "Ground"]
		state = if mapped then mapped.state else "Ground"
		subState = if mapped then mapped.sub else nil
	end

	local lastEvent: string? = nil
	local lastEventTime = 0
	local function consider(kind: string)
		local last = MovementSignals.GetLast(character, kind)
		if last and last.time >= lastEventTime then
			lastEvent = kind
			lastEventTime = last.time
		end
	end
	for _, kind in net.EventKinds do
		consider(kind)
	end
	consider(net.KindTeleport)

	local multiplier = record.player:GetAttribute(FlightConfig.Attributes.FlightSpeedMultiplier)
	local speedMultiplier = if typeof(multiplier) == "number" and multiplier > 0 then multiplier else 1
	local velocity = record.velocity
	local speed = velocity.Magnitude

	return {
		state = state,
		subState = subState,
		lastEvent = lastEvent,
		lastEventTime = lastEventTime,
		velocity = velocity,
		horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude,
		verticalSpeed = velocity.Y,
		turnRate = record.turnRate,
		grounded = record.grounded,
		groundDistance = record.groundDistance,
		speedMultiplier = speedMultiplier,
		excessSpeed = math.max(0, speed - FlightConfig.Move.BaseSpeed * speedMultiplier),
		lastTeleportTime = getTeleportTime(character),
	}
end

-- Der PosePlayer eines FREMDEN Charakters (nil bei ausgeschaltetem Hauptschalter, eigenem Charakter oder noch nicht bereit).
function MovementPresence.GetPosePlayer(character: Model): PosePlayer.PosePlayer?
	local record = records[character]
	return if record then record.posePlayer else nil
end

-- Debug: wie viele PosePlayer dieser Charakter hat (0 oder 1).
function MovementPresence.GetPosePlayerCount(character: Model): number
	local record = records[character]
	return if record and record.posePlayer then 1 else 0
end

function MovementPresence.Start()
	if started then
		return
	end
	started = true
	MovementSignals.OnAttach(onAttach)
	-- Bewusst immer angemeldet (auch bei PosesEnabled = false): die abgetasteten Presence-Daten (Tempo, grounded, ...) brauchen
	-- das Debug-Billboard und die Folge-Tasks (T-109ff.) unabhaengig vom Hauptschalter; Kosten: ein Strahl pro Charakter und Takt.
	PoseClock.OnTick(tick)
	require(script.Parent.PresenceDebug).Start(MovementPresence)
end

return MovementPresence
