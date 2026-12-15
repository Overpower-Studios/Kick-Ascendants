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

export type ScoreboardConfig = {
	RefreshRate: number, -- Hz, HP-/Respawn-Anzeige bei offener Tafel
	PanelMaxWidth: number, -- virtuelle px, Gesamtbreite der Tafel im Querformat
	RowHeight: number, -- virtuelle px
	HeaderHeight: number, -- virtuelle px, Kopfzeile je Team
	StackBelowAspect: number, -- Breite/Hoehe des Fensters; darunter stehen die Teams untereinander
	NameMaxChars: number, -- Zeichen, danach "..."
	ShowCombatColumns: boolean, -- Spalten K.O. und Kicks (bis zum Kampf-Feature aus)
	DebugFillRows: number, -- nur Studio: jedes Team mit Platzhalterzeilen auf diese Anzahl auffuellen (0 = aus)
}

export type HudConfig = {
	Health: HealthConfig,
	Scoreboard: ScoreboardConfig,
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

	Scoreboard = {
		RefreshRate = 10,
		PanelMaxWidth = 720,
		RowHeight = 26,
		HeaderHeight = 30,
		StackBelowAspect = 1.2,
		NameMaxChars = 16,
		ShowCombatColumns = false,
		DebugFillRows = 0,
	},
}

return table.freeze(config)
