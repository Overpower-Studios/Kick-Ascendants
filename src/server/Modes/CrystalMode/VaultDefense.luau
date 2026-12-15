--!strict
-- Hort-Abwehr (T-024): Jeder Hort (Tag "Vault") trifft alle VaultDefenseInterval Sekunden jeden lebenden Gegner
-- innerhalb VaultDefenseRange mit VaultDefenseDamage. Feuert immer, auch bei leerem Hort.
-- Schaden nur ueber Humanoid:TakeDamage (Spawnschutz-ForceField aus T-018 wirkt dadurch).
-- Platzhalter-Feedback: kurzer Strahl (duenner Part) vom Hort zum Ziel.
-- Nicht Teil: finale Effekte/Sounds, Zielpriorisierung, Sichtlinie.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalModeData = require(Shared.Data.CrystalMode)

local TAG_VAULT = "Vault"
local ATTR_TEAM = "Team"
local BEAM_DURATION = 0.15 -- Sekunden
local BEAM_THICKNESS = 0.4 -- Studs
local BEAM_COLOR = Color3.fromRGB(255, 80, 80)

local VaultDefense = {}

local running = false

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

local function fireVault(vault: BasePart)
	local teamName = vault:GetAttribute(ATTR_TEAM)
	if type(teamName) ~= "string" then
		return
	end
	local origin = vault.Position
	for _, player in Players:GetPlayers() do
		local team = player.Team
		local character = player.Character
		if not team or team.Name == teamName or not character then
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
	if running then
		return
	end
	running = true
	task.spawn(function()
		while running do
			task.wait(CrystalModeData.VaultDefenseInterval)
			if not running then
				break
			end
			for _, vault in CollectionService:GetTagged(TAG_VAULT) do
				if vault:IsA("BasePart") then
					fireVault(vault)
				end
			end
		end
	end)
end

function VaultDefense.stop()
	running = false
end

return VaultDefense
