--!strict
-- Ein PosePlayer pro Charakter (T-107): setzt Posen aus src/shared/Data/Poses.luau auf die Motor6D-Gelenke, ohne
-- Roblox-Animationen und ohne Upload.
--
-- Weg: PoseClock-Takt (PoseRate) berechnet die gehaltenen Ziel-Transforms neu (Pose + Ebenen, ggf. Zwischentakt);
-- jeden Frame schreibt der Player die gehaltenen Werte auf Motor6D.Transform. Der Schreib-Rueckruf laeuft in
-- PreSimulation (PoseClock), also NACH dem Animator-Schritt; der Animator hat hier keine Tracks mehr (Animation/init.luau
-- stoppt sie), ueberschreibt also nichts. Posen aendern nur Motor6D.Transform: keine Physik, kein Tempo, keine Kollision.
-- Hinweis: Transform wird nicht repliziert; andere Spieler sehen die Posen erst mit T-108.
--
-- API (Form von T-107 festgelegt):
--   PosePlayer.new(character): PosePlayer?   -- nil, wenn Gelenke fehlen (Warnung)
--   :SetPose(name)                -- Grundpose; wirkt im naechsten Takt (<= 1 Takt Verzoegerung), harter Schnitt
--   :PlayOneShot(name, ticks)     -- zeigt die Pose `ticks` Takte (Smear/Impact), danach Rueckkehr zur Grundpose
--   :SetLayer(name, joints?)      -- Ebene: Gelenkname -> CFrame, wird auf die Pose multipliziert (pose * ebene); nil entfernt sie
--   :Reset()                      -- bricht One-Shots/Zwischentakt/Ebenen ab, schreibt SOFORT die Grundpose (z. B. bei Teleport, T-012)
--   :GetShownPose(): string, :Destroy()

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local PoseData = require(Shared.Data.Poses)

local PoseClock = require(script.Parent.PoseClock)

type JointCFrames = { [string]: CFrame }

local PosePlayer = {}
PosePlayer.__index = PosePlayer

export type PosePlayer = typeof(setmetatable(
	{} :: {
		_joints: { [string]: Motor6D },
		_pose: string,
		_oneShot: { name: string, ticksLeft: number }?,
		_oneShotEnded: boolean,
		_layers: { [string]: JointCFrames },
		_held: JointCFrames,
		_pending: JointCFrames?,
		_lastWritten: JointCFrames,
		_shown: string,
		_destroyed: boolean,
		_disconnectTick: (() -> ())?,
		_disconnectFrame: (() -> ())?,
	},
	PosePlayer
))

-- Zaehler fuer Debug-Anzeige (kumulativ, ueber alle Player).
local stats = {
	recomputes = 0, -- Takte, in denen eine Pose neu berechnet wurde
	changedFrames = 0, -- Frames, in denen sich ein geschriebener Transform gegenueber dem Vorframe aendert
	active = 0, -- lebende Player-Objekte
}
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[PosePlayer] " .. message)
	end
end

local cache: { [string]: JointCFrames } = {}

local function poseCFrames(name: string): JointCFrames
	local cached = cache[name]
	if cached then
		return cached
	end
	local result: JointCFrames = {}
	local pose = PoseData.Poses[name]
	if pose then
		for jointName, joint in pose do
			local rot = joint.rot
			local pos = joint.pos or Vector3.zero
			result[jointName] = CFrame.new(pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		end
	end
	cache[name] = result
	return result
end

local function compose(self: PosePlayer, poseName: string): JointCFrames
	local base = poseCFrames(poseName)
	local layerNames = {}
	for layerName in self._layers do
		table.insert(layerNames, layerName)
	end
	table.sort(layerNames)
	local result: JointCFrames = {}
	for _, jointName in PoseData.JointNames do
		local cf = base[jointName] or CFrame.identity
		for _, layerName in layerNames do
			local layerCf = self._layers[layerName][jointName]
			if layerCf then
				cf = cf * layerCf
			end
		end
		result[jointName] = cf
	end
	return result
end

-- Groesster Drehunterschied (Grad) ueber alle Gelenke.
local function maxAngleDifference(a: JointCFrames, b: JointCFrames): number
	local maxAngle = 0
	for _, jointName in PoseData.JointNames do
		local _, angle = (a[jointName]:Inverse() * b[jointName]):ToAxisAngle()
		maxAngle = math.max(maxAngle, math.deg(math.abs(angle)))
	end
	return maxAngle
end

local function halfway(a: JointCFrames, b: JointCFrames): JointCFrames
	local result: JointCFrames = {}
	for _, jointName in PoseData.JointNames do
		result[jointName] = a[jointName]:Lerp(b[jointName], 0.5)
	end
	return result
end

function PosePlayer.new(character: Model): PosePlayer?
	local joints: { [string]: Motor6D } = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") and table.find(PoseData.JointNames, descendant.Name) then
			joints[descendant.Name] = descendant
		end
	end
	for _, jointName in PoseData.JointNames do
		if joints[jointName] == nil then
			warnOnce("joint" .. jointName, "Gelenk fehlt im Charakter: " .. jointName .. " (keine Posen)")
			return nil
		end
	end

	local self = setmetatable({
		_joints = joints,
		_pose = AnimationConfig.NeutralPose,
		_oneShot = nil,
		_oneShotEnded = false,
		_layers = {},
		_held = {},
		_pending = nil,
		_lastWritten = {},
		_shown = AnimationConfig.NeutralPose,
		_destroyed = false,
		_disconnectTick = nil,
		_disconnectFrame = nil,
	}, PosePlayer) :: PosePlayer
	self._held = compose(self, AnimationConfig.NeutralPose)
	self._disconnectTick = PoseClock.OnTick(function()
		PosePlayer._tick(self)
	end)
	self._disconnectFrame = PoseClock.OnFrame(function()
		PosePlayer._write(self)
	end)
	stats.active += 1
	return self
end

-- Takt: neue gehaltene Werte berechnen (hier und nur hier aendert sich, was angezeigt wird).
function PosePlayer._tick(self: PosePlayer)
	if self._destroyed then
		return
	end
	stats.recomputes += 1

	-- Zwischentakt laeuft: im naechsten Takt das eigentliche Ziel zeigen.
	local pending = self._pending
	if pending then
		self._held = pending
		self._pending = nil
		return
	end

	local name = self._pose
	local hardCut = false
	local oneShot = self._oneShot
	if oneShot then
		if oneShot.ticksLeft <= 0 then
			self._oneShot = nil
			self._oneShotEnded = true
		else
			oneShot.ticksLeft -= 1
			name = oneShot.name
			hardCut = true
		end
	end
	if self._oneShotEnded and not oneShot then
		hardCut = true
		self._oneShotEnded = false
	end

	local target = compose(self, name)
	self._shown = name
	if
		not hardCut
		and AnimationConfig.InbetweenCount >= 1
		and maxAngleDifference(self._held, target) > AnimationConfig.BigChangeAngle
	then
		self._pending = target
		self._held = halfway(self._held, target)
		return
	end
	self._held = target
end

-- Frame: gehaltene Werte auf die Gelenke schreiben.
function PosePlayer._write(self: PosePlayer)
	if self._destroyed then
		return
	end
	local changed = false
	for jointName, cf in self._held do
		if self._lastWritten[jointName] ~= cf then
			changed = true
			self._lastWritten[jointName] = cf
		end
		self._joints[jointName].Transform = cf
	end
	if changed then
		stats.changedFrames += 1
	end
end

function PosePlayer.SetPose(self: PosePlayer, name: string)
	if PoseData.Poses[name] == nil then
		warnOnce("pose" .. name, "Unbekannte Pose: " .. name)
		return
	end
	self._pose = name
end

function PosePlayer.PlayOneShot(self: PosePlayer, name: string, ticks: number)
	if PoseData.Poses[name] == nil then
		warnOnce("pose" .. name, "Unbekannte Pose: " .. name)
		return
	end
	self._oneShot = { name = name, ticksLeft = math.max(1, math.floor(ticks)) }
	self._oneShotEnded = false
	self._pending = nil
end

function PosePlayer.SetLayer(self: PosePlayer, name: string, joints: JointCFrames?)
	self._layers[name] = joints
end

function PosePlayer.Reset(self: PosePlayer)
	if self._destroyed then
		return
	end
	self._pose = AnimationConfig.NeutralPose
	self._oneShot = nil
	self._oneShotEnded = false
	self._pending = nil
	table.clear(self._layers)
	self._shown = AnimationConfig.NeutralPose
	self._held = compose(self, AnimationConfig.NeutralPose)
	PosePlayer._write(self)
end

function PosePlayer.GetShownPose(self: PosePlayer): string
	return self._shown
end

function PosePlayer.Destroy(self: PosePlayer)
	if self._destroyed then
		return
	end
	self._destroyed = true
	stats.active -= 1
	local disconnectTick = self._disconnectTick
	if disconnectTick then
		disconnectTick()
	end
	local disconnectFrame = self._disconnectFrame
	if disconnectFrame then
		disconnectFrame()
	end
	for _, joint in self._joints do
		if joint.Parent then
			joint.Transform = CFrame.identity
		end
	end
end

function PosePlayer.GetStats()
	return stats
end

return PosePlayer
