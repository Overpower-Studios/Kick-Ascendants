--!strict
-- Animations-Einstieg (T-107): bereitet den eigenen Charakter vor und haelt genau einen PosePlayer pro Charakter.
-- Standard-Animationen werden abgeschaltet (Animate-Skript entfernt, laufende Tracks gestoppt, neue Tracks sofort gestoppt).
-- R15 wird vorausgesetzt (GDD AV-1); bei R6 einmalige Warnung und keine Posen.

local Players = game:GetService("Players")

local AnimationConfig = require(game:GetService("ReplicatedStorage").Shared.Data.AnimationConfig)
local PosePlayer = require(script.PosePlayer)

local player = Players.LocalPlayer

local Animation = {}

local current: PosePlayer.PosePlayer? = nil
local currentCharacter: Model? = nil
local generation = 0
local rigConnections: { RBXScriptConnection } = {}
local warnedR6 = false
local started = false

local function destroyCurrent()
	for _, connection in rigConnections do
		connection:Disconnect()
	end
	table.clear(rigConnections)
	local old = current
	current = nil
	currentCharacter = nil
	if old then
		old:Destroy()
	end
end

local function setupCharacter(character: Model)
	destroyCurrent()
	generation += 1
	local myGeneration = generation
	currentCharacter = character

	task.spawn(function()
		local humanoid = character:WaitForChild("Humanoid", AnimationConfig.RigWaitTimeout) :: Humanoid?
		if humanoid == nil or generation ~= myGeneration then
			return
		end
		if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
			if not warnedR6 then
				warnedR6 = true
				warn("[Animation] R6-Figur erkannt: keine Posen (R15 wird vorausgesetzt, GDD AV-1)")
			end
			return
		end
		-- R15 ist vollstaendig geladen, sobald die Fuesse da sind.
		character:WaitForChild("RightFoot", AnimationConfig.RigWaitTimeout)
		character:WaitForChild("LeftFoot", AnimationConfig.RigWaitTimeout)
		if generation ~= myGeneration then
			return
		end

		-- Erst PosePlayer anlegen: findet er die Gelenke nicht (Warnung kommt aus PosePlayer, einmalig),
		-- bleibt die Standardanimation unveraendert (Animate laeuft weiter, Tracks werden nicht gestoppt).
		local created = PosePlayer.new(character)
		if created == nil then
			return
		end
		if generation ~= myGeneration then
			created:Destroy()
			return
		end
		current = created

		local animate = character:FindFirstChild("Animate") or character:WaitForChild("Animate", AnimationConfig.AnimateWaitTimeout)
		if animate and animate:IsA("LuaSourceContainer") then
			if animate:IsA("LocalScript") then
				animate.Disabled = true
			end
			animate:Destroy()
		end
		if generation ~= myGeneration then
			return -- destroyCurrent hat den PosePlayer bereits entfernt
		end

		local animator = humanoid:FindFirstChildOfClass("Animator") or humanoid:WaitForChild("Animator", AnimationConfig.AnimatorWaitTimeout)
		if animator and animator:IsA("Animator") then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0)
			end
			table.insert(
				rigConnections,
				animator.AnimationPlayed:Connect(function(track)
					track:Stop(0)
				end)
			)
		end
	end)
end

function Animation.Start()
	if started or not AnimationConfig.PosesEnabled then
		-- Hauptschalter aus: Standardanimation bleibt, kein PosePlayer (GetLocalPlayer liefert nil)
		return
	end
	started = true
	player.CharacterAdded:Connect(setupCharacter)
	player.CharacterRemoving:Connect(function(character)
		if character == currentCharacter then
			generation += 1
			destroyCurrent()
		end
	end)
	if player.Character then
		setupCharacter(player.Character)
	end
	require(script.AnimationDebug).Start(Animation.GetLocalPlayer, Animation.GetRigConnectionCount)
	require(script.States.GroundPoses).Start(Animation.GetLocalPlayer) -- T-109: Bodengang-Posen (eigener und fremde Charaktere)
end

-- Der PosePlayer des eigenen Charakters (nil, solange er nicht bereit ist). Folge-Tasks rufen SetPose/PlayOneShot/Reset darauf.
function Animation.GetLocalPlayer(): PosePlayer.PosePlayer?
	return current
end

-- Debug: Anzahl aktiver Verbindungen dieses Moduls (soll nach Respawns nicht wachsen).
function Animation.GetRigConnectionCount(): number
	return #rigConnections
end

return Animation
