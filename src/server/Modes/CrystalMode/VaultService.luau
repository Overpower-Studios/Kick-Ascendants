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
local Remotes = require(Shared.Remotes)
local MatchService = require(script.Parent.Parent.Parent.Match.MatchService)
local MatchStats = require(script.Parent.Parent.Parent.Match.MatchStats)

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
local lastAlert: { [string]: number } = {} -- Teamname -> os.clock() des letzten VaultAlert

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

-- Schaden am Hort (T-025). Je VaultHealthPerCrystal Schaden faellt ein eingelagerter Kristall als Drop neben den
-- Hort. Angefangener Schaden bleibt (PendingDamage), keine Regeneration. Nur in Kampfphasen; keine Eigenschaeden;
-- leerer Hort ignoriert. attacker == nil (z. B. Debug) ist erlaubt.
function VaultService.applyDamage(vault: BasePart, amount: number, attacker: Player?)
	if amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	if not MatchService.isFightPhase() then
		return
	end
	local teamName = vault:GetAttribute(ATTR_TEAM)
	if type(teamName) ~= "string" or vaults[teamName] ~= vault then
		return
	end
	if attacker and attacker.Team ~= nil and attacker.Team.Name == teamName then
		return
	end
	local stored = getStored(vault)
	if stored <= 0 then
		return
	end

	local perCrystal = CrystalModeData.VaultHealthPerCrystal
	local pending = getPending(vault) + amount
	local released = math.min(stored, math.floor(pending / perCrystal))
	pending -= released * perCrystal
	if attacker and released > 0 then
		MatchStats.add(attacker, "VaultReleased", released) -- vor apply(): ScoreChanged kann das Match beenden
	end
	-- Erst Bestand senken (Erhaltungsregel), danach Drops spawnen. Leer -> apply() verwirft den Restschaden.
	-- Nur ein apply()-Aufruf: ScoreChanged feuert einmal (CrystalOutcome im SuddenDeath).
	apply(vault, stored - released, pending)

	if released > 0 and MatchService.isFightPhase() then -- ScoreChanged kann das Match beendet haben
		local CrystalDrops = require(script.Parent.CrystalDrops) -- lazy: CrystalDrops -> CrystalField -> VaultService
		local center = vault.Position + Vector3.yAxis * (vault.Size.Y / 2 + CrystalModeData.DropScatterRadius / 2)
		CrystalDrops.spawnDrops(center, released)
	end

	local now = os.clock()
	local last = lastAlert[teamName]
	if last == nil or now - last >= CrystalModeData.VaultAlertCooldown then
		lastAlert[teamName] = now
		local team = findTeam(teamName)
		if team then
			for _, player in team:GetPlayers() do
				Remotes.VaultAlert:FireClient(player, vault:GetAttribute(ATTR_HEALTH))
			end
		end
	end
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
	table.clear(lastAlert)
end

return VaultService
