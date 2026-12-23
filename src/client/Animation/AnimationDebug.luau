--!strict
-- Debug-Testhilfen der Posen (T-107, T-126), nur in Studio (AnimationConfig.Debug.Enabled). Tasten: InputConfig.Debug.
--   PoseNext      Testposen durchschalten: TestA -> TestB -> TestSmear -> Neutral -> frei (Zustandsmodule wirken wieder) -> TestA ...
--                 Die gewaehlte Pose uebersteuert die Boden-Posen (jedes Frame als Ziel), die Uebergaenge laufen ueber Blende + Feder.
--   PoseAutoCycle Auto-Wechsel der Testposen in jedem Takt (an/aus)
--   PoseResetTest TestSmear als One-Shot, nach ResetTestDelayTicks Takten Reset() -> Neutral (Teleport-Test)
-- Overlay-Zeilen ueber FlightDebugOverlay.AddExtraProvider (die Overlay-Datei bleibt unveraendert).

local UserInputService = game:GetService("UserInputService")

local Shared = game:GetService("ReplicatedStorage").Shared
local AnimationConfig = require(Shared.Data.AnimationConfig)
local FlightConfig = require(Shared.Data.FlightConfig)
local InputConfig = require(Shared.Data.InputConfig)

local FlightDebugOverlay = require(script.Parent.Parent.Movement.FlightDebugOverlay)
local PoseClock = require(script.Parent.PoseClock)
local PosePlayer = require(script.Parent.PosePlayer)

local AnimationDebug = {}

local CYCLE = { "TestA", "TestB", "TestSmear", "Neutral" } -- danach wieder frei
local cycleIndex = 0 -- 0 = frei
local overrideName: string? = nil -- uebersteuert die Zustandsmodule (jedes Frame als Ziel gesetzt)
local disconnectOverride: (() -> ())? = nil
local disconnectAuto: (() -> ())? = nil
local disconnectReset: (() -> ())? = nil
local started = false

local rateWindowStart = os.clock()
local lastUpdates = 0
local lastChanged = 0
local lastForeign = 0
local lastSeconds = 0
local lastFrames = PoseClock.GetFrameCount()
local updateRate = 0
local changedRate = 0
local foreignRate = 0
local msPerFrame = 0
local fps = 0

local getLocalPlayer: () -> PosePlayer.PosePlayer? = function()
	return nil
end
local getRigConnectionCount: () -> number = function()
	return 0
end

local function localPlayer(): PosePlayer.PosePlayer?
	return getLocalPlayer()
end

local function stopAuto()
	local disconnect = disconnectAuto
	if disconnect then
		disconnect()
		disconnectAuto = nil
	end
end

local function stopResetTest()
	local disconnect = disconnectReset
	if disconnect then
		disconnect()
		disconnectReset = nil
	end
end

-- Uebersteuerung: nach den Zustandsmodulen (FramePriority.Debug) jedes Frame das Ziel erneut setzen (Blende laeuft weiter).
local function setOverride(name: string?)
	overrideName = name
	if name == nil then
		local disconnect = disconnectOverride
		if disconnect then
			disconnect()
			disconnectOverride = nil
		end
		return
	end
	if disconnectOverride == nil then
		disconnectOverride = PoseClock.OnFrame(function()
			local posePlayer = localPlayer()
			local current = overrideName
			if posePlayer and current then
				posePlayer:SetBlend({ [current] = 1 }, 0)
			end
		end, AnimationConfig.FramePriority.Debug)
	end
	local posePlayer = localPlayer()
	if posePlayer then
		posePlayer:SetPose(name) -- einmal mit StateBlend einblenden
	end
end

local function nextPose()
	stopAuto()
	stopResetTest()
	cycleIndex += 1
	if cycleIndex > #CYCLE then
		cycleIndex = 0
		setOverride(nil)
		return
	end
	setOverride(CYCLE[cycleIndex])
end

local function toggleAuto()
	if disconnectAuto then
		stopAuto()
		setOverride(nil)
		cycleIndex = 0
		return
	end
	local index = 0
	disconnectAuto = PoseClock.OnTick(function()
		local list = AnimationConfig.Debug.AutoCycleTestPoses
		index = index % #list + 1
		overrideName = list[index]
		setOverride(list[index])
	end)
end

local function resetTest()
	stopAuto()
	stopResetTest()
	setOverride(nil)
	cycleIndex = 0
	local posePlayer = localPlayer()
	if posePlayer == nil then
		return
	end
	posePlayer:PlayOneShot("TestSmear", AnimationConfig.Debug.ResetTestOneShotTicks / AnimationConfig.PoseRate)
	local waited = 0
	disconnectReset = PoseClock.OnTick(function()
		waited += 1
		if waited > AnimationConfig.Debug.ResetTestDelayTicks then
			stopResetTest()
			local target = localPlayer()
			if target then
				target:Reset()
			end
		end
	end)
end

local function overlayText(): string
	local now = os.clock()
	local stats = PosePlayer.GetStats()
	local elapsed = now - rateWindowStart
	if elapsed >= AnimationConfig.Debug.RateWindowSeconds then
		local frames = PoseClock.GetFrameCount()
		updateRate = (stats.updates - lastUpdates) / elapsed
		changedRate = (stats.changedFrames - lastChanged) / elapsed
		foreignRate = (stats.foreignFrames - lastForeign) / elapsed
		fps = (frames - lastFrames) / elapsed
		msPerFrame = if frames > lastFrames then (PoseClock.GetDispatchSeconds() - lastSeconds) / (frames - lastFrames) * 1000 else 0
		lastUpdates = stats.updates
		lastChanged = stats.changedFrames
		lastForeign = stats.foreignFrames
		lastSeconds = PoseClock.GetDispatchSeconds()
		lastFrames = frames
		rateWindowStart = now
	end
	local posePlayer = localPlayer()
	local shown = if posePlayer then posePlayer:GetShownPose() else "-"
	return string.format(
		"Pose: %s%s | FPS %.0f | Pose-Updates/s (alle): %.0f | Frames mit neuem Transform/s (alle): %.0f | Fremde Transform-Aenderungen/s (soll 0): %.1f\nPosen ms/Frame (Mittel 1 s, alle Charaktere): %.3f (Budget %.1f) | PosePlayer aktiv: %d | Rueckrufe: %d | Rig-Verbindungen: %d",
		shown,
		if overrideName then " [Debug-Override]" else "",
		fps,
		updateRate,
		changedRate,
		foreignRate,
		msPerFrame,
		AnimationConfig.PoseBudgetMs,
		stats.active,
		PoseClock.GetListenerCount(),
		getRigConnectionCount()
	)
end

-- Die Zugriffe kommen als Funktionen von Animation/init.luau (kein require-Kreis init <-> AnimationDebug).
function AnimationDebug.Start(localPlayerGetter: () -> PosePlayer.PosePlayer?, rigConnectionCounter: () -> number)
	getLocalPlayer = localPlayerGetter
	getRigConnectionCount = rigConnectionCounter
	if started or not AnimationConfig.Debug.Enabled or not FlightConfig.Debug.ShowOverlay then
		return
	end
	started = true
	local keys = InputConfig.Debug
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == keys.PoseNext then
			nextPose()
		elseif input.KeyCode == keys.PoseAutoCycle then
			toggleAuto()
		elseif input.KeyCode == keys.PoseResetTest then
			resetTest()
		end
	end)
	FlightDebugOverlay.AddExtraProvider(overlayText)
end

return AnimationDebug
