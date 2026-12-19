--!strict
-- Tempo-Modifikator, Server-Seite (T-014): Spielmodi senken das Bewegungstempo eines Spielers serverseitig (z. B. Kristall-Tragen).
--
-- NUTZUNG (fuer Modi, z. B. Kristall-Modus T-020):
--   local SpeedModifiers = require(ServerScriptService.Server.Movement.SpeedModifiers)
--   SpeedModifiers.SetModifier(player, "CrystalCarry", CrystalMode.getSpeedMultiplier(carried)) -- bei jeder Aenderung
--   SpeedModifiers.ClearModifier(player, "CrystalCarry")                                         -- Quelle entfernen
-- Regeln:
--   * Modi setzen NUR ueber SetModifier/ClearModifier, mit einer EIGENEN sourceId (z. B. "CrystalCarry"), nie das Attribut direkt.
--   * Mehrere Quellen werden multipliziert; das Ergebnis liegt in [FlightConfig.SpeedModifier.MinMultiplier, 1]. Eine einzelne
--     Quelle ueber 1 zaehlt als 1 (Erhoehungen sind nicht vorgesehen); Werte <= 0 oder NaN werden abgelehnt (false, Warnung).
--   * Der Multiplikator haengt am Player, nicht am Charakter: er bleibt nach einem Respawn erhalten. Beim Verlassen werden die
--     Eintraege entfernt.
--   * Der Wert wird als Player-Attribut FlightConfig.Attributes.FlightSpeedMultiplier an alle Clients repliziert (den Namen immer
--     ueber die Config lesen; der Wert wirkt trotz des Namens in ALLEN Zustaenden: Flug, Segelabstieg, Bodengang). Der Client
--     (SpeedScale) skaliert damit alle Tempi und Schwung-Grenzen, der FlightValidator rechnet mit derselben Skalierung.
--   * Keine Rueckmeldung ueber den Client: Der Server ist die einzige Quelle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlightConfig = require(ReplicatedStorage.Shared.Data.FlightConfig)

local SpeedModifiers = {}

local sources: { [Player]: { [string]: number } } = {}
local removing: { [Player]: boolean } = {} -- Spieler im Abgang: SetModifier wird ignoriert (kein Leak)
local started = false

-- Produkt aller Quellen, geklemmt auf [MinMultiplier, 1].
local function compute(player: Player): number
	local product = 1
	local own = sources[player]
	if own then
		for _, value in own do
			product *= value
		end
	end
	return math.clamp(product, FlightConfig.SpeedModifier.MinMultiplier, 1)
end

local function publish(player: Player)
	player:SetAttribute(FlightConfig.Attributes.FlightSpeedMultiplier, compute(player))
end

-- Setzt (oder ersetzt) die Quelle `sourceId` des Spielers. Gibt false bei ungueltigen Werten zurueck.
function SpeedModifiers.SetModifier(player: Player, sourceId: string, multiplier: number): boolean
	if player.Parent ~= Players or removing[player] then
		return false
	end
	if type(sourceId) ~= "string" or sourceId == "" then
		warn("SpeedModifiers.SetModifier: sourceId muss ein nicht leerer String sein")
		return false
	end
	if type(multiplier) ~= "number" or multiplier ~= multiplier or multiplier <= 0 then
		warn(string.format("SpeedModifiers.SetModifier: ungueltiger Multiplikator fuer Quelle %s (erwartet Zahl > 0)", sourceId))
		return false
	end
	local own = sources[player]
	if own == nil then
		own = {}
		sources[player] = own
	end
	own[sourceId] = math.min(multiplier, 1)
	publish(player)
	return true
end

-- Entfernt die Quelle `sourceId` (unbekannte Quelle: nichts passiert).
function SpeedModifiers.ClearModifier(player: Player, sourceId: string)
	local own = sources[player]
	if own == nil or own[sourceId] == nil then
		return
	end
	own[sourceId] = nil
	publish(player)
end

-- Aktueller Gesamt-Multiplikator des Spielers in [MinMultiplier, 1] (1 ohne Quellen). Fuer den FlightValidator.
function SpeedModifiers.Get(player: Player): number
	return compute(player)
end

-- Einmal starten (init.server): raeumt die Eintraege beim Verlassen auf.
function SpeedModifiers.start()
	if started then
		return
	end
	started = true
	Players.PlayerRemoving:Connect(function(player: Player)
		removing[player] = true
		sources[player] = nil
		-- Spaeter laufende PlayerRemoving-Handler anderer Module koennen SetModifier nicht mehr wirksam aufrufen (removing);
		-- nach dem Abgang zusaetzlich leeren und die Markierung loesen.
		task.defer(function()
			sources[player] = nil
			removing[player] = nil
		end)
	end)
end

return SpeedModifiers
