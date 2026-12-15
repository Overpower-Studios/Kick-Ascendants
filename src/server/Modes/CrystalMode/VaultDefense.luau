--!strict
-- Hort-Abwehr (T-024): Jeder Hort (Tag "Vault") trifft alle VaultDefenseInterval Sekunden jeden lebenden Gegner
-- innerhalb VaultDefenseRange mit VaultDefenseDamage. Feuert auch bei leerem Hort, aber nur in
-- Running/SuddenDeath (MatchService.isFightPhase), nie in Waiting/Countdown/Ended (T-027).
-- Schaden nur ueber Humanoid:TakeDamage (Spawnschutz-ForceField aus T-018 wirkt dadurch).
-- Platzhalter-Feedback: kurzer Strahl (duenner Part) vom Hort zum Ziel.
-- Nicht Teil: finale Effekte/Sounds, Zielpriorisierung, Sichtlinie.

local Teams = game:GetService("Teams")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalModeData = require(Shared.Data.CrystalMode)
local MatchService = require(script.Parent.Parent.Parent.Match.MatchService)
local VaultService = require(script.Parent.VaultService)

local BEAM_DURATION = 0.15 -- Sekunden
local BEAM_THICKNESS = 0.4 -- Studs
local BEAM_COLOR = Color3.fromRGB(255, 80, 80)

local VaultDefense = {}

local runId = 0 -- erhoeht bei start()/stop(); beendet die alte Schleife

local function showBeam(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.1 then
		return
	end
	local beam = Instance.new("Part")
	beam.Name = "VaultDefenseBeam"
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = BEAM_COLOR
	beam.Size = Vector3.new(BEAM_THICKNESS, BEAM_THICKNESS, length)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2)
	beam.Parent = workspace
	Debris:AddItem(beam, BEAM_DURATION)
end

local function fireVault(vaultTeam: Team, vault: BasePart)
	local origin = vault.Position
	for _, player in Players:GetPlayers() do
		local team = player.Team
		local character = player.Character
		if not team or team == vaultTeam or not character then
			continue
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
			continue
		end
		if (root.Position - origin).Magnitude <= CrystalModeData.VaultDefenseRange then
			humanoid:TakeDamage(CrystalModeData.VaultDefenseDamage)
			showBeam(origin, root.Position)
		end
	end
end

function VaultDefense.start()
	runId += 1
	local myRun = runId
	task.spawn(function()
		while runId == myRun do
			task.wait(CrystalModeData.VaultDefenseInterval)
			if runId ~= myRun then
				break
			end
			if not MatchService.isFightPhase() then
				continue
			end
			for _, team in Teams:GetTeams() do
				local vault = VaultService.getVaultForTeam(team)
				if vault then
					fireVault(team, vault)
				end
			end
		end
	end)
end

function VaultDefense.stop()
	runId += 1
end

return VaultDefense
