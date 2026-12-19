--!strict
-- Posen am Boden (T-109): Stehen, Laufen, Sprung, weiche Landung. Gilt nur im Zustand "Ground" (MovementPresence), fuer den
-- eigenen Charakter und fuer alle fremden (jeder Client rechnet die Posen selbst aus Presence-Daten, nichts wird repliziert).
--
-- Im Takt (AnimationConfig.TickPriority.States: nach der Presence-Abtastung, vor dem PosePlayer-Takt):
--   Stehen   horizontalSpeed < Ground.IdleSpeed: GroundIdleA/B im Wechsel alle Ground.IdleSwapTime
--   Laufen   4 Posen pro Doppelschritt; Fortschritt nach gelaufener Strecke (Tempo * dt / Ground.StrideLength), also folgt der
--            Zyklus dem echten Tempo (auch bei Tempo-Multiplikator). Zyklus-Tempo gedeckelt auf Ground.MaxCycleRate Posen/s.
--   Sprung   nicht grounded: JumpRise / JumpApex / JumpFall nach Vertikaltempo
--   Landung  nicht grounded -> grounded im Zustand Ground: PlayOneShot(LandSoft, Ground.SoftLandTicks)
--   Teleport/Korrektur (T-012): Reset() und GroundIdleA, keine Landung (bis zum ersten grounded, hoechstens
--            Ground.TeleportQuietMaxSeconds, wird keine erkannt). Reset() nur, wenn der Zustand Ground ist.
--   Scheitel JumpApex ist mindestens einen Takt zu sehen: Das Fenster |v| < ApexSpeed ist kuerzer als ein Takt; wechselt die
--            Luft-Pose von JumpRise direkt auf JumpFall, zeigt dieser Takt JumpApex.
-- Verlaesst ein Charakter den Zustand Ground, wird einmalig die Grundpose gesetzt; danach gibt dieses Modul nichts mehr vor.

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightDebugOverlay = require(script.Parent.Parent.Parent.Movement.FlightDebugOverlay)
local MovementPresence = require(script.Parent.Parent.MovementPresence)
local MovementSignals = require(script.Parent.Parent.Parent.Movement.MovementSignals)
local PoseClock = require(script.Parent.Parent.PoseClock)
local PosePlayer = require(script.Parent.Parent.PosePlayer)

local GroundPoses = {}

local STATE_GROUND = "Ground"
local MODE_IDLE = "Idle"
local MODE_RUN = "Run"
local MODE_AIR = "Air"

type Record = {
	character: Model,
	isLocal: boolean,
	active: boolean, -- Charakter war im letzten Takt im Zustand Ground (und wir haben Posen vorgegeben)
	mode: string?,
	wasGrounded: boolean,
	quiet: boolean, -- nach Teleport: keine Landung bis zum ersten grounded oder quietUntil
	quietUntil: number, -- os.clock-Zeitpunkt, an dem quiet spaetestens endet
	lastAirPose: string?, -- Luft-Pose des letzten Takts (nil am Boden)
	idleTime: number,
	strideProgress: number, -- 0..1 innerhalb des aktuellen Doppelschritts
	strideTotal: number, -- Doppelschritte seit Beginn (nur Debug)
	rateStart: number,
	rateTotal: number,
	strideRate: number, -- Debug: Doppelschritte/s im letzten Messfenster
	landSoftCount: number, -- Debug: ausgeloeste weiche Landungen
	lastTime: number,
}

local records: { [Model]: Record } = {}
local getLocalPlayer: () -> PosePlayer.PosePlayer? = function()
	return nil
end
local started = false

local function getPosePlayer(record: Record): PosePlayer.PosePlayer?
	if record.isLocal then
		return getLocalPlayer()
	end
	return MovementPresence.GetPosePlayer(record.character)
end

local function pickAirPose(verticalSpeed: number): string
	local names = AnimationConfig.Ground.PoseNames
	if math.abs(verticalSpeed) < AnimationConfig.Ground.ApexSpeed then
		return names.JumpApex
	elseif verticalSpeed > 0 then
		return names.JumpRise
	end
	return names.JumpFall
end

local function update(record: Record, now: number)
	local dt = math.clamp(now - record.lastTime, 0, AnimationConfig.Ground.MaxStepSeconds)
	record.lastTime = now

	local posePlayer = getPosePlayer(record)
	local info = MovementPresence.Get(record.character)
	if posePlayer == nil or info == nil then
		return
	end

	local ground = AnimationConfig.Ground
	local names = ground.PoseNames

	if info.state ~= STATE_GROUND then
		if record.active then
			record.active = false
			record.mode = nil
			posePlayer:SetPose(AnimationConfig.NeutralPose)
		end
		return
	end
	if not record.active then
		-- Eintritt in den Zustand Ground: keine Landung melden (harte Landung/Auffangen sind Sache von T-111/T-112)
		record.active = true
		record.mode = nil
		record.wasGrounded = info.grounded
	end

	if record.quiet then
		-- Teleport: der erste Takt am Boden (oder die Obergrenze) beendet die Ruhe und zaehlt nicht als Landung
		if info.grounded or now >= record.quietUntil then
			record.quiet = false
		end
		record.wasGrounded = true
	end
	local justLanded = info.grounded and not record.wasGrounded
	record.wasGrounded = info.grounded

	if info.grounded then
		record.lastAirPose = nil
	end

	local poseName: string
	if not info.grounded then
		record.mode = MODE_AIR
		poseName = pickAirPose(info.verticalSpeed)
		if poseName == names.JumpFall and record.lastAirPose == names.JumpRise then
			poseName = names.JumpApex -- Scheitel garantiert mindestens einen Takt
		end
		record.lastAirPose = poseName
	elseif info.horizontalSpeed < ground.IdleSpeed then
		if record.mode ~= MODE_IDLE then
			record.mode = MODE_IDLE
			record.idleTime = 0
		end
		record.idleTime = (record.idleTime + dt) % (2 * ground.IdleSwapTime)
		poseName = if record.idleTime < ground.IdleSwapTime then names.IdleA else names.IdleB
	else
		if record.mode ~= MODE_RUN then
			record.mode = MODE_RUN
			record.strideProgress = 0
		end
		-- Zyklus-Tempo gedeckelt: 4 Posen pro Doppelschritt, hoechstens MaxCycleRate Posen/s
		local cyclePoses = #names.RunCycle
		local maxSpeed = ground.MaxCycleRate * ground.StrideLength / cyclePoses
		local advance = math.min(info.horizontalSpeed, maxSpeed) * dt / ground.StrideLength
		record.strideProgress = (record.strideProgress + advance) % 1
		record.strideTotal += advance
		poseName = names.RunCycle[math.floor(record.strideProgress * cyclePoses) + 1]
	end

	posePlayer:SetPose(poseName)
	if justLanded then
		record.landSoftCount += 1
		posePlayer:PlayOneShot(names.LandSoft, ground.SoftLandTicks)
	end

	if AnimationConfig.Debug.Enabled then
		local elapsed = now - record.rateStart
		if elapsed >= AnimationConfig.Debug.RateWindowSeconds then
			record.strideRate = (record.strideTotal - record.rateTotal) / elapsed
			record.rateTotal = record.strideTotal
			record.rateStart = now
		end
	end
end

local function tick()
	local now = os.clock()
	for _, record in records do
		update(record, now)
	end
end

local function onAttach(character: Model, _player: Player, isLocal: boolean): () -> ()
	local now = os.clock()
	local record: Record = {
		character = character,
		isLocal = isLocal,
		active = false,
		mode = nil,
		wasGrounded = true,
		quiet = false,
		quietUntil = 0,
		lastAirPose = nil,
		idleTime = 0,
		strideProgress = 0,
		strideTotal = 0,
		rateStart = now,
		rateTotal = 0,
		strideRate = 0,
		landSoftCount = 0,
		lastTime = now,
	}
	records[character] = record
	return function()
		records[character] = nil
	end
end

-- Teleport/Korrektur (T-012): Posen zuruecksetzen, Standpose, keine Landung
local function onSignal(character: Model, kind: string, active: boolean)
	if kind ~= FlightConfig.Effects.Net.KindTeleport or not active then
		return
	end
	local record = records[character]
	if record == nil then
		return
	end
	-- Landungs-Ruhe immer setzen: auch ein Absturz aus dem Sinkflug (Zustand wechselt erst nach dem Signal auf Ground)
	-- soll am Ziel keine LandSoft ausloesen.
	record.quiet = true
	record.quietUntil = os.clock() + AnimationConfig.Ground.TeleportQuietMaxSeconds
	record.wasGrounded = true
	record.lastAirPose = nil
	record.mode = nil
	record.idleTime = 0
	record.strideProgress = 0
	-- Posen nur zuruecksetzen, wenn der Boden zustaendig ist; Flug-/Segel-Posen (T-110/T-111) bleiben unberuehrt. Kommt das
	-- Signal vor dem Wechsel auf Ground, setzt der erste Ground-Takt die Pose ohnehin selbst (kein Neutral-Takt, K3).
	local info = MovementPresence.Get(character)
	if info == nil or info.state ~= STATE_GROUND then
		return
	end
	local posePlayer = getPosePlayer(record)
	if posePlayer == nil then
		return
	end
	posePlayer:Reset()
	posePlayer:SetPose(AnimationConfig.Ground.PoseNames.IdleA)
end

-- Debug-Daten eines Charakters (Billboard ueber Fremden, Overlay beim eigenen): nil, wenn nicht verfolgt.
function GroundPoses.GetDebug(character: Model): { mode: string, strideRate: number, landSoftCount: number }?
	local record = records[character]
	if record == nil then
		return nil
	end
	return { mode = record.mode or "-", strideRate = record.strideRate, landSoftCount = record.landSoftCount }
end

local function overlayText(): string
	for _, record in records do
		if record.isLocal then
			local posePlayer = getLocalPlayer()
			return string.format(
				"Boden: %s | Pose %s | Doppelschritte/s %.2f | LandSoft-Zaehler %d",
				record.mode or "-",
				if posePlayer then posePlayer:GetShownPose() else "-",
				record.strideRate,
				record.landSoftCount
			)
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
	PoseClock.OnTick(tick, AnimationConfig.TickPriority.States)
	if AnimationConfig.Debug.Enabled and FlightConfig.Debug.ShowOverlay then
		FlightDebugOverlay.AddExtraProvider(overlayText)
	end
end

return GroundPoses
