--!strict
-- Eingabebelegung (GDD, Tabelle "Steuerung pro Plattform", Entscheidung F4: Vorschlag).
-- Reserviert fuer Kampf und hier NICHT belegt: Maustasten links/rechts, E, F (Tastatur);
-- ButtonX, ButtonY, ButtonR3 (Controller).
-- Maus-Kamera und Maus-Zeigersperre sind keine KeyCodes und werden im Kamera-Modul behandelt.

export type KeyboardBindings = {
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
	}),

	StickDeadzone = 0.15, -- Anteil 0..1 des Stick-Ausschlags -- Tuning (P)
	DoubleTapWindow = 0.3, -- s; max. Abstand zweier Ascend-Tipps fuer den Doppeltipp (Flug an/aus) -- Tuning (P)
	TouchJoystickRadius = 60, -- Pixel (virtuell); Auslenkung = Abstand zum Aufsetzpunkt / Radius -- Tuning (P)
	TouchLeftZoneWidth = 0.5, -- Anteil 0..1 der Bildschirmbreite; Touches links davon = Joystick, rechts davon = Kamera-Ziehen (T-009) -- Tuning (P)
	TouchKnobFraction = 0.45, -- Anteil des Joystick-Radius; Radius des Griffs (nur Optik, T-009) -- Tuning (P)
	TouchEdgeMargin = 12, -- Pixel; Mindestabstand des Joystick-Kreises zum Bildschirmrand (Mittelpunkt wird nach innen geschoben, T-009) -- Tuning (P)
	TouchDisplayOrder = 2, -- ScreenGui.DisplayOrder des Joysticks; unter allen HUD-Elementen (Lebensleiste 3, Schub 4, Minimap 5, CrystalHud 6), damit er sie nie verdeckt (T-009)
	TouchMouseEchoWindow = 0.5, -- s; Maus-Button-Druecke bis so lange nach dem letzten Touch-Ereignis gelten als Touch-Echo und schalten nicht auf Tastatur (T-009) -- Tuning (P)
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

return table.freeze(config)
