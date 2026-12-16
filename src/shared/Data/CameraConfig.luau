--!strict
-- Kamera-Werte fuer den Flug (siehe docs/design/GDD.md, Abschnitt "Kamera").
-- Alle Werte: Tuning (P) = Annahme des Planners, Tuning (R) = Vorschlag aus der Recherche.

export type CameraConfig = {
	Distance: number,
	ShoulderOffsetRight: number,
	ShoulderOffsetUp: number,
	MaxPitchDegrees: number,
	MouseSensitivity: number,
	CollisionPadding: number,
	MinDistance: number,
	GamepadTurnSpeed: number,
	TouchSensitivity: number,
	BaseFov: number,
	BoostFov: number,
	FovTransitionTime: number,
}

local config: CameraConfig = {
	Distance = 14, -- Studs; Abstand Kamera-Charakter -- Tuning (P)
	ShoulderOffsetRight = 2, -- Studs; Kamera sitzt um diesen Wert rechts hinter dem Charakter (positiv = Kamera rechts), er erscheint links der Bildmitte -- Tuning (P)
	ShoulderOffsetUp = 2, -- Studs; Kamera sitzt um diesen Wert ueber dem Charakter, er erscheint unterhalb der Bildmitte -- Tuning (P)
	MaxPitchDegrees = 80, -- Grad; Neigungsgrenze nach oben und unten -- Tuning (P)
	MouseSensitivity = 0.3, -- Grad/Pixel -- Tuning (P)
	CollisionPadding = 0.5, -- Studs; Radius der Kollisions-Kugel / Abstand der Kamera vor Hindernissen -- Tuning (P), ergaenzt in T-003
	MinDistance = 1.5, -- Studs; unterhalb dieses Kamera-Abstands wird der eigene Charakter lokal ausgeblendet -- Tuning (P), ergaenzt in T-003
	GamepadTurnSpeed = 180, -- Grad/s bei vollem Stick -- Tuning (P)
	TouchSensitivity = 0.4, -- Grad/Pixel -- Tuning (P)
	BaseFov = 70, -- Grad; Grund-FOV -- Tuning (P)
	BoostFov = 80, -- Grad; FOV waehrend Schub -- Tuning (R)
	FovTransitionTime = 0.15, -- s; FOV-Uebergang -- Tuning (P)
}

assert(
	config.BaseFov > 0 and config.BoostFov > config.BaseFov and config.BoostFov <= 120 and config.FovTransitionTime > 0,
	"CameraConfig: 0 < BaseFov < BoostFov <= 120 (Roblox-Maximum) und FovTransitionTime > 0 erwartet"
)

return table.freeze(config)
