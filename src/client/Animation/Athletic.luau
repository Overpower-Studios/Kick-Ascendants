--!strict
-- Athletik-Schicht (T-126 Teil B): prozedurale, additive Ebene "Athletic" ueber den Bodenposen -- pro Charakter, jedes Frame,
-- aus Presence-Daten (Tempo, Beschleunigung) und der Lauf-Phase von GroundPoses. Alle Staerken: AnimationConfig.Athletic.
--   Vorneigung      RunLeanDeg * Tempo/Walk.Speed + Beschleunigung * AccelLeanDegPerStudsPerS2 (begrenzt; Abbremsen = Ruecklage),
--                   weich saettigend (tanh), verteilt auf Waist (WaistLeanShare) und Root
--   Huefte          Wippen 2x pro Doppelschritt (Root-Versatz, soweit TorsoJointMaxOffset es zulaesst; bis T-124 zusaetzlich ueber Knie/Huefte),
--                   Becken-Rolle (sinkt zur Schwungbein-Seite)
--   Arme/Rumpf      Arm-Schwung nach Tempo skaliert (ArmSwingScaleMin .. 1), Waist-Gegendrehung (rechte Schulter vorn bei linkem Bein vorn)
--   Kopf            Neck gleicht HeadStabilize der Neigung/Rolle von Root + Waist aus (der weichere Kopf laeuft nach)
--   Stand           Atmen (Waist, Schultern; gleiche Phase wie die Pose-Mischung A/B) und Gewichtsverlagerung (Root-Rolle)
-- Die Schicht begrenzt ihre Rumpf-Beitraege selbst weich; die harte Begrenzung im PosePlayer soll nie greifen.
-- Die Ebenen-Tabelle ist pro Charakter einmalig angelegt und wird jedes Frame an Ort und Stelle beschrieben (keine Allokation
-- ausser den Vector3-Werten).

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local FlightConfig = require(Shared.Data.FlightConfig)
local PoseData = require(Shared.Data.Poses)

local MovementPresence = require(script.Parent.MovementPresence)
local PoseMath = require(script.Parent.PoseMath)
local PosePlayer = require(script.Parent.PosePlayer)

local Athletic = {}

local LAYER_NAME = "Athletic"
local TWO_PI = 2 * math.pi
local JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftHip", "RightHip", "LeftKnee", "RightKnee" }

type Layer = { [string]: { rot: Vector3, pos: Vector3? } }

export type State = {
	layer: Layer,
	offset: number, -- 0..1, pro Charakter versetzt (Atem, Gewichtsverlagerung)
	leanDeg: number, -- Debug: Vorneigung dieser Schicht
	bobStuds: number, -- Debug: angeforderter Hueft-Versatz (nach unten positiv)
}

-- Schulter-x der 8 Lauf-Schluessel (Kontakt L ... Hochpunkt R), einmalig aus den Pose-Daten
local swingLeft: { number } = {}
local swingRight: { number } = {}
do
	local names = AnimationConfig.Ground.PoseNames
	local keys: { string } = {}
	for _, name in names.RunKeys do
		table.insert(keys, name)
	end
	for _, name in names.RunKeysMirror do
		table.insert(keys, name)
	end
	for index, name in keys do
		local pose = PoseData.Poses[name]
		local left = pose.LeftShoulder
		local right = pose.RightShoulder
		swingLeft[index] = if left then left.rot.X else 0
		swingRight[index] = if right then right.rot.X else 0
	end
end

function Athletic.new(userId: number): State
	local layer: Layer = {}
	for _, jointName in JOINTS do
		layer[jointName] = { rot = Vector3.zero, pos = nil }
	end
	return { layer = layer, offset = PoseMath.characterOffset(userId), leanDeg = 0, bobStuds = 0 }
end

-- Schicht ausschalten (Charakter verlaesst den Boden-Zustand).
function Athletic.Clear(state: State, posePlayer: PosePlayer.PosePlayer)
	posePlayer:SetLayer(LAYER_NAME, nil)
	state.leanDeg = 0
	state.bobStuds = 0
end

-- phase: Lauf-Phase 0..1; runWeight: Lauf-Gewicht 0..1; groundWeight: Boden-Gewicht (1 - Luft) 0..1.
function Athletic.Update(
	state: State,
	posePlayer: PosePlayer.PosePlayer,
	motion: MovementPresence.Motion,
	now: number,
	phase: number,
	runWeight: number,
	groundWeight: number
)
	if motion.lodTier == "Far" then
		posePlayer:SetLayer(LAYER_NAME, nil) -- weit weg / ausserhalb des Bilds: keine Athletik-Schicht
		state.leanDeg = 0
		state.bobStuds = 0
		return
	end
	local cfg = AnimationConfig.Athletic
	local ground = AnimationConfig.Ground
	local layer = state.layer
	local walkSpeed = FlightConfig.Walk.Speed * motion.speedMultiplier
	local speed = motion.horizontalSpeed
	local run = runWeight * groundWeight
	local stand = (1 - runWeight) * groundWeight

	-- Vorneigung (positiv = nach vorn; Waist x negativ = vorgeneigt), weich begrenzt
	local speedFraction = math.min(speed / walkSpeed, 1)
	local accelLean = math.clamp(motion.forwardAccel * cfg.AccelLeanDegPerStudsPerS2, -cfg.AccelLeanMaxDeg, cfg.AccelLeanMaxDeg)
	local rawLean = (cfg.RunLeanDeg * speedFraction + accelLean) * groundWeight
	local lean = cfg.LeanSoftMaxDeg * math.tanh(rawLean / cfg.LeanSoftMaxDeg)
	local waistLean = lean * cfg.WaistLeanShare
	local rootLean = lean - waistLean
	state.leanDeg = lean

	-- Huefte: Wippen (tiefster Punkt an den Tiefpunkt-Schluesseln) und Rolle
	local bob = (0.5 - 0.5 * math.cos(2 * TWO_PI * phase + cfg.HipBobPhase)) * run
	state.bobStuds = cfg.HipBobStuds * bob
	local roll = -cfg.HipRollDeg * math.sin(TWO_PI * phase) * run

	-- Stand: Atem und Gewichtsverlagerung
	local breath = PoseMath.breath(now, cfg.BreathPeriod, state.offset) * stand
	local shift = cfg.WeightShiftRootRollDeg * math.sin(TWO_PI * (now / cfg.WeightShiftPeriod + (state.offset + cfg.WeightShiftPhaseOffset) % 1)) * stand

	-- Rumpf-Gegendrehung (rechte Schulter vorn, wenn das linke Bein vorn ist: Kontakt links bei Phase 0)
	local twist = cfg.TorsoTwistDeg * math.cos(TWO_PI * phase) * run

	-- Arm-Schwung nach Tempo skaliert
	local scale = cfg.ArmSwingScaleMin
		+ (1 - cfg.ArmSwingScaleMin) * math.clamp((speed - ground.RunFullSpeed) / math.max(walkSpeed - ground.RunFullSpeed, 1e-3), 0, 1)
	local swingFactor = (scale - 1) * run
	local leftSwing = PoseMath.sampleCyclic(swingLeft, phase) * swingFactor
	local rightSwing = PoseMath.sampleCyclic(swingRight, phase) * swingFactor
	local shoulder = cfg.BreathShoulderDeg * breath

	local root = layer.Root
	root.rot = Vector3.new(-rootLean, 0, roll + shift)
	root.pos = Vector3.new(0, -state.bobStuds, 0)
	layer.Waist.rot = Vector3.new(-waistLean + cfg.BreathWaistDeg * breath, twist, 0)
	layer.LeftShoulder.rot = Vector3.new(leftSwing, 0, -shoulder)
	layer.RightShoulder.rot = Vector3.new(rightSwing, 0, shoulder)
	local kneeBob = cfg.HipBobKneeDeg * bob
	layer.LeftKnee.rot = Vector3.new(-kneeBob, 0, 0)
	layer.RightKnee.rot = Vector3.new(-kneeBob, 0, 0)
	layer.LeftHip.rot = Vector3.new(kneeBob * cfg.HipBobHipShare, 0, 0)
	layer.RightHip.rot = Vector3.new(kneeBob * cfg.HipBobHipShare, 0, 0)

	-- Kopf: Neigung und Rolle von Root + Waist (gefederter Ist-Wert des letzten Updates) zu HeadStabilize ausgleichen
	local rootRot = posePlayer:GetJointRotation("Root") or Vector3.zero
	local waistRot = posePlayer:GetJointRotation("Waist") or Vector3.zero
	layer.Neck.rot = Vector3.new(-cfg.HeadStabilize * (rootRot.X + waistRot.X), 0, -cfg.HeadStabilize * (rootRot.Z + waistRot.Z))

	posePlayer:SetLayer(LAYER_NAME, layer)
end

return Athletic
