--!strict
-- Kamera-Werte fuer den Flug (siehe docs/design/GDD.md, Abschnitt "Kamera").
-- Alle Werte: Tuning (P) = Annahme des Planners, Tuning (R) = Vorschlag aus der Recherche.

export type CameraConfig = {
	Distance: number,
	ShoulderOffsetRight: number,
	ShoulderOffsetUp: number,
	MaxPitchDegrees: number,
	MouseSensitivity: number,
	GamepadTurnSpeed: number,
	TouchSensitivity: number,
	BaseFov: number,
	BoostFov: number,
	FovTransitionTime: number,
}

local config: CameraConfig = {
	Distance = 14, -- Studs; Abstand Kamera-Charakter -- Tuning (P)
	ShoulderOffsetRight = 2, -- Studs; Schulter-Versatz nach rechts -- Tuning (P)
	ShoulderOffsetUp = 2, -- Studs; Schulter-Versatz nach oben -- Tuning (P)
	MaxPitchDegrees = 80, -- Grad; Neigungsgrenze nach oben und unten -- Tuning (P)
	MouseSensitivity = 0.3, -- Grad/Pixel -- Tuning (P)
	GamepadTurnSpeed = 180, -- Grad/s bei vollem Stick -- Tuning (P)
	TouchSensitivity = 0.4, -- Grad/Pixel -- Tuning (P)
	BaseFov = 70, -- Grad; Grund-FOV -- Tuning (P)
	BoostFov = 80, -- Grad; FOV waehrend Schub -- Tuning (R)
	FovTransitionTime = 0.15, -- s; FOV-Uebergang -- Tuning (P)
}

return table.freeze(config)
