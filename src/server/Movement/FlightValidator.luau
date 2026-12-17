--!strict
-- Server-Plausibilitaetspruefung fuer den Flug (T-012). Der Client besitzt die Bewegung (Network Ownership), der Server
-- prueft nur: zu schnell / Teleport / weit ausserhalb der Arena -> nach ViolationsBeforeCorrection Verstoessen in Folge
-- Korrektur auf die letzte gueltige Position. Wer unter die Absturzgrenze faellt, wird ohne Zaehlung und ohne Tod an den
-- Spawn gesetzt.
--
-- Tempo: Der Server kennt den Bewegungszustand des Clients nicht und prueft zustandsunabhaengig. Der Client klemmt den
-- Gesamtvektor auf Momentum.AbsoluteMaxSpeed (Haken, Schub, Sturz, alle Kombinationen), der Rueckdruck der Arena (T-011) kann
-- das Tempo nie darueber heben (Schwung-Deckel). Maximaltempo = AbsoluteMaxSpeed * SpeedToleranceFactor.
-- Budget-Modell (statt "Strecke seit letzter gueltiger Probe"): Pro Probe zaehlt die Strecke zur vorigen Probe; in der
-- vergangenen Zeit darf man bis MaxPlausibleSpeed * Zeit zurueckgelegt haben, jedes Mehr wird als Ueberschuss aufsummiert (nie
-- unter 0). Verstoss, sobald der Ueberschuss ReplicationSlack * MaxPlausibleSpeed + ExtraDistancePerInterval uebersteigt.
-- So faengt der Puffer Replikations-Stockungen ab (stehende Probe, dann Aufholen), gibt aber kein Dauer-Plus: Ein Dauer-Tempo
-- ueber dem Maximum waechst den Ueberschuss von Probe zu Probe und fliegt auf.
-- Ohne AutoCatchFall kommt fuer die ABWAERTS-Komponente die freie Fallgeschwindigkeit (Gravity, MaxHeight - MinHeight) dazu.
--
-- Versetzungen (ServerTeleport): Ziel = neue Basis. In der Schonfrist werden nur Proben ignoriert, die naeher am ALTEN Standort
-- als am Ziel liegen (der Client hat die Versetzung noch nicht uebernommen); alles andere wird normal gegen das Ziel geprueft.
-- Neuer Charakter ohne Basis: waehrend der Schonfrist keine Pruefung, danach wird die erste Position (mit Grenzpruefung) Basis.
--
-- Harte Grenze: horizontal um die begehbare Flaeche der aktiven Arena (Radius, Boden, Sicherheitsboden, Bounds) + HardLimitMargin,
-- sonst wuerden Fussgaenger in den Ecken des Sicherheitsbodens als "ausserhalb" gelten (Rueckdruck wirkt nur im Flug).
--
-- Signale: FlightValidator.FellOut(player, position) bei Absturz (Kristall-Modus, GDD F32, T-033).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Shared
local ActiveArena = require(Shared.Data.Arenas.Active)
local ArenaConfig = require(Shared.Data.ArenaConfig)
local FlightConfig = require(Shared.Data.FlightConfig)

local MatchService = require(script.Parent.Parent.Match.MatchService)
local ServerTeleport = require(script.Parent.ServerTeleport)

type PlayerState = {
	character: Model?, -- Charakter, fuer den der Zustand gilt
	lastValid: Vector3?, -- Basis/Korrekturziel: letzte gueltige Position (nil = noch keine)
	lastPos: Vector3?, -- letzte gemessene Probe (Streckenbasis)
	lastTime: number, -- os.clock() von lastPos
	excess: number, -- aufsummierter Tempo-Ueberschuss in Studs
	violations: number,
	graceUntil: number, -- os.clock()
	graceFrom: Vector3?, -- alter Standort vor der Versetzung (noch nicht replizierte Proben dort werden ignoriert)
	characterConnection: RBXScriptConnection?,
}

local FlightValidator = {}

local fellOutEvent = Instance.new("BindableEvent")
-- (player: Player, position: Vector3) - letzte Position beim Erkennen des Absturzes (liegt unter ArenaConfig.MinHeight)
FlightValidator.FellOut = fellOutEvent.Event

local states: { [Player]: PlayerState } = {}
local connections: { RBXScriptConnection } = {}
local started = false
local accumulator = 0

local validation = FlightConfig.Validation
local COORDINATE_LIMIT = validation.CoordinateLimit
local maxPlausibleSpeed = FlightConfig.Momentum.AbsoluteMaxSpeed * validation.SpeedToleranceFactor
local excessLimit = maxPlausibleSpeed * validation.ReplicationSlack + validation.ExtraDistancePerInterval
local limitRadius = ArenaConfig.Radius + ArenaConfig.HardLimitMargin -- wird in start() aus der Arena abgeleitet
local limitHeight = ArenaConfig.MaxHeight + ArenaConfig.HardLimitMargin

local function newState(): PlayerState
	return {
		character = nil,
		lastValid = nil,
		lastPos = nil,
		lastTime = 0,
		excess = 0,
		violations = 0,
		graceUntil = 0,
		graceFrom = nil,
		characterConnection = nil,
	}
end

local function getState(player: Player): PlayerState
	local state = states[player]
	if state == nil then
		state = newState()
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

-- Horizontaler Radius (um ArenaConfig.Center) der begehbaren/bespielbaren Flaeche der aktiven Arena. Eckpunkte von Bounds und
-- Sicherheitsboden zaehlen (Quadrate: Ecke = Halbdiagonale), die Zylinder-Arena (ArenaConfig.Radius) ist die Untergrenze.
local function computeWalkableRadius(): number
	local center = Vector2.new(ArenaConfig.Center.X, ArenaConfig.Center.Z)
	local radius = ArenaConfig.Radius
	local layout = ActiveArena
	if layout.Floor then
		radius = math.max(radius, layout.Floor.Radius)
	end
	if layout.BoundsRadius then
		radius = math.max(radius, layout.BoundsRadius)
	end
	for _, x in { layout.Bounds.Min.X, layout.Bounds.Max.X } do
		for _, z in { layout.Bounds.Min.Z, layout.Bounds.Max.Z } do
			radius = math.max(radius, (Vector2.new(x, z) - center).Magnitude)
		end
	end
	local safety = layout.SafetyFloor
	if safety and safety.Enabled then
		local half = Vector2.new(safety.Size.X / 2, safety.Size.Z / 2).Magnitude -- Halbdiagonale (Boden um Center)
		radius = math.max(radius, half)
	end
	return radius
end

-- Freie Fallgeschwindigkeit (Studs/s) vom Dach der Arena bis zur Absturzgrenze; nur relevant ohne AutoCatchFall.
local function freeFallSpeed(): number
	if FlightConfig.States.AutoCatchFall then
		return 0
	end
	local height = math.max(ArenaConfig.MaxHeight - ArenaConfig.MinHeight, 0)
	return math.sqrt(2 * Workspace.Gravity * height)
end

local function outOfHardLimit(position: Vector3): string?
	local flat = Vector3.new(position.X - ArenaConfig.Center.X, 0, position.Z - ArenaConfig.Center.Z).Magnitude
	if flat > limitRadius or position.Y > limitHeight then
		return string.format(
			"ausserhalb der harten Arena-Grenze (Abstand %.0f > %.0f, Hoehe %.0f > %.0f)",
			flat,
			limitRadius,
			position.Y,
			limitHeight
		)
	end
	return nil
end

-- Setzt Streckenbasis und Zaehler neu (Basis = Position, Ueberschuss 0).
local function setBase(state: PlayerState, position: Vector3, now: number)
	state.lastValid = position
	state.lastPos = position
	state.lastTime = now
	state.excess = 0
	state.violations = 0
end

-- Versetzt den Spieler an den Team-Spawn (MatchService.moveToSpawn laeuft ueber ServerTeleport), sonst auf den Rueckfall.
-- Auch das Ziel eines selbst ausgeloesten Absturzes ist immer der Spawn: kein Teleport-Vorteil.
local function sendToSpawn(player: Player, character: Model, root: BasePart, state: PlayerState)
	state.violations = 0
	state.graceUntil = os.clock() + validation.SpawnGraceTime -- gegen doppeltes Ausloesen, bis der Client die Versetzung uebernommen hat
	state.graceFrom = root.Position
	if player.Team ~= nil then
		MatchService.moveToSpawn(player, character)
		if root.Position.Y >= ArenaConfig.MinHeight then
			return
		end
		-- kein Spawn gefunden (moveToSpawn hat dann nichts versetzt)
	end
	ServerTeleport.teleport(player, CFrame.new(ArenaConfig.FallbackSpawnPosition), "Teleport")
end

-- Absturz: ohne Zaehlung, ohne Tod, ohne Warn-Log.
local function handleFellOut(player: Player, character: Model, root: BasePart, state: PlayerState)
	fellOutEvent:Fire(player, root.Position)
	sendToSpawn(player, character, root, state)
end

local function resetForCharacter(state: PlayerState, character: Model?, now: number)
	state.character = character
	state.lastValid = nil -- neue Basis kommt durch Teleported (Spawn) bzw. nach der Schonfrist
	state.lastPos = nil
	state.excess = 0
	state.violations = 0
	state.graceUntil = now + validation.SpawnGraceTime
	state.graceFrom = nil
end

local function checkPlayer(player: Player, now: number)
	local character = player.Character
	local state = getState(player)
	if character ~= state.character then
		resetForCharacter(state, character, now) -- Fallback, falls CharacterAdded nicht zuvor kam
	end
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if character == nil or humanoid == nil or root == nil or not root:IsA("BasePart") or humanoid.Health <= 0 then
		return
	end

	local position = root.Position
	local inGrace = now < state.graceUntil
	if inGrace then
		if state.lastPos == nil then
			return -- neuer Charakter: Spawn-Versetzung steht noch aus
		end
		local graceFrom = state.graceFrom
		if graceFrom ~= nil and isFiniteVector(position) and (position - graceFrom).Magnitude < (position - state.lastPos).Magnitude then
			return -- Client hat die Versetzung noch nicht uebernommen: alte, noch nicht replizierte Position
		end
	end

	if isFiniteVector(position) and position.Y < ArenaConfig.MinHeight then
		handleFellOut(player, character, root, state)
		return
	end

	local lastPos = state.lastPos
	local lastValid = state.lastValid
	if lastPos == nil or lastValid == nil then
		-- Neue Basis (nach Schonfrist ohne Versetzung): nur mit bestandener Grenzpruefung
		local reason = if isFiniteVector(position) then outOfHardLimit(position) else "ungueltige Position"
		if reason ~= nil then
			warn(string.format("FlightValidator: %s - %s bei neuer Basis, Ruecksetzung an den Spawn", player.Name, reason))
			sendToSpawn(player, character, root, state)
			return
		end
		setBase(state, position, now)
		return
	end

	-- Messung
	local reason: string? = nil
	if not isFiniteVector(position) then
		reason = "ungueltige Position"
	else
		local elapsed = math.max(now - state.lastTime, 0)
		local delta = position - lastPos
		local horizontal = Vector3.new(delta.X, 0, delta.Z).Magnitude
		local vertical = math.abs(delta.Y)
		if delta.Y < 0 then
			vertical = math.max(vertical - freeFallSpeed() * elapsed, 0) -- Fall-Zuschlag nur auf die Abwaertskomponente
		end
		local distance = math.sqrt(horizontal * horizontal + vertical * vertical)
		state.excess = math.max(state.excess + distance - maxPlausibleSpeed * elapsed, 0)
		state.lastPos = position
		state.lastTime = now
		local hardLimit = outOfHardLimit(position)
		if hardLimit ~= nil then
			reason = hardLimit
		elseif state.excess > excessLimit then
			reason = string.format(
				"zu schnell (%.0f Studs in %.2f s = %.0f Studs/s, Ueberschuss %.0f > %.0f)",
				delta.Magnitude,
				elapsed,
				delta.Magnitude / math.max(elapsed, 1e-3),
				state.excess,
				excessLimit
			)
		end
	end

	if reason == nil then
		state.violations = 0
		state.lastValid = position
		return
	end

	state.violations += 1
	warn(string.format("FlightValidator: %s - %s (Verstoss %d/%d)", player.Name, reason, state.violations, validation.ViolationsBeforeCorrection))
	if state.violations >= validation.ViolationsBeforeCorrection then
		-- Teleported (von ServerTeleport) setzt Basis, Zaehler und Schonfrist neu
		ServerTeleport.teleport(player, CFrame.new(lastValid) * root.CFrame.Rotation, "Correction")
	end
end

-- Versetzung durch den Server: Ziel = neue Basis (nicht verwerfen!), Schonfrist nur fuer noch nicht replizierte alte Positionen.
local function onTeleported(player: Player, from: Vector3, to: Vector3)
	local state = getState(player)
	local now = os.clock()
	state.character = player.Character
	setBase(state, to, now)
	state.graceUntil = now + validation.SpawnGraceTime
	state.graceFrom = from
end

local function watchPlayer(player: Player)
	local state = getState(player)
	if state.characterConnection then
		return
	end
	state.characterConnection = player.CharacterAdded:Connect(function(character: Model)
		resetForCharacter(getState(player), character, os.clock())
	end)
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

local function removePlayer(player: Player)
	local state = states[player]
	if state and state.characterConnection then
		state.characterConnection:Disconnect()
	end
	states[player] = nil
end

function FlightValidator.start()
	if started then
		return
	end
	started = true
	assert(
		validation.CheckInterval > 0
			and validation.ViolationsBeforeCorrection >= 1
			and validation.SpawnGraceTime >= 0
			and validation.ReplicationSlack >= 0,
		"FlightValidator: Validation.CheckInterval > 0, ViolationsBeforeCorrection >= 1, SpawnGraceTime >= 0, ReplicationSlack >= 0 erwartet"
	)
	limitRadius = computeWalkableRadius() + ArenaConfig.HardLimitMargin
	table.insert(connections, ServerTeleport.Teleported:Connect(onTeleported))
	table.insert(connections, RunService.Heartbeat:Connect(onHeartbeat))
	table.insert(connections, Players.PlayerAdded:Connect(watchPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(removePlayer))
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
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
	for _, state in states do
		if state.characterConnection then
			state.characterConnection:Disconnect()
		end
	end
	table.clear(states)
end

return FlightValidator
