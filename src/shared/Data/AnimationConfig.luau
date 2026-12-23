--!strict
-- Animations-Werte (GDD "Movement-Animation & VFX", T-107, T-126). Alle Zahlen sind Tuning-Startwerte des Planners.
-- Gemeinsam genutzt (shared): Client-Posen (src/client/Animation) und spaeter Effekte (src/client/Vfx).

local RunService = game:GetService("RunService")

export type DebugConfig = {
	Enabled: boolean,
	AutoCycleTestPoses: { string },
	ResetTestOneShotTicks: number,
	ResetTestDelayTicks: number,
	RateWindowSeconds: number,
	MaxJointStepDeg: number,
	TransitionStepDeg: number,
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

export type GroundPoseNames = {
	IdleA: string,
	IdleB: string,
	RunKeys: { string }, -- vier Schluesselposen eines halben Zyklus (linkes Bein): Kontakt, Tiefpunkt, Durchgang, Hochpunkt
	RunKeysMirror: { string }, -- die gespiegelte zweite Haelfte, gleiche Reihenfolge
	JumpRise: string,
	JumpApex: string,
	JumpFall: string,
	LandSoft: string,
}

export type LandConfig = {
	Frequency: number,
	Damping: number,
	FullSpeed: number,
	RootDrop: number,
	MinValue: number,
}

export type GroundConfig = {
	IdleSpeed: number,
	StrideLength: number,
	MaxStrideRate: number,
	RunFullSpeed: number,
	JumpBlendSpeed: number,
	AirDelay: number,
	MaxStepSeconds: number,
	TeleportQuietMaxSeconds: number,
	Land: LandConfig,
	PoseNames: GroundPoseNames,
}

export type SpringGroup = { Frequency: number, Damping: number }

export type SmoothingConfig = {
	Groups: { Legs: SpringGroup, Torso: SpringGroup, Arms: SpringGroup, Head: SpringGroup },
	StateBlend: number,
	AirBlend: number,
	OneShotBlendIn: number,
	OneShotBlendOut: number,
	ManeuverBlendIn: number,
	ManeuverBlendOut: number,
	MaxStepSeconds: number,
}

export type AthleticConfig = {
	BreathPeriod: number,
	BreathWaistDeg: number,
	BreathShoulderDeg: number,
	WeightShiftPeriod: number,
	WeightShiftRootRollDeg: number,
	RunLeanDeg: number,
	LeanSoftMaxDeg: number,
	WaistLeanShare: number,
	AccelLeanDegPerStudsPerS2: number,
	AccelLeanMaxDeg: number,
	AccelSmoothTime: number,
	HipBobStuds: number,
	HipBobKneeDeg: number,
	HipBobPhase: number,
	HipBobHipShare: number,
	WeightShiftPhaseOffset: number,
	HipRollDeg: number,
	TorsoTwistDeg: number,
	ArmSwingScaleMin: number,
	HeadStabilize: number,
}

export type LodConfig = {
	NearDistance: number,
	MidDistance: number,
	MidRate: number,
	FarRate: number,
	OffscreenMargin: number,
}

export type AnimationConfig = {
	PosesEnabled: boolean,
	PoseRate: number,
	SmearSeconds: number,
	SmearOvershoot: number,
	SmearStretch: number,
	ImpactHoldSeconds: number,
	NeutralPose: string,
	GroundProbeLength: number,
	GroundContactDistance: number,
	RigWaitTimeout: number,
	AnimateWaitTimeout: number,
	AnimatorWaitTimeout: number,
	PoseBudgetMs: number,
	TorsoJointMaxAngle: { [string]: number },
	TorsoJointMaxOffset: { [string]: number },
	TickPriority: { Default: number },
	FramePriority: { Presence: number, States: number, Debug: number, PosePlayer: number },
	Smoothing: SmoothingConfig,
	Athletic: AthleticConfig,
	Lod: LodConfig,
	Ground: GroundConfig,
	Debug: DebugConfig,
}

local config: AnimationConfig = {
	-- bool; Hauptschalter fuer das Posen-System. false = Roblox-Standardanimation bleibt (main bleibt spielbar). Fuer den
	-- Playtest lokal auf true setzen; das dauerhafte Einschalten (Commit) entscheidet Patrick nach dem Playtest.
	PosesEnabled = false,
	-- Posen/s; Takt fuer Effekte (src/client/Vfx) und fuer die Abtastung weit entfernter Charaktere. NICHT mehr der Posen-Takt:
	-- Posen werden seit T-126 jedes Frame berechnet und interpoliert (Feder). -- Tuning (P)
	PoseRate = 12,
	SmearSeconds = 0.06, -- s; Dauer des Ueberzieh-Anteils (Smear) eines One-Shots (genutzt ab T-111/T-113/T-114) -- Tuning (P)
	SmearOvershoot = 0.15, -- 0..1; Anteil, um den das Ziel waehrend SmearSeconds ueber die Pose hinaus gezogen wird -- Tuning (P)
	SmearStretch = 0.6, -- Studs; Versatz im Gelenk fuer den gedehnten Smear-Zustand (Testpose TestSmear) -- Tuning (P)
	ImpactHoldSeconds = 0.17, -- s; Haltedauer der Impact-Pose (genutzt ab T-112) -- Tuning (P)
	NeutralPose = "Neutral", -- Name der Grundpose (Ziel von Reset())
	GroundProbeLength = 4, -- Studs unter den Fuessen; Laenge des Bodenstrahls (T-108), liefert groundDistance -- Tuning (P)
	GroundContactDistance = 0.6, -- Studs; Fuss-Abstand zum Boden, bis zu dem grounded = true gilt -- Tuning (P)
	RigWaitTimeout = 10, -- s; Warten auf Humanoid/Fuesse beim Spawn
	AnimateWaitTimeout = 3, -- s; Warten auf das Animate-Skript
	AnimatorWaitTimeout = 3, -- s; Warten auf den Animator
	PoseBudgetMs = 0.6, -- ms pro Frame; Zielwert fuer alle Charaktere zusammen (Pruefwert im Overlay, kein Begrenzer) -- Tuning (P)
	-- Grad; maximale Drehung der Rumpf-Gelenke (Physik-Entscheidung T-107: Rumpf/Kopf haben Masse und Kollision, Posen duerfen
	-- den Physik-Koerper nicht merklich veraendern). Groessere Winkel erst nach Massless/Kollisionsgruppe-Umbau (T-124).
	TorsoJointMaxAngle = table.freeze({ Root = 15, Waist = 35, Neck = 45 }),
	-- Studs; maximaler Versatz der Rumpf-Gelenke NACH UNTEN (Y negativ; andere Achsen und nach oben immer 0). Bis T-124 = 0
	-- (Patrick, 2026-12-19, GDD AV-12 entschieden: Einfedern nur ueber Knie/Huefte/Rumpfneigung). Nach T-124 fuer Root auf ca. 0,4 heben.
	TorsoJointMaxOffset = table.freeze({ Root = 0, Waist = 0, Neck = 0 }),
	-- Takt-Reihenfolge fuer PoseClock.OnTick: niedrig zuerst.
	TickPriority = table.freeze({ Default = 0 }),
	-- Frame-Reihenfolge fuer PoseClock.OnFrame: Presence (Abtastung) vor States (Zustands-Posen) vor Debug (Test-Override) vor PosePlayer.
	FramePriority = table.freeze({ Presence = 0, States = 50, Debug = 75, PosePlayer = 100 }),
	-- Feder und Blenden (T-126). Frequenz in Hz; Daempfung 1,0 = kritisch (kein Ueberschwingen), < 1 = leichtes Nachschwingen.
	Smoothing = table.freeze({
		Groups = table.freeze({
			Legs = table.freeze({ Frequency = 7, Damping = 1.0 }),
			Torso = table.freeze({ Frequency = 5, Damping = 1.0 }), -- Root und Waist
			Arms = table.freeze({ Frequency = 4.5, Damping = 0.7 }),
			Head = table.freeze({ Frequency = 3.5, Damping = 0.8 }), -- Neck
		}),
		StateBlend = 0.15, -- s; lineare Blende der Basis bei Zustandswechseln (zusaetzlich zur Feder)
		AirBlend = 0.06, -- s; Boden <-> Luft
		OneShotBlendIn = 0.06, -- s
		OneShotBlendOut = 0.15, -- s
		ManeuverBlendIn = 0.04, -- s; erst ab T-113 genutzt
		ManeuverBlendOut = 0.12, -- s; erst ab T-113 genutzt
		MaxStepSeconds = 0.1, -- s; groesster Zeitschritt der Feder (Hitch-Schutz; Rest wird verworfen)
	}),
	-- Athletik-Schicht (T-126 Teil B): prozedurale Zusatzbewegung auf den Posen. Winkel in Grad, Laengen in Studs.
	Athletic = table.freeze({
		BreathPeriod = 3.5, -- s; Atemzug im Stand
		BreathWaistDeg = 2, -- Grad; Waist-Ausschlag beim Atmen
		BreathShoulderDeg = 2, -- Grad; Schulter-Ausschlag beim Atmen
		WeightShiftPeriod = 7, -- s; Gewichtsverlagerung im Stand
		WeightShiftRootRollDeg = 2, -- Grad; Root-Rolle bei der Gewichtsverlagerung
		RunLeanDeg = 8, -- Grad; Vorneigung bei Walk.Speed
		LeanSoftMaxDeg = 30, -- Grad; weiche Obergrenze (tanh) der Gesamt-Vorneigung dieser Schicht
		WaistLeanShare = 0.7, -- 0..1; Anteil der Vorneigung auf Waist, der Rest auf Root
		AccelLeanDegPerStudsPerS2 = 0.15, -- Grad pro (Studs/s^2) Beschleunigung in Blickrichtung (Abbremsen = Ruecklage)
		AccelLeanMaxDeg = 12, -- Grad; Obergrenze des Beschleunigungs-Anteils (beide Richtungen)
		AccelSmoothTime = 0.12, -- s; Glaettung der Beschleunigung (Presence)
		HipBobStuds = 0.15, -- Studs; senkrechtes Huefte-Wippen (wirkt nur, soweit TorsoJointMaxOffset es zulaesst)
		HipBobKneeDeg = 9, -- Grad; Ersatz bis T-124: gleiche Wippbewegung ueber Knie (Huefte +Haelfte)
		HipBobHipShare = 0.5, -- 0..1; Anteil von HipBobKneeDeg, der als Hueft-Beugung mitgeht
		WeightShiftPhaseOffset = 0.37, -- 0..1; Phasenversatz der Gewichtsverlagerung gegen den Atem
		HipBobPhase = math.pi / 2, -- rad; tiefster Punkt an den Tiefpunkt-Schluesseln (Phase 0,125 und 0,625)
		HipRollDeg = 4, -- Grad; Becken-Rolle im Lauf (sinkt zur Schwungbein-Seite)
		TorsoTwistDeg = 8, -- Grad; Waist-Gierung gegen die Huefte
		ArmSwingScaleMin = 0.5, -- Faktor des Arm-Schwungs bei Ground.RunFullSpeed (1,0 bei Walk.Speed)
		HeadStabilize = 0.7, -- 0..1; Anteil der Rumpf-Neigung/-Rolle, den der Kopf ausgleicht
	}),
	-- Pose-LOD (T-126 Teil B): Abstand Kamera -> HumanoidRootPart
	Lod = table.freeze({
		NearDistance = 120, -- Studs; bis hier jedes Frame
		MidDistance = 250, -- Studs; bis hier MidRate, darueber (und ausserhalb des Bildes) FarRate ohne Athletik-Schicht
		MidRate = 30, -- Updates/s
		FarRate = 10, -- Updates/s
		OffscreenMargin = 0.15, -- Anteil der Bildschirmgroesse; so weit ausserhalb des Bilds gilt ein Charakter noch als sichtbar
	}),
	-- Bodengang (T-109, T-126): Stehen, Laufen, Sprung, Landung; alle Zahlen Tuning-Startwerte des Planners
	Ground = table.freeze({
		IdleSpeed = 1, -- Studs/s; Horizontaltempo darunter = Stehen (absolut, unabhaengig vom Tempo-Multiplikator)
		StrideLength = 8, -- Studs pro Doppelschritt; 16 Studs/s = 2 Doppelschritte/s
		MaxStrideRate = 2.5, -- Doppelschritte/s; Deckel der Zyklus-Geschwindigkeit
		RunFullSpeed = 8, -- Studs/s; ab hier voller Lauf-Anteil (darunter Mischung Stand <-> Lauf)
		JumpBlendSpeed = 25, -- Studs/s; |Vertikaltempo| ab hier reine Steig-/Fall-Pose, darunter Mischung mit dem Scheitel
		AirDelay = 0.05, -- s; so lange ohne Bodenkontakt, dann gilt "in der Luft" (entprellt Rampen/Kanten)
		MaxStepSeconds = 0.25, -- s; groesster Zeitschritt pro Frame fuer Zyklus/Atem (Hitch-Schutz)
		TeleportQuietMaxSeconds = 1, -- s; Obergrenze: nach Teleport/Korrektur keine Landung bis zum ersten grounded (T-012)
		Land = table.freeze({
			Frequency = 4, -- Hz; Lande-Feder
			Damping = 0.5, -- Federn mit ca. 16 % Zurueckfedern
			FullSpeed = 60, -- Studs/s; Aufprall-Tempo fuer Hoechstwert 1
			RootDrop = 0.35, -- Studs; Absenken des Wurzelgelenks bei x = 1 (wirkt erst, wenn TorsoJointMaxOffset.Root > 0)
			MinValue = -0.2, -- Untergrenze der Lande-Feder (Zurueckfedern)
		}),
		PoseNames = table.freeze({
			IdleA = "GroundIdleA", -- ausgeatmet
			IdleB = "GroundIdleB", -- eingeatmet
			RunKeys = table.freeze({ "RunContactL", "RunDownL", "RunPassL", "RunUpL" }),
			RunKeysMirror = table.freeze({ "RunContactR", "RunDownR", "RunPassR", "RunUpR" }),
			JumpRise = "JumpRise",
			JumpApex = "JumpApex",
			JumpFall = "JumpFall",
			LandSoft = "LandSoft", -- additiv (Delta), Gewicht = Lande-Feder
		}),
	}),
	Debug = table.freeze({
		Enabled = RunService:IsStudio(), -- bool; Debug-Tasten und Overlay-Zeilen, nur Studio
		AutoCycleTestPoses = table.freeze({ "TestA", "TestB" }), -- Auto-Wechsel: pro Takt die naechste Pose
		ResetTestOneShotTicks = 6, -- Takte; Dauer des One-Shots beim Reset-Test (wird vorzeitig per Reset() abgebrochen)
		ResetTestDelayTicks = 1, -- Takte bis zum Reset()-Aufruf im Reset-Test
		RateWindowSeconds = 1, -- s; Messfenster fuer die Raten im Overlay
		MaxJointStepDeg = 12, -- Grad pro Frame; Pruefwert fuer den Lauf (Overlay markiert Ueberschreitung, kein Begrenzer)
		TransitionStepDeg = 20, -- Grad pro Frame; Pruefwert fuer Uebergaenge (kein Begrenzer)
		SignalBurstCount = 100, -- Meldungen; Debug-Taste Rate-Limit-Test (T-108)
		SignalBurstSeconds = 1, -- s; Dauer des Rate-Limit-Tests (T-108)
		SignalBurstKind = "Takeoff", -- Art der Test-Meldungen im Burst (muss in FlightConfig.Effects.Net.EventKinds stehen)
		LateObserverSeconds = 1, -- s; Spaet-Beobachter meldet sich nach dieser Zeit ab (T-108)
		PresenceBillboardInterval = 0.1, -- s; Aktualisierungstakt des Debug-Billboards
		PresenceBillboardBackgroundTransparency = 0.5, -- 0..1
		PresenceBillboardBackgroundColor = Color3.new(0, 0, 0),
		PresenceBillboardSize = UDim2.fromOffset(480, 240), -- Pixel; Debug-Billboard ueber fremden Charakteren (T-108, T-126)
		PresenceBillboardOffset = Vector3.new(0, 4, 0), -- Studs ueber dem HumanoidRootPart
		PresenceBillboardMaxDistance = 400, -- Studs; darueber ausgeblendet
		PresenceBillboardTextSize = 14, -- Pixel
	}),
}

assert(config.PoseRate > 0, "AnimationConfig: PoseRate muss groesser als 0 sein")
assert(config.SmearSeconds > 0 and config.ImpactHoldSeconds > 0, "AnimationConfig: Haltedauern muessen groesser als 0 sein")
assert(config.SmearOvershoot >= 0 and config.SmearOvershoot <= 1, "AnimationConfig: SmearOvershoot muss in 0..1 liegen")
for groupName, group in config.Smoothing.Groups do
	assert(group.Frequency > 0, "AnimationConfig: Smoothing.Groups." .. groupName .. ".Frequency muss groesser als 0 sein")
	assert(group.Damping >= 0.3 and group.Damping <= 1.5, "AnimationConfig: Smoothing.Groups." .. groupName .. ".Damping muss in 0.3..1.5 liegen")
end
assert(
	config.Smoothing.StateBlend >= 0 and config.Smoothing.AirBlend > 0 and config.Smoothing.MaxStepSeconds > 0,
	"AnimationConfig: Smoothing-Zeiten ungueltig"
)
assert(
	config.Ground.StrideLength > 0 and config.Ground.MaxStrideRate > 0 and config.Ground.MaxStepSeconds > 0,
	"AnimationConfig: Ground-Werte muessen groesser als 0 sein"
)
assert(
	config.Ground.RunFullSpeed > config.Ground.IdleSpeed and config.Ground.JumpBlendSpeed > 0 and config.Ground.AirDelay >= 0,
	"AnimationConfig: Ground.RunFullSpeed muss ueber IdleSpeed liegen"
)
assert(
	config.Ground.Land.Frequency > 0 and config.Ground.Land.Damping >= 0.3 and config.Ground.Land.Damping < 1 and config.Ground.Land.FullSpeed > 0,
	"AnimationConfig: Ground.Land ungueltig (Daempfung muss in 0.3..<1 liegen, die Lande-Feder muss nachschwingen)"
)
assert(#config.Ground.PoseNames.RunKeys == 4, "AnimationConfig: RunKeys braucht genau 4 Posen")
assert(#config.Ground.PoseNames.RunKeysMirror == 4, "AnimationConfig: RunKeysMirror braucht genau 4 Posen")
assert(
	config.Lod.NearDistance > 0 and config.Lod.MidDistance > config.Lod.NearDistance and config.Lod.MidRate > config.Lod.FarRate and config.Lod.FarRate > 0,
	"AnimationConfig: Lod-Werte ungueltig"
)
assert(config.Athletic.BreathPeriod > 0 and config.Athletic.WeightShiftPeriod > 0 and config.Athletic.AccelSmoothTime > 0, "AnimationConfig: Athletic-Zeiten muessen groesser als 0 sein")
assert(config.Athletic.LeanSoftMaxDeg > 0 and config.Athletic.WaistLeanShare >= 0 and config.Athletic.WaistLeanShare <= 1, "AnimationConfig: Athletic-Vorneigung ungueltig")
assert(config.FramePriority.Presence < config.FramePriority.States and config.FramePriority.States < config.FramePriority.PosePlayer, "AnimationConfig: FramePriority-Reihenfolge ungueltig")

return table.freeze(config)
