--!strict
-- Server-Plausibilitaetspruefung fuer den Flug (T-012). Der Client besitzt die Bewegung (Network Ownership), der Server
-- prueft nur: zu schnell / Teleport / weit ausserhalb der Arena -> nach ViolationsBeforeCorrection Verstoessen in Folge
-- Korrektur auf die letzte gueltige Position. Wer unter die Absturzgrenze faellt, wird ohne Zaehlung und ohne Tod an den
-- Spawn gesetzt.
--
-- Tempo: Der Server kennt den Bewegungszustand des Clients nicht und prueft zustandsunabhaengig. Der Client klemmt den
-- Gesamtvektor auf Momentum.AbsoluteMaxSpeed (Haken, Schub, Sturz, alle Kombinationen), der Rueckdruck der Arena (T-011) kann
-- das Tempo nie darueber heben (Schwung-Deckel). Erlaubt: AbsoluteMaxSpeed * SpeedToleranceFactor * Zeit + ExtraDistance.
-- Streckenbasis ist die letzte GUELTIGE Position (nicht die letzte Probe), so bleibt ein dauerhafter Verstoss ein Verstoss.
-- Ohne AutoCatchFall kommt fuer Abwaertsbewegung die freie Fallgeschwindigkeit aus Gravity und MaxHeight - MinHeight dazu.
--
-- Signale: FlightValidator.FellOut(player, position) bei Absturz (Kristall-Modus, GDD F32, T-033).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local ArenaConfig = require(Shared.Data.ArenaConfig)
local FlightConfig = require(Shared.Data.FlightConfig)

local MatchService = require(script.Parent.Parent.Match.MatchService)
local ServerTeleport = require(script.Parent.ServerTeleport)

type PlayerState = {
	character: Model?, -- Charakter, fuer den der Zustand gilt (neuer Charakter = Schonfrist, Verwerfen der Position)
	lastValid: Vector3?,
	lastValidTime: number,
	violations: number,
	graceUntil: number, -- os.clock()
}

local ARENA_FOLDER_NAME = "Arena"
local SPAWNS_FOLDER_NAME = "Spawns"
local SPAWN_HEIGHT_OFFSET = 3 -- Studs ueber dem Rueckfall-Spawn-Part
local COORDINATE_LIMIT = 1e6

local FlightValidator = {}

local fellOutEvent = Instance.new("BindableEvent")
-- (player: Player, position: Vector3) - letzte Position beim Erkennen des Absturzes (liegt unter ArenaConfig.MinHeight)
FlightValidator.FellOut = fellOutEvent.Event

local states: { [Player]: PlayerState } = {}
local connections: { RBXScriptConnection } = {}
local started = false
local accumulator = 0

local validation = FlightConfig.Validation
local maxPlausibleSpeed = FlightConfig.Momentum.AbsoluteMaxSpeed * validation.SpeedToleranceFactor

local function getState(player: Player): PlayerState
	local state = states[player]
	if state == nil then
		state = { character = nil, lastValid = nil, lastValidTime = 0, violations = 0, graceUntil = 0 }
		states[player] = state
	end
	return state
end

local function isFiniteVector(vector: Vector3): boolean
	return vector == vector
		and math.abs(vector.X) < COORDINATE_LIMIT
		and math.abs(vector.Y) < COORDINATE_LIMIT
		and math.abs(vector.Z) < COORDINATE_LIMIT
end

-- Freie Fallgeschwindigkeit (Studs/s) vom Dach der Arena bis zur Absturzgrenze; nur relevant ohne AutoCatchFall.
local function freeFallSpeed(): number
	if FlightConfig.States.AutoCatchFall then
		return 0
	end
	local height = math.max(ArenaConfig.MaxHeight - ArenaConfig.MinHeight, 0)
	return math.sqrt(2 * Workspace.Gravity * height)
end

-- Erster Spawn-Part der Arena (Rueckfall fuer Spieler ohne Team).
local function findAnySpawnPosition(): Vector3?
	local arena = Workspace:FindFirstChild(ARENA_FOLDER_NAME)
	local spawns = arena and arena:FindFirstChild(SPAWNS_FOLDER_NAME)
	if spawns then
		for _, child in spawns:GetChildren() do
			if child:IsA("BasePart") then
				return child.Position + Vector3.new(0, SPAWN_HEIGHT_OFFSET, 0)
			end
		end
	end
	return nil
end

-- Absturz: ohne Tod an den Team-Spawn (MatchService.moveToSpawn laeuft ueber ServerTeleport), sonst Rueckfall.
local function handleFellOut(player: Player, character: Model, root: BasePart, state: PlayerState)
	local position = root.Position
	state.violations = 0
	state.graceUntil = os.clock() + validation.SpawnGraceTime -- gegen doppeltes Ausloesen, bis der Client die Versetzung uebernommen hat
	fellOutEvent:Fire(player, position)
	if player.Team ~= nil then
		MatchService.moveToSpawn(player, character)
		if root.Position.Y >= ArenaConfig.MinHeight then
			return
		end
		-- kein Spawn gefunden (moveToSpawn hat dann nichts versetzt)
	end
	local target = findAnySpawnPosition() or ArenaConfig.FallbackSpawnPosition
	ServerTeleport.teleport(player, CFrame.new(target), "Teleport")
end

local function checkPlayer(player: Player, now: number)
	local character = player.Character
	local state = getState(player)
	if character ~= state.character then
		-- neuer Charakter (Respawn): letzte gueltige Position verwerfen, Schonfrist
		state.character = character
		state.lastValid = nil
		state.violations = 0
		state.graceUntil = now + validation.SpawnGraceTime
	end
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if character == nil or humanoid == nil or root == nil or not root:IsA("BasePart") or humanoid.Health <= 0 then
		return
	end

	local position = root.Position
	if now < state.graceUntil then
		state.lastValid = nil -- nach der Schonfrist neu aufsetzen
		return
	end
	if isFiniteVector(position) and position.Y < ArenaConfig.MinHeight then
		handleFellOut(player, character, root, state)
		return
	end
	local lastValid = state.lastValid
	if lastValid == nil and isFiniteVector(position) then
		state.lastValid = position
		state.lastValidTime = now
		return
	end

	-- Messung
	local reason: string? = nil
	if lastValid == nil or not isFiniteVector(position) then
		reason = "ungueltige Position"
	else
		local flat = Vector3.new(position.X - ArenaConfig.Center.X, 0, position.Z - ArenaConfig.Center.Z).Magnitude
		local limitRadius = ArenaConfig.Radius + ArenaConfig.HardLimitMargin
		local limitHeight = ArenaConfig.MaxHeight + ArenaConfig.HardLimitMargin
		if flat > limitRadius or position.Y > limitHeight then
			reason = string.format("ausserhalb der harten Arena-Grenze (Abstand %.0f > %.0f, Hoehe %.0f > %.0f)", flat, limitRadius, position.Y, limitHeight)
		else
			local elapsed = now - state.lastValidTime
			local delta = position - lastValid
			local allowed = maxPlausibleSpeed * elapsed + validation.ExtraDistancePerInterval
			if delta.Y < 0 then
				allowed += freeFallSpeed() * elapsed
			end
			if delta.Magnitude > allowed then
				reason = string.format("zu schnell (%.0f Studs in %.2f s = %.0f Studs/s, erlaubt %.0f Studs)", delta.Magnitude, elapsed, delta.Magnitude / math.max(elapsed, 1e-3), allowed)
			end
		end
	end

	if reason == nil then
		state.violations = 0
		state.lastValid = position
		state.lastValidTime = now
		return
	end

	state.violations += 1
	warn(string.format("FlightValidator: %s - %s (Verstoss %d/%d)", player.Name, reason, state.violations, validation.ViolationsBeforeCorrection))
	if state.violations >= validation.ViolationsBeforeCorrection and lastValid ~= nil then
		-- Teleported (von ServerTeleport) setzt Zaehler, Position und Schonfrist zurueck
		ServerTeleport.teleport(player, CFrame.new(lastValid) * root.CFrame.Rotation, "Correction")
	end
end

local function onTeleported(player: Player, _from: Vector3, to: Vector3)
	local state = getState(player)
	state.lastValid = to
	state.lastValidTime = os.clock()
	state.violations = 0
	state.graceUntil = os.clock() + validation.SpawnGraceTime
end

local function onHeartbeat(dt: number)
	accumulator += dt
	if accumulator < validation.CheckInterval then
		return
	end
	accumulator = 0
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		checkPlayer(player, now)
	end
end

function FlightValidator.start()
	if started then
		return
	end
	started = true
	assert(
		validation.CheckInterval > 0 and validation.ViolationsBeforeCorrection >= 1 and validation.SpawnGraceTime >= 0,
		"FlightValidator: Validation.CheckInterval > 0, ViolationsBeforeCorrection >= 1, SpawnGraceTime >= 0 erwartet"
	)
	table.insert(connections, ServerTeleport.Teleported:Connect(onTeleported))
	table.insert(connections, RunService.Heartbeat:Connect(onHeartbeat))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player: Player)
			states[player] = nil
		end)
	)
end

function FlightValidator.stop()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(states)
end

return FlightValidator
