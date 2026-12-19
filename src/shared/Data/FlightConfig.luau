--!strict
-- Balancing- und Konfigurationswerte fuer den Flug (siehe docs/design/GDD.md, Abschnitt "Flug").
-- Alle Werte sind Startwerte. "Tuning (R)" = Vorschlag aus docs/research/flugsteuerung.md,
-- "Tuning (P)" = Annahme des Planners.
-- Die Tabelle ist (tief) eingefroren; zur Laufzeit nicht beschreibbar.

local RunService = game:GetService("RunService")

local InputConfig = require(script.Parent.InputConfig)

export type MoveConfig = {
	BaseSpeed: number,
	VerticalSpeed: number,
	AccelTime: number,
	DecelTime: number,
	CoastDecel: number,
	FollowCameraPitch: boolean,
}

export type MomentumConfig = {
	HeightToSpeed: number,
	CruiseCap: number,
	MaxDiveSpeed: number,
	SlowExcessDecay: number,
	FastExcessDecay: number,
	IdleExcessDecay: number,
	TurnExcessLossPerRad: number,
	MaxLateralAccel: number,
	BrakeAngleDegrees: number,
	AbsoluteMaxSpeed: number,
	HitExcessFactor: number,
	KickExcessFactor: number,
}

export type PhysicsConfig = {
	AlignResponsiveness: number,
	AlignMaxTorque: number,
	LinearMaxForce: number,
}

export type BoostConfig = {
	GroundSpeed: number,
	MomentumBonus: number,
	Speed: number,
	Duration: number,
	Cost: number,
	MaxEnergy: number,
	RegenPerSecond: number,
	RegenDelay: number,
	AttributeStep: number,
}

export type BrakeConfig = {
	TimeToStop: number,
}

export type TurnConfig = {
	Duration: number,
	Cooldown: number,
	ExcessLoss: number,
}

export type DashConfig = {
	Speed: number,
	GroundSpeed: number,
	Duration: number,
	Cooldown: number,
	EndDecel: number,
	ExcessLoss: number,
	ForwardFactor: number,
	InputDeadzone: number,
	EnergyCost: number,
	InvulnerableTime: number,
	CounterWindow: number,
}

export type SpeedModifierConfig = {
	MinMultiplier: number,
}

export type ValidationConfig = {
	SpeedToleranceFactor: number,
	CheckInterval: number,
	ExtraDistancePerInterval: number,
	ViolationsBeforeCorrection: number,
	SpawnGraceTime: number,
	ReplicationSlack: number,
	CoordinateLimit: number,
}

export type AttributesConfig = {
	BoostEnergy: string,
	IsBoosting: string,
	IsDashing: string,
	LastDashTime: string,
	FxBoosting: string,
	FxDashAt: string,
	FxState: string,
	FxBraking: string,
	FxDashDir: string,
	FxLandSpeed: string,
	FxTakeoffAt: string,
	FxFoldAt: string,
	FxReleaseAt: string,
	FxCatchAt: string,
	FxLandAt: string,
	FxTurnAt: string,
	FxTeleportAt: string,
	FxDebugAccepted: string,
	FlightSpeedMultiplier: string,
	MovementState: string,
}

-- Platzhalter-Effekte (T-013). Eine Stelle fuer alle Effekt-Referenzen (Assets) und Parameter; Folge-Tasks (T-107ff) tauschen hier aus.
export type EffectsNetConfig = {
	KindBoost: string,
	KindDash: string,
	KindBrake: string,
	KindLand: string,
	KindTeleport: string,
	StateKinds: { string },
	SwitchKinds: { string },
	EventKinds: { string },
	Kinds: { string },
	EventAttributes: { [string]: string },
	BucketSize: number,
	RefillPerSecond: number,
	BoostMaxSeconds: number,
	BrakeMaxSeconds: number,
	WarnIntervalSeconds: number,
	DirMaxLength: number,
	WaitTimeout: number,
}

export type EffectsAssetsConfig = {
	BoostParticleTexture: string,
	DashTrailTexture: string,
}

export type EffectsBoostConfig = {
	Rate: number,
	Lifetime: number,
	Speed: number,
	Size: number,
	Transparency: number,
	Color: Color3,
}

export type EffectsDashConfig = {
	TrailLifetime: number,
	WidthOffset: number,
	Color: Color3,
	Transparency: number,
}

export type EffectsConfig = {
	Net: EffectsNetConfig,
	Assets: EffectsAssetsConfig,
	Boost: EffectsBoostConfig,
	Dash: EffectsDashConfig,
	MaxVisibleDashSeconds: number,
}

export type DebugConfig = {
	ShowOverlay: boolean,
	MaxSmoothAcceleration: number,
	TestOverrideSpeed: number,
	TestOverrideDuration: number,
	TestJumpSpeed: number,
	TestBlendDuration: number,
	TestMomentumSpeed: number,
	TestDiveSpeed: number,
	MomentumLogSeconds: number,
	MeasureSeconds: number,
	MeasureArmSeconds: number,
	TakeoffMeasureSeconds: number,
	TakeoffHeightTime: number,
	TakeoffHoverFrom: number,
	JumpMinHeight: number,
	TransitionMeasureSeconds: number,
}

export type DescentConfig = {
	SinkSpeed: number,
	HorizontalSpeed: number,
	BlendTime: number,
	ExitToFlightTime: number,
	ExitLockTime: number,
	MinHeight: number,
	GroundProbeLength: number,
	ContactDistance: number,
	MinHorizontalSpeed: number,
	MinSinkSpeed: number,
	SlowRampTime: number,
	InputThreshold: number,
}

export type DiveConfig = {
	Angle: number,
	RecoverRate: number,
}

export type BlendConfig = {
	ArmThreshold: number,
	RetargetThreshold: number,
}

export type WalkConfig = {
	Speed: number,
	JumpHeight: number,
	AccelTime: number,
	DecelTime: number,
	OverspeedDecel: number,
	MaxForce: number,
	BlockedSpeedGap: number,
	BlockedTime: number,
	ExitForceHeadroom: number,
}

export type TakeoffConfig = {
	HopHeight: number,
	HopDuration: number,
}

export type StatesConfig = {
	StartState: "Ground" | "Flight",
	AutoCatchFall: boolean,
}

export type SetupConfig = {
	CharacterWaitTimeout: number,
}

export type FlightConfig = {
	Move: MoveConfig,
	Momentum: MomentumConfig,
	Physics: PhysicsConfig,
	Boost: BoostConfig,
	Brake: BrakeConfig,
	Turn: TurnConfig,
	Dash: DashConfig,
	SpeedModifier: SpeedModifierConfig,
	Validation: ValidationConfig,
	Attributes: AttributesConfig,
	Effects: EffectsConfig,
	Debug: DebugConfig,
	Blend: BlendConfig,
	Setup: SetupConfig,
	Walk: WalkConfig,
	Takeoff: TakeoffConfig,
	Descent: DescentConfig,
	Dive: DiveConfig,
	States: StatesConfig,
}

local config: FlightConfig = {
	Move = table.freeze({
		BaseSpeed = 60, -- Studs/s; Grundtempo Gleitflug -- Tuning (R)
		VerticalSpeed = 45, -- Studs/s; Steig-/Sinktempo bei reiner Hoch/Runter-Eingabe -- Tuning (P)
		AccelTime = 0.35, -- s; Zeit 0 -> Grundtempo -- Tuning (P)
		DecelTime = 0.6, -- s; T-002-Rate Grundtempo -> 0; ab T-106 nur noch fuer Zustands-Module (Abheb-Sprung), NICHT mehr fuers Loslassen -- Tuning (P)
		CoastDecel = 20, -- Studs/s^2; Ausgleiten ohne Eingabe unter Grundtempo bis Schweben (60 -> 0 in 3 s, GDD F29) -- Tuning (P)
		FollowCameraPitch = true, -- Vorwaerts folgt der Kamera-Neigung (false = horizontal); Schalter fuer F5 -- Tuning (R)
	}),

	Momentum = table.freeze({
		HeightToSpeed = 40, -- Studs/s^2; Tempo-Gewinn pro Abwaertsanteil bzw. Ueberschuss-Verlust beim Steigen -- Tuning (P)
		CruiseCap = 85, -- Studs/s; Schwung-Deckel fuer gehaltenes Tempo -- Tuning (P)
		MaxDiveSpeed = 100, -- Studs/s; Sturz-Hoechsttempo, nur im Gefaelle erreichbar -- Tuning (P)
		SlowExcessDecay = 5, -- Studs/s^2; Verfall des Ueberschusses bis CruiseCap mit Eingabe -- Tuning (P)
		FastExcessDecay = 25, -- Studs/s^2; Verfall ueber CruiseCap ohne Gefaelle -- Tuning (P)
		IdleExcessDecay = 10, -- Studs/s^2; Verfall bis CruiseCap ohne Eingabe (Ausgleiten, F29) -- Tuning (P)
		TurnExcessLossPerRad = 0.3, -- 1/rad; Ueberschuss * exp(-Wert * Kurvenwinkel) -- Tuning (P)
		MaxLateralAccel = 171, -- Studs/s^2; max. seitliche Beschleunigung bei Ueberschuss (= BaseSpeed/AccelTime) -- Tuning (P)
		BrakeAngleDegrees = 120, -- Grad; Eingabe mehr als so weit gegen die Flugrichtung (S) bremst den Ueberschuss mit der normalen Rampenrate statt zu drehen -- Tuning (P)
		AbsoluteMaxSpeed = 150, -- Studs/s; Klemme fuer den Gesamtvektor, einziger Wert fuer T-012 -- Tuning (P)
		HitExcessFactor = 0, -- Faktor auf den Ueberschuss bei Treffer (Kampf-Feature, hier ungenutzt) -- Tuning (P)
		KickExcessFactor = 0.5, -- Faktor auf den Ueberschuss beim eigenen Kick (Kampf-Feature, hier ungenutzt) -- Tuning (P)
	}),

	Physics = table.freeze({
		AlignResponsiveness = 25, -- AlignOrientation.Responsiveness (dimensionslos) -- Tuning (P)
		AlignMaxTorque = 100000, -- AlignOrientation.MaxTorque (Krafteinheit); gross genug, um nie zu limitieren -- Tuning (P)
		LinearMaxForce = 1000000, -- LinearVelocity.MaxForce (Krafteinheit); gross genug, um nie zu limitieren -- Tuning (P)
	}),

	Boost = table.freeze({
		Speed = 110, -- Studs/s; Flug-Schub: Tempo waehrend Schub ohne Schwung (Schub = max(Speed, Schwung-Tempo + MomentumBonus)) -- Tuning (R)
		GroundSpeed = 110, -- Studs/s; Boden-/Segelabstieg-Schub: waagrechtes Tempo waehrend Schub (T-004) -- Tuning (P)
		MomentumBonus = 15, -- Studs/s; Flug-Schub auf Schwung: gehaltenes Tempo + Bonus, Obergrenze MaxDiveSpeed + Bonus = 115 (T-004) -- Tuning (P)
		Duration = 0.6, -- s; Dauer eines Schub-Stosses -- Tuning (P)
		Cost = 25, -- Energie; Kosten pro Schub -- Tuning (R)
		MaxEnergy = 100, -- Energie; Maximum Schubenergie -- Tuning (R)
		RegenPerSecond = 15, -- Energie/s; Regeneration -- Tuning (R)
		RegenDelay = 0.8, -- s; Pause nach Schub vor Regeneration -- Tuning (R)
		AttributeStep = 0.5, -- Energie; Attribut BoostEnergy wird bei der Regeneration erst ab dieser Aenderung neu gesetzt (HUD-Refresh, T-004) -- Tuning (P)
	}),

	Brake = table.freeze({
		TimeToStop = 0.25, -- s; Vollbremsung bis Stillstand -- Tuning (R)
	}),

	Turn = table.freeze({
		Duration = 0.2, -- s; Dauer der 180-Grad-Drehung -- Tuning (R)
		Cooldown = 0.5, -- s; Abklingzeit Kehre -- Tuning (P)
		ExcessLoss = 0.61, -- Anteil des Ueberschusses, den eine ganze Kehre (180 Grad) kostet; = 1 - e^(-TurnExcessLossPerRad * pi), wie eine normale 180-Grad-Kurve -- Tuning (P)
	}),

	Dash = table.freeze({
		Speed = 140, -- Studs/s; Haken-Tempo im Flug (zaehlt zur absoluten Klemme) -- Tuning (P)
		GroundSpeed = 140, -- Studs/s; Haken-Tempo am Boden und im Segelabstieg (waagrecht, T-007) -- Tuning (P)
		Duration = 0.2, -- s; Dauer (ca. 28 Studs) -- Tuning (P)
		Cooldown = 1.0, -- s; Abklingzeit Haken -- Tuning (P)
		EndDecel = 450, -- Studs/s^2; Auslauf-Rate nach dem Haken in allen Zustaenden (140 -> 0 in ca. 0,31 s, GDD F25, T-007) -- Tuning (P)
		ExcessLoss = 0.1, -- Anteil des gehaltenen Schwung-Ueberschusses, den ein Haken kostet (T-007) -- Tuning (P)
		ForwardFactor = 0, -- NUR 0 oder 1 (Schalter): 0 = Haken ohne Vorwaertsanteil (nur seitlich/vertikal/rueckwaerts; Ausweichmanoever, kein Tempo-Werkzeug; Patrick bestaetigt), 1 = Haken in jede Richtung. Werte dazwischen waeren nicht monoton (die skalierte Richtung wird neu normiert, bei reinem W ergibt jeder Wert > 0 den vollen Vorwaerts-Haken) -- Tuning (P)
		InputDeadzone = 0.3, -- Betrag; Seiten-/Vertikalanteil der Bewegungseingabe darunter zaehlt als "nur vorwaerts" (Analogstick, T-008) -- Tuning (P)
		EnergyCost = 0, -- Energie; Haken kostet keine Schubenergie (F3) -- Tuning (P)
		InvulnerableTime = 0.2, -- s; Unverwundbarkeit beim Haken (fuer Kampf, ungenutzt) -- Tuning (R)
		CounterWindow = 0.15, -- s; Konter-Haken-Zeitfenster vor Treffer (fuer Kampf, ungenutzt) -- Tuning (R)
	}),

	SpeedModifier = table.freeze({
		MinMultiplier = 0.3, -- Faktor; Untergrenze des Tempo-Multiplikators -- Tuning (P)
	}),

	Validation = table.freeze({
		SpeedToleranceFactor = 1.25, -- Faktor auf das erlaubte Max-Tempo -- Tuning (P)
		CheckInterval = 0.25, -- s; Pruefintervall Server -- Tuning (P)
		ExtraDistancePerInterval = 10, -- Studs; Zusatztoleranz Strecke pro Intervall -- Tuning (P)
		ViolationsBeforeCorrection = 3, -- Anzahl Verstoesse in Folge bis Korrektur -- Tuning (P)
		SpawnGraceTime = 1.0, -- s; keine Pruefung nach neuem Charakter (Respawn) und nach jeder Server-Versetzung/Korrektur (T-012) -- Tuning (P)
		ReplicationSlack = 0.4, -- s; Replikations-Puffer: erlaubter Ueberschuss ueber das Tempo-Budget = MaxPlausibleSpeed * ReplicationSlack + ExtraDistancePerInterval (faengt Stockungen/Paketverlust, kein Dauer-Vorteil; T-012 Review W1) -- Tuning (P)
		CoordinateLimit = 1e6, -- Studs; Betrag, ab dem eine Koordinate als ungueltig gilt (NaN/Inf-Schutz, Server-Teleport und Validator) -- fest
	}),

	Attributes = table.freeze({
		BoostEnergy = "BoostEnergy", -- Attribut-Name (String)
		IsBoosting = "IsBoosting", -- Attribut-Name (String)
		IsDashing = "IsDashing", -- Attribut-Name (String)
		LastDashTime = "LastDashTime", -- Attribut-Name (String); lokaler Zeitstempel (workspace:GetServerTimeNow()) des letzten Haken-Starts, fuer den Konter-Haken (Kampf-Feature)
		FxBoosting = "FxBoosting", -- Attribut-Name (String); AM CHARACTER, vom Server gesetzt (T-013): Schub-Zustand fuer alle Clients
		FxDashAt = "FxDashAt", -- Attribut-Name (String); AM CHARACTER, vom Server gesetzt (T-013): workspace:GetServerTimeNow() des letzten Haken-Starts
		FxState = "FxState", -- Attribut-Name (String); AM CHARACTER, vom Server gesetzt (T-108): aktueller Zustand (Ground/Flight/Descent/DescentDive/DescentSlow)
		FxBraking = "FxBraking", -- Attribut-Name (String); AM CHARACTER (T-108): Vollbremsung an/aus
		FxDashDir = "FxDashDir", -- Attribut-Name (String); AM CHARACTER (T-108): Haken-Richtung (Vector3, Einheitsvektor), vor FxDashAt gesetzt
		FxLandSpeed = "FxLandSpeed", -- Attribut-Name (String); AM CHARACTER (T-108): Aufprall-Tempo der letzten Landung, vor FxLandAt gesetzt
		FxTakeoffAt = "FxTakeoffAt", -- Attribut-Name (String); AM CHARACTER (T-108): Serverzeit des letzten Abhebens
		FxFoldAt = "FxFoldAt", -- Attribut-Name (String); AM CHARACTER (T-108): Serverzeit des letzten Einklappens
		FxReleaseAt = "FxReleaseAt", -- Attribut-Name (String); AM CHARACTER (T-108): Serverzeit des letzten Ausklinkens
		FxCatchAt = "FxCatchAt", -- Attribut-Name (String); AM CHARACTER (T-108): Serverzeit des letzten Auffangens
		FxLandAt = "FxLandAt", -- Attribut-Name (String); AM CHARACTER (T-108): Serverzeit der letzten Landung
		FxTurnAt = "FxTurnAt", -- Attribut-Name (String); AM CHARACTER (T-108): Serverzeit der letzten Kehre
		FxTeleportAt = "FxTeleportAt", -- Attribut-Name (String); AM CHARACTER (T-108): Serverzeit der letzten Server-Versetzung/-Korrektur (T-012)
		FxDebugAccepted = "FxDebugAccepted", -- Attribut-Name (String); AM CHARACTER, nur Studio (T-108): Zaehler der vom Server angenommenen Meldungen
		FlightSpeedMultiplier = "FlightSpeedMultiplier", -- Attribut-Name (String)
		MovementState = "MovementState", -- Attribut-Name (String); lokales LocalPlayer-Attribut mit der Code-ID des Bewegungszustands
	}),

	Effects = table.freeze({
		Net = table.freeze({
			KindBoost = "Boost", -- Art-Wert im Remote (String-Enum) -- fest
			KindDash = "Dash", -- Art-Wert im Remote (String-Enum) -- fest
			KindBrake = "Brake", -- Art-Wert im Remote (String-Enum) -- fest
			KindLand = "Land", -- Art-Wert im Remote (String-Enum); Nutzdaten speed -- fest
			KindTeleport = "Teleport", -- NUR lokal (nie im Remote): Server-Versetzung/-Korrektur, T-012/T-108 -- fest
			-- Zustaende (genau einer aktiv), Schalter (an/aus mit Sicherheits-Rueckstellung), Ereignisse (einmalig). Kinds = alle gueltigen Arten im Remote.
			StateKinds = table.freeze({ "Ground", "Flight", "Descent", "DescentDive", "DescentSlow" }),
			SwitchKinds = table.freeze({ "Boost", "Brake" }),
			EventKinds = table.freeze({ "Dash", "Takeoff", "Fold", "Release", "Catch", "Land", "Turn" }),
			Kinds = table.freeze({
				"Ground", "Flight", "Descent", "DescentDive", "DescentSlow",
				"Boost", "Brake",
				"Dash", "Takeoff", "Fold", "Release", "Catch", "Land", "Turn",
			}),
			-- Ereignis-Art -> Zeitstempel-Attribut am Character (Namen wie in Attributes)
			EventAttributes = table.freeze({
				Dash = "FxDashAt",
				Takeoff = "FxTakeoffAt",
				Fold = "FxFoldAt",
				Release = "FxReleaseAt",
				Catch = "FxCatchAt",
				Land = "FxLandAt",
				Turn = "FxTurnAt",
			}),
			BucketSize = 12, -- Meldungen; Burst-Groesse des Rate-Limits pro Spieler (T-108: mehr Arten, bisher 6) -- Tuning (P)
			RefillPerSecond = 10, -- Meldungen/s; Nachfuellrate des Rate-Limits (bisher 4) -- Tuning (P)
			BoostMaxSeconds = 2, -- s; Server setzt FxBoosting spaetestens danach zurueck (verlorenes "Aus", Rate-Limit) -- Tuning (P)
			BrakeMaxSeconds = 2, -- s; Server setzt FxBraking spaetestens danach zurueck -- Tuning (P)
			WarnIntervalSeconds = 60, -- s; hoechstens eine Warnung (nur Studio) pro Spieler und Intervall bei verworfenen Meldungen -- Tuning (P)
			DirMaxLength = 1.01, -- Laenge der Haken-Richtung (Einheitsvektor plus Rundung) -- fest
			WaitTimeout = 5, -- s; max. Wartezeit auf HumanoidRootPart eines Charakters -- Tuning (P)
		}),
		Assets = table.freeze({
			BoostParticleTexture = "rbxasset://textures/particles/smoke_main.dds", -- Roblox-Standardtextur; Platzhalter, spaeter Asset A-001 -- Tuning (P)
			DashTrailTexture = "", -- leer = einfarbiger Trail; spaeter Asset -- Tuning (P)
		}),
		Boost = table.freeze({
			Rate = 40, -- Partikel/s waehrend Schub -- Tuning (P)
			Lifetime = 0.35, -- s -- Tuning (P)
			Speed = 30, -- Studs/s; Partikel fliegen vom Charakter weg -- Tuning (P)
			Size = 1.2, -- Studs; Breite der Linien -- Tuning (P)
			Transparency = 0.5, -- 0..1 -- Tuning (P)
			Color = Color3.fromRGB(255, 255, 255), -- Tuning (P)
		}),
		Dash = table.freeze({
			TrailLifetime = 0.08, -- s; Nachleuchten des Trails nach dem Stoss (Stoss 0,2 s + Nachleuchten <= MaxVisibleDashSeconds) -- Tuning (P)
			WidthOffset = 1.5, -- Studs; Abstand der beiden Trail-Anker links/rechts von der Mitte -- Tuning (P)
			Color = Color3.fromRGB(255, 255, 255), -- Tuning (P)
			Transparency = 0.3, -- 0..1 -- Tuning (P)
		}),
		MaxVisibleDashSeconds = 0.3, -- s; Obergrenze fuer die sichtbare Haken-Effektdauer (Kriterium) -- Tuning (P)
	}),

	Debug = table.freeze({
		ShowOverlay = RunService:IsStudio(), -- bool; Debug-Overlay, Start true in Studio
		MaxSmoothAcceleration = 600, -- Studs/s^2; Pruefwert Sprung-Zaehler (= 10 Studs/s pro Frame bei 60 FPS) -- Tuning (P)
		TestOverrideSpeed = 110, -- Studs/s; Debug-Taste Override-Test -- Tuning (P)
		TestOverrideDuration = 0.5, -- s; Debug-Taste Override-Test -- Tuning (P)
		TestJumpSpeed = 100, -- Studs/s; Debug-Taste unmarkierter Sprung (nach oben) -- Tuning (P)
		TestBlendDuration = 1.0, -- s; Debug-Taste Blend-Test -- Tuning (P)
		TestMomentumSpeed = 85, -- Studs/s; Debug-Tasten Schwung-Impuls (Numpad 6/7) -- Tuning (P)
		TestDiveSpeed = 100, -- Studs/s; Debug-Taste Schwung-Impuls + sofortiger Schub (Numpad 9, T-004) -- Tuning (P)
		MomentumLogSeconds = 10, -- s; max. Dauer des Schwung-Logs (Numpad 5), danach automatisch aus -- Tuning (P)
		MeasureSeconds = 3, -- s; Dauer der Mess-Aufzeichnung (Output) -- Tuning (P)
		MeasureArmSeconds = 10, -- s; max. Wartezeit auf den Eingabewechsel nach "Messung scharf" -- Tuning (P)
		TakeoffMeasureSeconds = 6, -- s; Dauer der Abheb-Aufzeichnung (Output), deckt "5 s schweben" ab -- Tuning (P)
		TakeoffHeightTime = 0.35, -- s; Zeitpunkt, an dem die Abheb-Hoehe laut Kriterium gelesen wird -- Tuning (P)
		TakeoffHoverFrom = 1, -- s; ab hier zaehlt die Schwebe-Schwankung (Anstieg und Auslauf vorbei) -- Tuning (P)
		JumpMinHeight = 1, -- Studs; Luftphasen im Bodengang unter dieser Hoehe werden nicht als Sprung geloggt -- Tuning (P)
		TransitionMeasureSeconds = 3, -- s; Dauer der Uebergangs-Aufzeichnung (Output) nach jedem Zustandswechsel -- Tuning (P)
	}),

	Blend = table.freeze({
		ArmThreshold = 5, -- Studs/s; Abstand zum Ziel, ab dem ein Blend scharf wird -- Tuning (P)
		RetargetThreshold = 5, -- Studs/s; Zielaenderung, die die Blend-Rate neu berechnet -- Tuning (P)
	}),

	Setup = table.freeze({
		CharacterWaitTimeout = 5, -- s; max. Wartezeit auf Humanoid/HumanoidRootPart beim Setup (Respawn) -- Tuning (P)
	}),

	Walk = table.freeze({
		Speed = 16, -- Studs/s; Lauftempo am Boden (Roblox-Standard als Start) -- Tuning (P)
		JumpHeight = 7.2, -- Studs; Sprunghoehe am Boden (Humanoid.JumpHeight); muss unter Descent.MinHeight bleiben (T-102) -- Tuning (P)
		AccelTime = 0.25, -- s; Zeit 0 -> Walk.Speed und Richtungswechsel am Boden (= 64 Studs/s^2, GDD F26, T-105) -- Tuning (P)
		DecelTime = 0.2, -- s; Zeit Walk.Speed -> 0 ohne Eingabe (= 80 Studs/s^2, GDD F26, T-105) -- Tuning (P)
		OverspeedDecel = 100, -- Studs/s^2; Abbau des waagrechten Tempos ueber Walk.Speed am Boden (Landung, Impulse; T-105) -- Tuning (P)
		MaxForce = 150, -- Studs/s^2 (Kraft PRO MASSE: GroundMovement setzt LinearVelocity.MaxForce = AssemblyMass x Wert); begrenzt, wie hart die Boden-Constraint gegen Hindernisse/Gegner drueckt; muss ueber allen Boden-Raten liegen (Assert) -- Tuning (P)
		BlockedSpeedGap = 8, -- Studs/s; Soll liegt mehr als so viel ueber dem Ist in Bewegungsrichtung = blockiert (Wand, Stufe, Gegner) -- Tuning (P)
		BlockedTime = 0.15, -- s; so lange dauerhaft blockiert, dann folgt das Soll dem Ist (kurze Stufen-Verzoegerungen zaehlen nicht) -- Tuning (P)
		ExitForceHeadroom = 1.5, -- Faktor; beim BREMSEN eines Auslaufs (Ist >= Soll, z. B. Haken-Auslauf Dash.EndDecel) darf die Constraint Kraft pro Masse = Auslauf-Rate x Faktor haben, sonst Walk.MaxForce (T-007) -- Tuning (P)
	}),

	Takeoff = table.freeze({
		HopHeight = 6, -- Studs; Anstieg des Abheb-Sprungs -- Tuning (P)
		HopDuration = 0.25, -- s; Obergrenze der Dauer des Aufwaertsanteils (Anstieg endet frueher, sobald HopHeight erreicht ist) -- Tuning (P)
	}),

	Descent = table.freeze({
		SinkSpeed = 12, -- Studs/s; Sinkrate im Segelabstieg -- Tuning (P)
		HorizontalSpeed = 20, -- Studs/s; Gleittempo waagrecht (auch ohne Eingabe, GDD F19) -- Tuning (P)
		BlendTime = 1.0, -- s; Einklappen/Auffangen: Zeit vom Ist-Tempo auf die Segel-Werte -- Tuning (P)
		ExitToFlightTime = 0.8, -- s; Ausklinken: Zeit vom Ist-Tempo auf das Flug-Ziel -- Tuning (P)
		ExitLockTime = 0.35, -- s; Sperre fuer den Ausklink-Tipp nach jedem Eintritt; muss > InputConfig.DoubleTapWindow sein -- Tuning (P)
		MinHeight = 8, -- Studs Fusshoehe; darunter kein Segeln/Auffangen; muss > Walk.JumpHeight sein -- Tuning (P)
		GroundProbeLength = 1000, -- Studs; Laenge des Bodenstrahls; kein Treffer = "sehr hoch" -- Tuning (P)
		ContactDistance = 1, -- Studs Fusshoehe; bis hierhin gilt der Boden als beruehrt (Aufsetzen) -- Tuning (P)
		MinHorizontalSpeed = 5, -- Studs/s; Anbremsen (S): Horizontaltempo, weiter vorwaerts (T-103) -- Tuning (P)
		MinSinkSpeed = 6, -- Studs/s; Anbremsen (S): Sinkrate (GDD F20) -- Tuning (P)
		SlowRampTime = 0.5, -- s; Rampe Segeln <-> Anbrems-Minimum (T-103) -- Tuning (P)
		InputThreshold = 0.5, -- Betrag der Vorwaerts-Achse, ab dem W/S im Segelabstieg zaehlt (Stick-Totzone) -- Tuning (P)
	}),

	Dive = table.freeze({
		Angle = 40, -- Grad; fester Neigungswinkel im Sturzflug, unabhaengig von der Kamera-Neigung (GDD F21) -- Tuning (P)
		RecoverRate = 60, -- Studs/s^2; Abbau des Sturz-Tempos auf das Segel-Tempo (W loslassen, S aus dem Sturz) -- Tuning (P)
	}),

	States = table.freeze({
		StartState = "Ground" :: "Ground" | "Flight", -- Zustand beim Spawn: "Ground" | "Flight" (GDD F14)
		AutoCatchFall = true, -- bool; Fall aus Hoehe im Bodengang geht in den Segelabstieg ueber (GDD F16b)
	}),
}

-- Abhaengigkeiten zwischen Werten (sonst bricht Tuning still die Doppeltipp-/Segel-Logik).
assert(
	config.Descent.ExitLockTime > InputConfig.DoubleTapWindow,
	"FlightConfig: Descent.ExitLockTime muss groesser als InputConfig.DoubleTapWindow sein (Ausklink-Tipp vs. Doppeltipp)"
)
assert(
	config.Descent.MinHeight > config.Walk.JumpHeight,
	"FlightConfig: Descent.MinHeight muss groesser als Walk.JumpHeight sein (sonst loest ein normaler Sprung das Auffangen aus)"
)
assert(
	config.Momentum.CruiseCap > config.Move.BaseSpeed
		and config.Momentum.MaxDiveSpeed >= config.Momentum.CruiseCap
		and config.Momentum.AbsoluteMaxSpeed >= config.Momentum.MaxDiveSpeed,
	"FlightConfig: erwartet Move.BaseSpeed < Momentum.CruiseCap <= MaxDiveSpeed <= AbsoluteMaxSpeed"
)
assert(
	config.Momentum.MaxLateralAccel > 0 and config.Move.CoastDecel > 0 and config.Momentum.TurnExcessLossPerRad >= 0,
	"FlightConfig: Momentum.MaxLateralAccel und Move.CoastDecel muessen > 0, TurnExcessLossPerRad >= 0 sein"
)
assert(
	config.Dive.Angle > 0 and config.Dive.Angle < 90 and config.Dive.RecoverRate > 0 and config.Descent.SlowRampTime > 0,
	"FlightConfig: Dive.Angle muss in (0, 90) Grad liegen, Dive.RecoverRate und Descent.SlowRampTime muessen > 0 sein"
)
assert(
	config.Descent.MinHorizontalSpeed >= 0
		and config.Descent.MinHorizontalSpeed <= config.Descent.HorizontalSpeed
		and config.Descent.MinSinkSpeed >= 0
		and config.Descent.MinSinkSpeed <= config.Descent.SinkSpeed
		and config.Descent.InputThreshold > 0
		and config.Descent.InputThreshold <= 1,
	"FlightConfig: Anbrems-Werte duerfen die Segel-Werte nicht uebersteigen, Descent.InputThreshold muss in (0, 1] liegen"
)
assert(
	config.Walk.Speed > 0 and config.Walk.AccelTime > 0 and config.Walk.DecelTime > 0 and config.Walk.OverspeedDecel > 0,
	"FlightConfig: Walk.Speed, Walk.AccelTime, Walk.DecelTime und Walk.OverspeedDecel muessen > 0 sein"
)

assert(
	config.Walk.MaxForce > math.max(config.Walk.OverspeedDecel, config.Walk.Speed / config.Walk.AccelTime, config.Walk.Speed / config.Walk.DecelTime)
		and config.Walk.BlockedSpeedGap > 0
		and config.Walk.BlockedTime > 0,
	"FlightConfig: Walk.MaxForce muss groesser als Walk.OverspeedDecel und die Boden-Raten (Speed/AccelTime, Speed/DecelTime) sein; Walk.BlockedSpeedGap und Walk.BlockedTime muessen > 0 sein"
)

assert(
	config.Boost.Speed > 0
		and config.Boost.GroundSpeed > config.Walk.Speed
		and config.Boost.MomentumBonus >= 0
		and config.Boost.Duration > 0
		and config.Boost.Cost > 0
		and config.Boost.MaxEnergy >= config.Boost.Cost
		and config.Boost.RegenPerSecond > 0
		and config.Boost.RegenDelay >= 0
		and config.Boost.AttributeStep > 0,
	"FlightConfig: Boost.Speed, Duration, Cost, RegenPerSecond > 0, MaxEnergy >= Cost, RegenDelay und MomentumBonus >= 0, AttributeStep > 0, GroundSpeed > Walk.Speed erwartet"
)
assert(
	math.max(config.Boost.Speed, config.Momentum.MaxDiveSpeed + config.Boost.MomentumBonus) <= config.Momentum.AbsoluteMaxSpeed
		and config.Boost.GroundSpeed <= config.Momentum.AbsoluteMaxSpeed,
	"FlightConfig: Schub-Tempi (Boost.Speed, MaxDiveSpeed + MomentumBonus, GroundSpeed) duerfen Momentum.AbsoluteMaxSpeed nicht uebersteigen"
)
assert(
	config.Debug.TestDiveSpeed > config.Debug.TestMomentumSpeed and config.Debug.TestDiveSpeed <= config.Momentum.MaxDiveSpeed,
	"FlightConfig: Debug.TestDiveSpeed muss ueber Debug.TestMomentumSpeed und hoechstens bei Momentum.MaxDiveSpeed liegen"
)

assert(
	config.Brake.TimeToStop > 0
		and config.Turn.Duration > 0
		and config.Turn.Cooldown >= config.Turn.Duration
		and config.Turn.ExcessLoss >= 0
		and config.Turn.ExcessLoss < 1,
	"FlightConfig: Brake.TimeToStop und Turn.Duration muessen > 0, Turn.Cooldown >= Turn.Duration (keine ueberlappenden Kehren), Turn.ExcessLoss in [0, 1) sein"
)

assert(
	config.Dash.Speed > 0
		and config.Dash.GroundSpeed > config.Walk.Speed
		and math.max(config.Dash.Speed, config.Dash.GroundSpeed) <= config.Momentum.AbsoluteMaxSpeed
		and config.Dash.Duration > 0
		and config.Dash.Cooldown >= config.Dash.Duration
		and config.Dash.EndDecel > 0
		and config.Dash.EndDecel <= config.Debug.MaxSmoothAcceleration
		and config.Dash.ExcessLoss >= 0
		and config.Dash.ExcessLoss < 1
		and (config.Dash.ForwardFactor == 0 or config.Dash.ForwardFactor == 1)
		and config.Dash.InputDeadzone > 0
		and config.Dash.InputDeadzone < 1
		and config.Walk.ExitForceHeadroom >= 1
		and config.Dash.EnergyCost >= 0
		and config.Dash.EnergyCost <= config.Boost.MaxEnergy,
	"FlightConfig: Dash.Speed/Duration/EndDecel > 0, Dash.GroundSpeed > Walk.Speed, beide Tempi <= Momentum.AbsoluteMaxSpeed, Dash.Cooldown >= Dash.Duration, Dash.EndDecel <= Debug.MaxSmoothAcceleration (sonst zaehlt der Sprung-Zaehler den Auslauf), Dash.ExcessLoss in [0, 1), Dash.ForwardFactor genau 0 oder 1, Dash.InputDeadzone in (0, 1), Walk.ExitForceHeadroom >= 1, Dash.EnergyCost in [0, Boost.MaxEnergy] erwartet"
)

assert(
	config.Effects.Net.BucketSize >= 1
		and config.Effects.Net.RefillPerSecond > 0
		and config.Effects.Net.BoostMaxSeconds > config.Boost.Duration
		and config.Effects.Net.WaitTimeout > 0
		and config.Effects.Net.KindBoost ~= config.Effects.Net.KindDash
		and config.Effects.Net.BrakeMaxSeconds > 0
		and config.Effects.Net.WarnIntervalSeconds > 0
		and config.Effects.Net.DirMaxLength >= 1
		and config.Effects.Boost.Rate > 0
		and config.Effects.Boost.Lifetime > 0
		and config.Effects.Boost.Transparency >= 0
		and config.Effects.Boost.Transparency <= 1
		and config.Effects.Dash.Transparency >= 0
		and config.Effects.Dash.Transparency <= 1
		and config.Effects.Dash.WidthOffset > 0
		and config.Effects.Dash.TrailLifetime >= 0
		and config.Dash.Duration + config.Effects.Dash.TrailLifetime <= config.Effects.MaxVisibleDashSeconds,
	"FlightConfig: Effects.Net (BucketSize >= 1, RefillPerSecond > 0, BoostMaxSeconds > Boost.Duration), Boost-/Dash-Parameter in Bereich und Dash.Duration + Effects.Dash.TrailLifetime <= Effects.MaxVisibleDashSeconds erwartet"
)

return table.freeze(config)
