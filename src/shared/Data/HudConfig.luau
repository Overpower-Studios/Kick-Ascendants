--!strict
-- Werte fuer die Match-HUD (siehe docs/design/GDD.md, Abschnitt "Game-UI im Match (Prototyp)").
-- Spaetere UI-Tasks (T-035 bis T-039) ergaenzen hier eigene Abschnitte.
-- Alle Werte: Tuning (P) = Annahme des Planners.

export type HealthConfig = {
	LowHealthFraction: number, -- Anteil der Max-HP, unter dem die Warnfarbe gilt
	DamageFlashDuration: number, -- s, Aufblitzen der Fuellung bei Schaden
	TrailDelay: number, -- s, Wartezeit, bevor der Nachlauf-Balken schrumpft
	TrailDrainTime: number, -- s, Dauer des Schrumpfens auf den neuen Wert
	BarHeight: number, -- virtuelle px
	TextSize: number, -- virtuelle px
}

export type HudConfig = {
	Health: HealthConfig,
}

local config: HudConfig = {
	Health = {
		LowHealthFraction = 0.3,
		DamageFlashDuration = 0.25,
		TrailDelay = 0.4,
		TrailDrainTime = 0.3,
		BarHeight = 18,
		TextSize = 14,
	},
}

return table.freeze(config)
