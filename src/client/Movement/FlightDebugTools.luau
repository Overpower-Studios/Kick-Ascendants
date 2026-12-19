--!strict
-- Debug-Testhilfen fuer den Flug (T-104): Tasten, die die Funktionen des LAUFENDEN FlightController-Moduls aufrufen
-- (ein require aus der Command Bar waere eine eigene Modul-Instanz ohne Session), plus eine Mess-Aufzeichnung
-- fuer Zeitkriterien. Nur aktiv bei FlightConfig.Debug.ShowOverlay (Studio). Tasten: InputConfig.Debug.
-- Messgenauigkeit: ein Frame (Heartbeat-Abtastung, Reihenfolge zum Controller-Schritt nicht festgelegt).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)
local InputConfig = require(Shared.Data.InputConfig)

local Boost = require(script.Parent.Boost)
local FlightController = require(script.Parent.FlightController)
local FlightInput = require(script.Parent.FlightInput)
local GroundMovement = require(script.Parent.GroundMovement)
local MovementState = require(script.Parent.MovementState)
local SpeedScale = require(script.Parent.SpeedScale)

local player = Players.LocalPlayer

-- Auswertungs-Schwellen (keine Balancing-Werte)
local REACH_TOLERANCE = 2 -- Studs/s unter dem Grundtempo gilt als "Grundtempo erreicht"
local STOP_SPEED = 1 -- Studs/s; darunter gilt das Tempo als "steht"
local LOG_INTERVAL = 0.1 -- s; Abstand der Zeitreihen-Zeilen im Output
local MIN_LOOK_LENGTH = 1e-3 -- darunter (Blick senkrecht) gibt es keine waagrechte Richtung
local REACH_TOLERANCE_DESCENT = 1 -- Studs/s; Toleranz fuer "Segel-Werte erreicht"
local REACH_TOLERANCE_GROUND = 1 -- Studs/s; Toleranz fuer "Lauftempo erreicht" am Boden (T-105)
local STOP_SPEED_GROUND = 0.5 -- Studs/s; am Boden gilt das Tempo darunter als "steht" (T-105)

local FlightDebugTools = {}

-- Soll-/Ist-Tempo je Zustand (T-105): am Boden liegt das Soll bei GroundMovement (waagrecht), das Ist wird waagrecht gelesen.
local function currentSoll(): Vector3
	if MovementState.Is("Ground") then
		return GroundMovement.GetVelocity()
	end
	return FlightController.GetVelocity()
end

local function currentIst(root: BasePart): Vector3
	local v = root.AssemblyLinearVelocity
	if MovementState.Is("Ground") then
		return Vector3.new(v.X, 0, v.Z)
	end
	return v
end

type Sample = { t: number, speed: number, velocity: Vector3, actual: number }

local measurement: {
	armedMove: Vector3,
	armedAt: number,
	t0: number?,
	samples: { Sample },
	label: string,
	ground: boolean,
}? = nil

local function startMeasurement(label: string, immediate: boolean)
	local now = os.clock()
	measurement = {
		armedMove = FlightInput.GetMove(),
		armedAt = now,
		t0 = if immediate then now else nil,
		samples = {},
		label = label,
		ground = MovementState.Is("Ground"),
	}
	if immediate then
		print(("[Messung %s] laeuft ab jetzt %.1f s"):format(label, FlightConfig.Debug.MeasureSeconds))
	else
		print(("[Messung %s] scharf: startet beim naechsten Eingabewechsel (max. %.1f s)"):format(
			label,
			FlightConfig.Debug.MeasureArmSeconds
		))
	end
end

local function finishMeasurement(m: { samples: { Sample }, label: string, ground: boolean })
	local samples = m.samples
	-- Minimum des Tempos (bei W -> S der Durchgang durch 0)
	local minSpeed, minT = math.huge, 0
	for _, sample in samples do
		if sample.speed < minSpeed then
			minSpeed, minT = sample.speed, sample.t
		end
	end
	-- Am Boden (T-105) gelten Walk.Speed und die engere Stopp-Schwelle, im Flug Grundtempo.
	local reachSpeed = if m.ground then SpeedScale.WalkSpeed() - REACH_TOLERANCE_GROUND else SpeedScale.BaseSpeed() - REACH_TOLERANCE
	local stopSpeed = if m.ground then STOP_SPEED_GROUND else STOP_SPEED
	local settleSpeed = SpeedScale.WalkSpeed() + REACH_TOLERANCE_GROUND
	local tSettle: number? = nil -- Boden: erster Zeitpunkt mit Tempo <= Walk.Speed + Toleranz (Ueberschuss-Abbau)
	local tReach: number? = nil
	local tStop: number? = nil
	for _, sample in samples do
		if tStop == nil and sample.speed < stopSpeed then
			tStop = sample.t
		end
		if m.ground and tSettle == nil and sample.speed <= settleSpeed then
			tSettle = sample.t
		end
		if tReach == nil and sample.t >= minT and sample.speed >= reachSpeed then
			tReach = sample.t
		end
	end
	local lines = { ("[Messung %s] Zeit t=0 ab Eingabewechsel/Ausloesung; Zeilen alle %.1f s:"):format(m.label, LOG_INTERVAL) }
	local nextLog = 0
	for _, sample in samples do
		if sample.t >= nextLog then
			nextLog += LOG_INTERVAL
			table.insert(
				lines,
				("  t=%.2f  Soll=%.1f  Ist=%.1f  v=(%.1f, %.1f, %.1f)"):format(
					sample.t,
					sample.speed,
					sample.actual,
					sample.velocity.X,
					sample.velocity.Y,
					sample.velocity.Z
				)
			)
		end
	end
	table.insert(
		lines,
		("  Auswertung: min Tempo %.1f bei t=%.2f s; t(Tempo < %g) = %s; t(Tempo >= %.0f nach dem Minimum) = %s"):format(
			minSpeed,
			minT,
			stopSpeed,
			if tStop then ("%.2f s"):format(tStop) else "nie",
			reachSpeed,
			if tReach then ("%.2f s"):format(tReach) else "nie"
		)
	)
	if m.ground then
		table.insert(lines, ("  Boden: t(Tempo <= %g, Ueberschuss abgebaut) = %s"):format(settleSpeed, if tSettle then ("%.2f s"):format(tSettle) else "nie"))
	end
	print(table.concat(lines, "\n"))
end


-- ---------------------------------------------------------------------------
-- Abheb-Aufzeichnung (T-101): startet bei jedem Wechsel Ground -> Flight (Doppeltipp) und schreibt nach
-- TakeoffMeasureSeconds eine Zeitreihe (alle LOG_INTERVAL s) mit relativer Hoehe, waagrechtem Soll/Ist-Tempo,
-- Vertikaltempo und dem Sprung-Zaehler-relevanten Soll. t = 0 ist der Zustandswechsel (Rueckruf im selben Frame wie der
-- zweite Tipp, daher entspricht der Zeitstempel dem Tipp).
-- ---------------------------------------------------------------------------

type TakeoffSample = { t: number, height: number, sollH: number, istH: number, sollY: number, istY: number }

local takeoffRecording: { t0: number, y0: number, samples: { TakeoffSample } }? = nil

local function onTakeoffHeartbeat()
	local rec = takeoffRecording
	if rec == nil then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		takeoffRecording = nil
		return
	end
	local t = os.clock() - rec.t0
	local soll = FlightController.GetVelocity()
	local ist = root.AssemblyLinearVelocity
	table.insert(rec.samples, {
		t = t,
		height = root.Position.Y - rec.y0,
		sollH = Vector3.new(soll.X, 0, soll.Z).Magnitude,
		istH = Vector3.new(ist.X, 0, ist.Z).Magnitude,
		sollY = soll.Y,
		istY = ist.Y,
	})
	if t < FlightConfig.Debug.TakeoffMeasureSeconds then
		return
	end
	takeoffRecording = nil
	local lines = { ("[Messung Abheben] t=0 = Zustandswechsel; Hoehe relativ zum Wechsel; Zeilen alle %.1f s:"):format(LOG_INTERVAL) }
	local nextLog = 0
	local firstSollH = rec.samples[1].sollH
	local peak, tPeak, hAt035 = -math.huge, 0, 0
	local hoverMin, hoverMax = math.huge, -math.huge
	for _, sample in rec.samples do
		if sample.height > peak then
			peak, tPeak = sample.height, sample.t
		end
		if sample.t <= FlightConfig.Debug.TakeoffHeightTime then
			hAt035 = sample.height
		end
		-- Schwebe-Fenster: ab 1 s (Anstieg und Auslauf vorbei) bis zum Ende
		if sample.t >= FlightConfig.Debug.TakeoffHoverFrom then
			hoverMin = math.min(hoverMin, sample.height)
			hoverMax = math.max(hoverMax, sample.height)
		end
		if sample.t >= nextLog then
			nextLog += LOG_INTERVAL
			table.insert(
				lines,
				("  t=%.2f  Hoehe=%+.2f  waagr. Soll=%.1f Ist=%.1f  vertikal Soll=%+.1f Ist=%+.1f"):format(
					sample.t,
					sample.height,
					sample.sollH,
					sample.istH,
					sample.sollY,
					sample.istY
				)
			)
		end
	end
	table.insert(
		lines,
		("  Auswertung: waagr. im ersten Frame Soll %.1f Ist %.1f; Hoehe bei t<=%.2f: %+.2f; Scheitel %+.2f bei t=%.2f; Schwebe-Schwankung (t>=%.1f s): %.2f Studs"):format(
			firstSollH,
			rec.samples[1].istH,
			FlightConfig.Debug.TakeoffHeightTime,
			hAt035,
			peak,
			tPeak,
			FlightConfig.Debug.TakeoffHoverFrom,
			if hoverMax >= hoverMin then hoverMax - hoverMin else 0
		)
	)
	print(table.concat(lines, "\n"))
end

local function onMovementChanged(newState: string, oldState: string)
	if newState == "Flight" and oldState == "Ground" then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			takeoffRecording = { t0 = os.clock(), y0 = root.Position.Y, samples = {} }
			print("[Messung Abheben] laeuft ab jetzt " .. FlightConfig.Debug.TakeoffMeasureSeconds .. " s")
		end
	end
end



-- ---------------------------------------------------------------------------
-- Uebergangs-Aufzeichnung (T-102): bei JEDEM Zustandswechsel ausser Ground -> Flight (dafuer gibt es "Abheben")
-- eine Zeile "Uebergang" sofort (Zeit, von -> nach, Tempo davor/erster Frame, Hoehe, Bodenabstand-Quelle) und nach
-- TransitionMeasureSeconds (oder beim naechsten Wechsel) eine Zeitreihe mit Auswertung: Tempo im ersten Frame,
-- Zeit bis waagr. 20 +-1 / vertikal -12 +-1 (Segel-Werte), Zeit bis Tempo < 1, hoechste Hoehe relativ zum Wechsel,
-- Sprung-Zaehler-Zuwachs (Sollwert: 0) und Spitzen-Beschleunigung. t = 0 ist der Zustandswechsel.
-- ---------------------------------------------------------------------------

type TransitionSample = { t: number, height: number, soll: Vector3, ist: Vector3, state: string }

local lastSoll = Vector3.zero -- Soll-Geschwindigkeit des vorigen Heartbeat ("Tempo davor")
local transition: {
	label: string,
	t0: number,
	y0: number,
	before: Vector3,
	jumps0: number,
	samples: { TransitionSample },
	toGround: boolean,
}? = nil

local function finishTransition(rec: { label: string, t0: number, y0: number, before: Vector3, jumps0: number, samples: { TransitionSample }, toGround: boolean }, reason: string)
	local samples = rec.samples
	if #samples == 0 then
		return
	end
	local tol = REACH_TOLERANCE_DESCENT
	local config = FlightConfig.Descent
	local stopSpeed = if rec.toGround then STOP_SPEED_GROUND else STOP_SPEED
	local tWalk: number? = nil -- Zustand Ground: Zeit bis waagr. Walk.Speed +- Toleranz
	local tSegel: number? = nil
	local tStop: number? = nil
	local maxHeight, minHeight = -math.huge, math.huge
	local lines = { ("[Uebergang %s] %s; Zeilen alle %.1f s (t=0 = Wechsel):"):format(rec.label, reason, LOG_INTERVAL) }
	local nextLog = 0
	for _, sample in samples do
		local h = Vector3.new(sample.soll.X, 0, sample.soll.Z).Magnitude
		if tSegel == nil and math.abs(h - config.HorizontalSpeed * SpeedScale.Get()) <= tol and math.abs(sample.soll.Y + config.SinkSpeed) <= tol then
			tSegel = sample.t
		end
		if rec.toGround and tWalk == nil and h <= SpeedScale.WalkSpeed() + REACH_TOLERANCE_GROUND then
			tWalk = sample.t
		end
		if tStop == nil and (if rec.toGround then h else sample.soll.Magnitude) < stopSpeed then
			tStop = sample.t
		end
		maxHeight = math.max(maxHeight, sample.height)
		minHeight = math.min(minHeight, sample.height)
		if sample.t >= nextLog then
			nextLog += LOG_INTERVAL
			table.insert(
				lines,
				("  t=%.2f  %-8s Soll=%.1f (h %.1f, y %+.1f)  Ist=%.1f  Hoehe=%+.2f"):format(
					sample.t,
					sample.state,
					sample.soll.Magnitude,
					h,
					sample.soll.Y,
					sample.ist.Magnitude,
					sample.height
				)
			)
		end
	end
	local jumps, peak = FlightController.GetDebugStats()
	local first = samples[1]
	table.insert(
		lines,
		("  Auswertung: Tempo davor %.1f -> erster Frame %.1f (%.0f %%); Segel-Werte (%g/-%g +-%g) erreicht: %s; Tempo < %g: %s; Hoehe relativ: max %+.2f min %+.2f; Sprung-Zaehler +%d (Spitze %.0f)"):format(
			rec.before.Magnitude,
			first.soll.Magnitude,
			if rec.before.Magnitude > 0 then first.soll.Magnitude / rec.before.Magnitude * 100 else 100,
			config.HorizontalSpeed,
			config.SinkSpeed,
			tol,
			if tSegel then ("%.2f s"):format(tSegel) else "nie",
			STOP_SPEED,
			if tStop then ("%.2f s"):format(tStop) else "nie",
			maxHeight,
			minHeight,
			jumps - rec.jumps0,
			peak
		)
	)
	if rec.toGround then
		table.insert(
			lines,
			("  Boden: Zeit bis waagr. Soll <= %g (Lauftempo + Toleranz): %s; Zeit bis < %g: %s (jeweils ab Wechsel)"):format(
				SpeedScale.WalkSpeed() + REACH_TOLERANCE_GROUND,
				if tWalk then ("%.2f s"):format(tWalk) else "nie",
				stopSpeed,
				if tStop then ("%.2f s"):format(tStop) else "nie"
			)
		)
	end
	print(table.concat(lines, "\n"))
end

local function onTransitionHeartbeat()
	local soll = currentSoll()
	local rec = transition
	if rec then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			transition = nil
		else
			local t = os.clock() - rec.t0
			table.insert(rec.samples, {
				t = t,
				height = root.Position.Y - rec.y0,
				soll = soll,
				ist = currentIst(root),
				state = MovementState.Get(),
			})
			if t >= FlightConfig.Debug.TransitionMeasureSeconds then
				transition = nil
				finishTransition(rec, "Aufzeichnung beendet")
			end
		end
	end
	lastSoll = soll
end

local function onTransitionChanged(newState: string, oldState: string)
	local previous = transition
	if previous then
		transition = nil
		finishTransition(previous, "vorzeitig beendet durch neuen Wechsel")
	end
	if newState == "Flight" and oldState == "Ground" then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local jumps = FlightController.GetDebugStats()
	local label = oldState .. " -> " .. newState
	print(("[Uebergang %s] jetzt (Tempo davor %.1f, Sprung-Zaehler %d); Zeitreihe folgt nach %.0f s"):format(
		label,
		lastSoll.Magnitude,
		jumps,
		FlightConfig.Debug.TransitionMeasureSeconds
	))
	transition = { label = label, t0 = os.clock(), y0 = root.Position.Y, before = lastSoll, jumps0 = jumps, samples = {}, toGround = newState == "Ground" }
end

-- Sprunghoehe im Bodengang (T-101): Luftphase von Verlassen bis Beruehren des Bodens. Gibt die maximale Hoehe ueber
-- der Startposition aus (Kriterium: Einzeltipp-Sprung 7,2 +-1). Luftphasen unter Debug.JumpMinHeight (Stufen, kleine
-- Faelle) und solche, die in den Flug muenden, werden verworfen.
local airborne: { startY: number, maxY: number }? = nil

local function onJumpHeartbeat()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or root == nil or not root:IsA("BasePart") or not MovementState.Is("Ground") then
		airborne = nil
		return
	end
	local y = root.Position.Y
	local inAir = humanoid.FloorMaterial == Enum.Material.Air
	local current = airborne
	if inAir and current == nil then
		-- Startposition = Hoehe im letzten Bodenframe (hier naeherungsweise die aktuelle Hoehe, 1 Frame spaeter)
		airborne = { startY = y, maxY = y }
	elseif inAir and current then
		current.maxY = math.max(current.maxY, y)
	elseif current then
		airborne = nil
		local height = current.maxY - current.startY
		if height >= FlightConfig.Debug.JumpMinHeight then
			print(("[Messung Sprung] max. Hoehe ueber Start: %.2f Studs"):format(height))
		end
	end
end

-- ---------------------------------------------------------------------------
-- Schwung-Log (T-106, Numpad 5 an/aus, endet spaetestens nach Debug.MomentumLogSeconds): Zeile alle LOG_INTERVAL s mit
-- Soll-/Ist-Tempo, Ueberschuss, Verfallsrate, Hoehe <-> Tempo, Kurvenverlust, Drehrate, Hoehenaenderung und Strecke;
-- am Ende eine Auswertung (Zeit/Strecke/Hoehenaenderung bis Ueberschuss 0, Tempo < 1, Hoechsttempo, Kurvenverlust
-- gesamt, Sprung-Zaehler-Zuwachs). t = 0 ist der Tastendruck.
-- ---------------------------------------------------------------------------

type MomentumRecording = {
	t0: number,
	y0: number,
	lastPosition: Vector3,
	distance: number,
	nextLog: number,
	startSpeed: number,
	maxSpeed: number,
	maxSpeedT: number,
	maxSpeedDy: number,
	turnLossTotal: number,
	jumps0: number,
	tNoExcess: number?,
	dyNoExcess: number?,
	distNoExcess: number?,
	tStop: number?,
	distStop: number?,
	lines: { string },
}

local momentumRecording: MomentumRecording? = nil

local function finishMomentumLog(rec: MomentumRecording, reason: string)
	local jumps = FlightController.GetDebugStats()
	local function fmt(value: number?, unit: string): string
		return if value then ("%.2f %s"):format(value, unit) else "nie"
	end
	table.insert(
		rec.lines,
		("  Auswertung (%s): Start-Tempo %.1f; Hoechsttempo %.1f bei t=%.2f s (Hoehe %+.1f); Ueberschuss 0 nach %s, Hoehe %s, Strecke %s; Tempo < %d nach %s, Strecke %s; Kurvenverlust gesamt %.1f; Sprung-Zaehler +%d"):format(
			reason,
			rec.startSpeed,
			rec.maxSpeed,
			rec.maxSpeedT,
			rec.maxSpeedDy,
			fmt(rec.tNoExcess, "s"),
			fmt(rec.dyNoExcess, "Studs"),
			fmt(rec.distNoExcess, "Studs"),
			STOP_SPEED,
			fmt(rec.tStop, "s"),
			fmt(rec.distStop, "Studs"),
			rec.turnLossTotal,
			jumps - rec.jumps0
		)
	)
	print(table.concat(rec.lines, "\n"))
end

local function startMomentumLog()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local speed = FlightController.GetSpeed()
	momentumRecording = {
		t0 = os.clock(),
		y0 = root.Position.Y,
		lastPosition = root.Position,
		distance = 0,
		nextLog = 0,
		startSpeed = speed,
		maxSpeed = speed,
		maxSpeedT = 0,
		maxSpeedDy = 0,
		turnLossTotal = 0,
		jumps0 = FlightController.GetDebugStats(),
		tNoExcess = nil,
		dyNoExcess = nil,
		distNoExcess = nil,
		tStop = nil,
		distStop = nil,
		lines = { ("[Schwung-Log] laeuft (max. %.0f s, Numpad 5 beendet); Zeilen alle %.1f s:"):format(
			FlightConfig.Debug.MomentumLogSeconds,
			LOG_INTERVAL
		) },
	}
end

local function onMomentumHeartbeat(dt: number)
	local rec = momentumRecording
	if rec == nil then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		momentumRecording = nil
		return
	end
	local t = os.clock() - rec.t0
	local dy = root.Position.Y - rec.y0
	rec.distance += (root.Position - rec.lastPosition).Magnitude
	rec.lastPosition = root.Position
	local speed = FlightController.GetSpeed()
	local excess = FlightController.GetExcessSpeed()
	local stats = FlightController.GetMomentumStats()
	rec.turnLossTotal += stats.turnLossRate * dt
	if speed > rec.maxSpeed then
		rec.maxSpeed, rec.maxSpeedT, rec.maxSpeedDy = speed, t, dy
	end
	if rec.tNoExcess == nil and excess <= 0 and rec.startSpeed > SpeedScale.BaseSpeed() then
		rec.tNoExcess, rec.dyNoExcess, rec.distNoExcess = t, dy, rec.distance
	end
	if rec.tStop == nil and speed < STOP_SPEED then
		rec.tStop, rec.distStop = t, rec.distance
	end
	if t >= rec.nextLog then
		rec.nextLog += LOG_INTERVAL
		table.insert(
			rec.lines,
			("  t=%.2f  Tempo=%.1f (Ist %.1f)  Ueberschuss=%.1f  Verfall=%.1f/s2  Hoehe->Tempo=%+.1f/s2  Kurve=-%.1f/s (%.0f Grad/s)  dHoehe=%+.1f  Strecke=%.1f  %s"):format(
				t,
				speed,
				root.AssemblyLinearVelocity.Magnitude,
				excess,
				stats.decay,
				stats.heightRate,
				stats.turnLossRate,
				math.deg(stats.turnRate),
				dy,
				rec.distance,
				MovementState.Get()
			)
		)
	end
	if t >= FlightConfig.Debug.MomentumLogSeconds then
		momentumRecording = nil
		finishMomentumLog(rec, "Zeit abgelaufen")
	end
end

local function onHeartbeat()
	local m = measurement
	if m == nil then
		return
	end
	local now = os.clock()
	if m.t0 == nil then
		if FlightInput.GetMove() ~= m.armedMove then
			m.t0 = now
		elseif now - m.armedAt > FlightConfig.Debug.MeasureArmSeconds then
			print(("[Messung %s] abgebrochen: kein Eingabewechsel"):format(m.label))
			measurement = nil
			return
		else
			return
		end
	end
	local t0 = m.t0 :: number
	local t = now - t0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local actual = 0
	if root and root:IsA("BasePart") then
		local v = root.AssemblyLinearVelocity
		actual = if MovementState.Is("Ground") then Vector3.new(v.X, 0, v.Z).Magnitude else v.Magnitude
	end
	-- Im Bodengang (T-105) liegt das Soll-Tempo bei GroundMovement, nicht im FlightController.
	local soll = currentSoll()
	table.insert(m.samples, {
		t = t,
		speed = soll.Magnitude,
		velocity = soll,
		actual = actual,
	})
	if t >= FlightConfig.Debug.MeasureSeconds then
		measurement = nil
		finishMeasurement(m)
	end
end

local function onInput(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	local keys = InputConfig.Debug
	local dbg = FlightConfig.Debug
	local code = input.KeyCode
	if code == keys.TestOverride then
		startMeasurement("Override", true)
		print("SetSpeedOverride:", FlightController.SetSpeedOverride(dbg.TestOverrideSpeed, dbg.TestOverrideDuration))
	elseif code == keys.TestUnflaggedJump then
		print("DebugInjectUnflaggedJump:", FlightController.DebugInjectUnflaggedJump(Vector3.new(0, dbg.TestJumpSpeed, 0)))
	elseif code == keys.TestBlend then
		startMeasurement("Blend", false)
		print("BlendFromCurrent:", FlightController.BlendFromCurrent(dbg.TestBlendDuration))
	elseif code == keys.Measure then
		startMeasurement("Eingabe", false)
	elseif code == keys.MomentumLog then
		local rec = momentumRecording
		if rec then
			momentumRecording = nil
			finishMomentumLog(rec, "per Taste beendet")
		else
			startMomentumLog()
		end
	elseif code == keys.RefillBoostEnergy then
		Boost.DebugRefill()
	elseif code == keys.TestBoostOnMomentum or code == keys.TestBoostOnDive then
		-- T-004: Schwung-Impuls in Blickrichtung (3D) und im selben Frame ein Schub darauf (der Schwung zerfaellt sonst waehrend
		-- der Tastenwechsel). Nur im Flug; die Schub-Messung startet ueber Boost.OnStarted.
		local camera = workspace.CurrentCamera
		if camera == nil or not MovementState.Is("Flight") then
			print("Schub-Test auf Schwung: nur im Flug")
			return
		end
		local speed = if code == keys.TestBoostOnDive then dbg.TestDiveSpeed else dbg.TestMomentumSpeed
		print("ApplyImpulse:", FlightController.ApplyImpulse(camera.CFrame.LookVector * speed), speed)
		print("Boost.Trigger:", Boost.Trigger())
	elseif code == keys.TestMomentumHorizontal or code == keys.TestMomentumLook then
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		local look = camera.CFrame.LookVector
		if code == keys.TestMomentumHorizontal then
			look = Vector3.new(look.X, 0, look.Z)
			if look.Magnitude < MIN_LOOK_LENGTH then
				return
			end
			look = look.Unit
		end
		if MovementState.Is("Ground") then
			-- Bodengang (T-105): waagrechter Impuls (Landung simulieren) mit gleichem Betrag fuer Numpad 6 und 7: die
			-- Blickrichtung wird erst waagrecht normiert, dann mit TestMomentumSpeed multipliziert. Startet die Messung.
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude < MIN_LOOK_LENGTH then
				return
			end
			look = flat.Unit
			startMeasurement("Impuls", true)
			print("GroundMovement.ApplyImpulse:", GroundMovement.ApplyImpulse(look * dbg.TestMomentumSpeed), dbg.TestMomentumSpeed)
			return
		end
		print("ApplyImpulse:", FlightController.ApplyImpulse(look * dbg.TestMomentumSpeed), dbg.TestMomentumSpeed)
	end
end

-- Startet die Testhilfen (nur Studio/Overlay aktiv).
function FlightDebugTools.Start()
	if not FlightConfig.Debug.ShowOverlay then
		return
	end
	UserInputService.InputBegan:Connect(onInput)
	-- T-004: jeder Schub startet eine Messung (Soll/Ist alle 0,1 s im Output, t = 0 ist der Schub-Start).
	Boost.OnStarted(function()
		startMeasurement("Schub", true)
	end)
	RunService.Heartbeat:Connect(onHeartbeat)
	RunService.Heartbeat:Connect(onMomentumHeartbeat)
	RunService.Heartbeat:Connect(onTakeoffHeartbeat)
	RunService.Heartbeat:Connect(onJumpHeartbeat)
	MovementState.OnChanged(onMovementChanged)
	MovementState.OnChanged(onTransitionChanged)
	RunService.Heartbeat:Connect(onTransitionHeartbeat)
end

return FlightDebugTools
