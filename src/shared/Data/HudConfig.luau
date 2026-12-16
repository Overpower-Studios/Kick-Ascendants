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

export type MinimapConfig = {
	ShowArenaShapes: boolean, -- Umrisse der Karte (T-044) unter den Markern
	ShapeColor: Color3, -- Platzhalter, finale Farbe nach M5
	ShapeTransparencyLow: number, -- Transparenz auf Hoehe Bounds.Min.Y (dunkel)
	ShapeTransparencyHigh: number, -- Transparenz auf Hoehe Bounds.Max.Y (hell)
	MinShapePx: number, -- Mindestgroesse eines Umrisses in px
	BeaconStrokePx: number, -- Randstaerke der Leuchtfeuer in Teamfarbe
	WallColor: Color3, -- Mauern der Ringmauer (T-049), Platzhalter, finale Farbe nach M5
	WallTransparency: number, -- Mauern, nicht nach Hoehe abgestuft (reichen bis zur Decke)
	WindowTransparency: number, -- Fensterstuecke: heller, damit "oben offen" erkennbar ist
	OpeningTransparency: number, -- Riegel mit Durchlass
}

export type ResultConfig = {
	TableMaxWidth: number, -- virtuelle px, Gesamtbreite der Tabellen im Ergebnis-Bildschirm im Querformat
	BestRowStroke: number, -- virtuelle px, Rahmen der Zeile des besten Spielers
	RowHeight: number, -- virtuelle px, Spielerzeile (hoeher als in der Punktetafel: Platz fuer die Kennzeichnung)
}

export type RespawnConfig = {
	DimTransparency: number, -- Transparenz der Abdunkelung waehrend der Wartezeit
	BarWidth: number, -- virtuelle px
	BarHeight: number, -- virtuelle px
	MaxHoldAfterRespawn: number, -- s, so lange bleibt die Anzeige nach Ablauf hoechstens, bis CharacterAdded kommt
}

export type OverheadConfig = {
	HealthBarWidth: number, -- Billboard-px
	HealthBarHeight: number, -- Billboard-px
	HideAtFullHealth: boolean, -- Leiste bei voller HP ausblenden
	ShowEnemyHealth: boolean, -- Leiste auch ueber Gegnern (Entscheidung beim Kampf-Feature, U6)
}

export type HudConfig = {
	Health: HealthConfig,
	Scoreboard: ScoreboardConfig,
	Minimap: MinimapConfig,
	Result: ResultConfig,
	Respawn: RespawnConfig,
	Overhead: OverheadConfig,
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
		PanelMaxWidth = 760,
		RowHeight = 26,
		HeaderHeight = 30,
		StackBelowAspect = 1.2,
		NameMaxChars = 16,
		ShowCombatColumns = false,
		DebugFillRows = 0,
	},

	Minimap = {
		ShowArenaShapes = true,
		ShapeColor = Color3.fromRGB(190, 190, 195),
		ShapeTransparencyLow = 0.75,
		ShapeTransparencyHigh = 0.35,
		MinShapePx = 3,
		BeaconStrokePx = 1,
		WallColor = Color3.fromRGB(200, 200, 205),
		WallTransparency = 0.2,
		WindowTransparency = 0.6,
		OpeningTransparency = 0.6,
	},

	Result = {
		TableMaxWidth = 720,
		BestRowStroke = 3,
		RowHeight = 32,
	},

	Respawn = {
		DimTransparency = 0.55,
		BarWidth = 280,
		BarHeight = 10,
		MaxHoldAfterRespawn = 2,
	},

	Overhead = {
		HealthBarWidth = 60,
		HealthBarHeight = 6,
		HideAtFullHealth = true,
		ShowEnemyHealth = false,
	},
}

return table.freeze(config)
