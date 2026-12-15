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

local FlightController = require(script.Parent.FlightController)
local FlightInput = require(script.Parent.FlightInput)

local player = Players.LocalPlayer

-- Auswertungs-Schwellen (keine Balancing-Werte)
local REACH_TOLERANCE = 2 -- Studs/s unter dem Grundtempo gilt als "Grundtempo erreicht"
local STOP_SPEED = 1 -- Studs/s; darunter gilt das Tempo als "steht"
local LOG_INTERVAL = 0.1 -- s; Abstand der Zeitreihen-Zeilen im Output

local FlightDebugTools = {}

type Sample = { t: number, speed: number, velocity: Vector3, actual: number }

local measurement: {
	armedMove: Vector3,
	armedAt: number,
	t0: number?,
	samples: { Sample },
	label: string,
}? = nil

local function startMeasurement(label: string, immediate: boolean)
	local now = os.clock()
	measurement = {
		armedMove = FlightInput.GetMove(),
		armedAt = now,
		t0 = if immediate then now else nil,
		samples = {},
		label = label,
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

local function finishMeasurement(m: { samples: { Sample }, label: string })
	local samples = m.samples
	-- Minimum des Tempos (bei W -> S der Durchgang durch 0)
	local minSpeed, minT = math.huge, 0
	for _, sample in samples do
		if sample.speed < minSpeed then
			minSpeed, minT = sample.speed, sample.t
		end
	end
	local reachSpeed = FlightConfig.Move.BaseSpeed - REACH_TOLERANCE
	local tReach: number? = nil
	local tStop: number? = nil
	for _, sample in samples do
		if tStop == nil and sample.speed < STOP_SPEED then
			tStop = sample.t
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
		("  Auswertung: min Tempo %.1f bei t=%.2f s; t(Tempo < %d) = %s; t(Tempo >= %.0f nach dem Minimum) = %s"):format(
			minSpeed,
			minT,
			STOP_SPEED,
			if tStop then ("%.2f s"):format(tStop) else "nie",
			reachSpeed,
			if tReach then ("%.2f s"):format(tReach) else "nie"
		)
	)
	print(table.concat(lines, "\n"))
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
	local actual = if root and root:IsA("BasePart") then root.AssemblyLinearVelocity.Magnitude else 0
	table.insert(m.samples, {
		t = t,
		speed = FlightController.GetSpeed(),
		velocity = FlightController.GetVelocity(),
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
	end
end

-- Startet die Testhilfen (nur Studio/Overlay aktiv).
function FlightDebugTools.Start()
	if not FlightConfig.Debug.ShowOverlay then
		return
	end
	UserInputService.InputBegan:Connect(onInput)
	RunService.Heartbeat:Connect(onHeartbeat)
end

return FlightDebugTools
