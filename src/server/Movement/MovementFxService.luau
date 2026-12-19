--!strict
-- Kosmetik-Replikation (T-013, erweitert in T-108): Clients melden Zustaende, Schalter und Manoever-Ereignisse ueber das Remote
-- MovementFxState; der Server setzt daraus Attribute am Character (FxState, FxBoosting, FxBraking, FxDashAt/FxDashDir, Fx<Ereignis>At ...,
-- Namen in FlightConfig.Attributes). Nur der Server-Schreibweg repliziert an alle Clients; client-erzeugte Instanzen/Attribute
-- tun das nie. Rein kosmetisch: kein Einfluss auf Tempo, Schaden oder Punkte, deshalb nur minimale Pruefung
-- (Typen, bekannte Art, Nutzdaten in Grenzen, Rate-Limit, nur eigener lebender Charakter).
-- Server-Versetzung/-Korrektur (T-012) setzt FxTeleportAt; ein Client kann das NICHT melden (keine Art dafuer).
-- Tod: "aus"-Meldungen (Boost/Brake false) werden auch bei totem Charakter angenommen, und beim Tod stellt der Server
-- FxBoosting/FxBraking sofort auf false (T-013-Review, Mangel 1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local Remotes = require(Shared.Remotes)

local ServerTeleport = require(script.Parent.ServerTeleport)

local MovementFxService = {}

type Bucket = {
	tokens: number,
	lastRefill: number, -- os.clock()
	generation: { [string]: number }, -- pro Schalter-Art; erhoeht sich bei jeder Meldung, macht die Sicherheits-Rueckstellung ungueltig
	lastWarn: number?, -- os.clock() der letzten Warnung (nur Studio)
	accepted: number, -- angenommene Meldungen (Debug-Zaehler, nur Studio)
}

local IS_STUDIO = RunService:IsStudio()

local buckets: { [Player]: Bucket } = {}
local started = false

-- Nachschlagetabellen aus der Config (einmal gebaut)
local stateKinds: { [string]: boolean } = {}
local switchAttributes: { [string]: string } = {}
local switchMaxSeconds: { [string]: number } = {}
local eventAttributes: { [string]: string } = FlightConfig.Effects.Net.EventAttributes
local validKinds: { [string]: boolean } = {}

local function buildTables()
	local net = FlightConfig.Effects.Net
	local attributes = FlightConfig.Attributes
	for _, kind in net.StateKinds do
		stateKinds[kind] = true
	end
	switchAttributes[net.KindBoost] = attributes.FxBoosting
	switchAttributes[net.KindBrake] = attributes.FxBraking
	switchMaxSeconds[net.KindBoost] = net.BoostMaxSeconds
	switchMaxSeconds[net.KindBrake] = net.BrakeMaxSeconds
	for _, kind in net.Kinds do
		validKinds[kind] = true
	end
end

local function takeToken(bucket: Bucket): boolean
	local net = FlightConfig.Effects.Net
	local now = os.clock()
	bucket.tokens = math.min(net.BucketSize, bucket.tokens + (now - bucket.lastRefill) * net.RefillPerSecond)
	bucket.lastRefill = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function getBucket(player: Player): Bucket
	local bucket = buckets[player]
	if bucket == nil then
		bucket = { tokens = FlightConfig.Effects.Net.BucketSize, lastRefill = os.clock(), generation = {}, lastWarn = nil, accepted = 0 }
		buckets[player] = bucket
	end
	return bucket
end

-- Hoechstens eine Warnung pro Spieler und WarnIntervalSeconds, nur in Studio.
local function warnDropped(player: Player, bucket: Bucket, reason: string)
	if not IS_STUDIO then
		return
	end
	local now = os.clock()
	local last = bucket.lastWarn
	if last ~= nil and now - last < FlightConfig.Effects.Net.WarnIntervalSeconds then
		return
	end
	bucket.lastWarn = now
	warn("MovementFxService: Meldung von " .. player.Name .. " verworfen (" .. reason .. "); weitere dieser Art in den naechsten Sekunden werden nicht mehr gemeldet")
end

local function isFinite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

-- Prueft die Nutzdaten. Rueckgabe: ok, dir, speed.
local function checkPayload(payload: unknown): (boolean, Vector3?, number?)
	if payload == nil then
		return true, nil, nil
	end
	if typeof(payload) ~= "table" then
		return false, nil, nil
	end
	local fields = payload :: { [unknown]: unknown }
	local dir: Vector3? = nil
	local speed: number? = nil
	local rawDir = fields.dir
	if rawDir ~= nil then
		if typeof(rawDir) ~= "Vector3" then
			return false, nil, nil
		end
		local vector = rawDir :: Vector3
		if not (isFinite(vector.X) and isFinite(vector.Y) and isFinite(vector.Z)) or vector.Magnitude > FlightConfig.Effects.Net.DirMaxLength then
			return false, nil, nil
		end
		dir = vector
	end
	local rawSpeed = fields.speed
	if rawSpeed ~= nil then
		if typeof(rawSpeed) ~= "number" then
			return false, nil, nil
		end
		local value = rawSpeed :: number
		local limit = FlightConfig.Momentum.AbsoluteMaxSpeed * FlightConfig.Validation.SpeedToleranceFactor
		if not isFinite(value) or value < 0 or value > limit then
			return false, nil, nil
		end
		speed = value
	end
	return true, dir, speed
end

local function onEvent(player: Player, kind: unknown, active: unknown, payload: unknown)
	local net = FlightConfig.Effects.Net
	if typeof(kind) ~= "string" or typeof(active) ~= "boolean" then
		return
	end
	local kindName = kind :: string
	local isActive = active :: boolean
	local bucket = getBucket(player)
	if not validKinds[kindName] then
		warnDropped(player, bucket, "unbekannte Art")
		return
	end
	local ok, dir, speed = checkPayload(payload)
	if not ok then
		warnDropped(player, bucket, "ungueltige Nutzdaten")
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil then
		return
	end
	local switchAttribute = switchAttributes[kindName]
	-- "aus" darf auch bei totem Charakter durch, sonst bliebe ein Schalter haengen (T-013-Review, Mangel 1)
	local isOffSwitch = switchAttribute ~= nil and not isActive
	if humanoid.Health <= 0 and not isOffSwitch then
		return
	end
	if not takeToken(bucket) then
		warnDropped(player, bucket, "Rate-Limit")
		return
	end
	local attributes = FlightConfig.Attributes
	bucket.accepted += 1
	if IS_STUDIO then
		character:SetAttribute(attributes.FxDebugAccepted, bucket.accepted)
	end

	if stateKinds[kindName] then
		if isActive then
			character:SetAttribute(attributes.FxState, kindName)
		end
	elseif switchAttribute ~= nil then
		local generation = (bucket.generation[kindName] or 0) + 1
		bucket.generation[kindName] = generation
		character:SetAttribute(switchAttribute, isActive)
		if isActive then
			-- Verlorenes "Aus" (Rate-Limit, Verbindungsproblem): nie dauerhaft haengen bleiben.
			task.delay(switchMaxSeconds[kindName], function()
				if bucket.generation[kindName] == generation and character.Parent ~= nil then
					character:SetAttribute(switchAttribute, false)
				end
			end)
		end
	elseif isActive and eventAttributes[kindName] ~= nil then
		-- Nur der Start zaehlt; der Zeitstempel kommt vom Server (keine Client-Zeit uebernehmen). Nutzdaten VOR dem Zeitstempel.
		if kindName == net.KindDash then
			character:SetAttribute(attributes.FxDashDir, dir)
		elseif kindName == net.KindLand then
			character:SetAttribute(attributes.FxLandSpeed, speed or 0)
		end
		character:SetAttribute(eventAttributes[kindName], workspace:GetServerTimeNow())
	end
end

-- Beim Tod Schalter sofort aus (nicht erst nach BoostMaxSeconds).
local function watchCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", FlightConfig.Effects.Net.WaitTimeout)
	if humanoid == nil or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Connect(function()
		local attributes = FlightConfig.Attributes
		character:SetAttribute(attributes.FxBoosting, false)
		character:SetAttribute(attributes.FxBraking, false)
		local bucket = buckets[player]
		if bucket then
			-- laufende Sicherheits-Rueckstellungen ungueltig machen
			for kind in switchAttributes do
				bucket.generation[kind] = (bucket.generation[kind] or 0) + 1
			end
		end
	end)
end

local function trackPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
end

function MovementFxService.start()
	if started then
		return
	end
	started = true
	buildTables()
	Remotes.MovementFxState.OnServerEvent:Connect(onEvent)
	Players.PlayerAdded:Connect(trackPlayer)
	for _, player in Players:GetPlayers() do
		trackPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
	-- Server-Versetzung/Korrektur (T-012): Zeitstempel fuer alle Clients; der Client kann das nicht selbst melden.
	ServerTeleport.Teleported:Connect(function(player: Player)
		local character = player.Character
		if character then
			character:SetAttribute(FlightConfig.Attributes.FxTeleportAt, workspace:GetServerTimeNow())
		end
	end)
end

return MovementFxService
