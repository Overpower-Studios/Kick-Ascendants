--!strict
-- Hort-Verwaltung und Teamscore (T-021). Pro Hort (Tag "Vault", ein Hort je Team):
-- Attribute Team, Stored, PendingDamage, Health. Health wird nie separat gespeichert,
-- sondern immer aus Stored/PendingDamage abgeleitet (CrystalMode.getVaultHealth).
-- Teamscore = Attribut CrystalScore am Team-Objekt = Stored des Team-Horts (nur Eingelagertes zaehlt).
-- Einlagern (T-022), Abwehr (T-024), Schaden (T-025) und Anzeige (T-028) sind nicht Teil dieses Moduls.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CrystalModeData = require(Shared.Data.CrystalMode)
local MatchService = require(script.Parent.Parent.Parent.Match.MatchService)

local TAG_VAULT = "Vault"
local ATTR_TEAM = "Team"
local ATTR_STORED = "Stored"
local ATTR_PENDING = "PendingDamage"
local ATTR_HEALTH = "Health"
local ATTR_SCORE = "CrystalScore"

local VaultService = {}

local scoreEvent = Instance.new("BindableEvent")
-- Feuert (team: Team, score: number), wenn sich der Teamscore aendert.
VaultService.ScoreChanged = scoreEvent.Event

local started = false
local connections: { RBXScriptConnection } = {}
local vaults: { [string]: BasePart } = {} -- Teamname -> Hort

local function findTeam(name: string): Team?
	local team = Teams:FindFirstChild(name)
	if team and team:IsA("Team") then
		return team
	end
	return nil
end

local function getStored(vault: BasePart): number
	local value = vault:GetAttribute(ATTR_STORED)
	return if type(value) == "number" then value else 0
end

local function getPending(vault: BasePart): number
	local value = vault:GetAttribute(ATTR_PENDING)
	return if type(value) == "number" then value else 0
end

-- Schreibt Bestand, offenen Schaden und abgeleitete HP; aktualisiert den Teamscore.
local function apply(vault: BasePart, stored: number, pending: number)
	if stored <= 0 then
		stored = 0
		pending = 0 -- leerer Hort = 0 HP, kein Restschaden
	end
	vault:SetAttribute(ATTR_STORED, stored)
	vault:SetAttribute(ATTR_PENDING, pending)
	vault:SetAttribute(ATTR_HEALTH, CrystalModeData.getVaultHealth(stored, pending))

	local teamName = vault:GetAttribute(ATTR_TEAM)
	local team = if type(teamName) == "string" then findTeam(teamName) else nil
	if team and team:GetAttribute(ATTR_SCORE) ~= stored then
		team:SetAttribute(ATTR_SCORE, stored)
		scoreEvent:Fire(team, stored)
	end
end

local function registerVault(vault: Instance)
	if not vault:IsA("BasePart") then
		return
	end
	local teamName = vault:GetAttribute(ATTR_TEAM)
	if type(teamName) ~= "string" then
		warn("VaultService: Hort ohne Team-Attribut: " .. vault:GetFullName())
		return
	end
	if vaults[teamName] and vaults[teamName] ~= vault then
		warn("VaultService: mehrere Horte fuer Team " .. teamName)
		return
	end
	vaults[teamName] = vault
	apply(vault, 0, 0)
end

local function resetAll()
	for _, vault in vaults do
		apply(vault, 0, 0)
	end
end

local function onPhase(phase: MatchService.Phase)
	-- Neuer Match-Zyklus: ab Countdown beginnen alle Horte und Scores bei 0.
	if phase == "Countdown" then
		resetAll()
	end
end

function VaultService.getVaultForTeam(team: Team): BasePart?
	return vaults[team.Name]
end

function VaultService.getTeamScore(team: Team): number
	local vault = vaults[team.Name]
	return if vault then getStored(vault) else 0
end

-- Summe aller eingelagerten Kristalle (fuer die Erhaltungsregel im Feld).
function VaultService.getTotalStored(): number
	local sum = 0
	for _, vault in vaults do
		sum += getStored(vault)
	end
	return sum
end

-- Legt n Kristalle (ganzzahlig, > 0) in den Hort. Erhoeht Health automatisch um n * 60.
function VaultService.addCrystals(vault: BasePart, n: number)
	if n ~= n or math.abs(n) == math.huge then
		return -- NaN/inf ignorieren
	end
	local amount = math.floor(n)
	if amount <= 0 or vault:GetAttribute(ATTR_TEAM) == nil then
		return
	end
	apply(vault, getStored(vault) + amount, getPending(vault))
end

-- Entnimmt bis zu n Kristalle; gibt die tatsaechlich entnommene Anzahl zurueck (Bestand nie negativ).
function VaultService.removeCrystals(vault: BasePart, n: number): number
	if n ~= n or math.abs(n) == math.huge then
		return 0 -- NaN/inf ignorieren
	end
	local stored = getStored(vault)
	local amount = math.min(math.max(math.floor(n), 0), stored)
	if amount > 0 then
		apply(vault, stored - amount, getPending(vault))
	end
	return amount
end

-- Muss nach ArenaBuilder.build() und MatchService.start() (Team-Objekte) laufen.
function VaultService.start()
	if started then
		return
	end
	started = true
	for _, vault in CollectionService:GetTagged(TAG_VAULT) do
		registerVault(vault)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(TAG_VAULT):Connect(registerVault))
	table.insert(connections, MatchService.PhaseChanged:Connect(onPhase))
end

function VaultService.stop()
	if not started then
		return
	end
	started = false
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(vaults)
end

return VaultService
