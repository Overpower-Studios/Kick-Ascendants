--!strict
-- Debug-Testhilfen der Posen (T-107), nur in Studio (AnimationConfig.Debug.Enabled). Tasten: InputConfig.Debug.
--   PoseNext      Neutral -> TestA -> TestB -> TestSmear -> TestFlat -> Neutral
--   PoseAutoCycle Auto-Wechsel der Testposen in jedem Takt (an/aus) -> misst Pose-Updates/s und Frames mit geaendertem Transform
--   PoseResetTest TestSmear als One-Shot, nach ResetTestDelayTicks Takten Reset() -> Neutral im naechsten Takt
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

local CYCLE = { "Neutral", "TestA", "TestB", "TestSmear", "TestFlat" }
local cycleIndex = 1
local disconnectAuto: (() -> ())? = nil
local disconnectReset: (() -> ())? = nil
local started = false

local rateWindowStart = os.clock()
local lastRecomputes = 0
local lastChanged = 0
local tickRate = 0
local changedRate = 0
local foreignRate = 0
local lastForeign = 0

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

local function nextPose()
	stopAuto()
	local posePlayer = localPlayer()
	if posePlayer == nil then
		return
	end
	cycleIndex = cycleIndex % #CYCLE + 1
	posePlayer:SetPose(CYCLE[cycleIndex])
end

local function toggleAuto()
	if disconnectAuto then
		stopAuto()
		return
	end
	local index = 0
	disconnectAuto = PoseClock.OnTick(function()
		local posePlayer = localPlayer()
		if posePlayer then
			local list = AnimationConfig.Debug.AutoCycleTestPoses
			index = index % #list + 1
			posePlayer:SetPose(list[index])
		end
	end)
end

local function resetTest()
	stopAuto()
	stopResetTest()
	local posePlayer = localPlayer()
	if posePlayer == nil then
		return
	end
	posePlayer:PlayOneShot("TestSmear", AnimationConfig.Debug.ResetTestOneShotTicks)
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
		tickRate = (stats.recomputes - lastRecomputes) / elapsed
		changedRate = (stats.changedFrames - lastChanged) / elapsed
		lastRecomputes = stats.recomputes
		foreignRate = (stats.foreignFrames - lastForeign) / elapsed
		lastForeign = stats.foreignFrames
		lastChanged = stats.changedFrames
		rateWindowStart = now
	end
	local posePlayer = localPlayer()
	local shown = if posePlayer then posePlayer:GetShownPose() else "-"
	return string.format(
		"Pose: %s | Pose-Updates/s: %.1f | Frames mit neuem Transform/s: %.1f | Fremde Transform-Aenderungen/s (soll 0): %.1f\nPosePlayer aktiv: %d | Takt-Rueckrufe: %d | Rig-Verbindungen: %d",
		shown,
		tickRate,
		changedRate,
		foreignRate,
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
