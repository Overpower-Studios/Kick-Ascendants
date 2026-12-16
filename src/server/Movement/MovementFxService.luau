--!strict
-- Kosmetik-Replikation (T-013): Clients melden Schub/Haken ueber das Remote MovementFxState; der Server setzt daraus Attribute
-- am Character (FxBoosting, FxDashAt). Nur der Server-Schreibweg repliziert an alle Clients; client-erzeugte Instanzen/Attribute
-- tun das nie. Rein kosmetisch: kein Einfluss auf Tempo, Schaden oder Punkte, deshalb nur minimale Pruefung
-- (Typen, bekannte Art, Rate-Limit, nur eigener lebender Charakter).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local Remotes = require(Shared.Remotes)

local MovementFxService = {}

type Bucket = {
	tokens: number,
	lastRefill: number, -- os.clock()
	boostGeneration: number, -- erhoeht sich bei jeder Schub-Meldung; macht die Sicherheits-Rueckstellung ungueltig
}

local buckets: { [Player]: Bucket } = {}
local started = false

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
		bucket = { tokens = FlightConfig.Effects.Net.BucketSize, lastRefill = os.clock(), boostGeneration = 0 }
		buckets[player] = bucket
	end
	return bucket
end

local function onEvent(player: Player, kind: unknown, active: unknown)
	local net = FlightConfig.Effects.Net
	if typeof(kind) ~= "string" or typeof(active) ~= "boolean" then
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local bucket = getBucket(player)
	if not takeToken(bucket) then
		return
	end
	local attributes = FlightConfig.Attributes

	if kind == net.KindBoost then
		bucket.boostGeneration += 1
		local generation = bucket.boostGeneration
		character:SetAttribute(attributes.FxBoosting, active)
		if active then
			-- Verlorenes "Aus" (Rate-Limit, Verbindungsproblem): nie dauerhaft haengen bleiben.
			task.delay(net.BoostMaxSeconds, function()
				if bucket.boostGeneration == generation and character.Parent ~= nil then
					character:SetAttribute(attributes.FxBoosting, false)
				end
			end)
		end
	elseif kind == net.KindDash then
		-- Nur der Start zaehlt; der Zeitstempel kommt vom Server (keine Client-Zeit uebernehmen).
		if active then
			character:SetAttribute(attributes.FxDashAt, workspace:GetServerTimeNow())
		end
	end
end

function MovementFxService.start()
	if started then
		return
	end
	started = true
	Remotes.MovementFxState.OnServerEvent:Connect(onEvent)
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

return MovementFxService
