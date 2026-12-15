--!strict
-- Bodengang mit Schwung (T-105): das WAAGRECHTE Tempo am Boden (und in der Luft nach einem normalen Sprung) laeuft ueber
-- die Schwung-Logik statt ueber die Roblox-Laufbewegung. Der Humanoid bleibt fuer Schwerkraft, Springen, Stufen und
-- Bodenkontakt zustaendig.
--
-- Technik: eine eigene LinearVelocity im Modus Plane (Ebene X/Z, Welt). Senkrecht zur Ebene (Y) wirkt keine Kraft, die
-- Vertikale bleibt also frei (Schwerkraft, Sprung, Treppen, Rampen). Zusaetzlich bekommt der Humanoid pro Frame
-- Move(Tempo-Richtung) und WalkSpeed = aktuelles Tempo, damit sein eigener Laufantrieb dasselbe will wie die Constraint
-- und beide nicht gegeneinander arbeiten (Rollen: die Constraint ist massgeblich, der Humanoid liefert Blickrichtung
-- und Lauf-Animation).
--
-- Regeln (alle Werte in FlightConfig.Walk):
--   * Ziel = Eingaberichtung (kamerarelativ, waagrecht) x Walk.Speed x Multiplikator; Rate Walk.Speed / AccelTime bei
--     Eingabe (Anlaufen, Richtungswechsel), Walk.Speed / DecelTime ohne Eingabe. Gilt auch nach einem normalen Sprung.
--   * Kraftgrenze: LinearVelocity.MaxForce = AssemblyMass x Walk.MaxForce (pro Masse). Blockade (Soll laenger als
--     Walk.BlockedTime um > BlockedSpeedGap ueber dem Ist) fuehrt das Soll aufs Ist zurueck. Sitzen/Ragdoll: Constraint aus.
--   * Liegt das Tempo ueber Walk.Speed (Landung, Impulse), sinkt der Betrag mit Walk.OverspeedDecel (oder einer
--     uebergebenen Auslauf-Rate), die Richtung folgt der Eingabe mit der normalen Rate. Am Boden entsteht Tempo nur durch
--     Impulse; es gibt keinen Weg, hier Schwung aufzubauen (Boden ist nicht die Schwung-Buehne).
--   * Eintritt (Enter): der waagrechte Anteil der Ist-Geschwindigkeit bleibt (Landen), der Abwaertsanteil entfaellt
--     (kein Zurueckprallen). Der Eintritt ist ein Impuls (Sprung-Zaehler ignoriert ihn).
--
-- Schnittstelle fuer T-004/T-007 (Boden-Schub/-Haken): ApplyImpulse, SetImpulse, SetSpeedMultiplier (T-014).
-- Aufrufer der Zustandsfunktionen (Enter/Exit/Reset) ist nur MovementState.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightController = require(script.Parent.FlightController)
local FlightInput = require(script.Parent.FlightInput)
local Momentum = require(script.Parent.Momentum)

local ATTACHMENT_NAME = "GroundAttachment"
local VELOCITY_NAME = "GroundLinearVelocity"
-- Numerische Schwellen (keine Balancing-Werte)
local DIRECTION_EPSILON = 1e-3
local SPEED_EPSILON = 1e-3 -- Studs/s; darunter gilt das Tempo als "steht"
local MIN_WALK_SPEED = 0.1 -- Humanoid.WalkSpeed im Stand; > 0, damit der Humanoid sich zur Eingabe drehen kann
local BLOCKED_RELEASE_FACTOR = 0.5 -- Anteil von Walk.BlockedSpeedGap; darunter endet die Blockade (Hysterese)

local GroundMovement = {}

local player = Players.LocalPlayer

local active = false
local root: BasePart? = nil
local humanoid: Humanoid? = nil
local attachment: Attachment? = nil
local linearVelocity: LinearVelocity? = nil
local started = false

-- Waagrechte Soll-Geschwindigkeit (Welt, Y = 0)
local velocity = Vector3.zero
local impulsePending = false -- naechster Schritt ist ein Impuls (Sprung-Zaehler ignoriert ihn)
local override: { velocity: Vector3, expiresAt: number, endRate: number?, fresh: boolean }? = nil
local exitRate: number? = nil -- Auslauf-Rate fuer den Abbau ueber Walk.Speed nach einem Impuls, nil = Walk.OverspeedDecel
local speedMultiplier = 1 -- Tempo-Modifikator (T-014): multipliziert das Ziel Walk.Speed an genau dieser Stelle

local function horizontalVector(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function horizontalUnit(vector: Vector3): Vector3
	local flat = horizontalVector(vector)
	if flat.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return flat.Unit
end

local function isFiniteVector(vector: Vector3): boolean
	local sum = vector.X + vector.Y + vector.Z
	return sum == sum and sum > -math.huge and sum < math.huge
end

-- Bewegt `from` hoechstens um `maxStep` auf `to` zu (nie ein Sprung).
local function moveToward(from: Vector3, to: Vector3, maxStep: number): Vector3
	local delta = to - from
	if delta.Magnitude <= maxStep then
		return to
	end
	return from + delta.Unit * maxStep
end

local function destroyInstances()
	if linearVelocity then
		linearVelocity:Destroy()
		linearVelocity = nil
	end
	if attachment then
		attachment:Destroy()
		attachment = nil
	end
end

-- Legt Attachment + LinearVelocity (Plane) einmal pro Charakter an; bleiben ausgeschaltet ausserhalb von Ground.
local function ensureInstances(newRoot: BasePart)
	if linearVelocity and linearVelocity.Parent == newRoot then
		return
	end
	destroyInstances()
	local newAttachment = Instance.new("Attachment")
	newAttachment.Name = ATTACHMENT_NAME
	newAttachment.Parent = newRoot

	local constraint = Instance.new("LinearVelocity")
	constraint.Name = VELOCITY_NAME
	constraint.Attachment0 = newAttachment
	constraint.RelativeTo = Enum.ActuatorRelativeTo.World
	constraint.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	constraint.PrimaryTangentAxis = Vector3.xAxis
	constraint.SecondaryTangentAxis = Vector3.zAxis
	constraint.PlaneVelocity = Vector2.zero
	constraint.MaxForce = newRoot.AssemblyMass * FlightConfig.Walk.MaxForce -- wird pro Frame nachgefuehrt (Masse aendert sich)
	constraint.Enabled = false
	constraint.Parent = newRoot

	attachment = newAttachment
	linearVelocity = constraint
end

local function writeVelocity()
	local constraint = linearVelocity
	if constraint then
		constraint.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	end
end

-- Kamerarelative, waagrechte Eingaberichtung (Laenge <= 1).
local function inputDirection(): Vector3
	local camera = workspace.CurrentCamera
	if camera == nil then
		return Vector3.zero
	end
	local move = FlightInput.GetMove()
	local forward = horizontalUnit(camera.CFrame.LookVector)
	local right = horizontalUnit(camera.CFrame.RightVector)
	local direction = right * move.X + forward * move.Z
	if direction.Magnitude > 1 then
		direction = direction.Unit
	end
	return direction
end

-- Humanoid-Zustaende, in denen die Boden-Constraint wirken darf (Laufen, Springen, Fallen, Landen). In allen anderen
-- (Sitzen, Ragdoll/Physics, Klettern, Schwimmen, Tod ...) ist sie aus und das Soll folgt dem Ist.
local ALLOWED_STATES: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
}

-- Dreht `direction` hoechstens um `maxAngle` (rad) auf `targetDirection` (beide normiert, waagrecht).
local function rotateToward(direction: Vector3, targetDirection: Vector3, maxAngle: number): Vector3
	local cosine = math.clamp(direction:Dot(targetDirection), -1, 1)
	if math.acos(cosine) <= maxAngle then
		return targetDirection
	end
	local side = targetDirection - direction * cosine
	if side.Magnitude < DIRECTION_EPSILON then
		side = direction:Cross(Vector3.yAxis) -- Gegenrichtung: beliebige, stabile Drehseite
	end
	return (direction * math.cos(maxAngle) + side.Unit * math.sin(maxAngle)).Unit
end

local function actualHorizontal(currentRoot: BasePart): Vector3
	return horizontalVector(currentRoot.AssemblyLinearVelocity)
end

local blockedTime = 0 -- s, die das Soll dauerhaft ueber dem Ist (in Bewegungsrichtung) liegt

local function step(dt: number)
	local currentRoot = root
	local currentHumanoid = humanoid
	local constraint = linearVelocity
	if not active or currentRoot == nil or currentHumanoid == nil or constraint == nil or dt <= 0 then
		return
	end
	if currentHumanoid.Health <= 0 then
		return
	end

	-- Sitzen/Ragdoll/Klettern ...: Constraint aus, Soll folgt dem Ist (keine Fremdsteuerung, kein Sprung beim Zurueckkehren).
	-- Ausnahmen vom Zustandstest: der erste Frame nach Enter (impulsePending; der Humanoid-Zustand wechselt nach SetActive(false)
	-- erst im naechsten Physikschritt, unabhaengig von der Heartbeat-Reihenfolge) und PlatformStanding, solange PlatformStand
	-- schon aus ist (Uebergangsframe nach der Landung).
	local humanoidState = currentHumanoid:GetState()
	local stateOk = impulsePending
		or ALLOWED_STATES[humanoidState] == true
		or (humanoidState == Enum.HumanoidStateType.PlatformStanding and not currentHumanoid.PlatformStand)
	if currentHumanoid.SeatPart ~= nil or not stateOk then
		constraint.Enabled = false
		-- Der Humanoid bekommt weiter die Eingabe (Klettern, Schwimmen brauchen Move/WalkSpeed).
		currentHumanoid.WalkSpeed = FlightConfig.Walk.Speed * speedMultiplier
		currentHumanoid:Move(inputDirection(), false)
		local before = velocity
		velocity = actualHorizontal(currentRoot)
		override = nil
		exitRate = nil
		blockedTime = 0
		impulsePending = false
		FlightController.ReportGroundAccel((velocity - before).Magnitude / dt, true)
		return
	end
	constraint.Enabled = true
	-- Kraftgrenze pro Masse (Walk.MaxForce): die Constraint drueckt nie haerter als noetig gegen Waende/Gegner.
	-- Ein Auslauf mit hoher Rate (Haken: Dash.EndDecel 450 > Walk.MaxForce) braucht mehr Kraft zum BREMSEN, sonst hinkt das Ist dem
	-- Soll hinterher, die Blockade-Erkennung greift und der Auslauf dauert mehrfach so lang. Die Anhebung gilt nur dann: waehrend
	-- eines Auslaufs UND solange das Ist in Bewegungsrichtung mindestens so schnell ist wie das Soll. Liegt das Soll ueber dem Ist
	-- (Gegner, Teil, Wand im Weg), gilt Walk.MaxForce, die Constraint schiebt nie haerter als sonst.
	local forcePerMass = FlightConfig.Walk.MaxForce
	if exitRate ~= nil and velocity.Magnitude > SPEED_EPSILON then
		local along = actualHorizontal(currentRoot):Dot(velocity.Unit)
		if along >= velocity.Magnitude then
			forcePerMass = math.max(forcePerMass, exitRate * FlightConfig.Walk.ExitForceHeadroom)
		end
	end
	constraint.MaxForce = currentRoot.AssemblyMass * forcePerMass

	local config = FlightConfig.Walk
	local walk = config.Speed * speedMultiplier
	local direction = inputDirection()
	local hasInput = direction.Magnitude > DIRECTION_EPSILON
	local previous = velocity
	local isImpulse = impulsePending
	impulsePending = false

	local now = os.clock()
	local current = override
	if current and now >= current.expiresAt then
		-- Impuls-Ende: Abbau ab dem Impuls-Tempo mit der Auslauf-Rate (falls uebergeben)
		override = nil
		exitRate = current.endRate
		current = nil
	end

	if current then
		-- Impuls haelt das Tempo konstant; der Start ist als Impuls gekennzeichnet.
		velocity = current.velocity
		if current.fresh then
			current.fresh = false
			isImpulse = true
		end
		blockedTime = 0
	else
		local speed = velocity.Magnitude
		if speed > walk then
			-- Ueberschuss: Betrag und Richtung getrennt. Betrag sinkt NUR mit OverspeedDecel (oder der Auslauf-Rate eines
			-- Impulses), nie unter Walk.Speed durch diese Regel. Richtung dreht mit der normalen Rate (walk / AccelTime
			-- als Quer-Beschleunigung) zur Eingabe, ohne Eingabe bleibt sie.
			local unit = velocity / speed
			if hasInput then
				unit = rotateToward(unit, direction.Unit, (walk / config.AccelTime) * dt / speed)
			end
			velocity = unit * math.max(walk, speed - (exitRate or config.OverspeedDecel) * dt)
		else
			exitRate = nil
			local rate = if hasInput then walk / config.AccelTime else walk / config.DecelTime
			velocity = moveToward(velocity, direction * walk, rate * dt)
		end
	end
	velocity = horizontalVector(Momentum.ClampAbsolute(velocity))

	-- Impulse (Landung ausgenommen, dort ist Soll = Ist) wirken physisch sofort: die Constraint ist kraftbegrenzt und
	-- koennte einen Sprung im Soll sonst nur langsam nachfahren.
	if isImpulse then
		local actual = currentRoot.AssemblyLinearVelocity
		currentRoot.AssemblyLinearVelocity = Vector3.new(velocity.X, actual.Y, velocity.Z)
		blockedTime = 0
	elseif velocity.Magnitude > SPEED_EPSILON then
		-- Blockade (Wand, Stufe, Gegner): liegt das Ist laengs der Bewegung dauerhaft deutlich unter dem Soll, wird das Soll
		-- auf Ist + BlockedSpeedGap begrenzt, damit man nicht klebt oder hinter dem Hindernis "aufgeladen" davonschiesst.
		local unit = velocity.Unit
		local along = actualHorizontal(currentRoot):Dot(unit)
		local gap = velocity.Magnitude - along
		-- Hysterese: ein (Walk.BlockedTime lang) bestehender Rueckstand loest die Blockade aus; sie haelt, solange die Luecke
		-- ueber dem Freigabe-Anteil bleibt. Das Soll wird dann auf Ist + BlockedSpeedGap begrenzt (nicht auf das Ist), damit
		-- kein Saegezahn entsteht (Soll/WalkSpeed/Animation bleiben ruhig).
		local blocked = blockedTime >= config.BlockedTime
		if gap > config.BlockedSpeedGap or (blocked and gap > config.BlockedSpeedGap * BLOCKED_RELEASE_FACTOR) then
			blockedTime = math.min(blockedTime + dt, config.BlockedTime)
			if blockedTime >= config.BlockedTime then
				local limited = math.max(along, 0) + config.BlockedSpeedGap
				if limited < velocity.Magnitude then
					velocity = unit * limited
					isImpulse = true -- gewollte Begrenzung des Soll, kein Zaehler-Treffer
				end
			end
		else
			blockedTime = 0
		end
	end

	-- Humanoid: Blickrichtung/Lauf-Animation folgen dem Tempo; ohne Tempo der Eingabe.
	local speed = velocity.Magnitude
	local moveDirection = if speed > SPEED_EPSILON then velocity / speed elseif hasInput then direction.Unit else Vector3.zero
	currentHumanoid.WalkSpeed = math.max(speed, MIN_WALK_SPEED)
	currentHumanoid:Move(moveDirection, false)
	writeVelocity()

	FlightController.ReportGroundAccel((velocity - previous).Magnitude / dt, isImpulse)
end

-- Zustandswechsel -> Ground (nur MovementState). Uebernimmt den waagrechten Anteil der Ist-Geschwindigkeit; der
-- Abwaertsanteil bleibt der Physik ueberlassen (kein Zurueckprallen, wir schreiben nur die Ebene). Gibt false ohne
-- Charakter zurueck.
function GroundMovement.Enter(newRoot: BasePart?, newHumanoid: Humanoid?): boolean
	if newRoot == nil or newHumanoid == nil then
		return false
	end
	root = newRoot
	humanoid = newHumanoid
	ensureInstances(newRoot)
	override = nil
	blockedTime = 0
	exitRate = nil
	velocity = horizontalVector(Momentum.ClampAbsolute(horizontalVector(newRoot.AssemblyLinearVelocity)))
	impulsePending = true
	active = true
	writeVelocity()
	local constraint = linearVelocity
	if constraint then
		constraint.MaxForce = newRoot.AssemblyMass * FlightConfig.Walk.MaxForce
		constraint.Enabled = true
	end
	return true
end

-- Zustandswechsel weg von Ground (nur MovementState): Constraint aus, Humanoid wieder auf Standardwerte.
function GroundMovement.Exit()
	active = false
	velocity = Vector3.zero
	override = nil
	blockedTime = 0
	exitRate = nil
	impulsePending = false
	local constraint = linearVelocity
	if constraint then
		constraint.Enabled = false
	end
	local currentHumanoid = humanoid
	if currentHumanoid then
		currentHumanoid.WalkSpeed = FlightConfig.Walk.Speed
	end
end

-- Session-Ende/Neustart (Respawn, Tod): alles zurueck, Instanzen weg.
function GroundMovement.Reset()
	active = false
	velocity = Vector3.zero
	override = nil
	blockedTime = 0
	exitRate = nil
	impulsePending = false
	destroyInstances()
	root = nil
	humanoid = nil
end

function GroundMovement.IsActive(): boolean
	return active
end

-- Aktuelles waagrechtes Soll-Tempo (Welt, Y = 0); Nullvektor ausserhalb von Ground.
function GroundMovement.GetVelocity(): Vector3
	return velocity
end

-- Waagrechter Impuls (Welt): setzt das Tempo sofort (Y wird ignoriert, Gesamtklemme Momentum.AbsoluteMaxSpeed) und
-- kennzeichnet es als Impuls. Danach Abbau ueber Walk.OverspeedDecel bzw. die Rampe. Gibt false ausserhalb von Ground oder
-- bei ungueltigem Wert zurueck.
function GroundMovement.ApplyImpulse(newVelocity: Vector3): boolean
	if not active or not isFiniteVector(newVelocity) then
		return false
	end
	velocity = horizontalVector(Momentum.ClampAbsolute(horizontalVector(newVelocity)))
	override = nil
	blockedTime = 0
	exitRate = nil
	impulsePending = true
	return true
end

-- Waagrechter Impuls mit Dauer (Boden-Schub/-Haken, T-004/T-007): haelt `speed` in `direction` (Welt, Y ignoriert) fuer
-- `duration` s, dann Abbau auf Walk.Speed mit `endRate` (Studs/s^2) bzw. Walk.OverspeedDecel. Ohne Richtung: Richtung des
-- aktuellen Tempos, sonst die Blickrichtung des Charakters. Gibt false ausserhalb von Ground oder bei ungueltigen Werten zurueck.
function GroundMovement.SetImpulse(speed: number, direction: Vector3?, duration: number, endRate: number?): boolean
	local currentRoot = root
	if not active or currentRoot == nil then
		return false
	end
	local validSpeed = speed == speed and speed >= 0 and speed < math.huge
	local validDuration = duration == duration and duration > 0 and duration < math.huge
	local validRate = endRate == nil or (endRate == endRate and endRate > 0 and endRate < math.huge)
	if not (validSpeed and validDuration and validRate) or (direction ~= nil and not isFiniteVector(direction)) then
		return false
	end
	local dir = if direction then horizontalUnit(direction) else Vector3.zero
	if dir == Vector3.zero then
		dir = horizontalUnit(velocity)
	end
	if dir == Vector3.zero then
		dir = horizontalUnit(currentRoot.CFrame.LookVector)
	end
	local clamped = horizontalVector(Momentum.ClampAbsolute(dir * speed))
	override = { velocity = clamped, expiresAt = os.clock() + duration, endRate = endRate, fresh = true }
	exitRate = nil
	return true
end

-- Begrenzt das waagrechte Tempo auf `maxSpeed` (Studs/s) und setzt die Auslauf-Rate fuer den Abbau ueber Walk.Speed (Haken, T-007):
-- Landen waehrend eines Luft-Hakens. Betrag und Richtung des Ist-Tempos bleiben, nur der Betrag sinkt (nie ein Gewinn). Gibt false
-- ausserhalb von Ground oder bei ungueltigen Werten zurueck.
function GroundMovement.LimitSpeed(maxSpeed: number, endRate: number): boolean
	local currentRoot = root
	local valid = maxSpeed == maxSpeed and maxSpeed >= 0 and maxSpeed < math.huge and endRate == endRate and endRate > 0 and endRate < math.huge
	if not active or currentRoot == nil or not valid then
		return false
	end
	if velocity.Magnitude > maxSpeed and velocity.Magnitude > SPEED_EPSILON then
		velocity = velocity.Unit * maxSpeed
		local actual = currentRoot.AssemblyLinearVelocity
		currentRoot.AssemblyLinearVelocity = Vector3.new(velocity.X, actual.Y, velocity.Z)
	end
	exitRate = endRate
	return true
end

-- true, solange ein Impuls mit Dauer (SetImpulse) haelt. Der Haken (T-007) prueft damit, ob sein Stoss noch laeuft (Sitzen, Ragdoll
-- verwerfen den Impuls).
function GroundMovement.IsImpulseActive(): boolean
	return active and override ~= nil
end

-- true, wenn ein Impuls jetzt wirken wuerde (Ground aktiv, Humanoid nicht sitzend/kletternd/ragdoll; gleiche Bedingung wie in
-- step). Nur lesend; fuer Schub (T-004): sonst wuerde ein sofort verworfener Impuls Energie kosten.
function GroundMovement.CanImpulse(): boolean
	local currentHumanoid = humanoid
	if not active or currentHumanoid == nil or currentHumanoid.Health <= 0 or currentHumanoid.SeatPart ~= nil then
		return false
	end
	local humanoidState = currentHumanoid:GetState()
	return impulsePending
		or ALLOWED_STATES[humanoidState] == true
		or (humanoidState == Enum.HumanoidStateType.PlatformStanding and not currentHumanoid.PlatformStand)
end

-- Tempo-Modifikator (T-014): Faktor auf das Ziel Walk.Speed (nicht auf Impulse). Untergrenze SpeedModifier.MinMultiplier.
function GroundMovement.SetSpeedMultiplier(multiplier: number)
	if multiplier ~= multiplier or multiplier == math.huge then
		return
	end
	speedMultiplier = math.max(multiplier, FlightConfig.SpeedModifier.MinMultiplier)
end

-- Einmal starten (MovementState.Start). Die Verbindung lebt so lange wie das Modul; ohne aktiven Zustand tut step() nichts.
function GroundMovement.Start()
	if started then
		return
	end
	started = true
	RunService.Heartbeat:Connect(step)
	player.CharacterRemoving:Connect(GroundMovement.Reset)
end

return GroundMovement
