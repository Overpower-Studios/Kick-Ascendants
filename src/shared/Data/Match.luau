--!strict
-- Match-Grundregeln (Balancing-Startwerte, alle Zeiten in Sekunden).
-- Siehe docs/design/GDD.md, Abschnitt Kristall-Modus.

local Match = {
	TeamSize = 4,
	MatchDuration = 180,
	PreMatchCountdown = 5,
	RespawnDelay = 5,
	SpawnProtection = 2,
	FinalCountdownWarning = 20,
	SuddenDeathMax = 60,
}

return table.freeze(Match)
