--!strict
-- Match-Grundregeln (Balancing-Startwerte, alle Zeiten in Sekunden).
-- Siehe docs/design/GDD.md, Abschnitt Kristall-Modus.

local Match = {
	TeamSize = 4,
	MatchDuration = 180,
	PreMatchCountdown = 5,
	RespawnDelay = 10,
	SpawnProtection = 2,
	FinalCountdownWarning = 20,
	SuddenDeathMax = 60,
	MinPlayersToStart = 1, -- Prototyp: Match startet mit dem ersten Spieler
	EndScreenDuration = 10,

	-- Spieler-Statistik pro Match (T-035). Stat-ID -> Player-Attribut (vom Server gespiegelt).
	Stats = {
		Order = { "Deposited", "Collected", "VaultReleased", "Deaths", "Knockouts", "Kicks" },
		Attributes = {
			Deposited = "StatDeposited",
			Collected = "StatCollected",
			VaultReleased = "StatVaultReleased",
			Deaths = "StatDeaths",
			Knockouts = "StatKnockouts",
			Kicks = "StatKicks",
		},
		-- Punkte je Zaehlereinheit fuer "Bester Spieler" (Auswertung in T-037, Entscheidung U5).
		BestWeights = {
			Deposited = 1,
			VaultReleased = 1,
			Knockouts = 2,
			Collected = 0,
			Deaths = 0,
			Kicks = 0,
		},
	},
}

return table.freeze(Match)
