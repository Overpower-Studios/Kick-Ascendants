--!strict
-- Balancing-Werte des Kristall-Modus (Startwerte, siehe GDD K-1 bis K-11).
-- Distanzen in Studs, Zeiten in Sekunden.

local CrystalMode = {
	CrystalsInCirculation = 50,

	-- Tragen: kein Limit (K-5), linearer Slowdown mit Untergrenze
	SlowdownPerCrystal = 0.03,
	MinSpeedMultiplier = 0.5,
	HeavyCarryThreshold = 10, -- nur UI-Hervorhebung, kein Limit

	PickupRadius = 4,
	PickupCheckRate = 10, -- Hz, Abstandspruefung des Servers (mind. 10)

	-- Art des CrystalFeedback-Remotes (Server und Client lesen denselben Wert)
	FeedbackKind = table.freeze({
		Pickup = "Pickup",
		Deposit = "Deposit",
		Dropped = "Dropped",
		Released = "Released",
	}),
	DepositHoldTime = 1.5,
	DepositZoneRadius = 12,
	DepositDistanceTolerance = 2, -- Studs, Server-Toleranz fuer Ping beim Abstandstest
	DepositHoldTolerance = 0.3, -- Sekunden, Server-Toleranz fuer Jitter bei der Haltezeit

	-- Hort (K-6, K-7, K-11): HP ergibt sich aus dem Bestand
	VaultsPerTeam = 1,
	VaultHealthPerCrystal = 60,
	VaultDefenseRange = 25,
	VaultDefenseDamage = 25,
	VaultDefenseInterval = 1.0,
	VaultAlertCooldown = 3, -- Sekunden, max. 1 VaultAlert pro Hort

	-- Trage-Anzeige ueber Spielern (T-029)
	OverheadMaxDistance = 300,

	-- Drop bei Tod (K-1, K-3)
	DropScatterRadius = 6,
	DropLifetime = 15,
	DropWallClearance = 3, -- Studs, Mindestabstand eines Drops zu ArenaSolid-Teilen (T-051, nur Karten mit BoundsRadius)
	DropMaxPushDistance = 12, -- Studs, so weit wird eine Streu-Mitte an der Wand höchstens verschoben
	DropStepDistance = 1, -- Studs, Schrittweite beim Zurückziehen und Verschieben
	CountsCarriedAtEnd = false,
	LostOnDeathAttribute = "CrystalsLostOnDeath", -- Player-Attribut (T-038): beim Tod verlorene Kristalle, nur der Server setzt es

	-- HUD (T-028)
	VaultAlertBannerDuration = 2, -- Sekunden, Warnbanner bei VaultAlert

	-- Minimap (T-030)
	MinimapUpdateRate = 10, -- Hz, feste Aktualisierungsrate der Marker
}

-- Geschwindigkeits-Multiplikator für `carried` getragene Kristalle.
function CrystalMode.getSpeedMultiplier(carried: number): number
	return math.max(CrystalMode.MinSpeedMultiplier, 1 - CrystalMode.SlowdownPerCrystal * math.max(0, carried))
end

-- Aktuelle Hort-HP: Bestand * HP pro Kristall minus offenem Schaden, min. 0.
function CrystalMode.getVaultHealth(stored: number, pendingDamage: number): number
	return math.max(0, stored * CrystalMode.VaultHealthPerCrystal - pendingDamage)
end

return table.freeze(CrystalMode)
