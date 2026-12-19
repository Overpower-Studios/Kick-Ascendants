--!strict
-- Gleitflug (T-002) mit Schwung-Kern (T-104): LinearVelocity + AlignOrientation am HumanoidRootPart,
-- kamerarelativ, Schweben ohne Eingabe. Laeuft komplett clientseitig (Network Ownership beim Spieler).
-- Server-Pruefung kommt in einem eigenen Task.
--
-- Schwung-Prinzip: currentVelocity wird NIE zurueckgesetzt oder an der Rampe vorbei geschrieben. Jede Aenderung
-- laeuft ueber moveToward() (Rampe mit Maximalrate) oder ist ein als Impuls gekennzeichneter Sprung
-- (SetSpeedOverride-Start, ApplyImpulse). Einzige weitere Schreibstelle: der stetige Arena-Rueckdruck (ArenaBounds, T-011) am Ende von step().
-- Das Debug-Overlay zaehlt nicht gekennzeichnete Spruenge.
-- T-106 (Schwung-Modell, Modul Momentum): Ueber dem Grundtempo laufen Betrag (Ueberschuss) und Richtung getrennt
-- (Kurve, Hoehe <-> Tempo, Verfall); darunter gilt unveraendert die Rampe. Alle Schreibzugriffe laufen in step() zusammen,
-- am Ende klemmt Momentum.ClampAbsolute den Gesamtvektor.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local InputConfig = require(Shared.Data.InputConfig)

local FlightInput = require(script.Parent.FlightInput)
local FlightDebugOverlay = require(script.Parent.FlightDebugOverlay)
local Momentum = require(script.Parent.Momentum)
local ArenaBounds = require(script.Parent.ArenaBounds)

local ATTACHMENT_NAME = "FlightAttachment"
local VELOCITY_NAME = "FlightLinearVelocity"
local ALIGN_NAME = "FlightAlignOrientation"
-- Numerische Schwellen (keine Balancing-Werte)
local DIRECTION_EPSILON = 1e-3
local HIDDEN_SPEED_EPSILON = 1e-3
local OVERRIDE_DIRECTION_SPEED_EPSILON = 1e-3 -- Studs/s; darunter gilt das Tempo als "steht" (Richtung aus Kamera)
local COAST_STATE_SPEED = 0.5 -- Studs/s; ueber diesem Tempo heisst der Zustand ohne Eingabe "Ausgleiten", darunter "Schweben"

local FlightController = {}

-- "Schweben" | "Flug" | "Override" oder ein vom Ziel-Provider gesetzter Name (z. B. "Bodengang", "Segel").
export type State = string

-- Schwung, auf den ein Override-Auslauf zurueckkehrt (T-004 Schub): Ueberschuss ueber Move.BaseSpeed in `direction`.
-- keepRate (Haken, T-007): Der Auslauf behaelt seine eigene Rate auch bei einem Zustandswechsel (RetargetBoostExit) und der Schwung
-- wird dort nicht neu auf die aktuelle Richtung bezogen (er ist schon um Dash.ExcessLoss gemindert und zeigt in die Schwung-Richtung).
type ExitHold = { direction: Vector3, excess: number, keepRate: boolean?, heldSpeed: number? }
-- Optionen fuer das Ende eines Overrides mit gemerktem Schwung (SetSpeedOverride, T-007).
export type EndOptions = { direction: Vector3?, keepRate: boolean?, heldSpeed: number? }

-- Vorgabe eines Zustands-Moduls pro Frame (siehe SetTargetProvider).
export type TargetSpec = {
	target: Vector3, -- Zielgeschwindigkeit (Welt, Studs/s)
	maxRate: number, -- maximale Aenderungsrate der Geschwindigkeit (Studs/s^2), > 0
	facing: Vector3?, -- gewuenschte Blickrichtung (nur horizontale Anteile zaehlen), nil = unveraendert
	state: State?, -- Name fuer Overlay/GetState, nil = Standardname
}
-- inputTarget/inputMaxRate: Ziel und Rate, die die normale Eingabe in diesem Frame ergeben haetten (ohne Provider).
-- So kann ein Zustands-Modul die Eingabe ergaenzen (z. B. Abheb-Sprung als Zusatz) statt sie zu ersetzen.
export type TargetProvider = (dt: number, inputTarget: Vector3, inputMaxRate: number) -> TargetSpec?
export type SessionCallback = (active: boolean, humanoid: Humanoid?, root: BasePart?) -> ()

local player = Players.LocalPlayer

-- Ziel-Provider ueberlebt Respawn (Modul-Ebene); wird von dem Modul gesetzt/geloescht, dem er gehoert.
local targetProvider: TargetProvider? = nil
-- Rueckrufe bei Session-Start/-Ende (Respawn); Modul-Ebene, damit MovementState sie einmal registrieren kann.
local sessionCallbacks: { SessionCallback } = {}

-- Laufzeitzustand des aktuell gesteuerten Charakters (nil = kein Charakter aktiv)
local session: {
	root: BasePart,
	linearVelocity: LinearVelocity,
	align: AlignOrientation,
	attachment: Attachment,
	humanoid: Humanoid,
	active: boolean, -- true = Flug-Constraints laufen (Zustand Flight/Descent), false = Humanoid steuert (Ground)
	label: string, -- Bewegungszustand (Code-ID) fuer das Overlay
	overlay: FlightDebugOverlay.Overlay?,
	currentVelocity: Vector3,
	facing: Vector3, -- horizontale, normierte Blickrichtung
	override: { velocity: Vector3, expiresAt: number, endRate: number?, hold: ExitHold?, fresh: boolean }?,
	exitRate: number?, -- Auslauf-Rate nach einem Override, gilt bis das Eingabe-Ziel erreicht ist
	exitHold: ExitHold?, -- Schwung, auf den der Auslauf zurueckkehrt (T-004); gilt nur, solange exitRate gesetzt ist
	brakeRate: number?, -- Vollbremsung (T-006): Verzoegerungsrate (Studs/s^2) auf Ziel 0, solange gesetzt; nil = keine Bremse
	brakeHeld: number, -- Vollbremsung: gehaltener Schwung (Ueberschuss), nur noch kleiner werdend (min mit dem Ist-Ueberschuss)
	blend: { duration: number, armUntil: number, expiresAt: number?, rate: number?, refTarget: Vector3 }?,
	pendingInstant: { velocity: Vector3, impulse: boolean }?, -- sofortige Aenderung, wird im naechsten step angewandt
	state: State,
	accel: number, -- Studs/s^2, dieser Frame
	peakAccel: number, -- Studs/s^2, Spitze der nicht als Impuls markierten Frames
	jumps: number, -- Frames ueber MaxSmoothAcceleration ohne Impuls-Kennzeichnung
	connections: { RBXScriptConnection },
}? = nil

-- Label des Flug-Zustands (MovementState), nur dort wirkt die Vollbremsung (T-006).
local BRAKE_LABEL = "Flight"
-- Zustaende (Labels), in denen der Arena-Rueckdruck wirkt (T-011); im Bodengang begrenzt die Map-Geometrie.
local PUSHBACK_LABELS: { [string]: boolean } = { Flight = true, Descent = true }

-- Loest die Vollbremsung (T-006). Liegt der Ist-Ueberschuss ueber dem gemerkten Schwung, startet ein Auslauf auf genau diesen Wert
-- (Rate Move.BaseSpeed / Move.AccelTime, Richtung = Ist-Richtung), sonst gilt direkt der Schwung-Modus.
local function releaseBrake(current: typeof(session))
	if current == nil or current.brakeRate == nil then
		return
	end
	current.brakeRate = nil
	local velocity = current.currentVelocity
	local held = math.min(current.brakeHeld, Momentum.GetExcess(velocity))
	if Momentum.GetExcess(velocity) > held and velocity.Magnitude > DIRECTION_EPSILON then
		current.exitRate = FlightConfig.Move.BaseSpeed / FlightConfig.Move.AccelTime
		current.exitHold = { direction = velocity.Unit, excess = held }
	end
	current.brakeHeld = 0
end

local function cleanup()
	local current = session
	if current == nil then
		return
	end
	session = nil
	for _, connection in current.connections do
		connection:Disconnect()
	end
	if current.overlay then
		current.overlay:Destroy()
	end
	current.linearVelocity:Destroy()
	current.align:Destroy()
	current.attachment:Destroy()
	for _, callback in sessionCallbacks do
		task.spawn(callback, false, nil, nil)
	end
end

local function horizontal(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return flat.Unit
end

-- true, wenn die Zahl weder NaN noch unendlich ist.
local function isFinite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function isFiniteVector(vector: Vector3): boolean
	return isFinite(vector.X) and isFinite(vector.Y) and isFinite(vector.Z)
end

-- Bewegt `from` hoechstens um `maxStep` auf `to` zu (Vektor-Rampe, nie ein Sprung).
local function moveToward(from: Vector3, to: Vector3, maxStep: number): Vector3
	local delta = to - from
	if delta.Magnitude <= maxStep then
		return to
	end
	return from + delta.Unit * maxStep
end

-- Zielgeschwindigkeit + gewuenschte Blickrichtung aus Eingabe und Kamera.
local function computeTarget(camera: Camera, move: Vector3): (Vector3, Vector3)
	local cameraLook = camera.CFrame.LookVector
	local forward = cameraLook
	if not FlightConfig.Move.FollowCameraPitch then
		forward = horizontal(cameraLook)
	end
	local right = horizontal(camera.CFrame.RightVector)

	-- Horizontale Eingabe (X/Z) wird auf Laenge <= 1 begrenzt, damit Diagonalen nicht schneller sind.
	local planar = Vector3.new(move.X, 0, move.Z)
	if planar.Magnitude > 1 then
		planar = planar.Unit
	end
	local planarDir = right * planar.X + forward * planar.Z
	local velocity = planarDir * FlightConfig.Move.BaseSpeed + Vector3.yAxis * (move.Y * FlightConfig.Move.VerticalSpeed)

	-- Blickrichtung: horizontale Flugrichtung, sonst horizontale Kamerarichtung.
	local facing = horizontal(planarDir)
	if facing == Vector3.zero then
		facing = horizontal(cameraLook)
	end
	return velocity, facing
end

-- Overlay-Zeilen zum Schwung (T-106): Ueberschuss, Verfallsrate, Hoehe <-> Tempo, Kurvenkosten.
local function momentumText(velocity: Vector3): string
	local stats = Momentum.GetStats()
	return string.format(
		"Ueberschuss: %.1f  Verfall: %.1f/s2\nHoehe->Tempo: %+.1f/s2  Kurve: -%.1f/s (%.0f Grad/s)\n%s",
		Momentum.GetExcess(velocity),
		stats.decay,
		stats.heightRate,
		stats.turnLossRate,
		math.deg(stats.turnRate),
		ArenaBounds.GetDebugText()
	)
end

local function step(dt: number)
	local current = session
	local camera = workspace.CurrentCamera
	if current == nil or camera == nil or dt <= 0 then
		return
	end

	-- Ground: GroundMovement (T-105) steuert das waagrechte Tempo, hier laeuft keine Rampe; nur Overlay aktualisieren
	-- (accel kommt von GroundMovement ueber ReportGroundAccel).
	if not current.active then
		current.state = current.label
		if current.overlay then
			local actual = current.root.AssemblyLinearVelocity
			current.overlay:Update(
				actual.Magnitude,
				current.root.Position.Y,
				current.state,
				current.label,
				current.accel,
				current.peakAccel,
				current.jumps
			)
		end
		return
	end

	local previous = current.currentVelocity
	local now = os.clock()
	local isImpulse = false
	if current.exitRate == nil then
		current.exitHold = nil -- Auslauf beendet oder abgebrochen: der gemerkte Schwung gilt nicht mehr
	end

	-- Sofortige Aenderungen (ApplyImpulse / Debug-Sprung) vor der Rampe anwenden.
	local pending = current.pendingInstant
	if pending then
		current.pendingInstant = nil
		current.currentVelocity = pending.velocity
		isImpulse = pending.impulse
	end

	local move = FlightInput.GetMove()
	local target, facing = computeTarget(camera, move)
	local hasInput = target ~= Vector3.zero
	local planarInput = move.X ~= 0 or move.Z ~= 0
	local state: State = if hasInput
		then "Flug"
		elseif current.currentVelocity.Magnitude > COAST_STATE_SPEED then "Ausgleiten"
		else "Schweben"
	-- Rampe: Beschleunigen in AccelTime auf Grundtempo, Abbremsen ohne Eingabe in DecelTime. Diese (T-002-)Raten gehen
	-- an Zustands-Module (Provider); das Ausgleiten ohne Eingabe (Move.CoastDecel, T-106) gilt nur ohne Provider.
	local accelRate = FlightConfig.Move.BaseSpeed / FlightConfig.Move.AccelTime
	local maxRate = if hasInput then accelRate else FlightConfig.Move.BaseSpeed / FlightConfig.Move.DecelTime
	local inputTarget, inputMaxRate = target, maxRate
	local providerActive = false
	Momentum.ResetStats()

	-- Zustands-Modul (Bodengang, Segelabstieg, ...) darf Ziel, Rate und Blickrichtung vorgeben.
	-- Ein Fehler im Provider wird einmal gemeldet und der Provider entfernt (sonst Error in jedem Frame).
	local provider = targetProvider
	if provider then
		local ok, spec = pcall(provider, dt, inputTarget, inputMaxRate)
		if not ok then
			warn("FlightController: Ziel-Provider hat einen Fehler geworfen und wurde entfernt: " .. tostring(spec))
			targetProvider = nil
		elseif spec and isFiniteVector(spec.target) and isFinite(spec.maxRate) and spec.maxRate > 0 then
			providerActive = true
			target = spec.target
			maxRate = spec.maxRate
			if spec.facing then
				facing = horizontal(spec.facing)
			end
			if spec.state then
				state = spec.state
			end
		end
	end

	-- Vollbremsung (T-006): stetige Verzoegerung auf 0 mit brakeRate. Sie gewinnt gegen Eingabe, Hop, Zustands-Ziel und jeden
	-- Override/Auslauf/Blend: ein laufender Schub oder Auslauf wird hier abgebrochen (der Abbau startet beim aktuellen Tempo,
	-- kein Tempo-Sprung). Der gemerkte Schwung (brakeHeld) geht dabei NICHT verloren, er schrumpft nur mit dem Ist-Ueberschuss;
	-- beim Loesen laeuft ein Auslauf darauf zu (releaseBrake). Wirkt nur im Zustand-Label "Flight": in jedem anderen Zustand
	-- (Segelabstieg, Boden) wird sie hier verworfen, auch wenn der Aufrufer sie noch gesetzt laesst.
	local brakeRate = current.brakeRate
	if brakeRate and current.label ~= BRAKE_LABEL then
		current.brakeRate = nil
		brakeRate = nil
	end
	if brakeRate then
		current.brakeHeld = math.min(current.brakeHeld, Momentum.GetExcess(current.currentVelocity))
		current.override = nil
		current.exitRate = nil
		current.exitHold = nil
		current.blend = nil
		providerActive = true -- kein Schwung-Modus: gleiche Rampe fuer Ueberschuss und Grundtempo
		target = Vector3.zero
		maxRate = brakeRate
		state = "Bremse"
	end

	local override = current.override
	if override and now >= override.expiresAt then
		-- Override-Ende: weiche Rampe ab dem Override-Tempo, optional mit eigener Auslauf-Rate.
		current.override = nil
		current.exitRate = override.endRate
		current.exitHold = override.hold
		override = nil
	end

	-- Ein nie gestarteter Blend verfaellt `duration` nach dem Aufruf, auch waehrend eines Overrides.
	local blend = current.blend
	if blend and blend.expiresAt == nil and now >= blend.armUntil then
		current.blend = nil
		blend = nil
	end

	-- Ausgleiten ohne waagrechte Eingabe (T-125): der in diesem Frame angewandte waagrechte Tempoverlust (Rate * dt) wird von
	-- ArenaBounds dem Rueckdruck gutgeschrieben. 0 bei Override, Provider, Auslauf, Schub-Eingabe und in Frames mit sofortiger
	-- Aenderung (ApplyImpulse, Debug-Impuls/-Sprung, Kehre): diese werden wie in T-011 nur begrenzt.
	local coastLoss = Vector3.zero
	if override then
		-- Override setzt das Tempo sofort; der Start ist ein Impuls, danach bleibt das Tempo konstant.
		-- Ein wartender Blend startet erst nach dem Override (falls er bis dahin nicht verfallen ist).
		current.currentVelocity = override.velocity
		if override.fresh then
			override.fresh = false
			isImpulse = true
		end
		state = "Override"
	else
		if blend then
			local distance = (target - current.currentVelocity).Magnitude
			if blend.expiresAt == nil then
				-- Scharfstellen: erst bei merklichem Abstand zum Ziel (sonst winzige Rate, die den Spieler festhaelt).
				if distance > FlightConfig.Blend.ArmThreshold then
					blend.rate = distance / blend.duration
					blend.expiresAt = now + blend.duration
					blend.refTarget = target
				end
			elseif now >= blend.expiresAt then
				current.blend = nil
				blend = nil
			elseif (target - blend.refTarget).Magnitude > FlightConfig.Blend.RetargetThreshold then
				-- Ziel hat sich deutlich geaendert (Loslassen, Zustandswechsel): Rate nur ERHOEHEN, Ende bleibt
				-- unveraendert (spaetestens `duration` nach dem Scharfstellen). Obergrenze der neuen Rate ist
				-- Abstand / duration (<= ca. 2 * Hoechsttempo / duration, bei duration >= 0,4 s unter 600).
				blend.rate = math.max(blend.rate or 0, distance / blend.duration)
				blend.refTarget = target
			end
		end

		-- Schwung-Modus (T-106): kein Zustands-Modul gibt das Ziel vor und keine Auslauf-Rate laeuft.
		local exitRate = current.exitRate
		local momentumMode = not providerActive and exitRate == nil
		local velocity = current.currentVelocity
		local blendArmed = blend ~= nil and blend.rate ~= nil
		-- Tatsaechliche Sinkgeschwindigkeit (Physik des letzten Frames): Hoehe -> Tempo gibt es nur fuer echten Hoehenverlust.
		local actualDown = math.max(-current.root.AssemblyLinearVelocity.Y, 0)
		if momentumMode and hasInput and not planarInput and not blendArmed then
			-- Nur Leertaste/Strg (auch mit Ueberschuss): Flugrichtung bleibt, nur die Vertikale folgt der Eingabe, waagrecht
			-- gleitet man aus (CoastDecel). Das Tempo darf dabei nicht ueber max(Tempo davor, Grundtempo) steigen: kein
			-- Schwung durch Sinken mit Strg, kein Kurven-/Richtungseffekt.
			local flat = moveToward(Vector3.new(velocity.X, 0, velocity.Z), Vector3.zero, FlightConfig.Move.CoastDecel * dt)
			local y = velocity.Y + math.clamp(target.Y - velocity.Y, -accelRate * dt, accelRate * dt)
			local result = Vector3.new(flat.X, y, flat.Z)
			local ceiling = math.max(velocity.Magnitude, FlightConfig.Move.BaseSpeed)
			if result.Magnitude > ceiling then
				result = result.Unit * ceiling
			end
			current.currentVelocity = result
		elseif momentumMode and Momentum.HasExcess(velocity) then
			-- Ueber dem Grundtempo: Betrag und Richtung getrennt (Kurve, Bremsen, Hoehe <-> Tempo, Verfall); Rampe und Blend ruhen.
			local targetDirection = if hasInput then target.Unit else Vector3.zero
			current.currentVelocity = Momentum.StepExcess(velocity, targetDirection, hasInput, dt, actualDown)
		else
			-- Vorrang der Rate: Auslauf-Rate (exitRate) > laufender Blend > Provider-/Standard-Rate. Im Schwung-Modus ist
			-- die Standard-Rate ohne Eingabe CoastDecel (Ausgleiten, F29).
			local rate = maxRate
			if momentumMode and not hasInput then
				rate = FlightConfig.Move.CoastDecel
			end
			if exitRate then
				rate = exitRate
			elseif blend and blend.rate then
				rate = blend.rate
			end

			-- Im Schwung-Modus ist das Rampenziel hoechstens das Grundtempo (W + Leertaste = 60, kein Saegezahn ueber 60).
			-- Auslauf eines Overrides mit gemerktem Schwung (T-004 Schub): Ziel ist der gemerkte Schwung in der Override-Richtung
			-- (Grundtempo + Ueberschuss) statt des Eingabeziels; danach uebernimmt das Schwung-Modell. Nicht bei Zustands-Ziel.
			local hold = if exitRate then current.exitHold else nil
			local rampTarget = target
			if hold and hold.excess > 0 and not providerActive then
				rampTarget = hold.direction * (FlightConfig.Move.BaseSpeed + hold.excess)
			elseif (momentumMode or (hold ~= nil and not providerActive)) and target.Magnitude > FlightConfig.Move.BaseSpeed then
				-- Auch im Schub-Auslauf mit gemerktem Schwung 0: Eingabeziel auf Grundtempo klemmen (W + Leertaste waeren sonst bis ca. 105).
				rampTarget = target.Unit * FlightConfig.Move.BaseSpeed
			end
			current.currentVelocity = moveToward(velocity, rampTarget, rate * dt)
			if exitRate and current.currentVelocity == rampTarget then
				current.exitRate = nil
			end
			-- Hoehe -> Tempo nur bei aktiver Vorwaerts-/Seiten-/Rueckwaerts-Eingabe (ohne Eingabe bremst das Ausgleiten immer).
			if momentumMode and planarInput then
				current.currentVelocity = Momentum.ApplyHeightGain(current.currentVelocity, dt, actualDown)
			end
		end
		if momentumMode and not planarInput and pending == nil then
			-- Ausgleit-Verlust als Vektor (vorher minus nachher). Ohne jede Eingabe der ganze Verlust (oben wirkt der Rueckdruck
			-- senkrecht); bei Leertaste/Strg allein nur der waagrechte (Y = 0), damit der Rueckdruck die Steig-Eingabe nicht bremst.
			-- ArenaBounds projiziert ihn auf die Rueckdruckrichtung: reine Richtungsaenderungen geben keine Gutschrift (R3-K1/K2).
			local loss = velocity - current.currentVelocity
			coastLoss = if hasInput then Vector3.new(loss.X, 0, loss.Z) else loss
		end
	end

	-- Arena-Rueckdruck (T-011): als letzter Schreibzugriff vor der Klemme, damit Rampe, Schwung-Modell, Auslauf, Provider und
	-- Override ihn nicht zurueckholen. Ein laufender Override setzt sein Tempo jeden Frame neu: der Rueckdruck wird deshalb
	-- auch in override.velocity eingetragen (sonst wirkte er nur einen Frame lang). Die Impuls-Frames (Override-Start,
	-- ApplyImpulse) werden ebenfalls begrenzt, der Frame selbst bleibt als Impuls gekennzeichnet.
	if PUSHBACK_LABELS[current.label] then
		current.currentVelocity = ArenaBounds.Apply(current.root.Position, current.currentVelocity, previous, dt, coastLoss)
		if override then
			override.velocity = current.currentVelocity
		end
	end

	-- Absolute Klemme fuer den Gesamtvektor (inkl. Override, Impulse, Zustands-Ziele); einzige Quelle fuer T-012.
	current.currentVelocity = Momentum.ClampAbsolute(current.currentVelocity)

	-- Sprung-Zaehler (Debug): Soll-Aenderungsrate dieses Frames, nicht gekennzeichnete Ueberschreitungen zaehlen.
	local accel = (current.currentVelocity - previous).Magnitude / dt
	current.accel = accel
	if not isImpulse then
		current.peakAccel = math.max(current.peakAccel, accel)
		if accel > FlightConfig.Debug.MaxSmoothAcceleration then
			current.jumps += 1
		end
	end

	current.state = state
	current.linearVelocity.VectorVelocity = current.currentVelocity

	if facing ~= Vector3.zero then
		current.facing = facing
		current.align.CFrame = CFrame.lookAt(Vector3.zero, facing)
	end

	if current.overlay then
		local actual = current.root.AssemblyLinearVelocity
		current.overlay:Update(actual.Magnitude, current.root.Position.Y, state, current.label, accel, current.peakAccel, current.jumps, momentumText(current.currentVelocity))
	end
end

local function setup(character: Model)
	cleanup()

	local timeout = FlightConfig.Setup.CharacterWaitTimeout
	local humanoid = character:WaitForChild("Humanoid", timeout) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", timeout) :: BasePart?
	-- Ersetzter oder entfernter Charakter (schneller Respawn): still abbrechen.
	if player.Character ~= character or not character:IsDescendantOf(workspace) then
		return
	end
	if humanoid == nil or root == nil then
		warn("FlightController: Charakter nach bis zu " .. timeout * 2 .. " s unvollstaendig (Humanoid/HumanoidRootPart fehlt), kein Flug")
		return
	end

	-- Overlay vor dem Anlegen der Instanzen erzeugen (kann auf PlayerGui warten); danach Charakter erneut pruefen.
	local overlay = FlightDebugOverlay.new()
	if player.Character ~= character or not character:IsDescendantOf(workspace) then
		if overlay then
			overlay:Destroy()
		end
		return
	end
	-- Waehrend der Wartezeit kann ein ueberlappendes setup() eine Session angelegt haben.
	cleanup()

	-- Constraints werden einmal angelegt und bleiben deaktiviert (Ground); SetActive schaltet sie je Zustand um.
	-- Im Flug schaltet PlatformStand die Humanoid-Bewegung und das Aufrichten ab (kein Laufen, kein Springen,
	-- kein Bodenkontakt-Zustand); die Gravitation wird vom LinearVelocity (hohe MaxForce, Soll 0 im Schweben)
	-- kompensiert. Das Character-Rig bleibt dabei intakt.

	local attachment = Instance.new("Attachment")
	attachment.Name = ATTACHMENT_NAME
	attachment.Parent = root

	local linearVelocity = Instance.new("LinearVelocity")
	linearVelocity.Name = VELOCITY_NAME
	linearVelocity.Attachment0 = attachment
	linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVelocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	linearVelocity.MaxForce = FlightConfig.Physics.LinearMaxForce
	linearVelocity.VectorVelocity = Vector3.zero
	linearVelocity.Enabled = false
	linearVelocity.Parent = root

	local initialFacing = horizontal(root.CFrame.LookVector)
	if initialFacing == Vector3.zero then
		initialFacing = -Vector3.zAxis
	end

	local align = Instance.new("AlignOrientation")
	align.Name = ALIGN_NAME
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.RigidityEnabled = false
	align.MaxTorque = FlightConfig.Physics.AlignMaxTorque
	align.Responsiveness = FlightConfig.Physics.AlignResponsiveness
	align.CFrame = CFrame.lookAt(Vector3.zero, initialFacing)
	align.Enabled = false
	align.Parent = root

	local connections: { RBXScriptConnection } = {}
	session = {
		root = root,
		linearVelocity = linearVelocity,
		align = align,
		attachment = attachment,
		humanoid = humanoid,
		active = false,
		label = "Ground",
		overlay = overlay,
		currentVelocity = Vector3.zero,
		facing = initialFacing,
		override = nil,
		exitRate = nil,
		exitHold = nil,
		brakeRate = nil,
		brakeHeld = 0,
		blend = nil,
		pendingInstant = nil,
		accel = 0,
		peakAccel = 0,
		jumps = 0,
		state = "Schweben",
		connections = connections,
	}

	table.insert(connections, RunService.Heartbeat:Connect(step))
	table.insert(connections, humanoid.Died:Connect(cleanup))
	-- Debug: Sprung-Zaehler per Taste zuruecksetzen (nur mit Overlay, ohne Chat-/GUI-Fokus).
	if FlightConfig.Debug.ShowOverlay then
		table.insert(
			connections,
			UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
				if gameProcessed or input.KeyCode ~= InputConfig.Debug.ResetJumpCounter then
					return
				end
				local active = session
				if active then
					active.jumps = 0
					active.peakAccel = 0
				end
			end)
		)
	end
	table.insert(
		connections,
		character.AncestryChanged:Connect(function()
			if not character:IsDescendantOf(workspace) then
				cleanup()
			end
		end)
	)

	-- Session steht: MovementState setzt den Start-Zustand.
	for _, callback in sessionCallbacks do
		task.spawn(callback, true, humanoid, root)
	end
end

-- ---------------------------------------------------------------------------
-- Oeffentliche Schnittstelle fuer Folge-Tasks
-- ---------------------------------------------------------------------------

-- SetSpeedOverride(speed, duration, direction?, endRate?) ueberschreibt das Flugtempo fuer `duration` Sekunden.
-- Der Start ist ein Impuls (Tempo gilt sofort, kein Sprung-Zaehler-Treffer) in `direction` (Welt). Ohne Richtung:
-- Richtung von currentVelocity (3D), wenn das Tempo > Epsilon, sonst Kamera-Blickrichtung (3D).
-- Danach laeuft die Rampe vom Override-Tempo zum Eingabeziel (weich); mit `endRate` (Studs/s^2) mit dieser eigenen
-- Auslauf-Rate, bis das Ziel erreicht ist (Haken: FlightConfig.Dash.EndDecel, T-007).
-- speed = 0 ist KEINE sanfte Vollbremsung: es setzt das Tempo hart auf 0 (als Impuls markiert). Die Bremse
-- kommt ueber FlightController.SetBrake (T-006).
-- `endExcess` (nur mit `endRate`, T-004 Schub): gemerkter Ueberschuss (Studs/s ueber Move.BaseSpeed, >= 0). Statt auf das
-- Eingabeziel laeuft der Auslauf dann mit endRate auf Move.BaseSpeed + endExcess in der Override-Richtung und geht danach ins
-- Schwung-Modell ueber ("kehrt zum gespeicherten Schwung zurueck, nie darueber"). Bei endExcess = 0 gilt wie ohne den
-- Parameter das Eingabeziel. Zustands-Ziele (Segelabstieg) haben Vorrang; dort gilt endExcess nicht.
-- K5-VERTRAG (T-106): Ohne `endRate` laeuft ein Override ueber das Ueberschuss-Regime aus (110 -> 85 in 1 s, danach bis zu
-- 5 s Schwung bis 60). Manoever, die keinen Schwung aufbauen duerfen (Schub, Haken), MUESSEN `endRate` uebergeben.
-- `endOptions` (nur mit `endExcess`, T-007 Haken): `direction` = Richtung des gemerkten Schwungs fuer den Auslauf (Standard: die
-- Override-Richtung; der Haken kehrt so in die vorherige Schwung-Richtung zurueck, nicht in die Haken-Richtung); `keepRate` = der
-- Auslauf behaelt `endRate` auch bei einem Zustandswechsel, und der Segelabstieg deckelt waehrenddessen sein Sturz-Ziel auf den
-- gehaltenen Schwung (GetDashHeldSpeed); `heldSpeed` = Tempo (Studs/s) ohne Haken fuer diesen Deckel (Standard: Grundtempo + endExcess).
-- Ein neuer Aufruf ersetzt einen laufenden Override. Gibt false zurueck, wenn kein Charakter aktiv ist oder ein
-- Argument ungueltig ist (NaN/unendlich, speed < 0, duration <= 0, endRate <= 0, endExcess < 0, ohne endRate oder endOptions ohne endExcess).
function FlightController.SetSpeedOverride(
	speed: number,
	duration: number,
	direction: Vector3?,
	endRate: number?,
	endExcess: number?,
	endOptions: EndOptions?
): boolean
	local current = session
	if current == nil or not current.active then
		return false
	end
	if not (isFinite(speed) and speed >= 0 and isFinite(duration) and duration > 0) then
		return false
	end
	if endRate ~= nil and not (isFinite(endRate) and endRate > 0) then
		return false
	end
	if direction ~= nil and not isFiniteVector(direction) then
		return false
	end
	if endExcess ~= nil and not (endRate ~= nil and isFinite(endExcess) and endExcess >= 0) then
		return false
	end

	if endOptions ~= nil then
		local optionDirection = endOptions.direction
		local optionSpeed = endOptions.heldSpeed
		if
			endExcess == nil
			or (optionDirection ~= nil and not isFiniteVector(optionDirection))
			or (optionSpeed ~= nil and not (isFinite(optionSpeed) and optionSpeed >= 0))
		then
			return false
		end
	end

	local dir: Vector3
	if direction and direction.Magnitude > DIRECTION_EPSILON then
		dir = direction.Unit
	elseif current.currentVelocity.Magnitude > OVERRIDE_DIRECTION_SPEED_EPSILON then
		dir = current.currentVelocity.Unit
	else
		local camera = workspace.CurrentCamera
		dir = if camera then camera.CFrame.LookVector else current.facing
	end
	local holdDirection = dir
	if endOptions ~= nil and endOptions.direction ~= nil and endOptions.direction.Magnitude > DIRECTION_EPSILON then
		holdDirection = endOptions.direction.Unit
	end
	local hold: ExitHold? = if endExcess ~= nil
		then {
			direction = holdDirection,
			excess = endExcess,
			keepRate = endOptions ~= nil and endOptions.keepRate == true,
			heldSpeed = if endOptions ~= nil then endOptions.heldSpeed else nil,
		}
		else nil
	current.override = { velocity = dir * speed, expiresAt = os.clock() + duration, endRate = endRate, hold = hold, fresh = true }
	current.exitRate = nil
	return true
end

-- Hebt einen laufenden Tempo-Override vorzeitig auf (weiche Rampe ab dem aktuellen Tempo) und loescht eine
-- noch laufende Auslauf-Rate. Ausnahme (T-004): Ein Override MIT gemerktem Schwung (endExcess, Schub) wird nicht abgeschnitten,
-- sondern laeuft mit seiner endRate stetig auf den gespeicherten Schwung aus (RetargetBoostExit stellt die Rate fuer den
-- neuen Zustand ein); sonst wuerde das Schub-Tempo als Ueberschuss in den neuen Zustand uebernommen.
function FlightController.ClearSpeedOverride()
	local current = session
	if current == nil then
		return
	end
	local override = current.override
	current.override = nil
	if override and override.hold and override.endRate then
		current.exitRate = override.endRate
		current.exitHold = override.hold
	else
		current.exitRate = nil
		current.exitHold = nil
	end
end

-- Zustandswechsel waehrend eines Schubs oder seines Auslaufs (T-004): wandelt den laufenden Schub-Override in einen stetigen
-- Auslauf auf den gespeicherten Schwung um bzw. stellt einen laufenden Schub-Auslauf auf `endRate` (Schub-Rate des NEUEN
-- Zustands). So haengt das Verhalten nicht davon ab, ob man kurz vor oder nach dem Stoss-Ende wechselt. Gibt false zurueck, wenn
-- weder ein Schub-Override noch ein Schub-Auslauf laeuft (oder keine Flug-Session / ungueltige Rate).
function FlightController.RetargetBoostExit(endRate: number): boolean
	local current = session
	if current == nil or not current.active or not (isFinite(endRate) and endRate > 0) then
		return false
	end
	-- Richtung und Kurvenkosten: Der Auslauf zielt auf die AKTUELLE Flugrichtung; wich sie von der Richtung des gemerkten
	-- Schwungs ab, kostet das Ueberschuss wie eine Kurve (Momentum.TurnExcessLossPerRad), nicht mehr gratis alte Richtung.
	local function retarget(hold: ExitHold): ExitHold
		local velocity = current.currentVelocity
		-- Haken (keepRate): Der Schwung zeigt schon in die Schwung-Richtung und ist gemindert; die Haken-Richtung zaehlt nicht.
		if hold.keepRate or hold.excess <= 0 or velocity.Magnitude < DIRECTION_EPSILON then
			return hold
		end
		local direction = velocity.Unit
		local angle = math.acos(math.clamp(direction:Dot(hold.direction), -1, 1))
		return { direction = direction, excess = hold.excess * math.exp(-FlightConfig.Momentum.TurnExcessLossPerRad * angle) }
	end
	local override = current.override
	if override and override.hold then
		current.override = nil
		current.exitHold = retarget(override.hold)
		current.exitRate = if override.hold.keepRate then override.endRate or endRate else endRate
		return true
	end
	local exitHold = current.exitHold
	if current.exitRate ~= nil and exitHold ~= nil then
		current.exitHold = retarget(exitHold)
		if not exitHold.keepRate then
			current.exitRate = endRate
		end
		return true
	end
	return false
end

-- Startet einen Schub-Auslauf OHNE Schub-Override (T-004): Wechsel vom Boden in Flug/Segelabstieg waehrend des Boden-Schubs oder
-- seines Abbaus, bzw. nach einer Landung aus einem Schub. Das uebernommene waagrechte Ist-Tempo enthaelt dann noch Schub-Anteil;
-- er laeuft mit `endRate` (Schub-Rate des Zielzustands) stetig auf `excess` (gespeicherter Ueberschuss ueber Move.BaseSpeed,
-- >= 0) in Richtung des aktuellen waagrechten Tempos aus. Aufruf unmittelbar nach SetActive(true, ...). Nur bei laufender
-- Flug-Session; false sonst oder bei ungueltigen Werten.
function FlightController.StartBoostExit(endRate: number, excess: number): boolean
	local current = session
	if
		current == nil
		or not current.active
		or not (isFinite(endRate) and endRate > 0 and isFinite(excess) and excess >= 0)
	then
		return false
	end
	local pending = current.pendingInstant
	local velocity = if pending then pending.velocity else current.currentVelocity
	local direction = horizontal(velocity)
	if direction == Vector3.zero then
		direction = current.facing
	end
	current.exitHold = { direction = direction, excess = excess }
	current.exitRate = endRate
	return true
end

-- Gehaltener Schwung (T-004 Schub): Ueberschuss (Studs/s ueber Move.BaseSpeed) und Richtung, OHNE den Schub-Anteil eines
-- laufenden oder auslaufenden Overrides mit endExcess (sonst wuerde Schub-Spammen Schwung aufbauen). Sonst der Ueberschuss
-- des aktuellen (bzw. wartenden Impuls-)Tempos. (0, Nullvektor) ohne aktive Flug-Session.
function FlightController.GetHeldMomentum(): (number, Vector3)
	local current = session
	if current == nil or not current.active then
		return 0, Vector3.zero
	end
	local override = current.override
	if override and override.hold then
		return override.hold.excess, override.hold.direction
	end
	local exitHold = if current.exitRate then current.exitHold else nil
	if exitHold then
		return exitHold.excess, exitHold.direction
	end
	local pending = current.pendingInstant
	local velocity = if pending then pending.velocity else current.currentVelocity
	local direction = if velocity.Magnitude > DIRECTION_EPSILON then velocity.Unit else Vector3.zero
	return Momentum.GetExcess(velocity), direction
end

-- true, solange ein Tempo-Override laeuft (Schub, Haken, Debug). Ohne Charakter false. Der Haken (T-007) prueft damit, ob sein Stoss
-- noch laeuft (Kehre, Schub oder Bremse koennen ihn vorzeitig beenden).
function FlightController.IsSpeedOverrideActive(): boolean
	return session ~= nil and session.override ~= nil
end

-- Haken (T-007): Solange ein Haken-Override oder sein Auslauf (keepRate) laeuft, das Tempo, das ohne den Haken galt:
-- Move.BaseSpeed + gehaltener Schwung. Sonst nil. Der Segelabstieg deckelt damit sein Sturz-Ziel (sonst waere das Haken-Tempo im
-- Sturzflug der Ausgangswert fuer Momentum.DiveSpeed und der Haken wuerde Sturz-Tempo erzeugen).
function FlightController.GetDashHeldSpeed(): number?
	local current = session
	if current == nil then
		return nil
	end
	local override = current.override
	local hold = if override then override.hold elseif current.exitRate ~= nil then current.exitHold else nil
	if hold and hold.keepRate then
		return hold.heldSpeed or (FlightConfig.Move.BaseSpeed + hold.excess)
	end
	return nil
end

-- Normierte Richtung der aktuellen Bewegungseingabe (kamerarelativ, 3D wie im Flug); Nullvektor ohne Eingabe.
function FlightController.GetInputDirection(): Vector3
	local camera = workspace.CurrentCamera
	if camera == nil then
		return Vector3.zero
	end
	local target = computeTarget(camera, FlightInput.GetMove())
	if target.Magnitude < DIRECTION_EPSILON then
		return Vector3.zero
	end
	return target.Unit
end

-- BlendFromCurrent(duration): fuer `duration` s gilt als Rampenrate |currentVelocity - Ziel| / duration.
-- * Scharfstellen: erst im ersten Frame, in dem der Abstand zum Ziel > FlightConfig.Blend.ArmThreshold ist
--   (spaetestens `duration` nach dem Aufruf; ohne solchen Frame verfaellt der Blend wirkungslos).
-- * Aendert sich das Ziel waehrend des Blends um > FlightConfig.Blend.RetargetThreshold (Loslassen, Zustandswechsel),
--   wird die Rate nur ERHOEHT (max(alt, Abstand / duration)); das Ende bleibt `duration` nach dem Scharfstellen, der
--   Blend wird nie verlaengert (kein Tiefpass beim Lenken). Danach gilt wieder die Standardrate. Wurde der Blend frueher
--   scharf als das Ziel sich aendert, kann er vor dem Erreichen des Ziels enden; der Rest laeuft mit Standardrate (stetig).
-- * T-106: Ueber dem Grundtempo (Ueberschuss) ruht der Blend; dort regeln Momentum.StepExcess (Kurve, Verfall) die
--   Geschwindigkeit, ein Ausklinken mit Schwung verliert also nichts ausser dem normalen Verfall. Unter dem Grundtempo
--   gilt die Blend-Rate wie bisher.
-- * Waehrend eines Overrides startet der Blend nicht; er verfaellt `duration` nach dem Aufruf, auch wenn der Override
--   laenger dauert. Ein Aufruf loescht eine laufende Auslauf-Rate (endRate) und ersetzt einen laufenden Blend.
-- * Vorrang der Rate: Auslauf-Rate (endRate) > Blend > Provider-/Standard-Rate.
-- NUTZUNGSVERTRAG: Aufrufen, wenn das neue Ziel gilt, also im selben Frame wie der Zustands-/Provider-Wechsel (oder
-- unmittelbar danach). Frueher aufgerufen verfaellt der Blend evtl. vor dem Wechsel oder wird auf das alte Ziel scharf;
-- spaeter aufgerufen hat bis dahin schon die Standardrate gewirkt. Im Zustand Ground (Constraints aus): false.
-- currentVelocity wird nie zurueckgesetzt. Fuer Uebergaenge (Abheben T-101, Flug <-> Segelabstieg T-102,
-- Auffangen T-103). Gibt false bei ungueltiger Dauer oder ohne Charakter zurueck.
function FlightController.BlendFromCurrent(duration: number): boolean
	local current = session
	if current == nil or not current.active or not (isFinite(duration) and duration > 0) then
		return false
	end
	-- Ein Schub-Auslauf mit gemerktem Schwung (T-004) laeuft stetig zu Ende (Rate hat Vorrang vor dem Blend). Der Blend wird dabei
	-- scharf und verfaellt nach seiner Dauer; er wartet nicht, der Auslauf fuehrt selbst stetig zum Ziel.
	if current.exitHold == nil then
		current.exitRate = nil
	end
	current.blend = {
		duration = duration,
		armUntil = os.clock() + duration,
		expiresAt = nil,
		rate = nil,
		refTarget = Vector3.zero,
	}
	return true
end

-- ApplyImpulse(velocity): setzt die Geschwindigkeit sofort (Welt, Studs/s) und kennzeichnet die Aenderung als Impuls,
-- damit der Sprung-Zaehler sie nicht zaehlt. Fuer Manoever mit erlaubtem Richtungssprung (Kehre T-006).
-- Wirkt im naechsten Frame; ein Override ueberschreibt sie. Gibt false ohne Charakter / bei ungueltigem Wert zurueck.
function FlightController.ApplyImpulse(velocity: Vector3): boolean
	local current = session
	if current == nil or not current.active or not isFiniteVector(velocity) then
		return false
	end
	current.pendingInstant = { velocity = velocity, impulse = true }
	return true
end

-- SetBrake(rate): Vollbremsung (T-006). Mit rate (Studs/s^2, > 0) verzoegert currentVelocity stetig auf 0 (Rampe, KEIN Sprung);
-- Eingabe, Hop und Zustands-Ziel werden ignoriert, ein laufender Schub (Override), sein Auslauf (exitRate/exitHold) und ein
-- Blend werden abgebrochen. Der Aufrufer ruft pro Frame erneut auf bzw. mit nil, um die Bremse zu loesen (idempotent).
-- Solange die Bremse gesetzt ist, wirken SetSpeedOverride/Blend-Aufrufe nicht (sie werden im naechsten Frame verworfen).
-- Gehaltener Schwung: Beim ERSTEN Aufruf einer Bremse wird der gehaltene Schwung (Semantik GetHeldMomentum: Schub-Override-/
-- Auslauf-Schwung oder Ueberschuss des Ist-Tempos) gemerkt und waehrend der Bremse nur noch kleiner (min mit dem Ist-Ueberschuss).
-- Beim Loesen (rate = nil): liegt der Ist-Ueberschuss noch ueber diesem Wert, laeuft ein Auslauf mit Move.BaseSpeed /
-- Move.AccelTime stetig auf Grundtempo + gemerkten Schwung (in der Ist-Richtung). So hinterlaesst ein kurzes Antippen der Bremse
-- im Schub nie mehr Schwung als vor dem Schub (Schub-Tempo wird nie Schwung, T-004).
-- Gilt nur im Zustand-Label "Flight" (sonst false). Jeder Label-Wechsel und SetActive loeschen sie ohne Auslauf; zusaetzlich verwirft step() sie ausserhalb von "Flight".
-- Gibt false ohne aktive Flug-Session, ausserhalb "Flight" oder bei ungueltiger Rate zurueck.
function FlightController.SetBrake(rate: number?): boolean
	local current = session
	if current == nil then
		return false
	end
	if rate == nil then
		releaseBrake(current)
		return true
	end
	if not current.active or current.label ~= BRAKE_LABEL or not (isFinite(rate) and rate > 0) then
		return false
	end
	if current.brakeRate == nil then
		local held = FlightController.GetHeldMomentum()
		current.brakeHeld = held
	end
	current.brakeRate = rate
	return true
end

-- Gehaltener Schwung der laufenden Bremse (Studs/s Ueberschuss, 0 ohne Bremse). Fuer Boost.Cancel.
function FlightController.GetBrakeHeld(): number
	local current = session
	if current == nil or current.brakeRate == nil then
		return 0
	end
	return current.brakeHeld
end

-- true, solange die Vollbremsung gesetzt ist (die Schub-Ausloesung prueft das, T-006).
function FlightController.IsBraking(): boolean
	return session ~= nil and session.brakeRate ~= nil
end

-- TurnVelocity(angle, excessFactor): Kehre im Flug (T-006). Dreht die Flugrichtung um die Hochachse um `angle` (Radiant,
-- positiv = nach rechts, wie FlightCamera.AddRotation); der Betrag bleibt erhalten (Y-Anteil unveraendert). Der Ueberschuss
-- ueber Move.BaseSpeed wird mit `excessFactor` (0..1) multipliziert (Kurvenkosten der Kehre). Als Impuls markiert (kein
-- Sprung-Zaehler-Treffer). Der Aufrufer ruft es pro Frame mit dem Teilwinkel dieses Frames auf.
-- Schub (Annahme T-006, M9): Eine Kehre waehrend eines Schubs (Override mit gemerktem Schwung) BEENDET ihn: Der Override geht
-- stetig in den Schub-Auslauf auf den gemerkten, mit der Kehre geminderten Schwung ueber (neue Richtung); auch der Schub-Anteil
-- im Tempo verliert den Kehre-Faktor, es gibt keine kostenlose Kehrtwende mit Schub-Tempo, und Schub-Tempo wird nie Schwung (T-004).
-- Rueckgabe: (angewandt, schubBeendet). schubBeendet = true im Frame, in dem ein Schub-Override beendet wurde; der Aufrufer
-- meldet das an Boost (Boost.Cancel). (false, false) ohne aktive Flug-Session oder bei ungueltigen Werten.
function FlightController.TurnVelocity(angle: number, excessFactor: number): (boolean, boolean)
	local current = session
	if
		current == nil
		or not current.active
		or not (isFinite(angle) and isFinite(excessFactor) and excessFactor >= 0 and excessFactor <= 1)
	then
		return false, false
	end
	local rotation = CFrame.Angles(0, -angle, 0)
	local function turnedHold(hold: ExitHold): ExitHold
		return { direction = rotation:VectorToWorldSpace(hold.direction), excess = hold.excess * excessFactor, keepRate = hold.keepRate, heldSpeed = hold.heldSpeed }
	end
	local override = current.override
	local boostEnded = false
	if override and override.hold and override.endRate then
		-- Kehre beendet den Schub (Annahme T-006): Der Override geht stetig (gedrehte Ist-Geschwindigkeit) in den Schub-Auslauf
		-- ueber, der auf den gemerkten, mit der Kehre geminderten Schwung in der neuen Richtung zielt.
		current.pendingInstant = { velocity = override.velocity, impulse = true }
		current.override = nil
		current.exitRate = override.endRate
		current.exitHold = override.hold
		override = nil
		boostEnded = true
	elseif override then
		-- Override ohne gemerkten Schwung (z. B. kuenftiger Haken): nur mitdrehen, als Impuls markiert (Sprung-Zaehler).
		override.velocity = rotation:VectorToWorldSpace(override.velocity)
		current.pendingInstant = { velocity = override.velocity, impulse = true }
		return true, false
	end
	local pending = current.pendingInstant
	local base = if pending then pending.velocity else current.currentVelocity
	-- Das Tempo wird gedreht und sein Ueberschuss gemindert. Im Schub-Auslauf zaehlt dazu auch der Schub-Anteil (Tempo ueber
	-- dem gemerkten Schwung): Die Kehre ist keine kostenlose Kehrtwende mit Schub-Tempo.
	local rotated = Momentum.ScaleExcess(rotation:VectorToWorldSpace(base), excessFactor)
	local exitHold = current.exitHold
	if current.exitRate ~= nil and exitHold ~= nil then
		current.exitHold = turnedHold(exitHold)
	end
	current.pendingInstant = { velocity = rotated, impulse = true }
	return true, boostEnded
end

-- SetTargetProvider(provider): Ein Zustands-Modul (Bodengang T-105, Segelabstieg T-102/T-103) gibt pro Frame
-- Zielgeschwindigkeit + maximale Aenderungsrate (+ optional Blickrichtung/Zustandsname) vor. Gibt der Provider nil
-- zurueck (oder ungueltige Werte), gilt die normale Eingabe. currentVelocity folgt dem Ziel immer ueber die Rampe.
-- Es gibt genau einen Provider; er bleibt ueber Respawn erhalten, bis ClearTargetProvider() ihn entfernt.
-- WICHTIG (T-101): Den Slot besitzt MovementState (Dispatcher je Zustand, siehe MovementState.RegisterStateProvider).
-- Andere Module rufen SetTargetProvider NICHT direkt auf, sonst ueberschreiben sie den Dispatcher.
-- Der Provider bekommt (dt, inputTarget, inputMaxRate): Ziel/Rate der normalen Eingabe dieses Frames.
-- Wirft der Provider einen Fehler, wird einmal gewarnt und der Provider entfernt.
function FlightController.SetTargetProvider(provider: TargetProvider)
	targetProvider = provider
end

function FlightController.ClearTargetProvider()
	targetProvider = nil
end

-- Nur Debug (FlightConfig.Debug.ShowOverlay, Studio): schreibt eine Geschwindigkeitsaenderung OHNE Impuls-Kennzeichnung,
-- damit der Sprung-Zaehler pruefbar ist (Aenderung > MaxSmoothAcceleration erhoeht "Sprünge"). Gibt sonst false zurueck.
function FlightController.DebugInjectUnflaggedJump(velocity: Vector3): boolean
	local current = session
	if current == nil or not current.active or not FlightConfig.Debug.ShowOverlay or not isFiniteVector(velocity) then
		return false
	end
	current.pendingInstant = { velocity = velocity, impulse = false }
	return true
end

-- SetActive(active, label, initialVelocity?): schaltet zwischen Humanoid-Steuerung (false = Ground) und den
-- Flug-Constraints (true = Flight/Descent) um. `label` ist die Code-ID des Bewegungszustands (Overlay).
-- * active = true: Constraints an, PlatformStand an, AutoRotate aus. Mit `initialVelocity` startet currentVelocity
--   dort (als Impuls markiert; Rampe/Blend/Override werden zurueckgesetzt); ohne den Wert bleibt currentVelocity
--   erhalten, wenn schon aktiv, sonst 0.
-- * active = false: Constraints aus, PlatformStand aus, AutoRotate an. Die Soll-Geschwindigkeit (oder `exitVelocity`, z. B.
--   ohne Abwaertsanteil beim Aufsetzen, T-102; als Impuls zu verstehen) wird dem Charakter als
--   Ist-Geschwindigkeit mitgegeben (Schwung bleibt; danach gilt die normale Physik).
-- Wird nur von MovementState aufgerufen. Gibt false ohne Charakter / bei ungueltigem Wert zurueck.
function FlightController.SetActive(active: boolean, label: string, initialVelocity: Vector3?, exitVelocity: Vector3?): boolean
	local current = session
	if
		current == nil
		or (initialVelocity ~= nil and not isFiniteVector(initialVelocity))
		or (exitVelocity ~= nil and not isFiniteVector(exitVelocity))
	then
		return false
	end
	if current.label ~= label then
		current.brakeRate = nil -- Label-Wechsel (Flight <-> Descent / Ground): keine Bremse im neuen Zustand, ohne Auslauf
		current.brakeHeld = 0
	end
	current.label = label
	if active then
		if initialVelocity then
			current.currentVelocity = initialVelocity
			current.pendingInstant = { velocity = initialVelocity, impulse = true }
			current.override = nil
			current.exitRate = nil
			current.exitHold = nil
			current.brakeRate = nil
			current.blend = nil
			current.linearVelocity.VectorVelocity = initialVelocity
		elseif not current.active then
			current.currentVelocity = Vector3.zero
			current.linearVelocity.VectorVelocity = Vector3.zero
		end
		if not current.active then
			local facing = horizontal(current.root.CFrame.LookVector)
			if facing == Vector3.zero then
				facing = current.facing
			end
			current.facing = facing
			current.align.CFrame = CFrame.lookAt(Vector3.zero, facing)
			current.humanoid.PlatformStand = true
			current.humanoid.AutoRotate = false
			current.linearVelocity.Enabled = true
			current.align.Enabled = true
		end
	elseif current.active then
		current.linearVelocity.Enabled = false
		current.align.Enabled = false
		current.humanoid.PlatformStand = false
		current.humanoid.AutoRotate = true
		current.root.AssemblyLinearVelocity = exitVelocity or current.currentVelocity
		current.currentVelocity = Vector3.zero
		current.pendingInstant = nil
		current.override = nil
		current.exitRate = nil
		current.exitHold = nil -- kein Rest-Schwung ueber den Zustandswechsel (Review K-R2-2, T-004)
		current.brakeRate = nil
		current.blend = nil
		current.accel = 0
	end
	current.active = active
	return true
end

-- Server-Korrektur/-Versetzung (T-012, MovementCorrection): setzt Position und Blickrichtung, Tempo 0 (Ist-Geschwindigkeit,
-- Soll currentVelocity, Rampe/Override/Auslauf/Blend/Bremse). Ein Sprung auf 0 ist hier gewollt (kein Schwung ueber die
-- Versetzung hinweg), er ist als Impuls markiert und zaehlt nicht im Sprung-Zaehler. Der Zustand bleibt; den Wechsel nach
-- Ground bei "Teleport" erledigt MovementState. Gibt false ohne Charakter / bei ungueltigem CFrame zurueck.
function FlightController.ApplyCorrection(cframe: CFrame): boolean
	local current = session
	if current == nil or not isFiniteVector(cframe.Position) then
		return false
	end
	current.root.CFrame = cframe
	current.root.AssemblyLinearVelocity = Vector3.zero
	current.root.AssemblyAngularVelocity = Vector3.zero
	current.currentVelocity = Vector3.zero
	current.pendingInstant = { velocity = Vector3.zero, impulse = true }
	current.override = nil
	current.exitRate = nil
	current.exitHold = nil
	current.brakeRate = nil
	current.brakeHeld = 0
	current.blend = nil
	current.accel = 0
	current.linearVelocity.VectorVelocity = Vector3.zero
	local facing = horizontal(cframe.LookVector)
	if facing ~= Vector3.zero then
		current.facing = facing
		current.align.CFrame = CFrame.lookAt(Vector3.zero, facing)
	end
	return true
end

-- Registriert einen Rueckruf fuer Session-Start (active = true, mit Humanoid/Root) und -Ende (Respawn/Tod,
-- active = false). Gibt eine Funktion zurueck, die den Rueckruf wieder entfernt. Laeuft in eigenem Thread (task.spawn).
function FlightController.OnSession(callback: SessionCallback): () -> ()
	table.insert(sessionCallbacks, callback)
	return function()
		local index = table.find(sessionCallbacks, callback)
		if index then
			table.remove(sessionCallbacks, index)
		end
	end
end

-- Aktuelles Soll-Tempo (Studs/s) fuer andere Module.
function FlightController.GetSpeed(): number
	if session == nil then
		return 0
	end
	local speed = session.currentVelocity.Magnitude
	return if speed < HIDDEN_SPEED_EPSILON then 0 else speed
end

-- Aktuelle Soll-Geschwindigkeit als Vektor (Welt, Studs/s).
function FlightController.GetVelocity(): Vector3
	if session == nil then
		return Vector3.zero
	end
	return session.currentVelocity
end

-- Ueberschuss: aktuelles Soll-Tempo ueber Move.BaseSpeed (Studs/s, >= 0); 0 ohne Charakter / im Bodengang.
-- Fuer HUD, Effekte und Kampf (T-103/T-004/Kampf-Feature).
function FlightController.GetExcessSpeed(): number
	if session == nil or not session.active then
		return 0
	end
	return Momentum.GetExcess(session.currentVelocity)
end

-- ScaleExcess(factor): skaliert den Ueberschuss (z. B. Haken 0,9, Kick Momentum.KickExcessFactor, Treffer
-- Momentum.HitExcessFactor); die Richtung bleibt. Die Aenderung gilt im naechsten Frame und ist als
-- Impuls markiert (kein Sprung-Zaehler-Treffer). Ohne Ueberschuss wirkungslos. Gibt false ohne aktive Flug-Session
-- oder bei ungueltigem factor (NaN, unendlich, < 0) zurueck.
function FlightController.ScaleExcess(factor: number): boolean
	local current = session
	if current == nil or not current.active or not (isFinite(factor) and factor >= 0) then
		return false
	end
	local pending = current.pendingInstant
	local base = if pending then pending.velocity else current.currentVelocity
	current.pendingInstant = { velocity = Momentum.ScaleExcess(base, factor), impulse = true }
	return true
end

-- Tatsaechliche Sinkgeschwindigkeit des Charakters (Physik, Studs/s, >= 0); 0 ohne Charakter. Fuer Hoehe -> Tempo im
-- Sturzflug (Momentum.HeightGainRate, T-103): Gewinn nur bei echtem Hoehenverlust.
function FlightController.GetActualDownSpeed(): number
	if session == nil then
		return 0
	end
	return math.max(-session.root.AssemblyLinearVelocity.Y, 0)
end

-- Debug: Werte des letzten Schwung-Schritts (Ueberschuss, Verfallsrate, Hoehe <-> Tempo, Kurvenkosten), siehe Momentum.Stats.
function FlightController.GetMomentumStats(): Momentum.Stats
	return Momentum.GetStats()
end

-- Nur GroundMovement (T-105): meldet die Soll-Aenderungsrate des Bodengangs, damit der Sprung-Zaehler auch am Boden
-- zaehlt. Zaehlt wie im Flug nur, wenn der Frame nicht als Impuls gekennzeichnet ist. Im Flug wirkungslos.
function FlightController.ReportGroundAccel(accel: number, isImpulse: boolean)
	local current = session
	if current == nil or current.active or not isFinite(accel) then
		return
	end
	current.accel = accel
	if not isImpulse then
		current.peakAccel = math.max(current.peakAccel, accel)
		if accel > FlightConfig.Debug.MaxSmoothAcceleration then
			current.jumps += 1
		end
	end
end

-- Debug: Sprung-Zaehler und Spitzen-Beschleunigung (Studs/s^2) der nicht als Impuls markierten Frames.
function FlightController.GetDebugStats(): (number, number)
	if session == nil then
		return 0, 0
	end
	return session.jumps, session.peakAccel
end

function FlightController.Start()
	player.CharacterAdded:Connect(setup)
	player.CharacterRemoving:Connect(cleanup)
	if player.Character then
		task.spawn(setup, player.Character)
	end
end

return FlightController
