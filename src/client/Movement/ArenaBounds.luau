--!strict
-- Weiche Arena-Grenzen (T-011, GDD "Arena-Grenzen"): Rueckdruck seitlich und oben, nie unten. Reine Rechenfunktion auf
-- dem Geschwindigkeitsvektor; der FlightController ruft sie in step() NACH allen anderen Schreibzugriffen (Rampe, Schwung-
-- Modell, Override, Auslauf, Provider) und vor Momentum.ClampAbsolute auf, damit nichts den Rueckdruck wieder ueberschreibt.
--
-- Drei Teile pro Frame:
-- 1. Rueckdruck als Beschleunigung nach innen: linear 0 (Beginn der Randzone) bis PushbackAcceleration (Grenze), a * dt auf
--    currentVelocity. Das ist der stetige Anteil (kein Versatz des Ziels).
--    Gekuerzt um die Einwaertsaenderung, die der Frame schon enthaelt (W1: Summe <= max(Quelle, A*dt)), und nur bis zur
--    Rueckdrift-Geschwindigkeit ArenaConfig.ReturnSpeed (W2: Daempfung gegen Pendeln an der Grenze).
--    Ausnahme (T-125): beim Ausgleiten (Loslassen im Schwung-Modus) uebergibt der Aufrufer den echten Ausgleit-Verlust dieses
--    Frames als Vektor (coastLoss); sein Anteil entlang der Einwaertsrichtung ist die Gutschrift, der Rueckdruck wird um
--    min(Auswaertsaenderung, Gutschrift) laenger. Sofortige Aenderungen (Impuls, Sprung, Kehre) und alle anderen Quellen
--    bekommen keine Gutschrift (coastLoss = Nullvektor, Stand T-011).
-- 2. Schwung-Deckel: Der Rueckdruck darf das Tempo nie ueber max(Tempo davor, Grundtempo) heben. So kann man sich nicht von
--    der Grenze abstossen und Ueberschuss gewinnen; der Rueckdruck lenkt nur um bzw. bremst.
-- 3. Ausflug-Deckel: Die Auswaertskomponente (radial bzw. nach oben) darf nicht ueber v_max(s) liegen, der Geschwindigkeit,
--    die der Rueckdruck bis zur Grenze gerade noch abfaengt: v_max(s) = sqrt(A * (W^2 - s^2) / W) mit Tiefe s in der Zone,
--    Zonenbreite W, A = PushbackAcceleration (bei s = W gleich 0). Das entspricht genau der Bremsung des linearen Rueckdrucks,
--    greift also nur, wenn eine staerkere Quelle (Rampe auf ein Eingabeziel, Auslauf auf gemerkten Schwung, Zustands-Ziel,
--    Override) den Rueckdruck pro Frame zurueckholen wuerde. Pro Frame sinkt die Auswaertskomponente dabei hoechstens um
--    A * dt (unter dem Sprung-Zaehler-Pruefwert). Der Deckel erzeugt nie Tempo, er senkt nur.

local Shared = game:GetService("ReplicatedStorage").Shared
local ArenaConfig = require(Shared.Data.ArenaConfig)
local FlightConfig = require(Shared.Data.FlightConfig)

local DIRECTION_EPSILON = 1e-3
-- Untergrenze fuer ArenaConfig.ReturnSpeed (Studs/s): darunter bleibt man nach dem Loslassen in der Zone haengen; Review T-011 R2-K2.
-- Seit T-125 (CoastDecel 120) schreibt Apply den Ausgleit-Verlust beim Loslassen (coastLoss) dem Rueckdruck gut.
local MIN_RETURN_SPEED = 6

assert(
	ArenaConfig.SoftZoneWidth > 0
		and ArenaConfig.SoftZoneWidth < ArenaConfig.Radius
		and ArenaConfig.PushbackAcceleration > 0
		and ArenaConfig.ReturnSpeed >= MIN_RETURN_SPEED
		and FlightConfig.Momentum.AbsoluteMaxSpeed ^ 2 <= 2 * ArenaConfig.PushbackAcceleration * ArenaConfig.SoftZoneWidth
		and ArenaConfig.MaxHeight - ArenaConfig.SoftZoneWidth > ArenaConfig.Center.Y,
	"ArenaConfig: SoftZoneWidth in (0, Radius), PushbackAcceleration > 0, ReturnSpeed >= 6, Randzone oben ueber dem Mittelpunkt und Momentum.AbsoluteMaxSpeed <= sqrt(2 * PushbackAcceleration * SoftZoneWidth) erwartet (sonst haelt der Ausflug-Deckel die Grenze nicht)"
)

local ArenaBounds = {}

-- Debug-Werte des letzten Schritts (Overlay).
local stats = { sideFraction = 0, topFraction = 0, pushback = 0, capped = false }

-- Anteil in der Randzone (0 = ausserhalb/Beginn, 1 = an der Grenze oder dahinter) fuer eine Tiefe s >= 0.
local function zoneFraction(depth: number): number
	return math.clamp(depth / ArenaConfig.SoftZoneWidth, 0, 1)
end

-- Groesste Auswaertsgeschwindigkeit, die der lineare Rueckdruck ab Tiefe `depth` noch bis zur Grenze abfaengt.
local function outwardLimit(depth: number): number
	local width = ArenaConfig.SoftZoneWidth
	if depth >= width then
		return 0
	end
	return math.sqrt(ArenaConfig.PushbackAcceleration * (width * width - depth * depth) / width)
end

-- Horizontaler Abstand zum Mittelpunkt und radiale Einheitsrichtung nach aussen (Nullvektor genau im Zentrum).
local function radialOf(position: Vector3): (number, Vector3)
	local flat = Vector3.new(position.X - ArenaConfig.Center.X, 0, position.Z - ArenaConfig.Center.Z)
	local distance = flat.Magnitude
	if distance < DIRECTION_EPSILON then
		return distance, Vector3.zero
	end
	return distance, flat / distance
end

-- Tiefe in der seitlichen bzw. oberen Randzone (0 ausserhalb der Zone, wachsend nach aussen, auch ueber die Grenze hinaus).
local function depths(position: Vector3): (number, number, Vector3)
	local distance, radial = radialOf(position)
	local side = math.max(distance - (ArenaConfig.Radius - ArenaConfig.SoftZoneWidth), 0)
	local top = math.max(position.Y - (ArenaConfig.MaxHeight - ArenaConfig.SoftZoneWidth), 0)
	return side, top, radial
end

-- Rueckdruck-Schritt (Studs/s) entlang der Gesamt-Rueckdruckrichtung (R2-K1: auch die Ecke Seite/oben bleibt ohne Gutschrift
-- <= max(Quelle, A*dt)). `step` = a * Anteil * dt; `sourceInward` = Einwaertsaenderung dieses Frames durch andere Quellen
-- (> 0 zaehlt, Auslauf/Bremse); `inwardSpeed` = Einwaertskomponente der Geschwindigkeit (negativ = auswaerts);
-- `coastCredit` = Ausgleit-Verlust dieses Frames (Studs/s, >= 0): nur so viel der Auswaertsaenderung wird zusaetzlich gutgeschrieben,
-- sonst frisst CoastDecel 120 die Rueckdrift. Alles darueber (Impuls, Eingabe) bleibt wie in T-011 unberuehrt.
local function pushStep(step: number, sourceInward: number, inwardSpeed: number, coastCredit: number): number
	local credit = math.min(math.max(-sourceInward, 0), coastCredit)
	local shortened = math.max(0, step - math.max(sourceInward, 0) + credit)
	return math.min(shortened, math.max(0, ArenaConfig.ReturnSpeed - inwardSpeed))
end

-- Wendet den Rueckdruck auf `velocity` an. `previous` ist die Geschwindigkeit des Vorframes (Untergrenze fuer den Abbau des
-- Ausflug-Deckels). Gibt die neue Geschwindigkeit zurueck; ausserhalb der Randzone unveraendert.
function ArenaBounds.Apply(position: Vector3, velocity: Vector3, previous: Vector3, dt: number, coastLoss: Vector3): Vector3
	local sideDepth, topDepth, radial = depths(position)
	local sideFraction = zoneFraction(sideDepth)
	local topFraction = zoneFraction(topDepth)
	stats.sideFraction = sideFraction
	stats.topFraction = topFraction
	stats.pushback = 0
	stats.capped = false
	if sideDepth <= 0 and topDepth <= 0 then
		return velocity
	end

	local accel = ArenaConfig.PushbackAcceleration
	-- Gesamt-Rueckdruck (Seite + oben als ein Vektor): Schritt a * Anteil * dt, gekuerzt um die Einwaertsaenderung, die der Frame schon
	-- hat (Auslauf, Bremse; W1: Summe <= max(Quelle, A * dt) ausser um die Ausgleit-Gutschrift, unter dem Sprung-Zaehler-Pruefwert), und begrenzt auf die
	-- Rueckdrift-Geschwindigkeit ReturnSpeed (W2: gedaempft, kein Pendeln; Auswaerts-Tempo wird immer gebremst).
	local desired = -radial * (accel * sideFraction * dt) - Vector3.yAxis * (accel * topFraction * dt)
	local inward = Vector3.zero
	if desired.Magnitude > 0 then
		local direction = desired.Unit
		-- Nur der Anteil des Ausgleit-Verlusts entlang der Einwaertsrichtung zaehlt (nie > 0 fuer reine Richtungsaenderungen).
		local credit = math.max(coastLoss:Dot(direction), 0)
		inward = direction * pushStep(desired.Magnitude, (velocity - previous):Dot(direction), velocity:Dot(direction), credit)
	end
	stats.pushback = inward.Magnitude / dt

	-- 1. Rueckdruck (Schritt aus pushStep), 2. Schwung-Deckel (kein Tempo-Gewinn ueber max(vorher, Grundtempo)).
	local result = velocity + inward
	local ceiling = math.max(velocity.Magnitude, FlightConfig.Move.BaseSpeed)
	if result.Magnitude > ceiling then
		result = result.Unit * ceiling
	end

	-- 3. Ausflug-Deckel getrennt fuer die radiale und die vertikale Auswaertskomponente.
	local maxDrop = accel * dt
	if sideDepth > 0 then
		local outward = result:Dot(radial)
		local limit = math.max(outwardLimit(sideDepth), previous:Dot(radial) - maxDrop)
		if outward > limit then
			result -= radial * (outward - limit)
			stats.capped = true
		end
	end
	if topDepth > 0 then
		local limit = math.max(outwardLimit(topDepth), previous.Y - maxDrop)
		if result.Y > limit then
			result = Vector3.new(result.X, limit, result.Z)
			stats.capped = true
		end
	end
	return result
end

-- Overlay-Zeile "Randzone" (Debug).
function ArenaBounds.GetDebugText(): string
	if stats.sideFraction <= 0 and stats.topFraction <= 0 then
		return "Randzone: nein"
	end
	return string.format(
		"Randzone: Seite %.0f%% oben %.0f%% Rueckdruck %.0f/s2%s",
		stats.sideFraction * 100,
		stats.topFraction * 100,
		stats.pushback,
		if stats.capped then " (Deckel)" else ""
	)
end

return ArenaBounds
