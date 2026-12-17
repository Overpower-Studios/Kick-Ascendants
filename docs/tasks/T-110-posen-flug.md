# T-110: Posen Flug (Schweben, Gleitflug mit Neigung, Steigen/Sinken, Ausgleiten, Abheben)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-110-posen-flug
- **Abhängig von:** T-108 (bringt T-107/T-101 mit). Ausgleiten-Kriterium erst sinnvoll nach T-106 – siehe Kriterien.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-zustand

## Ziel
Im Flug zeigt der Körper klar, was der Spieler tut: schweben, vorwärts fliegen (je schneller, desto flacher),
in Kurven neigen, steigen, sinken. Das Abheben hat eine eigene kurze Posenfolge.

## Umfang
- `src/client/Animation/States/FlightPoses.luau` (neu), wählt im Takt aus `MovementPresence` (Zustand `Flight`):
  - **Schweben** (Tempo < `Flight.HoverSpeed`): `HoverA`/`HoverB` im Wechsel alle `HoverSwapTime`.
  - **Gleitflug:** Pose `Cruise`; Vorneigung des Wurzelgelenks in den Stufen `LeanSteps` nach Tempo (stufig, kein
    stufenloser Übergang). Rückwärtsflug (Bewegung entgegen der Blickrichtung des Charakters) = Rücklage `CruiseBack`.
  - **Kurven:** Seitenneigung aus `turnRate`, Stufen 0 / ½ / 1 × `MaxBankAngle` (Schwellen in Config).
  - **Steigen / Sinken:** überwiegend vertikale Bewegung (|vertikal| > `Flight.VerticalPoseRatio` × waagrecht):
    `Climb` bzw. `Sink`.
  - **Ausgleiten** (eigener Spieler: keine Bewegungseingabe; fremde: Tempo sinkt, kein Ereignis): gleiche Posen,
    die Neigung stuft sich mit dem sinkenden Tempo zurück. Für fremde Spieler reicht die Ableitung aus dem Tempo.
- **Abheben** (Signal `Takeoff` bzw. lokaler Zustandswechsel Ground → Flight mit Abheb-Sprung): 1 Takt `TakeoffCrouch`,
  dann `TakeoffPush` bis Ende von `Takeoff.HopDuration`, danach normale Flug-Auswahl. Das Abheben selbst wird
  dadurch **nicht** verzögert. Senden von `Takeoff` über `MovementSignals.Emit` an der Stelle in `MovementState`/
  `FlightController`, an der das Abheben ausgelöst wird.
- **Flug → Bodengang** (knapp über Boden): `JumpFall` (aus T-109) bis zur Landung.
- **Nicht** Teil dieses Tasks: Schwung-Pose bei Überschuss (T-111), Manöver-Posen (T-113/T-114), Effekte (T-116).

## Betroffene Dateien (geplant)
- `src/client/Animation/States/FlightPoses.luau` (neu)
- `src/client/Movement/MovementState.luau` oder `FlightController.luau` (nur `Emit("Takeoff")`)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A schwebt: zwei Schwebe-Posen im Wechsel alle 0,4 ±0,1 s, auf A und B sichtbar.
- [ ] A fliegt mit W: Vorneigung (Debug-Overlay „Neigung“) springt in Stufen: < 20 Studs/s 0°, 20–45 Studs/s 35°, ≥ 45 Studs/s 70° (±2°); nie Zwischenwerte ausserhalb der Stufen (bei `InbetweenCount = 0`).
- [ ] A fliegt eine enge Kurve (Maus schnell seitlich, W gehalten): Seitenneigung sichtbar in Kurvenrichtung, Stufe ≥ ½ × 35°; geradeaus wieder 0° innerhalb von 2 Takten.
- [ ] A hält nur Leertaste: Pose `Climb`; nur Strg: Pose `Sink` (Overlay-Posenname, auf B Billboard).
- [ ] A fliegt mit S rückwärts: Pose `CruiseBack`.
- [ ] Doppeltipp am Boden: Overlay zeigt `TakeoffCrouch` genau 1 Takt, dann `TakeoffPush`; die Abheb-Messwerte aus T-101 (6 ±1,5 Studs in ≤ 0,35 s) gelten unverändert. B sieht dieselbe Folge ≤ 0,5 s später.
- [ ] Ausgleiten (erst ab T-106 prüfbar, vorher überspringen und unter „Umsetzung“ vermerken): W bei 60 Studs/s loslassen → Neigung stuft sich 70° → 35° → 0° zurück, Endpose Schweben.
- [ ] Posen ändern die Flugphysik nicht (T-002-Stichprobe W 60 ±2 Studs/s; Sprung-Zähler aus T-104 bleibt 0).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau` (`Flight`):
| Wert | Start | Quelle |
|---|---|---|
| HoverSwapTime | 0,4 s | Planner |
| Flight.HoverSpeed | 3 Studs/s | Planner |
| LeanSteps | 0° / 35° / 70° bei < 20 / < 45 / ≥ 45 Studs/s | Planner |
| MaxBankAngle | 35° | Planner |
| Flight.BankThresholds | 0,8 / 2,0 rad/s → ½ / 1 × MaxBankAngle | Planner |
| Flight.VerticalPoseRatio | 1,5 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
