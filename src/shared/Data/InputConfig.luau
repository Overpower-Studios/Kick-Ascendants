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
}

export type InputConfig = {
	Keyboard: KeyboardBindings,
	Gamepad: GamepadBindings,
	Debug: DebugBindings,
	StickDeadzone: number,
	DoubleTapWindow: number,
	TouchJoystickRadius: number,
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
	}),

	StickDeadzone = 0.15, -- Anteil 0..1 des Stick-Ausschlags -- Tuning (P)
	DoubleTapWindow = 0.3, -- s; max. Abstand zweier Ascend-Tipps fuer den Doppeltipp (Flug an/aus) -- Tuning (P)
	TouchJoystickRadius = 60, -- Pixel -- Tuning (P)
}

return table.freeze(config)
