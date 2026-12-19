--!strict
-- Flug-Feedback (T-013): Platzhalter-Effekte fuer Schub und Haken an ALLEN Charakteren (eigener und fremde).
-- Der Kanal (Melden, Attribute lesen, Beobachter) wohnt seit T-108 in MovementSignals; diese Datei haengt nur noch die
-- Platzhalter-Instanzen (FlightBoostFx, FlightDashFx) an und schaltet sie ueber MovementSignals.Observe. Sie wird in T-117 geloescht.
-- Fuer Spieler sieht alles aus wie vorher.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local MovementSignals = require(script.Parent.MovementSignals)

local FlightEffects = {}

type Entry = {
	boosting: boolean,
	dashing: boolean,
	boostEmitter: ParticleEmitter?,
	dashTrail: Trail?,
}

-- Schwache Schluessel: Eintraege verschwinden mit dem Character; die Instanzen haengen am Character und werden mit ihm zerstoert.
local entries: { [Model]: Entry } = setmetatable({}, { __mode = "k" }) :: any
local started = false

local function applyVisuals(entry: Entry)
	if entry.boostEmitter then
		entry.boostEmitter.Enabled = entry.boosting
	end
	if entry.dashTrail then
		entry.dashTrail.Enabled = entry.dashing
	end
end

local function createInstances(entry: Entry, root: BasePart)
	local effects = FlightConfig.Effects

	local boost = Instance.new("ParticleEmitter")
	boost.Name = "FlightBoostFx"
	boost.Texture = effects.Assets.BoostParticleTexture
	boost.Color = ColorSequence.new(effects.Boost.Color)
	boost.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, effects.Boost.Transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	boost.Size = NumberSequence.new(effects.Boost.Size)
	boost.Lifetime = NumberRange.new(effects.Boost.Lifetime)
	boost.Speed = NumberRange.new(effects.Boost.Speed)
	boost.Rate = effects.Boost.Rate
	boost.EmissionDirection = Enum.NormalId.Back
	boost.Orientation = Enum.ParticleOrientation.VelocityParallel
	boost.Enabled = false
	boost.Parent = root

	local left = Instance.new("Attachment")
	left.Name = "FlightDashLeft"
	left.Position = Vector3.new(-effects.Dash.WidthOffset, 0, 0)
	left.Parent = root
	local right = Instance.new("Attachment")
	right.Name = "FlightDashRight"
	right.Position = Vector3.new(effects.Dash.WidthOffset, 0, 0)
	right.Parent = root

	local trail = Instance.new("Trail")
	trail.Name = "FlightDashFx"
	trail.Attachment0 = left
	trail.Attachment1 = right
	if effects.Assets.DashTrailTexture ~= "" then
		trail.Texture = effects.Assets.DashTrailTexture
	end
	trail.Color = ColorSequence.new(effects.Dash.Color)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, effects.Dash.Transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Lifetime = effects.Dash.TrailLifetime
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = root

	entry.boostEmitter = boost
	entry.dashTrail = trail
	applyVisuals(entry)
end

-- Instanzen anlegen, sobald der HumanoidRootPart da ist (Streaming: kann spaeter erscheinen; T-013-Review, Mangel 7).
-- Gibt eine Funktion zurueck, die das Warten beendet.
local function whenRoot(character: Model, entry: Entry): () -> ()
	local connection: RBXScriptConnection? = nil
	local function disconnect()
		if connection then
			connection:Disconnect()
			connection = nil
		end
	end
	local function tryCreate(): boolean
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			createInstances(entry, root)
			return true
		end
		return false
	end
	if not tryCreate() then
		connection = character.ChildAdded:Connect(function()
			if tryCreate() then
				disconnect()
			end
		end)
	end
	return disconnect
end

local function onSignal(character: Model, kind: string, active: boolean)
	local net = FlightConfig.Effects.Net
	if kind ~= net.KindBoost and kind ~= net.KindDash then
		return
	end
	local entry = entries[character]
	if entry == nil then
		return
	end
	if kind == net.KindBoost then
		entry.boosting = active
	else
		entry.dashing = active
	end
	applyVisuals(entry)
end

function FlightEffects.Start()
	if started then
		return
	end
	started = true
	MovementSignals.OnAttach(function(character: Model)
		local entry: Entry = { boosting = false, dashing = false, boostEmitter = nil, dashTrail = nil }
		entries[character] = entry
		local stopWaiting = whenRoot(character, entry)
		return function()
			stopWaiting()
			entries[character] = nil
			local emitter, trail = entry.boostEmitter, entry.dashTrail
			if emitter then
				emitter:Destroy()
			end
			if trail then
				local left, right = trail.Attachment0, trail.Attachment1
				trail:Destroy()
				if left then
					left:Destroy()
				end
				if right then
					right:Destroy()
				end
			end
		end
	end)
	-- Nach OnAttach: das Nachspielen des aktuellen Stands (Spaetbeitritt) trifft auf vorhandene Eintraege.
	MovementSignals.Observe(onSignal)
end

return FlightEffects
