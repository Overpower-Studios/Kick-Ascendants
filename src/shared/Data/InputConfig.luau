--!strict
-- Eingabebelegung (GDD, Tabelle "Steuerung pro Plattform", Entscheidung F4: Vorschlag).
-- Reserviert fuer Kampf und hier NICHT belegt: Maustasten links/rechts, E, F (Tastatur);
-- ButtonX, ButtonY, ButtonR3 (Controller).
-- Maus-Kamera und Maus-Zeigersperre sind keine KeyCodes und werden im Kamera-Modul behandelt.

export type KeyboardBindings = {
	FreeMouse: Enum.KeyCode,
	Ascend: Enum.KeyCode,
	Descend: Enum.KeyCode,
	Boost: Enum.KeyCode,
	Dash: Enum.KeyCode,
	Brake: Enum.KeyCode,
	Turn: Enum.KeyCode,
	MoveForward: Enum.KeyCode,
	MoveBackward: Enum.KeyCode,
	MoveLeft: Enum.KeyCode,
	MoveRight: Enum.KeyCode,
	Interact: Enum.KeyCode,
	Scoreboard: Enum.KeyCode,
}

export type GamepadBindings = {
	Ascend: Enum.KeyCode,
	Descend: Enum.KeyCode,
	Boost: Enum.KeyCode,
	Dash: Enum.KeyCode,
	Brake: Enum.KeyCode,
	Turn: Enum.KeyCode,
	MoveStick: Enum.KeyCode,
	CameraStick: Enum.KeyCode,
	Interact: Enum.KeyCode,
	Scoreboard: Enum.KeyCode,
}

export type DebugBindings = {
	ResetJumpCounter: Enum.KeyCode,
	TestOverride: Enum.KeyCode,
	TestUnflaggedJump: Enum.KeyCode,
	TestBlend: Enum.KeyCode,
	Measure: Enum.KeyCode,
	MomentumLog: Enum.KeyCode,
	TestMomentumHorizontal: Enum.KeyCode,
	TestMomentumLook: Enum.KeyCode,
	TestBoostOnMomentum: Enum.KeyCode,
	TestBoostOnDive: Enum.KeyCode,
	RefillBoostEnergy: Enum.KeyCode,
	PoseNext: Enum.KeyCode,
	PoseAutoCycle: Enum.KeyCode,
	PoseResetTest: Enum.KeyCode,
	SignalBurst: Enum.KeyCode,
	SignalInvalid: Enum.KeyCode,
	SignalBadObserver: Enum.KeyCode,
	SignalLateObserver: Enum.KeyCode,
}

-- Ein Touch-Button im Cluster rechts unten (T-010). Alle Masse in "Einheiten" u: 1 u = Kantenlaenge eines normalen Buttons.
-- X/Y = Abstand der Button-Mitte vom rechten bzw. unteren Rand (nach rechts bzw. oben positiv gezaehlt, ohne TouchButtonEdgeInset).
-- Action/Label sind bei reservierten Plaetzen nil.
export type TouchButtonSlot = {
	Action: string?,
	Label: string?,
	X: number,
	Y: number,
	Size: number,
}

export type InputConfig = {
	Keyboard: KeyboardBindings,
	Gamepad: GamepadBindings,
	Debug: DebugBindings,
	StickDeadzone: number,
	DoubleTapWindow: number,
	TouchJoystickRadius: number,
	TouchLeftZoneWidth: number,
	TouchKnobFraction: number,
	TouchEdgeMargin: number,
	TouchDisplayOrder: number,
	TouchMouseEchoWindow: number,
	TouchButtonDisplayOrder: number,
	TouchButtonSizeFraction: number,
	TouchButtonMinSize: number,
	TouchButtonMaxSize: number,
	TouchButtonTextFraction: number,
	TouchButtonEdgeInset: number,
	TouchButtons: { TouchButtonSlot },
	TouchReservedSlots: { TouchButtonSlot },
	StickActivation: number,
	TriggerPressThreshold: number,
	TriggerReleaseThreshold: number,
}

local config: InputConfig = {
	Keyboard = table.freeze({
		MoveForward = Enum.KeyCode.W,
		MoveBackward = Enum.KeyCode.S,
		MoveLeft = Enum.KeyCode.A,
		MoveRight = Enum.KeyCode.D,
		Ascend = Enum.KeyCode.Space, -- Steigen
		Descend = Enum.KeyCode.LeftControl, -- Sinken
		Boost = Enum.KeyCode.LeftShift, -- Schub
		Dash = Enum.KeyCode.Q, -- Haken
		Brake = Enum.KeyCode.X, -- Vollbremsung
		Turn = Enum.KeyCode.R, -- Kehre
		Interact = Enum.KeyCode.G, -- Halte-Interaktion (Modus, z. B. Einlagern), GDD F34
		Scoreboard = Enum.KeyCode.Tab, -- Punktetafel, halten (T-036, U4)
		FreeMouse = Enum.KeyCode.LeftAlt, -- Maus frei/gesperrt umschalten (Toggle, Kamera-Modul; T-003)
	}),

	Gamepad = table.freeze({
		MoveStick = Enum.KeyCode.Thumbstick1, -- linker Stick
		CameraStick = Enum.KeyCode.Thumbstick2, -- rechter Stick
		Ascend = Enum.KeyCode.ButtonA, -- A / Kreuz
		Descend = Enum.KeyCode.ButtonB, -- B / Kreis
		Boost = Enum.KeyCode.ButtonR2, -- R2 / RT
		Dash = Enum.KeyCode.ButtonR1, -- R1 / RB
		Brake = Enum.KeyCode.ButtonL2, -- L2 / LT
		Turn = Enum.KeyCode.ButtonL1, -- L1 / LB
		Interact = Enum.KeyCode.DPadUp, -- Steuerkreuz oben; Halte-Interaktion (Modus, z. B. Einlagern), GDD F34
		Scoreboard = Enum.KeyCode.DPadDown, -- Steuerkreuz unten; Punktetafel, halten (T-036, U4)
	}),

	-- Nur Debug (Studio): Numpad statt Buchstaben, damit spaetere Skill-/Kampftasten nicht kollidieren; F-Tasten
	-- sind wegen Studio-Belegungen (F5/F6/F12 u. a.) vermieden. Bei Bedarf hier umlegen.
	Debug = table.freeze({
		ResetJumpCounter = Enum.KeyCode.P, -- setzt den Sprung-Zaehler im Debug-Overlay zurueck
		TestOverride = Enum.KeyCode.KeypadOne, -- Override-Test (SetSpeedOverride), startet Messung sofort
		TestUnflaggedJump = Enum.KeyCode.KeypadTwo, -- unmarkierter Geschwindigkeitssprung -> Sprung-Zaehler
		TestBlend = Enum.KeyCode.KeypadThree, -- BlendFromCurrent; startet Messung beim naechsten Eingabewechsel
		Measure = Enum.KeyCode.KeypadFour, -- Messung scharf: startet beim naechsten Eingabewechsel
		MomentumLog = Enum.KeyCode.KeypadFive, -- Schwung-Log (Ueberschuss, Verfall, Kurvenkosten, Hoehe) an/aus (T-106)
		TestMomentumHorizontal = Enum.KeyCode.KeypadSix, -- Impuls: Debug.TestMomentumSpeed waagrecht in Blickrichtung (T-106)
		TestMomentumLook = Enum.KeyCode.KeypadSeven, -- Impuls: Debug.TestMomentumSpeed in Kamera-Blickrichtung inkl. Neigung (T-106)
		TestBoostOnMomentum = Enum.KeyCode.KeypadEight, -- Impuls Debug.TestMomentumSpeed in Blickrichtung + sofortiger Schub (T-004)
		TestBoostOnDive = Enum.KeyCode.KeypadNine, -- Impuls Debug.TestDiveSpeed in Blickrichtung + sofortiger Schub (T-004)
		RefillBoostEnergy = Enum.KeyCode.KeypadZero, -- Schubenergie voll auffuellen (T-004)
		PoseNext = Enum.KeyCode.KeypadPeriod, -- Testposen durchschalten: Neutral > TestA > TestB > TestSmear (T-107)
		PoseAutoCycle = Enum.KeyCode.KeypadPlus, -- Testposen in jedem Takt automatisch wechseln, an/aus (T-107)
		PoseResetTest = Enum.KeyCode.KeypadMinus, -- TestSmear als One-Shot, dann Reset() nach 1 Takt (T-107)
		SignalBurst = Enum.KeyCode.KeypadMultiply, -- 100 Test-Meldungen in 1 s (Rate-Limit-Test, T-108)
		SignalInvalid = Enum.KeyCode.KeypadDivide, -- Testhilfe: ungueltige Meldungen an den Server (T-108)
		SignalBadObserver = Enum.KeyCode.KeypadEnter, -- Testhilfe: Beobachter, der bei jedem Aufruf einen Fehler wirft, an/aus (T-108)
		SignalLateObserver = Enum.KeyCode.Home, -- Testhilfe: Beobachter jetzt anmelden, nachgespielten Stand ausgeben (T-108)
	}),

	StickDeadzone = 0.15, -- Anteil 0..1 des Stick-Ausschlags -- Tuning (P)
	DoubleTapWindow = 0.3, -- s; max. Abstand zweier Ascend-Tipps fuer den Doppeltipp (Flug an/aus) -- Tuning (P)
	TouchJoystickRadius = 60, -- Pixel (virtuell); Auslenkung = Abstand zum Aufsetzpunkt / Radius -- Tuning (P)
	TouchLeftZoneWidth = 0.5, -- Anteil 0..1 der Bildschirmbreite; Touches links davon = Joystick, rechts davon = Kamera-Ziehen (T-009) -- Tuning (P)
	TouchKnobFraction = 0.45, -- Anteil des Joystick-Radius; Radius des Griffs (nur Optik, T-009) -- Tuning (P)
	TouchEdgeMargin = 12, -- Pixel; Mindestabstand des Joystick-Kreises zum Bildschirmrand (Mittelpunkt wird nach innen geschoben, T-009) -- Tuning (P)
	TouchDisplayOrder = 2, -- ScreenGui.DisplayOrder des Joysticks; unter allen HUD-Elementen (Lebensleiste 3, Schub 4, Minimap 5, CrystalHud 6), damit er sie nie verdeckt (T-009)
	TouchMouseEchoWindow = 0.5, -- s; Maus-Button-Druecke bis so lange nach dem letzten Touch-Ereignis gelten als Touch-Echo und schalten nicht auf Tastatur (T-009) -- Tuning (P)
	TouchButtonDisplayOrder = 2, -- ScreenGui.DisplayOrder der Touch-Buttons; wie der Joystick unter dem HUD (3-6), die Buttons liegen unten rechts und verdecken nichts (T-010)
	TouchButtonSizeFraction = 0.15, -- Anteil der kuerzeren Bildschirmseite = 1 u (Querformat: Hoehe); danach auf Min/Max begrenzt -- Tuning (P)
	TouchButtonMinSize = 44, -- Pixel; kleinster Wert fuer 1 u (Mindestgroesse 44 x 44 pt, T-010)
	TouchButtonMaxSize = 72, -- Pixel; groesster Wert fuer 1 u (Tablets; bei 80 beruehrte die Bremse auf dem iPad den Einlager-Hinweis des HUD)
	TouchButtonTextFraction = 0.4, -- Anteil der Button-Kantenlaenge = Schriftgroesse der Platzhalter-Buchstaben -- Tuning (P)
	TouchButtonEdgeInset = 0.5, -- u; Abstand des ganzen Clusters zum rechten und unteren Rand; haelt den Randstreifen fuer Ziel-Icons/Lock-Button (Kampf, GDD U2) frei -- Tuning (P)
	-- Cluster fuer den rechten Daumen. Schub gross unten rechts; Aufwaerts/Abwaerts daneben; Haken ueber Schub; Bremse/Kehre aussen.
	TouchButtons = table.freeze({
		table.freeze({ Action = "Boost", Label = "S", X = 1.0, Y = 1.0, Size = 1.6 }),
		table.freeze({ Action = "Dash", Label = "H", X = 1.0, Y = 2.5, Size = 1.0 }),
		table.freeze({ Action = "Ascend", Label = "UP", X = 2.45, Y = 0.7, Size = 1.0 }),
		table.freeze({ Action = "Descend", Label = "DN", X = 2.45, Y = 1.85, Size = 1.0 }),
		table.freeze({ Action = "Brake", Label = "B", X = 3.6, Y = 0.7, Size = 1.0 }),
		table.freeze({ Action = "Turn", Label = "K", X = 3.6, Y = 1.85, Size = 1.0 }),
	}),
	-- Freigehaltene Plaetze fuer 2 Kampf-Buttons (Lock-Button u. a., spaeterer Task); hier wird nichts gezeichnet.
	TouchReservedSlots = table.freeze({
		table.freeze({ X = 2.45, Y = 3.0, Size = 1.0 }),
		table.freeze({ X = 3.6, Y = 3.0, Size = 1.0 }),
	}),
	StickActivation = 0.5, -- Anteil 0..1; so weit muss ein Stick ausgelenkt sein, damit das Gamepad als aktive Quelle zaehlt (Ruherauschen/Drift ignorieren, T-008); > StickDeadzone -- Tuning (P)
	TriggerPressThreshold = 0.6, -- Anteil 0..1; Trigger (R2/L2) gilt ab diesem Wert als gedrueckt (T-008) -- Tuning (P)
	TriggerReleaseThreshold = 0.4, -- Anteil 0..1; Trigger gilt unter diesem Wert wieder als losgelassen (Hysterese gegen Prellen, T-008); < TriggerPressThreshold -- Tuning (P)
}

assert(
	config.StickActivation > config.StickDeadzone and config.StickActivation <= 1,
	"InputConfig: StickActivation muss groesser als StickDeadzone und hoechstens 1 sein"
)
assert(
	config.TriggerReleaseThreshold > 0
		and config.TriggerReleaseThreshold < config.TriggerPressThreshold
		and config.TriggerPressThreshold <= 1,
	"InputConfig: Trigger-Schwellen muessen 0 < TriggerReleaseThreshold < TriggerPressThreshold <= 1 erfuellen"
)

assert(
	config.TouchLeftZoneWidth > 0 and config.TouchLeftZoneWidth < 1,
	"InputConfig: TouchLeftZoneWidth muss zwischen 0 und 1 liegen"
)
assert(
	config.TouchJoystickRadius > 0 and config.TouchKnobFraction > 0 and config.TouchKnobFraction <= 1,
	"InputConfig: TouchJoystickRadius muss > 0 und TouchKnobFraction in (0, 1] sein"
)
assert(config.TouchEdgeMargin >= 0, "InputConfig: TouchEdgeMargin darf nicht negativ sein")
assert(config.TouchMouseEchoWindow > 0, "InputConfig: TouchMouseEchoWindow muss groesser als 0 sein")
assert(
	config.TouchButtonSizeFraction > 0
		and config.TouchButtonMinSize >= 44
		and config.TouchButtonMaxSize >= config.TouchButtonMinSize
		and config.TouchButtonTextFraction > 0
		and config.TouchButtonTextFraction <= 1
		and config.TouchButtonEdgeInset >= 0,
	"InputConfig: Touch-Button-Werte ungueltig (Fraction > 0, Min >= 44, Max >= Min, EdgeInset >= 0)"
)
-- Alle Buttons und reservierten Plaetze: Groesse >= 1 u (44 pt bei Min) und keine Ueberlappung untereinander.
do
	local all: { TouchButtonSlot } = {}
	for _, slot in config.TouchButtons do
		table.insert(all, slot)
	end
	for _, slot in config.TouchReservedSlots do
		table.insert(all, slot)
	end
	for index, slot in all do
		assert(slot.Size >= 1 and slot.X - slot.Size / 2 >= 0 and slot.Y - slot.Size / 2 >= 0, "InputConfig: Touch-Button zu klein oder ausserhalb des Randes")
		for other = index + 1, #all do
			local b = all[other]
			local overlapX = math.abs(slot.X - b.X) < (slot.Size + b.Size) / 2
			local overlapY = math.abs(slot.Y - b.Y) < (slot.Size + b.Size) / 2
			assert(not (overlapX and overlapY), "InputConfig: Touch-Buttons ueberlappen sich")
		end
	end
end

return table.freeze(config)
