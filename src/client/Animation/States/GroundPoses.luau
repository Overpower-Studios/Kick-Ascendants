--!strict
-- Posen am Boden (T-109, T-126): Stehen, Laufen, Sprung, Landung -- stetig statt gestuft. Gilt nur im Zustand "Ground"
-- (MovementPresence), fuer den eigenen Charakter und fuer alle fremden (jeder Client rechnet die Posen selbst aus Presence-Daten,
-- nichts wird repliziert). Laeuft jedes Frame (AnimationConfig.FramePriority.States: nach der Presence-Abtastung, vor dem PosePlayer)
-- und gibt dem PosePlayer Gewichte (SetBlend) statt gehaltener Posen vor; die Feder im PosePlayer macht daraus weiche Bewegung.
--
--   Stehen   Atem: GroundIdleA (ausgeatmet) <-> GroundIdleB (eingeatmet) nach Sinus (Atem-Periode, Phase pro Charakter versetzt)
--   Laufen   Phase 0..1 pro Doppelschritt, Fortschritt nach gelaufener Strecke (Tempo * dt / StrideLength, Tempo gedeckelt auf
--            MaxStrideRate). Pose = Catmull-Rom (zyklisch) ueber 8 Schluessel (RunKeys + gespiegelt) -- als Gewichte der vier
--            benachbarten Schluessel (negative Gewichte moeglich). Lauf-Gewicht nach Tempo (IdleSpeed .. RunFullSpeed): Mischung Stand <-> Lauf.
--   Sprung   Mischung nach Vertikaltempo v (a = |v| / JumpBlendSpeed): v >= 0: Rise a + Apex 1-a; v < 0: Fall a + Apex 1-a; Luft-Gewicht
--            gegenueber Boden mit Smoothing.AirBlend. "In der Luft" erst nach Ground.AirDelay ohne Bodenkontakt (entprellt Rampen/Kanten).
--   Landung  Aufsetzen nach mindestens AirDelay Luftzeit: Lande-Feder (Ground.Land) wird angestossen, Hoechstwert nach Aufprall-Tempo;
--            ihr Wert ist das Gewicht der additiven Pose LandSoft.
--   Teleport/Korrektur (T-012): Reset() nur im Zustand Ground (sonst vorgemerkt, erster Ground-Frame loest ein); Phase, Lande-Feder, Luft
--            auf 0; keine Landung bis zum ersten grounded (hoechstens Ground.TeleportQuietMaxSeconds).
-- Verlaesst ein Charakter den Zustand Ground, wird die Basis ueber Smoothing.StateBlend auf Neutral gefuehrt; danach gibt dieses Modul
-- nichts mehr vor. Athletik-Schicht: Athletic.luau (wird von hier aus pro Frame aktualisiert).

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightDebugOverlay = require(script.Parent.Parent.Parent.Movement.FlightDebugOverlay)
local MovementPresence = require(script.Parent.Parent.MovementPresence)
local MovementSignals = require(script.Parent.Parent.Parent.Movement.MovementSignals)
local Athletic = require(script.Parent.Parent.Athletic)
local PoseClock = require(script.Parent.Parent.PoseClock)
local PoseMath = require(script.Parent.Parent.PoseMath)
local PosePlayer = require(script.Parent.Parent.PosePlayer)

local GroundPoses = {}

local STATE_GROUND = "Ground"
local MODE_IDLE = "Idle"
local MODE_RUN = "Run"
local MODE_AIR = "Air"

type Record = {
	character: Model,
	isLocal: boolean,
	offset: number, -- 0..1 pro Charakter (Atem)
	athletic: Athletic.State,
	active: boolean, -- Charakter war im letzten Frame im Zustand Ground (und wir haben Posen vorgegeben)
	entering: boolean, -- erster Frame im Zustand Ground: Basis ueber StateBlend einblenden
	mode: string?,
	inAir: boolean, -- seit mindestens AirDelay ohne Bodenkontakt
	airTimer: number,
	airWeight: number,
	quiet: boolean, -- nach Teleport: keine Landung bis zum ersten grounded oder quietUntil
	quietUntil: number, -- os.clock-Zeitpunkt, an dem quiet spaetestens endet
	pendingReset: boolean, -- Teleport kam ausserhalb des Zustands Ground: Reset() im ersten Ground-Frame
	phase: number, -- 0..1 innerhalb des aktuellen Doppelschritts
	strideTotal: number, -- Doppelschritte seit Beginn (nur Debug)
	rateStart: number,
	rateTotal: number,
	strideRate: number, -- Debug: Doppelschritte/s im letzten Messfenster
	landX: number, -- Lande-Feder: Wert (= Gewicht LandSoft) und Geschwindigkeit
	landV: number,
	landSoftCount: number, -- Debug: ausgeloeste Landungen
	runWeight: number, -- Debug
	rise: number, -- Debug: Gewichte innerhalb der Luft-Mischung
	apex: number,
	fall: number,
	weights: { [string]: number }, -- wiederverwendet, wird jedes Frame neu gefuellt
	lastTime: number,
}

local records: { [Model]: Record } = {}
local getLocalPlayer: () -> PosePlayer.PosePlayer? = function()
	return nil
end
local started = false

-- Die acht Lauf-Schluessel in Zyklus-Reihenfolge (Kontakt L, Tiefpunkt L, Durchgang L, Hochpunkt L, dann R)
local runKeys: { string } = {}
for _, name in AnimationConfig.Ground.PoseNames.RunKeys do
	table.insert(runKeys, name)
end
for _, name in AnimationConfig.Ground.PoseNames.RunKeysMirror do
	table.insert(runKeys, name)
end
local KEY_COUNT = #runKeys

local landCoefficients = PoseMath.newCoefficients()
-- Startgeschwindigkeit der Lande-Feder so, dass ihr Hoechstwert genau dem gewuenschten Wert entspricht
local landPeakFactor = PoseMath.impulsePeakFactor(AnimationConfig.Ground.Land.Frequency, AnimationConfig.Ground.Land.Damping)

local function getPosePlayer(record: Record): PosePlayer.PosePlayer?
	if record.isLocal then
		return getLocalPlayer()
	end
	return MovementPresence.GetPosePlayer(record.character)
end

local function resetMotionState(record: Record)
	record.mode = nil
	record.inAir = false
	record.airTimer = 0
	record.airWeight = 0
	record.phase = 0
	record.landX = 0
	record.landV = 0
end

local function update(record: Record, now: number)
	local ground = AnimationConfig.Ground
	local dt = math.clamp(now - record.lastTime, 0, ground.MaxStepSeconds)
	record.lastTime = now

	local posePlayer = getPosePlayer(record)
	local motion = MovementPresence.GetMotion(record.character)
	if posePlayer == nil or motion == nil then
		return
	end
	local names = ground.PoseNames
	local smoothing = AnimationConfig.Smoothing

	if record.pendingReset and now >= record.quietUntil then
		record.pendingReset = false -- vorgemerkter Reset verfaellt nach TeleportQuietMaxSeconds (kein spaeter Sprung beim Aufsetzen)
	end

	if motion.state ~= STATE_GROUND then
		if record.active then
			record.active = false
			resetMotionState(record)
			Athletic.Clear(record.athletic, posePlayer)
			posePlayer:SetAdditive(names.LandSoft, 0)
			posePlayer:SetBlend({ [AnimationConfig.NeutralPose] = 1 }, smoothing.StateBlend)
		end
		return
	end
	if not record.active then
		-- Eintritt in den Zustand Ground: keine Landung melden (harte Landung/Auffangen sind Sache von T-111/T-112)
		record.active = true
		record.entering = true
		resetMotionState(record)
	end
	if record.pendingReset then
		record.pendingReset = false
		posePlayer:Reset()
		resetMotionState(record)
		record.entering = false
	end

	-- Bodenkontakt entprellt: "in der Luft" erst nach AirDelay; Landung nur nach echter Luftzeit
	local justLanded = false
	if record.quiet then
		-- Teleport: der erste Frame am Boden (oder die Obergrenze) beendet die Ruhe und zaehlt nicht als Landung
		if motion.grounded or now >= record.quietUntil then
			record.quiet = false
		end
		record.inAir = false
		record.airTimer = 0
	elseif motion.grounded then
		justLanded = record.inAir
		record.inAir = false
		record.airTimer = 0
	else
		record.airTimer += dt
		if record.airTimer >= ground.AirDelay then
			record.inAir = true
		end
	end
	local airTarget = if record.inAir then 1 else 0
	local airStep = dt / smoothing.AirBlend
	record.airWeight = if record.airWeight < airTarget then math.min(airTarget, record.airWeight + airStep) else math.max(airTarget, record.airWeight - airStep)
	local groundWeight = 1 - record.airWeight

	-- Lauf-Gewicht nach Tempo, Phase laeuft weiter, solange es > 0 ist (nur ohne Luft)
	local speed = motion.horizontalSpeed
	local runWeight = math.clamp((speed - ground.IdleSpeed) / (ground.RunFullSpeed - ground.IdleSpeed), 0, 1)
	record.runWeight = runWeight
	if runWeight > 0 and not record.inAir then
		local advance = math.min(speed, ground.MaxStrideRate * ground.StrideLength) * dt / ground.StrideLength
		record.phase = (record.phase + advance) % 1
		record.strideTotal += advance
	end
	record.mode = if record.inAir then MODE_AIR elseif runWeight > 0 then MODE_RUN else MODE_IDLE

	-- Gewichte der Basis
	local weights = record.weights
	table.clear(weights)
	local breath = 0.5 + 0.5 * PoseMath.breath(now, AnimationConfig.Athletic.BreathPeriod, record.offset)
	local standWeight = (1 - runWeight) * groundWeight
	weights[names.IdleA] = (1 - breath) * standWeight
	weights[names.IdleB] = breath * standWeight
	if runWeight > 0 then
		local scaled = record.phase * KEY_COUNT
		local index = math.floor(scaled)
		local w0, w1, w2, w3 = PoseMath.catmullRomWeights(scaled - index)
		local scale = runWeight * groundWeight
		weights[runKeys[(index - 1) % KEY_COUNT + 1]] = w0 * scale
		weights[runKeys[index % KEY_COUNT + 1]] = w1 * scale
		weights[runKeys[(index + 1) % KEY_COUNT + 1]] = w2 * scale
		weights[runKeys[(index + 2) % KEY_COUNT + 1]] = w3 * scale
	end
	local vertical = motion.verticalSpeed
	local blend = math.clamp(math.abs(vertical) / ground.JumpBlendSpeed, 0, 1)
	record.apex = 1 - blend
	record.rise = if vertical >= 0 then blend else 0
	record.fall = if vertical >= 0 then 0 else blend
	if record.airWeight > 0 then
		weights[names.JumpApex] = record.apex * record.airWeight
		weights[names.JumpRise] = record.rise * record.airWeight
		weights[names.JumpFall] = record.fall * record.airWeight
	end
	posePlayer:SetBlend(weights, if record.entering then smoothing.StateBlend else 0)
	record.entering = false

	-- Landung: Lande-Feder anstossen (Hoechstwert nach Aufprall-Tempo), weiterfedern, als additive Pose ausgeben
	local land = ground.Land
	if justLanded then
		record.landSoftCount += 1
		local peak = math.clamp(math.abs(motion.lastAirVerticalSpeed) / land.FullSpeed, 0, 1)
		record.landV = peak / landPeakFactor
	end
	if record.landX ~= 0 or record.landV ~= 0 then
		PoseMath.springCoefficients(land.Frequency, land.Damping, dt, landCoefficients)
		local x, v = PoseMath.stepNumber(record.landX, record.landV, 0, landCoefficients)
		if x < land.MinValue then
			x = land.MinValue
			v = math.max(v, 0)
		end
		if math.abs(x) < 1e-4 and math.abs(v) < 1e-3 then
			x, v = 0, 0
		end
		record.landX, record.landV = x, v
	end
	posePlayer:SetAdditive(names.LandSoft, record.landX)

	Athletic.Update(record.athletic, posePlayer, motion, now, record.phase, runWeight, groundWeight)

	if AnimationConfig.Debug.Enabled then
		local elapsed = now - record.rateStart
		if elapsed >= AnimationConfig.Debug.RateWindowSeconds then
			record.strideRate = (record.strideTotal - record.rateTotal) / elapsed
			record.rateTotal = record.strideTotal
			record.rateStart = now
		end
	end
end

local function frame()
	local now = os.clock()
	for _, record in records do
		update(record, now)
	end
end

local function onAttach(character: Model, player: Player, isLocal: boolean): () -> ()
	local now = os.clock()
	local offset = PoseMath.characterOffset(player.UserId)
	local record: Record = {
		character = character,
		isLocal = isLocal,
		offset = offset,
		athletic = Athletic.new(player.UserId),
		active = false,
		entering = false,
		mode = nil,
		inAir = false,
		airTimer = 0,
		airWeight = 0,
		quiet = false,
		quietUntil = 0,
		pendingReset = false,
		phase = 0,
		strideTotal = 0,
		rateStart = now,
		rateTotal = 0,
		strideRate = 0,
		landX = 0,
		landV = 0,
		landSoftCount = 0,
		runWeight = 0,
		rise = 0,
		apex = 1,
		fall = 0,
		weights = {},
		lastTime = now,
	}
	records[character] = record
	return function()
		records[character] = nil
	end
end

-- Teleport/Korrektur (T-012): Posen zuruecksetzen, keine Landung
local function onSignal(character: Model, kind: string, active: boolean)
	if kind ~= FlightConfig.Effects.Net.KindTeleport or not active then
		return
	end
	local record = records[character]
	if record == nil then
		return
	end
	-- Landungs-Ruhe immer setzen: auch ein Absturz aus dem Sinkflug (Zustand wechselt erst nach dem Signal auf Ground)
	-- soll am Ziel keine Lande-Feder ausloesen.
	record.quiet = true
	record.quietUntil = os.clock() + AnimationConfig.Ground.TeleportQuietMaxSeconds
	resetMotionState(record)
	-- Posen nur zuruecksetzen, wenn der Boden zustaendig ist; Flug-/Segel-Posen (T-110/T-111) bleiben unberuehrt. Ist der Zustand noch
	-- nicht Ground (Absturz aus dem Sinkflug), wird der Reset vorgemerkt und im ersten Ground-Frame eingeloest.
	local motion = MovementPresence.GetMotion(character)
	if motion == nil or motion.state ~= STATE_GROUND then
		record.pendingReset = true
		return
	end
	local posePlayer = getPosePlayer(record)
	if posePlayer == nil then
		return
	end
	posePlayer:Reset()
end

export type DebugInfo = {
	mode: string,
	strideRate: number,
	landSoftCount: number,
}

-- Debug-Daten eines Charakters: nil, wenn nicht verfolgt.
function GroundPoses.GetDebug(character: Model): DebugInfo?
	local record = records[character]
	if record == nil then
		return nil
	end
	return { mode = record.mode or "-", strideRate = record.strideRate, landSoftCount = record.landSoftCount }
end

-- Debug-Text (3 Zeilen) fuer Overlay (eigener Charakter) und Billboard (Fremde): Gewichte, Phase, Lande-Feder, Rumpf, Messwerte des PosePlayers.
function GroundPoses.DescribeDebug(character: Model): string?
	local record = records[character]
	local posePlayer = if record then getPosePlayer(record) else nil
	if record == nil or posePlayer == nil then
		return nil
	end
	local cfg = AnimationConfig
	local debugInfo = posePlayer:GetDebug()
	local root = posePlayer:GetJointRotation("Root") or Vector3.zero
	local waist = posePlayer:GetJointRotation("Waist") or Vector3.zero
	local neck = posePlayer:GetJointRotation("Neck") or Vector3.zero
	local rightShoulder = posePlayer:GetJointRotation("RightShoulder") or Vector3.zero
	local leftShoulder = posePlayer:GetJointRotation("LeftShoulder") or Vector3.zero
	local rootOffset = posePlayer:GetJointOffset("Root") or Vector3.zero
	local lean = -(root.X + waist.X)
	local head = -(root.X + waist.X + neck.X)
	local stepFlag = if debugInfo.maxStepDeg > cfg.Debug.MaxJointStepDeg then " !" else ""
	local breathPhase = (os.clock() / cfg.Athletic.BreathPeriod + record.offset) % 1
	local air = record.airWeight
	return string.format(
		"Boden %s | Phase %.2f | Schritte/s %.2f | Atem %.2f\nStand/Lauf/Luft %.2f/%.2f/%.2f | R/A/F %.2f/%.2f/%.2f\nLande-x %.2f (%d) | Neigung %.1f | Waist x %.1f | Kopf %.1f\nWippen %.2f (Root-Y %.2f) | Schulter R-L %.0f (%s vorn)\nUpdates/s %.0f | Transform/s %.0f | Schritt %.1f%s (%s)",
		record.mode or "-",
		record.phase,
		record.strideRate,
		breathPhase,
		(1 - record.runWeight) * (1 - air),
		record.runWeight * (1 - air),
		air,
		record.rise,
		record.apex,
		record.fall,
		record.landX,
		record.landSoftCount,
		lean,
		waist.X,
		head,
		record.athletic.bobStuds,
		rootOffset.Y,
		rightShoulder.X - leftShoulder.X,
		if rightShoulder.X > leftShoulder.X then "rechts" else "links",
		debugInfo.updatesPerSecond,
		debugInfo.changedPerSecond,
		debugInfo.maxStepDeg,
		stepFlag,
		debugInfo.maxStepJoint
	)
end

local function overlayText(): string
	for character, record in records do
		if record.isLocal then
			return GroundPoses.DescribeDebug(character) or "Boden: -"
		end
	end
	return "Boden: -"
end

-- localPlayerGetter kommt von Animation/init.luau (kein require-Kreis init <-> GroundPoses).
function GroundPoses.Start(localPlayerGetter: () -> PosePlayer.PosePlayer?)
	if started then
		return
	end
	started = true
	getLocalPlayer = localPlayerGetter
	MovementSignals.OnAttach(onAttach)
	MovementSignals.Observe(onSignal)
	PoseClock.OnFrame(frame, AnimationConfig.FramePriority.States)
	if AnimationConfig.Debug.Enabled and FlightConfig.Debug.ShowOverlay then
		FlightDebugOverlay.AddExtraProvider(overlayText)
	end
end

return GroundPoses
