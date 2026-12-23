--!strict
-- Ein PosePlayer pro Charakter (T-107, T-126): setzt Posen aus src/shared/Data/Poses.luau auf die Gelenke (Motor6D oder
-- AnimationConstraint), ohne Roblox-Animationen und ohne Upload.
--
-- Weg (T-126, jedes Frame, PoseClock.OnFrame mit AnimationConfig.FramePriority.PosePlayer):
--   Ziel pro Gelenk = gewichtete Mischung der Basis-Posen (SetBlend) + additive Posen (SetAdditive) + additive Ebenen (SetLayer)
--   + One-Shot  ->  Begrenzung Rumpf  ->  gedaempfte Feder zum Ziel (Gruppen: Beine, Rumpf, Arme, Kopf)  ->  Begrenzung  ->  Transform.
-- Gerechnet wird in Euler-Grad (Vector3, wie die Pose-Daten: CFrame.Angles(x, y, z)); erst beim Schreiben entsteht ein CFrame.
-- Die Posen enthalten keine Winkel ueber +-150 Grad, also kein Umschlagen ueber +-180 Grad; ein Quaternion-Slerp ist nicht noetig.
-- Feder: geschlossene Loesung (PoseMath.springCoefficients) -> bildrate-unabhaengig, kein lerp mit fester Konstante pro Frame.
--
-- Der Schreib-Rueckruf laeuft in PreSimulation (PoseClock), also NACH dem Animator-Schritt; der Animator hat hier keine Tracks mehr
-- (Animation/init.luau stoppt sie). Posen aendern nur Transform (nie C0/C1/Attachments) und kein Tempo. ACHTUNG: Transform an
-- Root/Waist/Neck bewegt echte Teile (Torso, Kopf: Masse, Schwerpunkt, Kollision). Darum werden diese Gelenke begrenzt:
-- Drehung auf AnimationConfig.TorsoJointMaxAngle, Versatz auf TorsoJointMaxOffset (Ziel UND nach der Feder).
-- Hinweis: Transform wird nicht repliziert; jeder Client rechnet die Posen fuer alle Charaktere selbst (T-108).
-- Gelenke: R15 nach dem Avatar Joint Upgrade hat AnimationConstraint statt Motor6D (gleiche Namen; *BallSocket-Constraints werden ignoriert).
--
-- API (T-126, ersetzt die T-107-API):
--   PosePlayer.new(character): PosePlayer?   -- nil, wenn Gelenke fehlen (Warnung)
--   :SetBlend(weights, blendSeconds?)  -- Basis-Ziel als Mischung { [Posenname] = Gewicht }, auf Summe 1 normiert (Gewichte duerfen
--        negativ sein, z. B. Catmull-Rom). blendSeconds > 0 startet eine lineare Blende vom bisherigen zum neuen Ziel (zusaetzlich
--        zur Feder). blendSeconds 0/nil: setzt nur das Ziel; eine laufende Blende laeuft weiter und folgt dem neuen Ziel. Darf jedes
--        Frame aufgerufen werden (keine Allokation).
--   :SetPose(name, blendSeconds?)      -- Abkuerzung: SetBlend({ [name] = 1 }, blendSeconds oder Smoothing.StateBlend); NICHT jedes Frame
--   :SetAdditive(poseName, weight)     -- additive Pose (Delta zur Grundstellung, z. B. LandSoft) mit Gewicht; 0 entfernt sie
--   :SetLayer(name, joints?)           -- additive Ebene { [Gelenk] = { rot: Vector3 (Grad), pos: Vector3? (Studs) } }; die Tabelle wird
--        jedes Frame per Referenz gelesen und darf vom Aufrufer an Ort und Stelle veraendert werden; nil entfernt die Ebene
--   :PlayOneShot(name, holdSeconds, options?)  -- Pose ueber die Basis blenden: options.blendIn/blendOut/weight/overshoot
--   :Reset()                           -- Teleport: Basis Neutral, One-Shots/Ebenen/Additive weg, Federn springen ohne Blende
--   :SetUpdateInterval(seconds)        -- LOD: 0 = jedes Frame; sonst alle `seconds` (aufgelaufene Zeit geht an die Feder)
--   :GetShownPose(): string, :GetJointRotation(name): Vector3?, :GetDebug(), :Destroy()

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local PoseData = require(Shared.Data.Poses)

local PoseClock = require(script.Parent.PoseClock)
local PoseMath = require(script.Parent.PoseMath)

type Layer = { [string]: { rot: Vector3, pos: Vector3? } }
type Joint = Motor6D | AnimationConstraint -- R15 nach Avatar Joint Upgrade: AnimationConstraint; aeltere Rigs: Motor6D
type Weights = { [string]: number }

type JointState = {
	name: string,
	joint: Joint,
	group: string,
	rot: Vector3, -- Grad, aktueller (geschriebener) Wert
	rotV: Vector3,
	pos: Vector3, -- Studs
	posV: Vector3,
	tRot: Vector3, -- Ziel dieses Frames
	tPos: Vector3,
	lastRot: Vector3, -- Debug: Wert des Vor-Updates
	maxAngle: number?,
	maxDown: number?,
	last: CFrame?,
}

type OneShot = {
	name: string,
	hold: number,
	blendIn: number,
	blendOut: number,
	weight: number,
	overshoot: number,
	time: number,
}

export type OneShotOptions = { blendIn: number?, blendOut: number?, weight: number?, overshoot: number? }

type DebugWindow = {
	start: number,
	updates: number,
	changed: number,
	maxStep: number,
	maxStepJoint: string,
	updatesRate: number,
	changedRate: number,
	shownMaxStep: number,
	shownMaxStepJoint: string,
}

local PosePlayer = {}
PosePlayer.__index = PosePlayer

export type PosePlayer = typeof(setmetatable(
	{} :: {
		_states: { JointState },
		_byName: { [string]: JointState },
		_from: Weights,
		_to: Weights,
		_mixed: Weights,
		_weights: Weights, -- die gerade wirksamen Gewichte (_to oder _mixed)
		_blendTime: number,
		_blendDuration: number,
		_additives: Weights,
		_layers: { [string]: Layer },
		_shot: OneShot?,
		_interval: number,
		_accum: number,
		_coef: { [string]: PoseMath.SpringCoefficients },
		_skipStep: boolean,
		_destroyed: boolean,
		_disconnectFrame: (() -> ())?,
		_window: DebugWindow,
	},
	PosePlayer
))

-- Zaehler fuer Debug-Anzeige (kumulativ, ueber alle Player).
local stats = {
	updates = 0, -- Pose-Updates (Frames, in denen ein Player gerechnet hat)
	changedFrames = 0, -- Updates, in denen sich ein geschriebener Transform gegenueber dem Vor-Update aendert
	foreignFrames = 0, -- Updates, in denen Transform vor dem Schreiben vom zuletzt geschriebenen Wert abweicht (fremde Aenderung, soll 0 sein)
	active = 0, -- lebende Player-Objekte
	seconds = 0, -- Rechenzeit aller Player (nur mit Debug.Enabled)
}
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("[PosePlayer] " .. message)
	end
end

local GROUP_OF: { [string]: string } = {
	Root = "Torso",
	Waist = "Torso",
	Neck = "Head",
}
for _, jointName in PoseData.JointNames do
	if GROUP_OF[jointName] == nil then
		local isArm = string.find(jointName, "Shoulder") or string.find(jointName, "Elbow") or string.find(jointName, "Wrist")
		GROUP_OF[jointName] = if isArm then "Arms" else "Legs"
	end
end

type PoseVectors = { rot: { Vector3 }, pos: { Vector3 }, hasPos: boolean }
local poseCache: { [string]: PoseVectors } = {}

local function poseVectors(name: string): PoseVectors
	local cached = poseCache[name]
	if cached then
		return cached
	end
	local result: PoseVectors = { rot = {}, pos = {}, hasPos = false }
	local pose = PoseData.Poses[name]
	for index, jointName in PoseData.JointNames do
		local joint = if pose then pose[jointName] else nil
		result.rot[index] = if joint then joint.rot else Vector3.zero
		local pos = if joint then joint.pos else nil
		result.pos[index] = pos or Vector3.zero
		if pos then
			result.hasPos = true
		end
	end
	poseCache[name] = result
	return result
end

-- Rumpf-Begrenzung auf Drehung (Euler-Betrag) und Versatz (nur nach unten, nur Y); gibt die begrenzten Werte zurueck.
local function limitTorso(state: JointState, rot: Vector3, pos: Vector3): (Vector3, Vector3)
	local maxAngle = state.maxAngle
	if maxAngle then
		local magnitude = rot.Magnitude
		if magnitude > maxAngle then
			warnOnce("clamp", "Rumpf-Gelenk ueber TorsoJointMaxAngle, Drehung wird begrenzt (Fehler in den Posen-Daten?)")
			rot = rot * (maxAngle / magnitude)
		end
	end
	local maxDown = state.maxDown
	if maxDown then
		pos = Vector3.new(0, math.clamp(pos.Y, -maxDown, 0), 0)
	end
	return rot, pos
end

local function newDebugWindow(): DebugWindow
	return {
		start = os.clock(),
		updates = 0,
		changed = 0,
		maxStep = 0,
		maxStepJoint = "-",
		updatesRate = 0,
		changedRate = 0,
		shownMaxStep = 0,
		shownMaxStepJoint = "-",
	}
end

function PosePlayer.new(character: Model): PosePlayer?
	local joints: { [string]: Joint } = {}
	for _, descendant in character:GetDescendants() do
		if
			(descendant:IsA("Motor6D") or descendant:IsA("AnimationConstraint"))
			and joints[descendant.Name] == nil
			and table.find(PoseData.JointNames, descendant.Name)
		then
			joints[descendant.Name] = descendant
		end
	end
	for _, jointName in PoseData.JointNames do
		if joints[jointName] == nil then
			warnOnce("joint" .. jointName, "Gelenk fehlt im Charakter: " .. jointName .. " (keine Posen)")
			return nil
		end
	end

	local states: { JointState } = {}
	local byName: { [string]: JointState } = {}
	for _, jointName in PoseData.JointNames do
		local state: JointState = {
			name = jointName,
			joint = joints[jointName],
			group = GROUP_OF[jointName],
			rot = Vector3.zero,
			rotV = Vector3.zero,
			pos = Vector3.zero,
			posV = Vector3.zero,
			tRot = Vector3.zero,
			tPos = Vector3.zero,
			lastRot = Vector3.zero,
			maxAngle = AnimationConfig.TorsoJointMaxAngle[jointName],
			maxDown = AnimationConfig.TorsoJointMaxOffset[jointName],
			last = nil,
		}
		table.insert(states, state)
		byName[jointName] = state
	end

	local coef: { [string]: PoseMath.SpringCoefficients } = {}
	for groupName in AnimationConfig.Smoothing.Groups do
		coef[groupName] = PoseMath.newCoefficients()
	end

	local neutral: Weights = { [AnimationConfig.NeutralPose] = 1 }
	local self = setmetatable({
		_states = states,
		_byName = byName,
		_from = {},
		_to = neutral,
		_mixed = {},
		_weights = neutral,
		_blendTime = 0,
		_blendDuration = 0,
		_additives = {},
		_layers = {},
		_shot = nil,
		_interval = 0,
		_accum = 0,
		_coef = coef,
		_skipStep = true,
		_destroyed = false,
		_disconnectFrame = nil,
		_window = newDebugWindow(),
	}, PosePlayer) :: PosePlayer
	-- Start: Federn stehen auf der Grundpose, Transform wird im ersten Frame geschrieben
	self._disconnectFrame = PoseClock.OnFrame(function(dt)
		PosePlayer._frame(self, dt)
	end, AnimationConfig.FramePriority.PosePlayer)
	stats.active += 1
	return self
end

-- Ziel aller Gelenke dieses Frames berechnen (ohne Feder): Basis + Additive + Ebenen + One-Shot, dann Rumpf-Begrenzung.
local function computeTargets(self: PosePlayer, dt: number)
	local states = self._states
	local count = #states

	-- Basis: Gewichte (ggf. laufende Blende)
	local weights = self._to
	if self._blendDuration > 0 then
		self._blendTime += dt
		if self._blendTime >= self._blendDuration then
			self._blendDuration = 0
		else
			local s = self._blendTime / self._blendDuration
			local mixed = self._mixed
			table.clear(mixed)
			for name, weight in self._to do
				mixed[name] = weight * s
			end
			for name, weight in self._from do
				mixed[name] = (mixed[name] or 0) + weight * (1 - s)
			end
			weights = mixed
		end
	end
	self._weights = weights

	for index = 1, count do
		local state = states[index]
		state.tRot = Vector3.zero
		state.tPos = Vector3.zero
	end
	for name, weight in weights do
		if math.abs(weight) > 1e-4 then
			local vectors = poseVectors(name)
			for index = 1, count do
				local state = states[index]
				state.tRot += vectors.rot[index] * weight
				if vectors.hasPos then
					state.tPos += vectors.pos[index] * weight
				end
			end
		end
	end
	for name, weight in self._additives do
		local vectors = poseVectors(name)
		for index = 1, count do
			local state = states[index]
			state.tRot += vectors.rot[index] * weight
			if vectors.hasPos then
				state.tPos += vectors.pos[index] * weight
			end
		end
	end
	for _, layer in self._layers do
		for index = 1, count do
			local state = states[index]
			local entry = layer[state.name]
			if entry then
				state.tRot += entry.rot
				local pos = entry.pos
				if pos then
					state.tPos += pos
				end
			end
		end
	end

	-- One-Shot ueber die Basis
	local shot = self._shot
	if shot then
		shot.time += dt
		local total = shot.blendIn + shot.hold + shot.blendOut
		if shot.time >= total then
			self._shot = nil
		else
			local envelope = 1
			if shot.time < shot.blendIn then
				envelope = shot.time / shot.blendIn
			elseif shot.time > shot.blendIn + shot.hold then
				envelope = 1 - (shot.time - shot.blendIn - shot.hold) / shot.blendOut
			end
			local factor = shot.weight * envelope
			if shot.time < AnimationConfig.SmearSeconds then
				factor *= 1 + shot.overshoot -- Smear: Ziel ueber die Pose hinaus ziehen
			end
			local vectors = poseVectors(shot.name)
			for index = 1, count do
				local state = states[index]
				state.tRot += (vectors.rot[index] - state.tRot) * factor
				state.tPos += (vectors.pos[index] - state.tPos) * factor
			end
		end
	end

	for index = 1, count do
		local state = states[index]
		state.tRot, state.tPos = limitTorso(state, state.tRot, state.tPos)
	end
end

local function writeJoints(self: PosePlayer, debugEnabled: boolean)
	local changed = false
	local foreign = false
	local window = self._window
	for _, state in self._states do
		local rot = state.rot
		local cf = CFrame.new(state.pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		local last = state.last
		if last ~= cf then
			changed = true
		end
		if debugEnabled then
			if last ~= nil and state.joint.Transform ~= last then
				foreign = true -- Animator/Skript hat Transform seit unserem letzten Schreiben veraendert
			end
			if not self._skipStep then
				local step = (rot - state.lastRot).Magnitude
				if step > window.maxStep then
					window.maxStep = step
					window.maxStepJoint = state.name
				end
			end
			state.lastRot = rot
		end
		state.last = cf
		state.joint.Transform = cf
	end
	if debugEnabled then
		stats.updates += 1
		window.updates += 1
		if changed then
			stats.changedFrames += 1
			window.changed += 1
		end
		if foreign then
			stats.foreignFrames += 1
		end
	end
end

local function updateWindow(self: PosePlayer)
	local window = self._window
	local now = os.clock()
	local elapsed = now - window.start
	if elapsed >= AnimationConfig.Debug.RateWindowSeconds then
		window.updatesRate = window.updates / elapsed
		window.changedRate = window.changed / elapsed
		window.shownMaxStep = window.maxStep
		window.shownMaxStepJoint = window.maxStepJoint
		window.updates = 0
		window.changed = 0
		window.maxStep = 0
		window.maxStepJoint = "-"
		window.start = now
	end
end

-- Ein Pose-Update: Ziel, Feder, Schreiben. dt = seit dem letzten Update vergangene Zeit.
local function update(self: PosePlayer, dt: number)
	local debugEnabled = AnimationConfig.Debug.Enabled
	local startedAt = if debugEnabled then os.clock() else 0
	debug.profilebegin("Anim")

	computeTargets(self, dt)

	local smoothing = AnimationConfig.Smoothing
	local springDt = math.min(dt, smoothing.MaxStepSeconds)
	if springDt > 0 then
		for groupName, group in smoothing.Groups do
			PoseMath.springCoefficients(group.Frequency, group.Damping, springDt, self._coef[groupName])
		end
		for _, state in self._states do
			local c = self._coef[state.group]
			local rot, rotV = PoseMath.stepVector(state.rot, state.rotV, state.tRot, c)
			local pos, posV = state.pos, state.posV
			if state.tPos ~= pos or posV ~= Vector3.zero then
				pos, posV = PoseMath.stepVector(pos, posV, state.tPos, c)
			end
			local limitedRot, limitedPos = limitTorso(state, rot, pos)
			if limitedRot ~= rot then
				-- an der Grenze: Federgeschwindigkeit mitskalieren, damit das Gelenk nicht klebt
				rotV = rotV * (limitedRot.Magnitude / math.max(rot.Magnitude, 1e-6))
			end
			if limitedPos ~= pos then
				posV = Vector3.zero
			end
			state.rot, state.pos = limitedRot, limitedPos
			state.rotV, state.posV = rotV, posV
		end
	end
	writeJoints(self, debugEnabled)
	self._skipStep = false

	debug.profileend()
	if debugEnabled then
		stats.seconds += os.clock() - startedAt
		updateWindow(self)
	end
end

function PosePlayer._frame(self: PosePlayer, dt: number)
	if self._destroyed then
		return
	end
	local interval = self._interval
	self._accum += dt
	if interval > 0 and self._accum < interval - 0.5 * dt then
		return
	end
	local elapsed = self._accum
	self._accum = 0
	update(self, elapsed)
end

function PosePlayer.SetBlend(self: PosePlayer, weights: Weights, blendSeconds: number?)
	local duration = blendSeconds or 0
	if duration > 0 then
		-- Blende vom bisher wirksamen Ziel zum neuen starten
		local from = self._from
		table.clear(from)
		for name, weight in self._weights do
			from[name] = weight
		end
		self._blendTime = 0
		self._blendDuration = duration
	end
	local target = self._to
	table.clear(target)
	local sum = 0
	for name, weight in weights do
		if PoseData.Poses[name] == nil then
			warnOnce("pose" .. name, "Unbekannte Pose: " .. name)
		else
			target[name] = weight
			sum += weight
		end
	end
	if math.abs(sum) < 1e-4 then
		table.clear(target)
		target[AnimationConfig.NeutralPose] = 1
	elseif math.abs(sum - 1) > 1e-6 then
		for name, weight in target do
			target[name] = weight / sum
		end
	end
	if self._blendDuration <= 0 then
		self._weights = target
	end
end

function PosePlayer.SetPose(self: PosePlayer, name: string, blendSeconds: number?)
	self:SetBlend({ [name] = 1 }, blendSeconds or AnimationConfig.Smoothing.StateBlend)
end

function PosePlayer.SetAdditive(self: PosePlayer, poseName: string, weight: number)
	if PoseData.Poses[poseName] == nil then
		warnOnce("pose" .. poseName, "Unbekannte Pose: " .. poseName)
		return
	end
	self._additives[poseName] = if math.abs(weight) > 1e-4 then weight else nil
end

function PosePlayer.SetLayer(self: PosePlayer, name: string, joints: Layer?)
	self._layers[name] = joints
end

function PosePlayer.PlayOneShot(self: PosePlayer, name: string, holdSeconds: number, options: OneShotOptions?)
	if PoseData.Poses[name] == nil then
		warnOnce("pose" .. name, "Unbekannte Pose: " .. name)
		return
	end
	local smoothing = AnimationConfig.Smoothing
	local opts: OneShotOptions = options or {}
	self._shot = {
		name = name,
		hold = math.max(0, holdSeconds),
		blendIn = math.max(1e-3, opts.blendIn or smoothing.OneShotBlendIn),
		blendOut = math.max(1e-3, opts.blendOut or smoothing.OneShotBlendOut),
		weight = math.clamp(opts.weight or 1, 0, 1),
		overshoot = math.clamp(opts.overshoot or 0, 0, 1),
		time = 0,
	}
end

function PosePlayer.SetUpdateInterval(self: PosePlayer, seconds: number)
	self._interval = math.max(0, seconds)
end

function PosePlayer.Reset(self: PosePlayer)
	if self._destroyed then
		return
	end
	local target = self._to
	table.clear(target)
	target[AnimationConfig.NeutralPose] = 1
	self._weights = target
	self._blendDuration = 0
	self._blendTime = 0
	self._shot = nil
	self._accum = 0
	table.clear(self._additives)
	table.clear(self._layers)
	computeTargets(self, 0)
	for _, state in self._states do
		state.rot, state.pos = state.tRot, state.tPos
		state.rotV = Vector3.zero
		state.posV = Vector3.zero
	end
	self._skipStep = true -- der Teleport-Frame zaehlt nicht als Gelenkschritt
	writeJoints(self, AnimationConfig.Debug.Enabled)
end

function PosePlayer.GetShownPose(self: PosePlayer): string
	local best = AnimationConfig.NeutralPose
	local bestWeight = -math.huge
	for name, weight in self._weights do
		if weight > bestWeight then
			best = name
			bestWeight = weight
		end
	end
	return best
end

-- Aktuelle (gefederte) Drehung eines Gelenks in Grad; nil bei unbekanntem Namen.
function PosePlayer.GetJointRotation(self: PosePlayer, jointName: string): Vector3?
	local state = self._byName[jointName]
	return if state then state.rot else nil
end

-- Aktueller Versatz eines Gelenks in Studs; nil bei unbekanntem Namen.
function PosePlayer.GetJointOffset(self: PosePlayer, jointName: string): Vector3?
	local state = self._byName[jointName]
	return if state then state.pos else nil
end

-- Debug (nur Studio, Debug.Enabled): Messwerte des letzten Fensters und die wirksamen Gewichte (nicht veraendern!).
function PosePlayer.GetDebug(self: PosePlayer)
	local window = self._window
	return {
		updatesPerSecond = window.updatesRate,
		changedPerSecond = window.changedRate,
		maxStepDeg = window.shownMaxStep,
		maxStepJoint = window.shownMaxStepJoint,
		weights = self._weights,
	}
end

function PosePlayer.Destroy(self: PosePlayer)
	if self._destroyed then
		return
	end
	self._destroyed = true
	stats.active -= 1
	local disconnectFrame = self._disconnectFrame
	if disconnectFrame then
		disconnectFrame()
		self._disconnectFrame = nil
	end
	for _, state in self._states do
		if state.joint.Parent then
			state.joint.Transform = CFrame.identity
		end
	end
end

function PosePlayer.GetStats()
	return stats
end

return PosePlayer
