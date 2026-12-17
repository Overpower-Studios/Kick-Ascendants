--!strict
-- Kristalle im Feld (T-019): Spawn an allen Fundorten, server-autoritatives Aufsammeln per Abstandspruefung.
-- Aufgesammelt wird nur von lebenden Spielern mit Team; kein Tragelimit (GDD K-5).
-- Erhaltungsregel (K-4): spawnAt erzeugt nie mehr Kristalle, als in Umlauf sind (Feld + getragen).
-- Eingelagerte Kristalle (VaultService) zaehlen mit. Wer Kristalle freigibt (Drops, Hort-Abbau):
-- erst CarriedCrystals/Stored senken, dann spawnAt aufrufen.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalData = require(Shared.Data.CrystalMode)
local FlightConfig = require(Shared.Data.FlightConfig)
local Remotes = require(Shared.Remotes)
local MatchStats = require(script.Parent.Parent.Parent.Match.MatchStats)
local ServerTeleport = require(script.Parent.Parent.Parent.Movement.ServerTeleport)
local VaultService = require(script.Parent.VaultService)

local TAG_CRYSTAL = "Crystal"
local TAG_CRYSTAL_SPAWN = "CrystalSpawn"
local ATTR_HOME_SPAWN = "HomeSpawn"
local ATTR_CARRIED = "CarriedCrystals"
local ATTR_IS_DROP = "IsDrop"
local FOLDER_NAME = "Crystals"
local CRYSTAL_SIZE = Vector3.new(1.5, 2.5, 1.5) -- Platzhalter
local CRYSTAL_COLOR = Color3.fromRGB(190, 230, 235) -- neutral, keine Teamfarbe

type Track = { position: Vector3, character: Model, team: Team, time: number }

local CrystalField = {}
CrystalField.ATTR_HOME_SPAWN = ATTR_HOME_SPAWN -- geteilt mit CrystalDrops

local crystals: { [BasePart]: boolean } = {}
local count = 0
local tracks: { [Player]: Track } = {}
local checkConnection: RBXScriptConnection? = nil
local playerConnection: RBXScriptConnection? = nil
local teleportConnection: RBXScriptConnection? = nil

local function getFolder(): Folder
	local folder = Workspace:FindFirstChild(FOLDER_NAME)
	if folder then
		return folder :: Folder
	end
	local new = Instance.new("Folder")
	new.Name = FOLDER_NAME
	new.Parent = Workspace
	return new
end

local function carriedOf(player: Player): number
	local value = player:GetAttribute(ATTR_CARRIED)
	return if type(value) == "number" then value else 0
end

local function totalCarried(): number
	local sum = 0
	for _, player in Players:GetPlayers() do
		sum += carriedOf(player)
	end
	return sum
end

local function findSpawn(name: string): BasePart?
	for _, marker in CollectionService:GetTagged(TAG_CRYSTAL_SPAWN) do
		if marker.Name == name and marker:IsA("BasePart") then
			return marker
		end
	end
	return nil
end

local function remove(crystal: BasePart)
	if crystals[crystal] then
		crystals[crystal] = nil
		count -= 1
	end
	crystal:Destroy()
end

-- Erzeugt einen Kristall an `position`. Gibt nil zurueck, wenn schon alle Kristalle in Umlauf sind.
function CrystalField.spawnAt(position: Vector3, homeSpawn: string): BasePart?
	if count + totalCarried() + VaultService.getTotalStored() >= CrystalData.CrystalsInCirculation then
		return nil
	end
	local crystal = Instance.new("Part")
	crystal.Name = "Crystal"
	crystal.Size = CRYSTAL_SIZE
	crystal.Color = CRYSTAL_COLOR
	crystal.Material = Enum.Material.Neon
	crystal.Anchored = true
	crystal.CanCollide = false
	crystal.CanQuery = false
	crystal.CanTouch = false
	crystal.Position = position
	crystal:SetAttribute(ATTR_HOME_SPAWN, homeSpawn)
	CollectionService:AddTag(crystal, TAG_CRYSTAL)
	crystal.Parent = getFolder()
	crystals[crystal] = true
	count += 1
	return crystal
end

-- Gibt true zurueck, solange der Kristall im Feld liegt (nicht eingesammelt, nicht geloescht).
function CrystalField.contains(crystal: BasePart): boolean
	return crystals[crystal] == true
end

-- Name eines Fundorts, den aktuell kein Kristall im Feld (ausser `ignore`) als Heimat beansprucht.
-- `prefer` wird bevorzugt, falls frei; sonst zufaellig.
-- Sind alle beansprucht, wird irgendein Fundort geliefert (Kristalle stapeln sich dann).
function CrystalField.pickFreeSpawn(prefer: string?, ignore: BasePart?): string?
	local claimed: { [string]: boolean } = {}
	for crystal in crystals do
		local home = if crystal == ignore then nil else crystal:GetAttribute(ATTR_HOME_SPAWN)
		if type(home) == "string" then
			claimed[home] = true
		end
	end
	local free: { string } = {}
	if prefer ~= nil and not claimed[prefer] and findSpawn(prefer) then
		return prefer
	end
	local all: { string } = {}
	for _, marker in CollectionService:GetTagged(TAG_CRYSTAL_SPAWN) do
		if marker:IsA("BasePart") then
			table.insert(all, marker.Name)
			if not claimed[marker.Name] then
				table.insert(free, marker.Name)
			end
		end
	end
	local pool = if #free > 0 then free else all
	if #pool == 0 then
		return nil
	end
	return pool[math.random(1, #pool)]
end

-- Setzt einen Kristall an seinen Fundort zurueck (und macht ihn wieder zu einem normalen Kristall).
function CrystalField.returnHome(crystal: BasePart)
	if not crystals[crystal] then
		return
	end
	crystal:SetAttribute(ATTR_IS_DROP, nil)
	local home = crystal:GetAttribute(ATTR_HOME_SPAWN)
	local marker = if type(home) == "string" then findSpawn(home) else nil
	if marker then
		crystal.Position = marker.Position
	else
		warn("CrystalField: Fundort nicht gefunden: " .. tostring(home))
	end
end

function CrystalField.getCount(): number
	return count
end

-- Entfernt alle Kristalle im Feld und setzt CarriedCrystals aller Spieler auf 0.
function CrystalField.clearAll()
	for crystal in crystals do
		crystal:Destroy()
	end
	table.clear(crystals)
	count = 0
	for _, player in Players:GetPlayers() do
		player:SetAttribute(ATTR_CARRIED, 0)
	end
end

-- Je einen Kristall pro CrystalSpawn-Markierung.
function CrystalField.spawnAll()
	for _, marker in CollectionService:GetTagged(TAG_CRYSTAL_SPAWN) do
		if marker:IsA("BasePart") then
			CrystalField.spawnAt(marker.Position, marker.Name)
		end
	end
end

local function getRoot(player: Player): BasePart?
	if player.Team == nil then
		return nil
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Abstand von `point` zur Strecke a-b.
local function distanceToSegment(point: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local lengthSq = ab:Dot(ab)
	if lengthSq < 1e-6 then
		return (point - a).Magnitude
	end
	local t = math.clamp((point - a):Dot(ab) / lengthSq, 0, 1)
	return (point - (a + ab * t)).Magnitude
end

-- Segmenttest: Kristalle zwischen letzter und aktueller Position zaehlen mit, damit schnelle
-- Durchfluege bis zum absoluten Hoechsttempo (Momentum.AbsoluteMaxSpeed, wie der Server-Validator)
-- bei 10 Hz nicht durchrutschen. Ist die Strecke laenger als plausibel (Teleport), zaehlt nur der
-- aktuelle Punkt. Der Tempo-Multiplikator (T-014) wird bewusst nicht eingerechnet. Track entfaellt bei Tod, Respawn, Teamwechsel, Abgang.
local function checkPickups()
	local radius = CrystalData.PickupRadius
	local now = os.clock()
	local maxSpeed = FlightConfig.Momentum.AbsoluteMaxSpeed * FlightConfig.Validation.SpeedToleranceFactor
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		if not root then
			tracks[player] = nil
			continue
		end
		local origin = root.Position
		local start = origin
		local track = tracks[player]
		if track and track.character == root.Parent and track.team == player.Team then
			local plausible = maxSpeed * (now - track.time) + FlightConfig.Validation.ExtraDistancePerInterval
			if (origin - track.position).Magnitude <= plausible then
				start = track.position
			end
		end
		tracks[player] = {
			position = origin,
			character = root.Parent :: Model,
			team = player.Team :: Team,
			time = now,
		}
		local gained = 0
		local lastPosition = origin
		for crystal in crystals do
			if distanceToSegment(crystal.Position, start, origin) <= radius then
				lastPosition = crystal.Position
				remove(crystal)
				gained += 1
			end
		end
		if gained > 0 then
			player:SetAttribute(ATTR_CARRIED, carriedOf(player) + gained)
			MatchStats.add(player, "Collected", gained)
			Remotes.CrystalFeedback:FireClient(player, CrystalData.FeedbackKind.Pickup, gained, lastPosition)
		end
	end
end

-- Startet die periodische Abstandspruefung (PickupCheckRate Hz).
function CrystalField.startPickup()
	if checkConnection then
		return
	end
	local interval = 1 / CrystalData.PickupCheckRate
	local elapsed = 0
	checkConnection = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= interval then
			elapsed %= interval
			checkPickups()
		end
	end)
end

function CrystalField.stopPickup()
	if checkConnection then
		checkConnection:Disconnect()
		checkConnection = nil
		table.clear(tracks)
	end
end

-- CarriedCrystals fuer alle Spieler initialisieren (auch spaeter beitretende).
function CrystalField.init()
	if playerConnection then
		return
	end
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
	-- T-033: Server-Versetzung (Teleport, Absturz, Korrektur, Spawn) verwirft den Track; die gedachte Linie alt -> neu
	-- sammelt nichts ein, die naechste Pruefung wertet nur den aktuellen Punkt.
	teleportConnection = ServerTeleport.Teleported:Connect(function(player: Player)
		tracks[player] = nil
	end)
	playerConnection = Players.PlayerAdded:Connect(function(player)
		player:SetAttribute(ATTR_CARRIED, 0)
	end)
	for _, player in Players:GetPlayers() do
		player:SetAttribute(ATTR_CARRIED, 0)
	end
end

return CrystalField
