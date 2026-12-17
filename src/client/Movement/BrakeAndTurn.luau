--!strict
-- Vollbremsung (Taste X) und Kehre (Taste R), T-006. Clientseitig wie das ganze Movement.
--
-- Vollbremsung: nur im Zustand "Flight". Solange X gehalten wird, verzoegert der FlightController (SetBrake) stetig mit der Rate
-- Move.BaseSpeed / Brake.TimeToStop auf 0 (Eingabe ignoriert, KEIN Tempo-Sprung). Ein laufender Schub wird abgebrochen
-- (Boost.Cancel + SetBrake verwirft Override/Auslauf/Blend); der gemerkte Schwung bleibt erhalten und schrumpft nur (beim Loesen
-- laeuft ein Auslauf darauf, kein Schub-Tempo wird Schwung); waehrend der Bremse startet kein Schub (Boost.Trigger). Das
-- Anbremsen mit S (W3, Momentum.StepExcess) bleibt davon getrennt: S bremst nur den Ueberschuss mit der normalen Rampenrate,
-- X bremst alles bis 0 mit der hoeheren Rate. Im Bodengang und im Segelabstieg ohne Wirkung.
--
-- Kehre: in allen Zustaenden. Die Kamera dreht in Turn.Duration gleichmaessig um 180 Grad (FlightCamera.AddRotation, pro
-- Frame ein Teilwinkel nach der Uhr, Summe genau 180 Grad; Neigung bleibt). Abklingzeit Turn.Cooldown ab dem Druck. Im Flug
-- dreht die Flugrichtung mit der Kamera mit (FlightController.TurnVelocity, Betrag bleibt), der Ueberschuss (und der gemerkte
-- Schub-Schwung, Boost.ScaleStored) schrumpft ueber die ganze Kehre um Turn.ExcessLoss. Im Bodengang dreht zusaetzlich der Charakter selbst mit (Wurzel um die Hochachse); die
-- Bewegung folgt der neuen Kamerarichtung ueber die normale Boden-Traegheit. Im Segelabstieg folgt der Charakter der Kamera
-- ohnehin; die Bewegung folgt ueber die normale Segel-Rampe. Eine Kehre im Schub beendet ihn (Auslauf auf den geminderten
-- Schwung). Die Kehre aendert den Zustand nie.

local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local FlightConfig = require(Shared.Data.FlightConfig)

local FlightCamera = require(script.Parent.Parent.Camera.FlightCamera)
local Boost = require(script.Parent.Boost)
local FlightController = require(script.Parent.FlightController)
local FlightDebugOverlay = require(script.Parent.FlightDebugOverlay)
local FlightInput = require(script.Parent.FlightInput)
local SpeedScale = require(script.Parent.SpeedScale)
local GroundMovement = require(script.Parent.GroundMovement)
local MovementState = require(script.Parent.MovementState)

local TURN_BINDING = "KickAscendantsTurn"
-- Diese Bindung laeuft auf Camera - 1, also VOR der Flugkamera (Camera + 1): Die Drehung ist im selben Frame sichtbar.
local TURN_PRIORITY = Enum.RenderPriority.Camera.Value - 1
local HALF_TURN = math.pi -- rad; die Kehre ist per Definition 180 Grad
local DEGREES_PER_RADIAN = 180 / math.pi

local BrakeAndTurn = {}

local alive = false
local braking = false
local lastTurnAt = -math.huge -- os.clock() des letzten Kehre-Drucks
local turn: { startedAt: number, applied: number }? = nil -- applied: bisher gedrehter Winkel (rad)
local currentRoot: BasePart? = nil
local currentHumanoid: Humanoid? = nil
local started = false

-- Vollbremsung pro Frame: Wunsch = lebender Charakter, Zustand Flight, X gehalten. Idempotent; loest die Bremse beim
-- Loslassen oder Zustandswechsel (SetActive loescht sie zusaetzlich im Controller).
local function updateBrake()
	local want = alive and MovementState.Is("Flight") and FlightInput.IsActionDown("Brake")
	if want then
		local rate = SpeedScale.BaseSpeed() / FlightConfig.Brake.TimeToStop
		if FlightController.SetBrake(rate) then
			braking = true
			-- Jeden Frame: ein im selben Frame gestarteter Schub (Eingabe-Reihenfolge) wird sicher abgebrochen.
			Boost.Cancel(FlightController.GetBrakeHeld())
		end
	elseif braking then
		braking = false
		FlightController.SetBrake(nil)
	end
end

-- Teilwinkel dieses Frames nach der Uhr: nach Turn.Duration ist genau 180 Grad gedreht, unabhaengig von der Framerate.
local function stepTurn()
	local current = turn
	if current == nil then
		return
	end
	local progress = math.min((os.clock() - current.startedAt) / FlightConfig.Turn.Duration, 1)
	local target = HALF_TURN * progress
	local delta = target - current.applied
	current.applied = target
	if progress >= 1 then
		turn = nil
	end
	if delta <= 0 then
		return
	end
	-- Positives yawDegrees = Drehung nach rechts; Neigung bleibt (Pitch 0).
	if not FlightCamera.AddRotation(delta * DEGREES_PER_RADIAN, 0) then
		turn = nil -- Kamera weg (Tod/Respawn): Kehre abbrechen
		return
	end
	local state = MovementState.Get()
	if state == "Flight" then
		-- Kosten ueber die ganze Kehre: Ueberschuss * (1 - ExcessLoss), anteilig pro Teilwinkel.
		local factor = (1 - FlightConfig.Turn.ExcessLoss) ^ (delta / HALF_TURN)
		local _, boostEnded = FlightController.TurnVelocity(delta, factor)
		Boost.ScaleStored(factor)
		if boostEnded then
			-- Die Kehre beendet einen laufenden Schub (Auslauf auf den geminderten Schwung): IsBoosting false, Merker anpassen.
			local held = FlightController.GetHeldMomentum()
			Boost.Cancel(held)
		end
	elseif state == "Ground" then
		local root = currentRoot
		local humanoid = currentHumanoid
		-- Nur wenn GroundMovement die Bodenbewegung steuert (kein Sitzen, Klettern, Ragdoll): sonst dreht nur die Kamera.
		if root and humanoid and humanoid.Health > 0 and GroundMovement.CanImpulse() then
			-- Charakter mit der Kamera drehen (gleiche Konvention wie FlightCamera: rechts = negative Drehung um +Y). Nur die
			-- Ausrichtung; die Geschwindigkeit bleibt (Boden-Traegheit, kein Impuls).
			root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, -delta, 0) * root.CFrame.Rotation
		end
	end
end

local function onTurnPressed()
	if not alive or turn ~= nil then
		return
	end
	local now = os.clock()
	if now - lastTurnAt < FlightConfig.Turn.Cooldown then
		return
	end
	-- Ohne aktive Kamera (Tod/Respawn) gibt es nichts zu drehen: kein Start, keine Abklingzeit.
	if not FlightCamera.AddRotation(0, 0) then
		return
	end
	lastTurnAt = now
	turn = { startedAt = now, applied = 0 }
end

local function onSession(active: boolean, humanoid: Humanoid?, root: BasePart?)
	alive = active
	currentHumanoid = humanoid
	currentRoot = root
	braking = false
	turn = nil
	lastTurnAt = -math.huge
end

-- true, solange die Kehre dreht (der Haken, T-007, startet waehrend einer Kehre nicht: die Kehre wuerde ihn sofort beenden).
function BrakeAndTurn.IsTurning(): boolean
	return turn ~= nil
end

-- Verbleibende Abklingzeit der Kehre in Sekunden (0 = bereit). Nur zur Anzeige (Touch-Button, T-010).
function BrakeAndTurn.GetTurnCooldownLeft(): number
	return math.max(FlightConfig.Turn.Cooldown - (os.clock() - lastTurnAt), 0)
end

-- Einmal starten (init.client, nach Boost.Start und vor FlightController.Start, damit der Session-Rueckruf die erste Session sieht).
function BrakeAndTurn.Start()
	if started then
		return
	end
	started = true
	FlightController.OnSession(onSession)
	FlightInput.OnActionPressed("Turn", onTurnPressed)
	RunService.Heartbeat:Connect(updateBrake)
	RunService:BindToRenderStep(TURN_BINDING, TURN_PRIORITY, stepTurn)
	if FlightConfig.Debug.ShowOverlay then
		FlightDebugOverlay.AddExtraProvider(function(): string
			local camera = workspace.CurrentCamera
			local yaw, pitch = 0, 0
			if camera then
				local look = camera.CFrame.LookVector
				yaw = math.deg(math.atan2(-look.X, -look.Z))
				pitch = math.deg(math.asin(math.clamp(look.Y, -1, 1)))
			end
			return string.format(
				"Bremse: %s  Kehre: %s (Abkling. %.2f s)\nKamera Yaw %.1f  Neigung %.1f Grad",
				if braking then "ja" else "nein",
				if turn then "laeuft" else "bereit",
				math.max(FlightConfig.Turn.Cooldown - (os.clock() - lastTurnAt), 0),
				yaw,
				pitch
			)
		end)
	end
end

return BrakeAndTurn
