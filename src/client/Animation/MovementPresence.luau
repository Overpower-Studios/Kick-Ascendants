--!strict
-- Bewegungs-Praesenz (T-108, T-126): fuer JEDEN Charakter (eigener und fremde) ein einheitlicher Blick auf Zustand, letztes Manoever und
-- aus der Physik abgeleitete Werte. Posen- und Effekt-Tasks (T-109ff) lesen NUR hier, damit sie fuer alle Spieler gleich arbeiten.
--
--   MovementPresence.Get(character) -> Info?   (nil, wenn der Charakter nicht verfolgt wird)
--     state          "Ground" | "Flight" | "Descent"
--     subState       "Dive" | "Slow" im Segelabstieg (fremde: aus FxState), sonst nil
--     lastEvent / lastEventTime   letztes Ereignis (inkl. Teleport) und seine Serverzeit (0 = keins)
--     velocity, horizontalSpeed, verticalSpeed (mit Vorzeichen)
--     turnRate       Gierrate in rad/s (nach Teleport 0)
--     forwardAccel / lateralAccel   Beschleunigung entlang / quer zur Blickrichtung (Studs/s^2, geglaettet mit Athletic.AccelSmoothTime,
--                    nach Teleport 0; fremde aus der replizierten Geschwindigkeit, nie aus Positions-Differenzen)
--     grounded, groundDistance   Bodenkontakt per kurzem Strahl (AnimationConfig.GroundProbeLength)
--     airTime        Sekunden ohne Bodenkontakt (0 am Boden)
--     lastAirVerticalSpeed   Vertikaltempo im letzten Abtast-Schritt vor dem Aufsetzen (bleibt bis zum naechsten Abheben stehen)
--     speedMultiplier   Attribut FlightSpeedMultiplier am Spieler, Standard 1 (T-014 liefert es; kein require darauf)
--     excessSpeed    max(0, Tempo - Move.BaseSpeed * speedMultiplier)
--     lastTeleportTime  Serverzeit des letzten Teleports/der letzten Korrektur (0 = keine)
--     lodTier        "Near" | "Mid" | "Far" (Pose-LOD, AnimationConfig.Lod)
--   MovementPresence.GetMotion(character) -> Info?  wie Get, aber ohne Neuanlage der Tabelle (derselbe Tabellen-Inhalt wird jedes
--     Abtast-Schritt ueberschrieben; nur fuer den Frame-Pfad der Posen, nicht aufbewahren)
--
-- Abtastung (T-126): der eigene Charakter und fremde Charaktere bis Lod.NearDistance (und im Bild) jedes Frame (FramePriority.Presence),
-- alle anderen im Takt (PoseRate). Dasselbe LOD stellt PosePlayer:SetUpdateInterval ein.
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
	forwardAccel: number,
	lateralAccel: number,
	grounded: boolean,
	groundDistance: number?,
	airTime: number,
	lastAirVerticalSpeed: number,
	speedMultiplier: number,
	excessSpeed: number,
	lastTeleportTime: number,
	lodTier: string,
}

-- Schmaler Frame-Pfad: derselbe Inhalt wie Info, aber persistent pro Charakter (wird ueberschrieben, nicht kopieren).
export type Motion = {
	state: string,
	subState: string?,
	velocity: Vector3,
	horizontalSpeed: number,
	verticalSpeed: number,
	turnRate: number,
	forwardAccel: number,
	lateralAccel: number,
	grounded: boolean,
	groundDistance: number?,
	airTime: number,
	lastAirVerticalSpeed: number,
	speedMultiplier: number,
	lodTier: string,
}

type Record = {
	character: Model,
	player: Player,
	isLocal: boolean,
	alive: boolean,
	motion: Motion,
	lastVelocity: Vector3?,
	flightSource: boolean, -- Tempo kommt vom FlightController statt von der Physik
	lastYaw: number?,
	lastTime: number,
	seenTeleport: number,
	posePlayer: PosePlayer.PosePlayer?,
	animatorConnection: RBXScriptConnection?,
}

local TIER_NEAR = "Near"
local TIER_MID = "Mid"
local TIER_FAR = "Far"

local records: { [Model]: Record } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local filterList: { Instance } = {}
local started = false
local warnedR6 = false
local frameSampling = false -- true, sobald der Frame-Pfad (Nahbereich) angemeldet ist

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

-- Filterliste des Bodenstrahls: alle verfolgten Charaktere (aendert sich nur bei Anmelden/Abmelden und im Takt).
local function refreshFilter()
	table.clear(filterList)
	for character in records do
		table.insert(filterList, character)
	end
	for _, other in Players:GetPlayers() do
		local otherCharacter = other.Character
		if otherCharacter and not table.find(filterList, otherCharacter) then
			table.insert(filterList, otherCharacter)
		end
	end
	rayParams.FilterDescendantsInstances = filterList
end

-- Eine Abtastung: Tempo, Gierrate, Beschleunigung, Bodenkontakt (jedes Frame im Nahbereich, sonst im Takt).
local function sample(record: Record, now: number)
	local character = record.character
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		return
	end
	local motion = record.motion

	local velocity = root.AssemblyLinearVelocity
	local flightSource = false
	if record.isLocal and MovementState.Get() ~= "Ground" then
		velocity = FlightController.GetVelocity()
		flightSource = true
	end
	if flightSource ~= record.flightSource then
		record.lastVelocity = nil -- Tempo-Quelle gewechselt: keine Beschleunigungsspitze aus dem Quellensprung
		record.flightSource = flightSource
	end
	motion.velocity = velocity
	motion.horizontalSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	motion.verticalSpeed = velocity.Y

	-- Gierrate und Beschleunigung; nach einem Teleport/einer Korrektur neu ansetzen (kein Sprung im Winkel, keine Spitze)
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local teleportTime = getTeleportTime(character)
	local previous = record.lastYaw
	local previousVelocity = record.lastVelocity
	local dt = now - record.lastTime
	if previous == nil or teleportTime ~= record.seenTeleport or dt <= 0 then
		motion.turnRate = 0
		motion.forwardAccel = 0
		motion.lateralAccel = 0
	else
		local delta = yaw - previous
		delta = (delta + math.pi) % (2 * math.pi) - math.pi
		motion.turnRate = delta / dt
		if previousVelocity and dt <= AnimationConfig.Smoothing.MaxStepSeconds * 5 then
			local raw = (velocity - previousVelocity) / dt
			local forward = Vector3.new(look.X, 0, look.Z)
			if forward.Magnitude > 1e-3 then
				forward = forward.Unit
				local right = forward:Cross(Vector3.yAxis)
				local alpha = 1 - math.exp(-dt / AnimationConfig.Athletic.AccelSmoothTime)
				motion.forwardAccel += (raw:Dot(forward) - motion.forwardAccel) * alpha
				motion.lateralAccel += (raw:Dot(right) - motion.lateralAccel) * alpha
			end
		end
	end
	record.seenTeleport = teleportTime
	record.lastYaw = yaw
	record.lastVelocity = velocity
	record.lastTime = now

	-- Bodenkontakt: kurzer Strahl unter den Fuessen
	local footOffset = humanoid.HipHeight + root.Size.Y / 2
	local result = workspace:Raycast(root.Position, Vector3.new(0, -(footOffset + AnimationConfig.GroundProbeLength), 0), rayParams)
	if result then
		local distance = math.max(0, result.Distance - footOffset)
		motion.groundDistance = distance
		motion.grounded = distance <= AnimationConfig.GroundContactDistance
	else
		motion.groundDistance = nil
		motion.grounded = false
	end
	if motion.grounded then
		motion.airTime = 0
	else
		motion.airTime += math.max(0, dt)
		motion.lastAirVerticalSpeed = velocity.Y
	end
end

-- Pose-LOD: Stufe aus Abstand und Sichtbarkeit; stellt das Update-Intervall des PosePlayers ein.
local function updateLod(record: Record)
	local lod = AnimationConfig.Lod
	local tier = TIER_NEAR
	local camera = workspace.CurrentCamera
	local root = record.character:FindFirstChild("HumanoidRootPart")
	if not record.isLocal and camera and root and root:IsA("BasePart") then
		local position = root.Position
		local distance = (position - camera.CFrame.Position).Magnitude
		local screen = camera:WorldToViewportPoint(position)
		local size = camera.ViewportSize
		local marginX = size.X * lod.OffscreenMargin
		local marginY = size.Y * lod.OffscreenMargin
		local visible = screen.Z > 0 and screen.X > -marginX and screen.X < size.X + marginX and screen.Y > -marginY and screen.Y < size.Y + marginY
		if distance > lod.MidDistance or not visible then
			tier = TIER_FAR
		elseif distance > lod.NearDistance then
			tier = TIER_MID
		end
	end
	record.motion.lodTier = tier
	local posePlayer = record.posePlayer
	if posePlayer then
		local interval = 0
		if tier == TIER_MID then
			interval = 1 / lod.MidRate
		elseif tier == TIER_FAR then
			interval = 1 / lod.FarRate
		end
		posePlayer:SetUpdateInterval(interval)
	end
end

-- Takt (PoseRate): LOD-Stufen neu bestimmen, alle nicht im Nahbereich liegenden Charaktere abtasten.
local function tick()
	refreshFilter()
	local now = os.clock()
	for _, record in records do
		if not frameSampling or record.motion.lodTier ~= TIER_NEAR then
			sample(record, now)
		end
		updateLod(record)
	end
end

-- Jedes Frame: Nahbereich (eigener Charakter und Fremde der Stufe Near) abtasten.
local function frame()
	local now = os.clock()
	for _, record in records do
		if record.motion.lodTier == TIER_NEAR then
			sample(record, now)
		end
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
		updateLod(record)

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
	refreshFilter()
end

local function onAttach(character: Model, player: Player, isLocal: boolean): () -> ()
	local record: Record = {
		character = character,
		player = player,
		isLocal = isLocal,
		alive = true,
		motion = {
			state = "Ground",
			subState = nil,
			velocity = Vector3.zero,
			horizontalSpeed = 0,
			verticalSpeed = 0,
			turnRate = 0,
			forwardAccel = 0,
			lateralAccel = 0,
			grounded = false,
			groundDistance = nil,
			airTime = 0,
			lastAirVerticalSpeed = 0,
			speedMultiplier = 1,
			lodTier = TIER_NEAR,
		},
		lastVelocity = nil,
		flightSource = false,
		lastYaw = nil,
		lastTime = os.clock(),
		seenTeleport = getTeleportTime(character),
		posePlayer = nil,
		animatorConnection = nil,
	}
	records[character] = record
	refreshFilter()
	updateLod(record)
	setupPosePlayer(record)
	return function()
		release(record)
	end
end

-- Zustand und Tempo-Multiplikator des Charakters in die Motion-Tabelle schreiben (billig, jedes Frame).
local function refreshState(record: Record)
	local motion = record.motion
	if record.isLocal then
		motion.state = MovementState.Get()
		motion.subState = nil
	else
		local mapped = STATE_SUFFIX[MovementSignals.GetState(record.character) or "Ground"]
		motion.state = if mapped then mapped.state else "Ground"
		motion.subState = if mapped then mapped.sub else nil
	end
	local multiplier = record.player:GetAttribute(FlightConfig.Attributes.FlightSpeedMultiplier)
	motion.speedMultiplier = if typeof(multiplier) == "number" and multiplier > 0 then multiplier else 1
end

-- Frame-Pfad der Posen: persistente Tabelle, nicht aufbewahren und nicht veraendern (siehe Kopfkommentar).
function MovementPresence.GetMotion(character: Model): Motion?
	local record = records[character]
	if record == nil then
		return nil
	end
	refreshState(record)
	return record.motion
end

function MovementPresence.Get(character: Model): Info?
	local record = records[character]
	if record == nil then
		return nil
	end
	local net = FlightConfig.Effects.Net
	refreshState(record)
	local motion = record.motion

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

	local velocity = motion.velocity
	return {
		state = motion.state,
		subState = motion.subState,
		lastEvent = lastEvent,
		lastEventTime = lastEventTime,
		velocity = velocity,
		horizontalSpeed = motion.horizontalSpeed,
		verticalSpeed = motion.verticalSpeed,
		turnRate = motion.turnRate,
		forwardAccel = motion.forwardAccel,
		lateralAccel = motion.lateralAccel,
		grounded = motion.grounded,
		groundDistance = motion.groundDistance,
		airTime = motion.airTime,
		lastAirVerticalSpeed = motion.lastAirVerticalSpeed,
		speedMultiplier = motion.speedMultiplier,
		excessSpeed = math.max(0, velocity.Magnitude - FlightConfig.Move.BaseSpeed * motion.speedMultiplier),
		lastTeleportTime = getTeleportTime(character),
		lodTier = motion.lodTier,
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
	-- das Debug-Billboard und die Folge-Tasks unabhaengig vom Hauptschalter. Bei PosesEnabled = false bleibt es beim Takt
	-- (kein Frame-Rueckruf, alles im Takt abgetastet); mit Posen kommt der Frame-Pfad fuer den Nahbereich dazu.
	if AnimationConfig.PosesEnabled then
		frameSampling = true
		PoseClock.OnFrame(frame, AnimationConfig.FramePriority.Presence)
	end
	PoseClock.OnTick(tick)
	require(script.Parent.PresenceDebug).Start(MovementPresence)
end

return MovementPresence
