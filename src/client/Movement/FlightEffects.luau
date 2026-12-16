--!strict
-- Flug-Feedback (T-013): Platzhalter-Effekte fuer Schub und Haken an ALLEN Charakteren (eigener und fremde).
--
-- Replikation: Client-erzeugte Instanzen und Attribute erreichen Server und andere Clients nie. Darum
--   1. meldet der eigene Client Zustandswechsel ueber das Remote MovementFxState (rein kosmetisch),
--   2. setzt der Server Attribute am Character (FxBoosting, FxDashAt; MovementFxService),
--   3. rendert jeder Client die Effekte fuer fremde Charaktere lokal anhand dieser Attribute.
-- Der eigene Charakter reagiert sofort lokal auf die LocalPlayer-Attribute IsBoosting/IsDashing (T-004/T-007), ohne Serverrunde.
--
-- Einklinken spaeterer VFX-Tasks (T-107ff):
--   * Effekt-Referenzen (Texturen/Assets) und Parameter: nur FlightConfig.Effects.
--   * Zustandssignal: FlightEffects.Observe(callback) -> disconnect. callback(character, kind, active) feuert fuer jeden Charakter
--     (auch eigenen) bei jedem Wechsel; kind = FlightConfig.Effects.Net.KindBoost / KindDash. FlightEffects.IsActive(character, kind)
--     liefert den aktuellen Stand. Eigene Instanzen der Folge-Tasks haengen sie selbst an den Character und raeumen ueber Observe auf.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local Remotes = require(Shared.Remotes)

local FlightEffects = {}

type Observer = (character: Model, kind: string, active: boolean) -> ()

type Entry = {
	character: Model,
	isLocal: boolean,
	alive: boolean,
	boosting: boolean,
	dashing: boolean,
	boostEmitter: ParticleEmitter?,
	dashTrail: Trail?,
	instances: { Instance },
	connections: { RBXScriptConnection },
	dashThread: thread?, -- nur fremde Charaktere: Ende des Haken-Effekts nach Dash.Duration
}

local localPlayer = Players.LocalPlayer
local entries: { [Player]: Entry } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local observers: { Observer } = {}
local started = false

local function notify(entry: Entry, kind: string, active: boolean)
	for _, observer in observers do
		observer(entry.character, kind, active)
	end
end

local function applyVisuals(entry: Entry)
	if entry.boostEmitter then
		entry.boostEmitter.Enabled = entry.boosting
	end
	if entry.dashTrail then
		entry.dashTrail.Enabled = entry.dashing
	end
end

local function setState(entry: Entry, kind: string, active: boolean)
	local net = FlightConfig.Effects.Net
	if kind == net.KindBoost then
		if entry.boosting == active then
			return
		end
		entry.boosting = active
	else
		if entry.dashing == active then
			return
		end
		entry.dashing = active
	end
	applyVisuals(entry)
	notify(entry, kind, active)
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
	entry.instances = { boost, left, right, trail }
	applyVisuals(entry)
end

local function detach(player: Player)
	local entry = entries[player]
	if entry == nil then
		return
	end
	entries[player] = nil
	entry.alive = false
	if entry.dashThread then
		task.cancel(entry.dashThread)
		entry.dashThread = nil
	end
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	for _, instance in entry.instances do
		instance:Destroy()
	end
	table.clear(entry.connections)
	table.clear(entry.instances)
	-- Aktive Zustaende beenden, damit Beobachter (Folge-Tasks) aufraeumen koennen.
	local net = FlightConfig.Effects.Net
	if entry.boosting then
		entry.boosting = false
		notify(entry, net.KindBoost, false)
	end
	if entry.dashing then
		entry.dashing = false
		notify(entry, net.KindDash, false)
	end
end

local function attach(player: Player, character: Model)
	detach(player)
	local net = FlightConfig.Effects.Net
	local attributes = FlightConfig.Attributes
	local isLocal = player == localPlayer
	local entry: Entry = {
		character = character,
		isLocal = isLocal,
		alive = true,
		boosting = false,
		dashing = false,
		boostEmitter = nil,
		dashTrail = nil,
		instances = {},
		connections = {},
		dashThread = nil,
	}
	entries[player] = entry

	local root = character:WaitForChild("HumanoidRootPart", net.WaitTimeout)
	if not entry.alive or entries[player] ~= entry then
		return
	end
	if root == nil or not root:IsA("BasePart") then
		warn("FlightEffects: HumanoidRootPart von " .. player.Name .. " nach " .. net.WaitTimeout .. " s nicht gefunden, keine Effekte")
		return
	end
	createInstances(entry, root)

	if isLocal then
		-- Aktueller Stand der LocalPlayer-Attribute (Charakter kann mitten im Schub entstehen).
		setState(entry, net.KindBoost, player:GetAttribute(attributes.IsBoosting) == true)
		setState(entry, net.KindDash, player:GetAttribute(attributes.IsDashing) == true)
		return
	end

	local function readBoost()
		setState(entry, net.KindBoost, character:GetAttribute(attributes.FxBoosting) == true)
	end
	table.insert(entry.connections, character:GetAttributeChangedSignal(attributes.FxBoosting):Connect(readBoost))
	table.insert(
		entry.connections,
		character:GetAttributeChangedSignal(attributes.FxDashAt):Connect(function()
			if entry.dashThread then
				task.cancel(entry.dashThread)
				entry.dashThread = nil
			end
			setState(entry, net.KindDash, true)
			entry.dashThread = task.delay(FlightConfig.Dash.Duration, function()
				entry.dashThread = nil
				setState(entry, net.KindDash, false)
			end)
		end)
	)
	readBoost()
end

local function track(player: Player)
	if playerConnections[player] then
		return
	end
	local connections: { RBXScriptConnection } = {}
	playerConnections[player] = connections
	table.insert(
		connections,
		player.CharacterAdded:Connect(function(character)
			attach(player, character)
		end)
	)
	table.insert(
		connections,
		player.CharacterRemoving:Connect(function()
			detach(player)
		end)
	)
	local current = player.Character
	if current then
		task.spawn(attach, player, current)
	end
end

local function untrack(player: Player)
	detach(player)
	local connections = playerConnections[player]
	if connections then
		for _, connection in connections do
			connection:Disconnect()
		end
		playerConnections[player] = nil
	end
end

-- Eigener Client: Attribute sofort lokal anwenden und dem Server melden (fuer alle anderen Clients).
local function connectLocalSource()
	local net = FlightConfig.Effects.Net
	local attributes = FlightConfig.Attributes
	local remote = Remotes.MovementFxState

	localPlayer:GetAttributeChangedSignal(attributes.IsBoosting):Connect(function()
		local active = localPlayer:GetAttribute(attributes.IsBoosting) == true
		local entry = entries[localPlayer]
		if entry and entry.alive then
			setState(entry, net.KindBoost, active)
		end
		remote:FireServer(net.KindBoost, active)
	end)
	localPlayer:GetAttributeChangedSignal(attributes.IsDashing):Connect(function()
		local active = localPlayer:GetAttribute(attributes.IsDashing) == true
		local entry = entries[localPlayer]
		if entry and entry.alive then
			setState(entry, net.KindDash, active)
		end
		-- Nur der Start wird gemeldet; das Ende ergibt sich fuer andere aus Dash.Duration.
		if active then
			remote:FireServer(net.KindDash, true)
		end
	end)
end

-- Beobachter fuer Zustandswechsel aller Charaktere. Gibt eine Funktion zum Abmelden zurueck.
function FlightEffects.Observe(callback: Observer): () -> ()
	table.insert(observers, callback)
	return function()
		local index = table.find(observers, callback)
		if index then
			table.remove(observers, index)
		end
	end
end

function FlightEffects.IsActive(character: Model, kind: string): boolean
	local net = FlightConfig.Effects.Net
	for _, entry in entries do
		if entry.character == character then
			if kind == net.KindBoost then
				return entry.boosting
			elseif kind == net.KindDash then
				return entry.dashing
			end
		end
	end
	return false
end

function FlightEffects.Start()
	if started then
		return
	end
	started = true
	connectLocalSource()
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(untrack)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

return FlightEffects
