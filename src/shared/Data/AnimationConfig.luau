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
	SignalBurstCount: number,
	SignalBurstSeconds: number,
	SignalBurstKind: string,
	LateObserverSeconds: number,
	PresenceBillboardInterval: number,
	PresenceBillboardBackgroundTransparency: number,
	PresenceBillboardBackgroundColor: Color3,
	PresenceBillboardSize: UDim2,
	PresenceBillboardOffset: Vector3,
	PresenceBillboardMaxDistance: number,
	PresenceBillboardTextSize: number,
}

export type AnimationConfig = {
	PosesEnabled: boolean,
	PoseRate: number,
	InbetweenCount: number,
	BigChangeAngle: number,
	SmearHoldTicks: number,
	SmearStretch: number,
	ImpactHoldTicks: number,
	NeutralPose: string,
	GroundProbeLength: number,
	GroundContactDistance: number,
	InbetweenFactor: number,
	RigWaitTimeout: number,
	AnimateWaitTimeout: number,
	AnimatorWaitTimeout: number,
	TorsoJointMaxAngle: { [string]: number },
	TickPriority: { Default: number, PosePlayer: number },
	Debug: DebugConfig,
}

local config: AnimationConfig = {
	-- bool; Hauptschalter fuer das Posen-System. false = Roblox-Standardanimation bleibt (main bleibt spielbar, bis T-108/T-109
	-- echte Posen und Replikation liefern). Fuer den T-107-Playtest lokal auf true setzen. T-109 schaltet ihn dauerhaft ein.
	PosesEnabled = false,
	PoseRate = 12, -- Posen/s; Takt, in dem Gelenk-Posen neu berechnet werden (Choppy-Look; 8-24 testen) -- Tuning (P)
	InbetweenCount = 0, -- 0 = keine Zwischenpose, 1 = genau ein Zwischentakt bei grossem Wechsel (mehr wird als 1 behandelt) -- Tuning (P)
	BigChangeAngle = 60, -- Grad; Gelenk-Unterschied, ab dem ein Wechsel als gross gilt (nur relevant bei InbetweenCount >= 1) -- Tuning (P)
	SmearHoldTicks = 1, -- Takte; Dauer eines Smear-Takts (genutzt ab T-109) -- Tuning (P)
	SmearStretch = 0.6, -- Studs; Versatz im Gelenk fuer den gedehnten Smear-Takt -- Tuning (P)
	ImpactHoldTicks = 2, -- Takte; Haltedauer der Impact-Pose (genutzt ab T-112) -- Tuning (P)
	NeutralPose = "Neutral", -- Name der Grundpose (Ziel von Reset())
	GroundProbeLength = 4, -- Studs unter den Fuessen; Laenge des Bodenstrahls (T-108), liefert groundDistance -- Tuning (P)
	GroundContactDistance = 0.6, -- Studs; Fuss-Abstand zum Boden, bis zu dem grounded = true gilt -- Tuning (P)
	InbetweenFactor = 0.5, -- Anteil der Strecke im Zwischentakt (0.5 = halbe Strecke) -- Tuning (P)
	RigWaitTimeout = 10, -- s; Warten auf Humanoid/Fuesse beim Spawn
	AnimateWaitTimeout = 3, -- s; Warten auf das Animate-Skript
	AnimatorWaitTimeout = 3, -- s; Warten auf den Animator
	-- Grad; maximale Drehung der Rumpf-Gelenke (Physik-Entscheidung T-107: Rumpf/Kopf haben Masse und Kollision, Posen duerfen
	-- den Physik-Koerper nicht merklich veraendern). Groessere Winkel erst nach Massless/Kollisionsgruppe-Umbau (T-110/T-111).
	TorsoJointMaxAngle = table.freeze({ Root = 15, Waist = 35, Neck = 45 }),
	TickPriority = table.freeze({ Default = 0, PosePlayer = 100 }), -- Takt-Reihenfolge: niedrig zuerst; Zustandslogik vor PosePlayer
	Debug = table.freeze({
		Enabled = RunService:IsStudio(), -- bool; Debug-Tasten und Overlay-Zeilen, nur Studio
		AutoCycleTestPoses = table.freeze({ "TestA", "TestB" }), -- Auto-Wechsel: pro Takt die naechste Pose (misst Pose-Updates/s)
		ResetTestOneShotTicks = 6, -- Takte; Dauer des One-Shots beim Reset-Test (wird vorzeitig per Reset() abgebrochen)
		ResetTestDelayTicks = 1, -- Takte bis zum Reset()-Aufruf im Reset-Test
		RateWindowSeconds = 1, -- s; Messfenster fuer die Raten im Overlay
		SignalBurstCount = 100, -- Meldungen; Debug-Taste Rate-Limit-Test (T-108)
		SignalBurstSeconds = 1, -- s; Dauer des Rate-Limit-Tests (T-108)
		SignalBurstKind = "Takeoff", -- Art der Test-Meldungen im Burst (muss in FlightConfig.Effects.Net.EventKinds stehen)
		LateObserverSeconds = 1, -- s; Spaet-Beobachter meldet sich nach dieser Zeit ab (T-108)
		PresenceBillboardInterval = 0.1, -- s; Aktualisierungstakt des Debug-Billboards
		PresenceBillboardBackgroundTransparency = 0.5, -- 0..1
		PresenceBillboardBackgroundColor = Color3.new(0, 0, 0),
		PresenceBillboardSize = UDim2.fromOffset(260, 90), -- Pixel; Debug-Billboard ueber fremden Charakteren (T-108)
		PresenceBillboardOffset = Vector3.new(0, 4, 0), -- Studs ueber dem HumanoidRootPart
		PresenceBillboardMaxDistance = 400, -- Studs; darueber ausgeblendet
		PresenceBillboardTextSize = 14, -- Pixel
	}),
}

assert(config.PoseRate > 0, "AnimationConfig: PoseRate muss groesser als 0 sein")
assert(config.InbetweenCount >= 0 and config.BigChangeAngle >= 0, "AnimationConfig: Zwischenpose-Werte ungueltig")
assert(config.SmearHoldTicks >= 1 and config.ImpactHoldTicks >= 1, "AnimationConfig: Haltedauern muessen >= 1 Takt sein")

return table.freeze(config)
