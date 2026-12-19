# T-110: Posen Flug (Schweben, Gleitflug mit Neigung, Steigen/Sinken, Ausgleiten, Abheben)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17; 2026-12-19 auf flüssige Posen umgestellt, siehe T-126)
- **Owner:** Patrick
- **Branch:** feature/T-110-posen-flug
- **Abhängig von:** **T-126** (flüssiges Posen-Modell, bringt T-109/T-108/T-107/T-012 mit); **T-124** (Physik-Körper unabhängig von Posen – ohne ihn
  begrenzt T-107 das Wurzelgelenk auf 15°, Vorneigung 35°/70° und Seitenneigung 35° wären nicht erreichbar);
  T-014 (PR #66, offen) für das Multiplikator-Kriterium.
  T-101, T-106 (Ausgleiten) und T-011 (Randzone) sind gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-zustand

## Ziel
Im Flug zeigt der Körper klar, was der Spieler tut: schweben, vorwärts fliegen (je schneller, desto flacher),
in Kurven neigen, steigen, sinken. Das Abheben hat eine eigene kurze Posenfolge.

## Umfang
- `src/client/Animation/States/FlightPoses.luau` (neu), setzt **jedes Frame** Zielposen und Gewichte über die
  T-126-API (`SetBlend`, `SetLayer`, `PlayOneShot` in Sekunden) aus `MovementPresence` (Zustand `Flight`). Alle Übergänge
  sind weich (Feder + `Smoothing.StateBlend`), es gibt keine Stufen (Stand 2026-12-19, GDD AV-7):
  - **Schweben** (Tempo < `Flight.HoverSpeed`): Sinus-Mischung `HoverA`/`HoverB`, Periode `Flight.HoverPeriod`, Phase pro
    Charakter versetzt (wie das Atmen in T-126).
  - **Gleitflug:** Pose `Cruise`; Vorneigung des Wurzelgelenks **stufenlos** nach Tempo entlang `LeanCurve` (linear
    zwischen den Stützpunkten). Rückwärtsflug (Bewegung entgegen der Blickrichtung des Charakters) = Rücklage `CruiseBack`
    (Mischung nach Anteil der Rückwärtsbewegung).
  - **Kurven:** Seitenneigung stufenlos `MaxBankAngle × clamp(turnRate / Flight.BankFullTurnRate, −1, 1)`.
  - **Steigen / Sinken:** Mischung `Climb` bzw. `Sink` nach dem Verhältnis |vertikal| / waagrecht (voll ab
    `Flight.VerticalPoseRatio`).
  - **Ausgleiten** (eigener Spieler: keine Bewegungseingabe; fremde: Tempo sinkt, kein Ereignis): gleiche Posen,
    die Neigung geht mit dem sinkenden Tempo stetig zurück. Für fremde Spieler reicht die Ableitung aus dem Tempo.
  - Athletik im Flug (optional, gleiche Mittel wie T-126): Vorneigung zusätzlich nach `forwardAccel`, Kopf-Stabilisierung.
- **Abheben** (Signal `Takeoff` bzw. lokaler Zustandswechsel Ground → Flight mit Abheb-Sprung): `TakeoffCrouch` als
  One-Shot für `Takeoff.CrouchSeconds` (Einblendung `Smoothing.ManeuverBlendIn`), dann `TakeoffPush` bis Ende von
  `Takeoff.HopDuration`, danach normale Flug-Auswahl (Ausblendung `ManeuverBlendOut`). Das Abheben selbst wird
  dadurch **nicht** verzögert. Senden von `Takeoff` über `MovementSignals.Emit` (T-108, `src/client/Movement/`) an
  der Stelle in `MovementState`/`FlightController`, an der das Abheben ausgelöst wird.
- **Flug → Bodengang** (knapp über Boden): `JumpFall` (aus T-109) bis zur Landung.
- **Tempo-Multiplikator (T-014):** Die Tempo-Schwellen dieses Tasks (`Flight.HoverSpeed`, `LeanCurve`) werden mit
  `MovementPresence.speedMultiplier` multipliziert. Ein verlangsamter Spieler (z. B. Kristallträger, T-020) zeigt bei
  seinem vollen Grundtempo also dieselbe Neigung wie ein normaler Spieler bei 60 Studs/s.
- **Teleport/Korrektur (T-012):** Art `Teleport` → `PosePlayer.Reset()`; laufende `TakeoffCrouch`/`TakeoffPush` enden.
- **Randzone (T-011):** Der Rückdruck lenkt den Charakter um. Die Seitenneigung darf dadurch nicht flackern (siehe
  Kriterium); bei Bedarf `turnRate` über 0,15 s glätten (zusätzlich zur Feder).
- **Nicht** Teil dieses Tasks: Schwung-Pose bei Überschuss (T-111), Manöver-Posen (T-113/T-114), Effekte (T-116).

## Betroffene Dateien (geplant)
- `src/client/Animation/States/FlightPoses.luau` (neu)
- `src/client/Movement/MovementState.luau` oder `FlightController.luau` (nur `Emit("Takeoff")`)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A schwebt: sanftes Wiegen mit Periode 2,0 ±0,2 s (Overlay „Schwebe-Phase“), auf A und B sichtbar; „Max. Gelenkschritt“ (T-126) ≤ 2°/Frame.
- [ ] A fliegt mit W: Vorneigung (Debug-Overlay „Neigung“) folgt stetig der `LeanCurve`: bei 5 / 30 / ≥ 50 Studs/s 0° / 35° / 70° (±3°, nach dem Einschwingen); beim Beschleunigen 0 → 60 Studs/s kein Frame mit Neigungsänderung > 12° (T-126 `MaxJointStepDeg`).
- [ ] A fliegt eine enge Kurve (Maus schnell seitlich, W gehalten): Seitenneigung sichtbar in Kurvenrichtung, ≥ ½ × 35°; geradeaus wieder < 3° innerhalb von 0,4 s, ohne Sprung.
- [ ] A hält nur Leertaste: Pose `Climb`; nur Strg: Pose `Sink` (Overlay-Posenname, auf B Billboard).
- [ ] A fliegt mit S rückwärts: Pose `CruiseBack`.
- [ ] Doppeltipp am Boden: Overlay zeigt `TakeoffCrouch` für 0,08 ±0,02 s, dann `TakeoffPush`; die Abheb-Messwerte aus T-101 (6 ±1,5 Studs in ≤ 0,35 s) gelten unverändert. B sieht dieselbe Folge ≤ 0,5 s später. Kein Frame mit Gelenkschritt > 20° (T-126 `TransitionStepDeg`).
- [ ] Ausgleiten: W bei 60 Studs/s loslassen → Neigung sinkt stetig (ohne Stufen) von 70° auf < 3°, Endpose Schweben.
- [ ] Multiplikator 0,5 (`SetModifier(A, "test", 0.5)`): A fliegt mit W (30 ±2 Studs/s) → Neigung 70 ±3° (Stützpunkte × 0,5: 2,5 / 15 / 25 Studs/s); B sieht dieselbe Neigung ±5°.
- [ ] Randzone (T-011): A fliegt 5 s lang mit W schräg gegen die seitliche Grenze: Die Seitenneigung ändert sich höchstens um 5° pro 0,1 s und kehrt nicht öfter als einmal pro 0,5 s die Richtung um (Overlay).
- [ ] Teleport (T-012) im Gleitflug (Server-Command-Bar `ServerTeleport.teleport(A, CFrame)`, während A mit W fliegt): Overlay zeigt spätestens im nächsten Frame die Bodengang-Standpose (Reset, ein gewollter Sprung), keine Flug- oder Abheb-Pose mehr; B ebenso ≤ 0,5 s später.
- [ ] Posen ändern die Flugphysik nicht (T-002-Stichprobe W 60 ±2 Studs/s; Sprung-Zähler aus T-104 bleibt 0).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau` (`Flight`):
| Wert | Start | Quelle |
|---|---|---|
| Flight.HoverPeriod | 2,0 s (ersetzt HoverSwapTime 0,4 s) | Planner (2026-12-19) |
| Flight.HoverSpeed | 3 Studs/s | Planner |
| LeanCurve | 0° / 35° / 70° bei ≤ 5 / 30 / ≥ 50 Studs/s, linear dazwischen (ersetzt LeanSteps) | Planner (2026-12-19) |
| MaxBankAngle | 35° | Planner |
| Flight.BankFullTurnRate | 2,0 rad/s → 1 × MaxBankAngle, stufenlos (ersetzt BankThresholds) | Planner (2026-12-19) |
| Flight.VerticalPoseRatio | 1,5 | Planner |
| Takeoff.CrouchSeconds | 0,08 s (früher 1 Takt) | Planner (2026-12-19) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
