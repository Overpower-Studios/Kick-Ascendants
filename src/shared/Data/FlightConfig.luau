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
	FollowCameraPitch: boolean,
}

export type PhysicsConfig = {
	AlignResponsiveness: number,
	AlignMaxTorque: number,
	LinearMaxForce: number,
}

export type BoostConfig = {
	Speed: number,
	Duration: number,
	Cost: number,
	MaxEnergy: number,
	RegenPerSecond: number,
	RegenDelay: number,
}

export type BrakeConfig = {
	TimeToStop: number,
}

export type TurnConfig = {
	Duration: number,
	Cooldown: number,
}

export type DashConfig = {
	Speed: number,
	Duration: number,
	Cooldown: number,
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
}

export type AttributesConfig = {
	BoostEnergy: string,
	IsBoosting: string,
	IsDashing: string,
	FlightSpeedMultiplier: string,
	MovementState: string,
}

export type DebugConfig = {
	ShowOverlay: boolean,
	MaxSmoothAcceleration: number,
	TestOverrideSpeed: number,
	TestOverrideDuration: number,
	TestJumpSpeed: number,
	TestBlendDuration: number,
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
}

export type BlendConfig = {
	ArmThreshold: number,
	RetargetThreshold: number,
}

export type WalkConfig = {
	Speed: number,
	JumpHeight: number,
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
	Physics: PhysicsConfig,
	Boost: BoostConfig,
	Brake: BrakeConfig,
	Turn: TurnConfig,
	Dash: DashConfig,
	SpeedModifier: SpeedModifierConfig,
	Validation: ValidationConfig,
	Attributes: AttributesConfig,
	Debug: DebugConfig,
	Blend: BlendConfig,
	Setup: SetupConfig,
	Walk: WalkConfig,
	Takeoff: TakeoffConfig,
	Descent: DescentConfig,
	States: StatesConfig,
}

local config: FlightConfig = {
	Move = table.freeze({
		BaseSpeed = 60, -- Studs/s; Grundtempo Gleitflug -- Tuning (R)
		VerticalSpeed = 45, -- Studs/s; Steig-/Sinktempo bei reiner Hoch/Runter-Eingabe -- Tuning (P)
		AccelTime = 0.35, -- s; Zeit 0 -> Grundtempo -- Tuning (P)
		DecelTime = 0.6, -- s; Zeit Grundtempo -> 0 ohne Eingabe (Schweben) -- Tuning (P)
		FollowCameraPitch = true, -- Vorwaerts folgt der Kamera-Neigung (false = horizontal); Schalter fuer F5 -- Tuning (R)
	}),

	Physics = table.freeze({
		AlignResponsiveness = 25, -- AlignOrientation.Responsiveness (dimensionslos) -- Tuning (P)
		AlignMaxTorque = 100000, -- AlignOrientation.MaxTorque (Krafteinheit); gross genug, um nie zu limitieren -- Tuning (P)
		LinearMaxForce = 1000000, -- LinearVelocity.MaxForce (Krafteinheit); gross genug, um nie zu limitieren -- Tuning (P)
	}),

	Boost = table.freeze({
		Speed = 110, -- Studs/s; Tempo waehrend Schub -- Tuning (R)
		Duration = 0.6, -- s; Dauer eines Schub-Stosses -- Tuning (P)
		Cost = 25, -- Energie; Kosten pro Schub -- Tuning (R)
		MaxEnergy = 100, -- Energie; Maximum Schubenergie -- Tuning (R)
		RegenPerSecond = 15, -- Energie/s; Regeneration -- Tuning (R)
		RegenDelay = 0.8, -- s; Pause nach Schub vor Regeneration -- Tuning (R)
	}),

	Brake = table.freeze({
		TimeToStop = 0.25, -- s; Vollbremsung bis Stillstand -- Tuning (R)
	}),

	Turn = table.freeze({
		Duration = 0.2, -- s; Dauer der 180-Grad-Drehung -- Tuning (R)
		Cooldown = 0.5, -- s; Abklingzeit Kehre -- Tuning (P)
	}),

	Dash = table.freeze({
		Speed = 140, -- Studs/s; Haken-Tempo -- Tuning (P)
		Duration = 0.2, -- s; Dauer (ca. 28 Studs) -- Tuning (P)
		Cooldown = 1.0, -- s; Abklingzeit Haken -- Tuning (P)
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
	}),

	Attributes = table.freeze({
		BoostEnergy = "BoostEnergy", -- Attribut-Name (String)
		IsBoosting = "IsBoosting", -- Attribut-Name (String)
		IsDashing = "IsDashing", -- Attribut-Name (String)
		FlightSpeedMultiplier = "FlightSpeedMultiplier", -- Attribut-Name (String)
		MovementState = "MovementState", -- Attribut-Name (String); lokales LocalPlayer-Attribut mit der Code-ID des Bewegungszustands
	}),

	Debug = table.freeze({
		ShowOverlay = RunService:IsStudio(), -- bool; Debug-Overlay, Start true in Studio
		MaxSmoothAcceleration = 600, -- Studs/s^2; Pruefwert Sprung-Zaehler (= 10 Studs/s pro Frame bei 60 FPS) -- Tuning (P)
		TestOverrideSpeed = 110, -- Studs/s; Debug-Taste Override-Test -- Tuning (P)
		TestOverrideDuration = 0.5, -- s; Debug-Taste Override-Test -- Tuning (P)
		TestJumpSpeed = 100, -- Studs/s; Debug-Taste unmarkierter Sprung (nach oben) -- Tuning (P)
		TestBlendDuration = 1.0, -- s; Debug-Taste Blend-Test -- Tuning (P)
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

return table.freeze(config)
