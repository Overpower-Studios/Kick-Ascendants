--!strict
-- Physik-Koerper unabhaengig von Posen (T-124). Alle BaseParts eines Charakters ausser dem HumanoidRootPart bekommen
-- Massless = true und eine Kollisionsgruppe, die mit nichts kollidiert. Der HumanoidRootPart (2x2x1) traegt allein Welt-Kollision
-- und Masse. So veraendern Posen (Wurzelgelenk/Taille drehen Torso und Kopf) weder Kollisionsform noch Schwerpunkt.
-- Alles synchron im CharacterAdded-Handler (kein WaitForChild), damit die Werte mit der ersten Replikation beim Client ankommen.
-- Aktiv nur mit PhysicsConfig.Enabled. Kosmetik-Teile, die ein Client lokal anhaengt, sieht der Server nicht (siehe Task T-124).
-- Neu registrierte Kollisionsgruppen: isolateGroup(name) aufrufen (oder selbst mit BodyGroup auf nicht kollidierbar setzen).

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PhysicsConfig = require(ReplicatedStorage.Shared.Data.PhysicsConfig)

local CharacterPhysicsService = {}

local started = false
local characterConnections: { [Model]: { RBXScriptConnection } } = {}
local playerConnections: { [Player]: { RBXScriptConnection } } = {}
local warnedNoHumanoid: { [Model]: boolean } = {}

local function applyToPart(part: BasePart, isRoot: boolean)
	if isRoot then
		part.CollisionGroup = PhysicsConfig.DefaultGroup
		part.Massless = false
		part.CanCollide = true
	else
		part.CollisionGroup = PhysicsConfig.BodyGroup
		part.Massless = true
	end
end

local function restorePart(part: BasePart)
	part.CollisionGroup = PhysicsConfig.DefaultGroup
	part.Massless = false
end

-- BodyGroup mit jeder registrierten Gruppe (auch mit sich selbst) auf nicht kollidierbar setzen. Idempotent.
local function isolateBodyGroup()
	for _, group in PhysicsService:GetRegisteredCollisionGroups() do
		if PhysicsService:CollisionGroupsAreCollidable(PhysicsConfig.BodyGroup, group.name) then
			PhysicsService:CollisionGroupSetCollidable(PhysicsConfig.BodyGroup, group.name, false)
		end
	end
end

-- Oeffentlich: nach jeder neu registrierten Kollisionsgruppe aufrufen.
function CharacterPhysicsService.isolateGroup(name: string)
	if not started then
		return
	end
	if PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:CollisionGroupSetCollidable(PhysicsConfig.BodyGroup, name, false)
	end
end

local function cleanup(character: Model)
	local connections = characterConnections[character]
	if connections then
		for _, connection in connections do
			connection:Disconnect()
		end
		characterConnections[character] = nil
	end
	warnedNoHumanoid[character] = nil
end

local function setupCharacter(character: Model)
	if characterConnections[character] ~= nil then
		return
	end
	local connections: { RBXScriptConnection } = {}
	characterConnections[character] = connections
	isolateBodyGroup() -- Gruppen, die seit dem Start registriert wurden

	local function isRoot(part: BasePart): boolean
		return part.Name == "HumanoidRootPart" and part.Parent == character
	end

	-- Zuerst DescendantAdded verbinden, dann durchlaufen: keine Luecke fuer Teile, die dazwischen ankommen.
	table.insert(
		connections,
		character.DescendantAdded:Connect(function(descendant)
			if descendant:IsA("BasePart") then
				applyToPart(descendant, isRoot(descendant))
			end
		end)
	)
	-- Teile, die den Charakter verlassen (Accessory abgelegt, Teil umgehaengt): zurueck auf Standardwerte.
	table.insert(
		connections,
		character.DescendantRemoving:Connect(function(descendant)
			if descendant:IsA("BasePart") and not isRoot(descendant) then
				restorePart(descendant)
			end
		end)
	)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") then
			applyToPart(descendant, isRoot(descendant))
		end
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil and not warnedNoHumanoid[character] then
		warnedNoHumanoid[character] = true
		warn("[CharacterPhysicsService] Kein Humanoid in " .. character.Name .. ": Tod-Wiederherstellung entfaellt")
	end
	if humanoid and PhysicsConfig.RestoreGroupOnDeath then
		table.insert(
			connections,
			humanoid.Died:Once(function()
				-- Tod: Teile zerfallen (BreakJointsOnDeath); in der Standardgruppe fallen sie nicht durch den Boden.
				-- Neu hinzukommende Teile nach dem Tod werden nicht mehr veraendert.
				cleanup(character)
				for _, descendant in character:GetDescendants() do
					if descendant:IsA("BasePart") and not isRoot(descendant) then
						restorePart(descendant)
					end
				end
			end)
		)
	end
	table.insert(
		connections,
		character.AncestryChanged:Connect(function()
			if character.Parent == nil then
				cleanup(character)
			end
		end)
	)
end

local function setupPlayer(player: Player)
	if playerConnections[player] then
		return
	end
	playerConnections[player] = {
		player.CharacterAdded:Connect(setupCharacter),
		player.CharacterRemoving:Connect(cleanup),
	}
	local character = player.Character
	if character then
		setupCharacter(character)
	end
end

function CharacterPhysicsService.start()
	if started or not PhysicsConfig.Enabled then
		return
	end
	started = true

	if not PhysicsService:IsCollisionGroupRegistered(PhysicsConfig.BodyGroup) then
		PhysicsService:RegisterCollisionGroup(PhysicsConfig.BodyGroup)
	end
	isolateBodyGroup()

	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		local connections = playerConnections[player]
		if connections then
			for _, connection in connections do
				connection:Disconnect()
			end
			playerConnections[player] = nil
		end
		if player.Character then
			cleanup(player.Character)
		end
	end)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
end

return CharacterPhysicsService
