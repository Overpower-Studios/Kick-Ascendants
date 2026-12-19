--!strict
-- Debug-Testhilfen der Bewegungs-Signale (T-108), nur in Studio (AnimationConfig.Debug.Enabled und FlightConfig.Debug.ShowOverlay).
--   Billboard ueber jedem FREMDEN Charakter: state/subState, letztes Ereignis, Tempo, grounded, Multiplikator, PosePlayer-Zaehler,
--     Server-Zaehler der angenommenen Meldungen (Attribut FxDebugAccepted)
-- Tasten (InputConfig.Debug):
--   SignalBurst        100 Test-Meldungen in 1 s (Rate-Limit-Test)
--   SignalInvalid      ungueltige Meldungen (unbekannte Art, active = "x", payload = "x", dir Laenge 5, speed = NaN)
--   SignalBadObserver  Beobachter, der bei jedem Aufruf einen Fehler wirft, an/aus
--   SignalLateObserver Beobachter jetzt anmelden: gibt den nachgespielten Stand aus (Ausgabe), meldet sich nach AnimationConfig.Debug.LateObserverSeconds ab

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local FlightConfig = require(Shared.Data.FlightConfig)
local InputConfig = require(Shared.Data.InputConfig)
local Remotes = require(Shared.Remotes)

local MovementSignals = require(script.Parent.Parent.Movement.MovementSignals)
local PosePlayer = require(script.Parent.PosePlayer)
local GroundPoses = require(script.Parent.States.GroundPoses)

local PresenceDebug = {}

type PresenceApi = {
	Get: (character: Model) -> any?,
	GetPosePlayerCount: (character: Model) -> number,
	GetPosePlayer: (character: Model) -> PosePlayer.PosePlayer?,
}

local localPlayer = Players.LocalPlayer
local started = false
local badObserverDisconnect: (() -> ())? = nil
local burstConnection: RBXScriptConnection? = nil
local billboards: { [Model]: { gui: BillboardGui, label: TextLabel } } = {}

local function createBillboard(character: Model): { gui: BillboardGui, label: TextLabel }?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	local config = AnimationConfig.Debug
	local gui = Instance.new("BillboardGui")
	gui.Name = "PresenceDebug"
	gui.Adornee = root
	gui.AlwaysOnTop = true
	gui.Size = config.PresenceBillboardSize
	gui.StudsOffset = config.PresenceBillboardOffset
	gui.MaxDistance = config.PresenceBillboardMaxDistance
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = config.PresenceBillboardBackgroundTransparency
	label.BackgroundColor3 = config.PresenceBillboardBackgroundColor
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.Code
	label.TextSize = config.PresenceBillboardTextSize
	label.Size = UDim2.fromScale(1, 1)
	label.TextWrapped = true
	label.Text = ""
	label.Parent = gui
	gui.Parent = root
	return { gui = gui, label = label }
end

local function startBurst()
	local config = AnimationConfig.Debug
	if burstConnection then
		return
	end
	local startedAt = os.clock()
	local sent = 0
	burstConnection = RunService.Heartbeat:Connect(function()
		local fraction = math.min(1, (os.clock() - startedAt) / config.SignalBurstSeconds)
		local target = math.floor(fraction * config.SignalBurstCount + 0.5)
		while sent < target do
			sent += 1
			Remotes.MovementFxState:FireServer(config.SignalBurstKind, true)
		end
		if fraction >= 1 and burstConnection then
			burstConnection:Disconnect()
			burstConnection = nil
			print(string.format("[T-108] %d Test-Meldungen gesendet", sent))
		end
	end)
end

local function sendInvalid()
	local remote = Remotes.MovementFxState
	remote:FireServer("GibtEsNicht", true)
	remote:FireServer(FlightConfig.Effects.Net.KindBoost, "x")
	remote:FireServer(FlightConfig.Effects.Net.KindBoost, true, "x")
	remote:FireServer(FlightConfig.Effects.Net.KindDash, true, { dir = Vector3.new(5, 0, 0) })
	remote:FireServer(FlightConfig.Effects.Net.KindLand, true, { speed = 0 / 0 })
	remote:FireServer(FlightConfig.Effects.Net.KindLand, true, { speed = -5 })
	print("[T-108] ungueltige Test-Meldungen gesendet (Server verwirft, hoechstens eine Warnung pro Minute)")
end

local function toggleBadObserver()
	if badObserverDisconnect then
		badObserverDisconnect()
		badObserverDisconnect = nil
		print("[T-108] fehlerhafter Test-Beobachter abgemeldet")
		return
	end
	badObserverDisconnect = MovementSignals.Observe(function()
		error("T-108 Test-Beobachter: absichtlicher Fehler")
	end)
	print("[T-108] fehlerhafter Test-Beobachter angemeldet")
end

local function lateObserver()
	print("[T-108] Spaet-Beobachter: nachgespielter Stand folgt")
	local disconnect: (() -> ())? = nil
	disconnect = MovementSignals.Observe(function(character, kind, active)
		print(string.format("[T-108] Spaet-Beobachter: %s %s %s", character.Name, kind, tostring(active)))
	end)
	task.delay(AnimationConfig.Debug.LateObserverSeconds, function()
		if disconnect then
			disconnect()
		end
	end)
end

local function updateBillboards(presence: PresenceApi)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if player ~= localPlayer and character then
			local shown = billboards[character]
			if shown == nil then
				shown = createBillboard(character)
				if shown then
					billboards[character] = shown
				end
			end
			local info = presence.Get(character)
			if shown and info then
				local accepted = character:GetAttribute(FlightConfig.Attributes.FxDebugAccepted)
				local posePlayer = presence.GetPosePlayer(character)
				local ground = GroundPoses.GetDebug(character)
				shown.label.Text = string.format(
					"%s%s | %s\nTempo %.0f (H %.0f V %+.0f) | grounded %s\nx%.2f | Ueberschuss %.0f | PosePlayer %d\nPose %s | Doppelschritte/s %.2f | LandSoft %d\nServer-Meldungen: %s",
					info.state,
					if info.subState then "/" .. info.subState else "",
					info.lastEvent or "-",
					info.velocity.Magnitude,
					info.horizontalSpeed,
					info.verticalSpeed,
					tostring(info.grounded),
					info.speedMultiplier,
					info.excessSpeed,
					presence.GetPosePlayerCount(character),
					if posePlayer then posePlayer:GetShownPose() else "-",
					if ground then ground.strideRate else 0,
					if ground then ground.landSoftCount else 0,
					tostring(accepted or 0)
				)
			end
		end
	end
	for character, shown in billboards do
		if character.Parent == nil then
			shown.gui:Destroy()
			billboards[character] = nil
		end
	end
end

function PresenceDebug.Start(presence: PresenceApi)
	if started or not AnimationConfig.Debug.Enabled or not FlightConfig.Debug.ShowOverlay then
		return
	end
	started = true
	local keys = InputConfig.Debug
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == keys.SignalBurst then
			startBurst()
		elseif input.KeyCode == keys.SignalInvalid then
			sendInvalid()
		elseif input.KeyCode == keys.SignalBadObserver then
			toggleBadObserver()
		elseif input.KeyCode == keys.SignalLateObserver then
			lateObserver()
		end
	end)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < AnimationConfig.Debug.PresenceBillboardInterval then
			return
		end
		accumulator = 0
		updateBillboards(presence)
	end)
end

return PresenceDebug
