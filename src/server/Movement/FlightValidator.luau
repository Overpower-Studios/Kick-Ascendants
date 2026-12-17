--!strict
-- Server-Plausibilitaetspruefung fuer den Flug (T-012). Der Client besitzt die Bewegung (Network Ownership), der Server
-- prueft nur: zu schnell / Teleport / weit ausserhalb der Arena -> nach ViolationsBeforeCorrection Verstoessen in Folge
-- Korrektur auf die letzte gueltige Position. Wer PLAUSIBEL unter die Absturzgrenze faellt, wird ohne Zaehlung und ohne Tod
-- an den Spawn gesetzt. Erst wird gemessen, dann der Absturz gewertet: Eine Probe unter MinHeight, die von der letzten Probe
-- aus ueber dem Budget liegt (oder direkt nach einem Verstoss kommt), ist ein Verstoss (Korrektur auf die Basis, kein Spawn).
--
-- Tempo: Der Server kennt den Bewegungszustand des Clients nicht und prueft zustandsunabhaengig. Der Client klemmt den
-- Gesamtvektor auf Momentum.AbsoluteMaxSpeed (Haken, Schub, Sturz, alle Kombinationen), der Rueckdruck der Arena (T-011) kann
-- das Tempo nie darueber heben (Schwung-Deckel). Maximaltempo = AbsoluteMaxSpeed * SpeedToleranceFactor.
-- Tempo-Modifikator (T-014, SpeedModifiers): Maximaltempo = max(AbsoluteMaxSpeed * Multiplikator, Boden) * SpeedToleranceFactor; der
-- Boden (unskalierte Segel-Sinkrate bzw. Sprung-Abfluggeschwindigkeit) wird nie unterschritten. Beim Senken des Multiplikators
-- gilt SpeedModifier.TransitionTime lang noch der alte Wert (Attribut kommt verzoegert an, der Client baut mit ClampDecay ab).
-- Budget-Modell (statt "Strecke seit letzter gueltiger Probe"): Pro Probe zaehlt die Strecke zur vorigen Probe; in der
-- vergangenen Zeit darf man bis MaxPlausibleSpeed * Zeit zurueckgelegt haben, jedes Mehr wird als Ueberschuss aufsummiert (nie
-- unter 0). Verstoss, sobald der Ueberschuss ReplicationSlack * MaxPlausibleSpeed + ExtraDistancePerInterval uebersteigt.
-- So faengt der Puffer Replikations-Stockungen ab (stehende Probe, dann Aufholen), gibt aber kein Dauer-Plus: Ein Dauer-Tempo
-- ueber dem Maximum waechst den Ueberschuss von Probe zu Probe und fliegt auf.
-- Ohne AutoCatchFall kommt fuer die ABWAERTS-Komponente die freie Fallgeschwindigkeit (Gravity, MaxHeight - MinHeight) dazu.
--
-- Versetzungen (ServerTeleport): Ziel = neue Basis. In der Schonfrist wird nur eine Probe ignoriert, die plausibel vom ALTEN
-- (server-bekannten) Standort stammt: |Probe - alter Standort| <= MaxPlausibleSpeed * (Zeit seit Versetzung) + Ueberschuss-Grenze
-- (der Client hat die Versetzung noch nicht uebernommen). Alles andere wird normal gegen das Ziel geprueft. Ignorierte Proben
-- schieben die Zeitbasis der Messung mit (kein Budget der ganzen Schonfrist). Nach einer Korrektur gibt es keinen alten
-- Standort (er ist nicht als gueltig bekannt): dort wird sofort gegen das Ziel gemessen.
-- Neuer Charakter: Basis = HumanoidRootPart-Position beim Spawn (mit Grenzpruefung), keine ungemessene erste Probe.
--
-- Harte Grenze passend zur Kartenform (alles aus Arenas/Active und ArenaConfig, + HardLimitMargin): Karten mit BoundsRadius als
-- Kreis (Radius, Boden, BoundsRadius), Karten ohne als Rechteck (Bounds, Sicherheitsboden). Fussgaenger auf Boden/Sicherheitsboden
-- liegen nie ausserhalb (Rueckdruck wirkt nur im Flug).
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
local SpeedModifiers = require(script.Parent.SpeedModifiers)

type PlayerState = {
	character: Model?, -- Charakter, fuer den der Zustand gilt
	lastValid: Vector3?, -- Basis/Korrekturziel: letzte gueltige Position (nil = noch keine)
	lastPos: Vector3?, -- letzte gemessene Probe (Streckenbasis)
	lastTime: number, -- os.clock() von lastPos
	excess: number, -- aufsummierter Tempo-Ueberschuss in Studs
	violations: number,
	graceUntil: number, -- os.clock()
	graceStart: number, -- os.clock() der Versetzung
	graceFrom: Vector3?, -- alter Standort vor einer "Teleport"-Versetzung (plausibel von dort stammende Proben werden ignoriert)
	limitMultiplier: number?, -- Tempo-Modifikator (T-014): Multiplikator der geltenden Grenze (Senken verzoegert, Erhoehen sofort); nil = noch nicht gelesen
	observedMultiplier: number, -- zuletzt gesehener Multiplikator (erkennt ein erneutes Senken)
	limitHoldUntil: number, -- os.clock(): bis dahin gilt nach einem Senken noch der alte, hoehere Multiplikator
	characterConnection: RBXScriptConnection?,
}

type Rect = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }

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
local limitRadius: number? = nil -- Kreisgrenze (Karten mit BoundsRadius); in start() aus der Arena abgeleitet
local limitRect: Rect? = nil -- Rechteckgrenze (Karten ohne BoundsRadius); in start() aus der Arena abgeleitet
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
		graceStart = 0,
		graceFrom = nil,
		limitMultiplier = nil,
		observedMultiplier = 1,
		limitHoldUntil = 0,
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

-- Leitet die horizontale harte Grenze der aktiven Arena ab (+ HardLimitMargin).
-- BoundsRadius gesetzt: Kreis um ArenaConfig.Center aus ArenaConfig.Radius, Boden und BoundsRadius (die Bounds-Box ist dort nur
-- das umschliessende Quadrat und zaehlt nicht).
-- Sonst: Rechteck aus Bounds, Sicherheitsboden (zentriert auf die Bounds-Mitte, wie ArenaBuilder) und dem Quadrat der
-- Zylinder-Arena (Rueckdruck-Radius), damit die weiche Randzone nie ausserhalb liegt.
local function computeHorizontalLimit()
	local margin = ArenaConfig.HardLimitMargin
	local layout = ActiveArena
	local safety = layout.SafetyFloor
	local safetyEnabled = safety ~= nil and safety.Enabled
	if layout.BoundsRadius then
		local radius = math.max(ArenaConfig.Radius, layout.BoundsRadius)
		if layout.Floor then
			radius = math.max(radius, layout.Floor.Radius)
		end
		if safety ~= nil and safetyEnabled then
			radius = math.max(radius, Vector2.new(safety.Size.X / 2, safety.Size.Z / 2).Magnitude) -- Halbdiagonale
		end
		limitRadius = radius + margin
		limitRect = nil
		return
	end
	local bounds = layout.Bounds
	local minX, maxX = bounds.Min.X, bounds.Max.X
	local minZ, maxZ = bounds.Min.Z, bounds.Max.Z
	if safety ~= nil and safetyEnabled then
		local centerX = (bounds.Min.X + bounds.Max.X) / 2
		local centerZ = (bounds.Min.Z + bounds.Max.Z) / 2
		minX = math.min(minX, centerX - safety.Size.X / 2)
		maxX = math.max(maxX, centerX + safety.Size.X / 2)
		minZ = math.min(minZ, centerZ - safety.Size.Z / 2)
		maxZ = math.max(maxZ, centerZ + safety.Size.Z / 2)
	end
	minX = math.min(minX, ArenaConfig.Center.X - ArenaConfig.Radius)
	maxX = math.max(maxX, ArenaConfig.Center.X + ArenaConfig.Radius)
	minZ = math.min(minZ, ArenaConfig.Center.Z - ArenaConfig.Radius)
	maxZ = math.max(maxZ, ArenaConfig.Center.Z + ArenaConfig.Radius)
	limitRadius = nil
	limitRect = { MinX = minX - margin, MaxX = maxX + margin, MinZ = minZ - margin, MaxZ = maxZ + margin }
end

-- Freie Fallgeschwindigkeit (Studs/s) vom Dach der Arena bis zur Absturzgrenze; nur relevant ohne AutoCatchFall.
local function freeFallSpeed(): number
	if FlightConfig.States.AutoCatchFall then
		return 0
	end
	local height = math.max(ArenaConfig.MaxHeight - ArenaConfig.MinHeight, 0)
	return math.sqrt(2 * Workspace.Gravity * height)
end

-- Multiplikator, mit dem die Grenze gerade gerechnet wird (Tempo-Modifikator, T-014). Erhoehung gilt sofort. Beim SENKEN gilt
-- SpeedModifier.TransitionTime lang noch der alte, hoehere Wert: Der Client bekommt das Attribut verzoegert (Ping) und baut ein zu
-- hohes Tempo mit SpeedModifier.ClampDecay ab, er soll dafuer nicht korrigiert werden. Senkt der Server erneut, startet die Frist neu.
local function limitMultiplierFor(player: Player, state: PlayerState, now: number): number
	local current = SpeedModifiers.Get(player)
	local held = state.limitMultiplier
	if held == nil or current >= held then
		state.limitMultiplier = current
		state.observedMultiplier = current
		return current
	end
	if current < state.observedMultiplier then
		state.limitHoldUntil = now + FlightConfig.SpeedModifier.TransitionTime
	end
	state.observedMultiplier = current
	if now >= state.limitHoldUntil then
		state.limitMultiplier = current
		return current
	end
	return held
end

-- Hoechste plausible Geschwindigkeit (Studs/s) bei Multiplikator `multiplier`: AbsoluteMaxSpeed x Multiplikator x Toleranz, mindestens
-- aber die UNSKALIERTE Segel-Sinkrate (bleibt beim Modifikator gleich). Kein Sprung-Boden: Das Budget misst die Strecke pro Probe,
-- Sprung-Spitzen zaehlen nicht (bei 0,3: Grenze 56 Studs/s, mittleres Sprungtempo im ersten Intervall ca. 29).
local function maxPlausibleSpeedFor(multiplier: number): number
	local floorSpeed = FlightConfig.Descent.SinkSpeed
	return math.max(FlightConfig.Momentum.AbsoluteMaxSpeed * multiplier, floorSpeed) * validation.SpeedToleranceFactor
end

local function excessLimitFor(maxPlausibleSpeed: number): number
	return maxPlausibleSpeed * validation.ReplicationSlack + validation.ExtraDistancePerInterval
end

local function outOfHardLimit(position: Vector3): string?
	if position.Y > limitHeight then
		return string.format("ausserhalb der harten Arena-Grenze (Hoehe %.0f > %.0f)", position.Y, limitHeight)
	end
	local rect = limitRect
	if rect ~= nil then
		if position.X < rect.MinX or position.X > rect.MaxX or position.Z < rect.MinZ or position.Z > rect.MaxZ then
			return string.format(
				"ausserhalb der harten Arena-Grenze (x %.0f, z %.0f ausserhalb [%.0f..%.0f] x [%.0f..%.0f])",
				position.X,
				position.Z,
				rect.MinX,
				rect.MaxX,
				rect.MinZ,
				rect.MaxZ
			)
		end
		return nil
	end
	local radius = limitRadius
	if radius ~= nil then
		local flat = Vector3.new(position.X - ArenaConfig.Center.X, 0, position.Z - ArenaConfig.Center.Z).Magnitude
		if flat > radius then
			return string.format("ausserhalb der harten Arena-Grenze (Abstand %.0f > %.0f)", flat, radius)
		end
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
	local now = os.clock()
	state.violations = 0
	state.graceUntil = now + validation.SpawnGraceTime -- gegen doppeltes Ausloesen, bis der Client die Versetzung uebernommen hat
	state.graceStart = now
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

-- Neuer Charakter: Zustand zuruecksetzen; Basis = HumanoidRootPart-Position beim Spawn, falls schon da und innerhalb der Grenze
-- (sonst setzt sie checkPlayer bei der ersten Probe, ebenfalls mit Grenzpruefung).
local function resetForCharacter(state: PlayerState, character: Model?, now: number)
	state.character = character
	state.lastValid = nil
	state.lastPos = nil
	state.excess = 0
	state.violations = 0
	state.graceUntil = 0
	state.graceStart = now
	state.graceFrom = nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root ~= nil and root:IsA("BasePart") then
		local position = root.Position
		if isFiniteVector(position) and outOfHardLimit(position) == nil then
			setBase(state, position, now)
		end
	end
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
	local finite = isFiniteVector(position)
	local lastPos = state.lastPos
	local lastValid = state.lastValid
	if lastPos == nil or lastValid == nil then
		-- Noch keine Basis (Root fehlte beim Spawn oder lag ausserhalb der Grenze): jetzt setzen, aber nur mit Grenzpruefung
		local reason = if finite then outOfHardLimit(position) else "ungueltige Position"
		if reason ~= nil then
			warn(string.format("FlightValidator: %s - %s bei neuer Basis, Ruecksetzung an den Spawn", player.Name, reason))
			sendToSpawn(player, character, root, state)
			return
		end
		setBase(state, position, now)
		return
	end

	local maxPlausibleSpeed = maxPlausibleSpeedFor(limitMultiplierFor(player, state, now))
	local excessLimit = excessLimitFor(maxPlausibleSpeed)

	-- Schonfrist: nur eine Probe ignorieren, die plausibel vom alten Standort stammt (Client hat die Versetzung noch nicht
	-- uebernommen). Zeitbasis mitfuehren, damit die erste gemessene Probe nicht das Budget der ganzen Schonfrist bekommt.
	local graceFrom = state.graceFrom
	if finite and graceFrom ~= nil and now < state.graceUntil then
		if (position - graceFrom).Magnitude <= maxPlausibleSpeed * math.max(now - state.graceStart, 0) + excessLimit then
			state.lastTime = now
			return
		end
	end

	-- Erst messen ...
	local wasClean = state.violations == 0
	local reason: string? = nil
	if not finite then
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

	-- ... dann den Absturz werten: nur ein plausibel erreichter (sauber gemessen, kein Verstoss davor) fuehrt zum Spawn.
	if finite and position.Y < ArenaConfig.MinHeight then
		if reason == nil and wasClean then
			handleFellOut(player, character, root, state)
			return
		elseif reason == nil then
			reason = "Absturz nach unplausibler Bewegung"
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

-- Versetzung durch den Server: Ziel = neue Basis (nicht verwerfen!). Schonfrist mit altem Standort nur nach "Teleport"
-- (Spawn, Absturz); nach einer Korrektur ist die alte Position nicht als gueltig bekannt, dort wird sofort gemessen.
local function onTeleported(player: Player, from: Vector3, to: Vector3, reason: ServerTeleport.Reason?)
	local state = getState(player)
	local now = os.clock()
	state.character = player.Character
	setBase(state, to, now)
	state.graceStart = now
	if reason == "Correction" then
		state.graceUntil = 0
		state.graceFrom = nil
	else
		state.graceUntil = now + validation.SpawnGraceTime
		state.graceFrom = from
	end
end

local function watchPlayer(player: Player)
	local state = getState(player)
	if state.characterConnection then
		return
	end
	state.characterConnection = player.CharacterAdded:Connect(function(character: Model)
		local current = getState(player)
		if current.character == character then
			return -- Versetzung (Teleported) war schneller: Basis nicht verwerfen
		end
		resetForCharacter(current, character, os.clock())
	end)
end

local function onHeartbeat(dt: number)
	accumulator += dt
	if accumulator < validation.CheckInterval then
		return
	end
	accumulator -= validation.CheckInterval -- Rest behalten: Proben-Abstand bleibt im Mittel CheckInterval
	if accumulator > validation.CheckInterval then
		accumulator = 0 -- nach einer Lag-Spitze nicht aufstauen
	end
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
	computeHorizontalLimit()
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
