--!strict
-- Animations-Werte (GDD "Movement-Animation & VFX", T-107). Alle Zahlen sind Tuning-Startwerte des Planners.
-- Gemeinsam genutzt (shared): Client-Posen (src/client/Animation) und spaeter Effekte (src/client/Vfx).

local RunService = game:GetService("RunService")

export type DebugConfig = {
	Enabled: boolean,
	AutoCycleTestPoses: { string },
	ResetTestOneShotTicks: number,
	ResetTestDelayTicks: number,
	RateWindowSeconds: number,
}

export type AnimationConfig = {
	PoseRate: number,
	InbetweenCount: number,
	BigChangeAngle: number,
	SmearHoldTicks: number,
	SmearStretch: number,
	ImpactHoldTicks: number,
	NeutralPose: string,
	Debug: DebugConfig,
}

local config: AnimationConfig = {
	PoseRate = 12, -- Posen/s; Takt, in dem Gelenk-Posen neu berechnet werden (Choppy-Look; 8-24 testen) -- Tuning (P)
	InbetweenCount = 0, -- 0 = keine Zwischenpose, 1 = genau ein Zwischentakt bei grossem Wechsel (mehr wird als 1 behandelt) -- Tuning (P)
	BigChangeAngle = 60, -- Grad; Gelenk-Unterschied, ab dem ein Wechsel als gross gilt (nur relevant bei InbetweenCount >= 1) -- Tuning (P)
	SmearHoldTicks = 1, -- Takte; Dauer eines Smear-Takts (genutzt ab T-109) -- Tuning (P)
	SmearStretch = 0.6, -- Studs; Versatz im Gelenk fuer den gedehnten Smear-Takt -- Tuning (P)
	ImpactHoldTicks = 2, -- Takte; Haltedauer der Impact-Pose (genutzt ab T-112) -- Tuning (P)
	NeutralPose = "Neutral", -- Name der Grundpose (Ziel von Reset())
	Debug = table.freeze({
		Enabled = RunService:IsStudio(), -- bool; Debug-Tasten und Overlay-Zeilen, nur Studio
		AutoCycleTestPoses = table.freeze({ "TestA", "TestB" }), -- Auto-Wechsel: pro Takt die naechste Pose (misst Pose-Updates/s)
		ResetTestOneShotTicks = 6, -- Takte; Dauer des One-Shots beim Reset-Test (wird vorzeitig per Reset() abgebrochen)
		ResetTestDelayTicks = 1, -- Takte bis zum Reset()-Aufruf im Reset-Test
		RateWindowSeconds = 1, -- s; Messfenster fuer die Raten im Overlay
	}),
}

assert(config.PoseRate > 0, "AnimationConfig: PoseRate muss groesser als 0 sein")
assert(config.InbetweenCount >= 0 and config.BigChangeAngle >= 0, "AnimationConfig: Zwischenpose-Werte ungueltig")
assert(config.SmearHoldTicks >= 1 and config.ImpactHoldTicks >= 1, "AnimationConfig: Haltedauern muessen >= 1 Takt sein")

return table.freeze(config)
