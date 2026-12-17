# T-109: Posen Bodengang (Stehen, Laufen, Sprung, weiche Landung)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-109-posen-bodengang
- **Abhängig von:** T-108 (bringt T-107, T-012 und – für das Multiplikator-Kriterium – T-014 mit; T-101/T-105 gemerged)
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-zustand

## Ziel
Am Boden stehen, laufen und springen alle Charaktere mit eigenen, getakteten Posen – für den eigenen Spieler und für
alle anderen sichtbar.

## Umfang
- `src/client/Animation/States/GroundPoses.luau` (neu): wählt im Takt anhand `MovementPresence.Get(character)`
  (Zustand `Ground`):
  - **Stehen** (`horizontalSpeed` < `AnimationConfig.Ground.IdleSpeed`): `GroundIdleA`/`GroundIdleB` im Wechsel alle `IdleSwapTime`.
  - **Laufen:** 4 Posen pro Doppelschritt `RunContactL`, `RunPassL`, `RunContactR`, `RunPassR` (rechts = gespiegelt);
    Fortschritt nach gelaufener Strecke: ein voller Doppelschritt pro `StrideLength`. Bei 16 Studs/s sind das
    8 Posenwechsel/s – unter dem Takt von 12, also ohne Aussetzer. Würde der Zyklus schneller als
    `Ground.MaxCycleRate` Posen/s laufen (z. B. Lande-Schwung), wird die Zyklus-Geschwindigkeit dort gedeckelt
    (Rutschen/Sprint übernehmen T-112/T-113).
  - **Sprung** (nicht `grounded`, im Zustand `Ground`): `JumpRise` (vertikal > 0), `JumpApex` (|vertikal| <
    `ApexSpeed`), `JumpFall` (vertikal < 0).
  - **Weiche Landung:** beim Wechsel nicht-grounded → grounded im Zustand `Ground` `PlayOneShot("LandSoft",
    SoftLandTicks)`.
- **Teleport/Korrektur (T-012):** Bei der Art `Teleport` aus `MovementSignals` `PosePlayer.Reset()` und dann
  `GroundIdleA` – **keine** `LandSoft`, auch wenn der Charakter vorher in der Luft war (der Teleport setzt den Zustand
  auf `Ground`, das ist keine Landung).
- **Tempo-Multiplikator (T-014/T-020):** Der Lauf-Zyklus folgt der gelaufenen Strecke und wird dadurch automatisch
  langsamer; `Ground.IdleSpeed` und `ApexSpeed` bleiben absolut.
- Posen-Daten in `Poses.luau` (shared). Spiegelung links/rechts als Hilfsfunktion, nicht doppelt eintippen.
- Rutschen und harte Landung kommen in T-112.
- Nur Zustand `Ground`; andere Zustände behalten bis zu ihren Tasks die Pose `Neutral`.
- **Nicht** Teil dieses Tasks: Effekte (Staub: T-119), Rutschen/harte Landung (T-112).

## Betroffene Dateien (geplant)
- `src/client/Animation/States/GroundPoses.luau` (neu)
- `src/client/Animation/PosePlayer.luau` (nur falls eine Zustands-Auswahl-Schnittstelle fehlt)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A steht still: A's Pose wechselt sichtbar alle 0,5 ±0,1 s zwischen zwei Standposen (auf A und auf B).
- [ ] A läuft mit 16 Studs/s: Debug-Overlay zeigt 2,0 ±0,2 Doppelschritte pro Sekunde; Pose-Wechsel nur im Takt (Pose-Updates/s 12 ±1).
- [ ] A läuft mit halbem Tempo: einmal per Controller/Touch-Joystick halb ausgelenkt (T-008/T-009), einmal mit Tempo-Multiplikator 0,5 (Server-Command-Bar `SetModifier(A, "test", 0.5)`, T-014; Lauftempo 8 ±1 Studs/s): Doppelschritte halbieren sich jeweils (1,0 ±0,2/s), auch auf B.
- [ ] Teleport: A läuft über eine Kante ins Leere und sinkt (Auffangen/Segeln) unter `ArenaConfig.MinHeight` (Rücksetzung auf den Spawn, T-012): A steht auf dem Spawn in Standpose, das Overlay zeigt **keine** `LandSoft` (auf A und B).
- [ ] A springt: Reihenfolge Steigen → Scheitel → Fallen ist auf A und B sichtbar (Debug-Overlay zeigt Posen-Namen); bei der Landung 2 Takte Stauch-Pose.
- [ ] B sieht A's Lauf-Zyklus synchron zur Bewegung (Beine laufen nicht weiter, wenn A anhält: ≤ 2 Takte nach Stillstand Standpose).
- [ ] A in einem anderen Zustand (Doppeltipp → Flug): GroundPoses gibt keine Pose mehr vor.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau` (`Ground`):
| Wert | Start | Quelle |
|---|---|---|
| IdleSwapTime | 0,5 s | Planner |
| Ground.IdleSpeed | 1 Stud/s | Planner |
| StrideLength | 8 Studs pro Doppelschritt | Planner (16 Studs/s → 2 Doppelschritte/s) |
| Ground.ApexSpeed | 4 Studs/s | Planner |
| Ground.MaxCycleRate | 10 Posenwechsel/s | Planner (unter `PoseRate` 12) |
| Ground.SoftLandTicks | 2 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
