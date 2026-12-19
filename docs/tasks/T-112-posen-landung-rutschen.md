# T-112: Posen Landung (weich/hart) und Rutschen am Boden

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17; 2026-12-19 auf flüssige Posen umgestellt, siehe T-126)
- **Owner:** Patrick
- **Branch:** feature/T-112-posen-landung-rutschen
- **Abhängig von:** T-109, **T-126** (Lande-Feder, One-Shots in Sekunden), T-111 (bringen T-108 und damit T-012 mit); T-014 (PR #66, offen) für das
  Multiplikator-Kriterium. T-105 (Lande-Schwung) ist gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Eine Landung aus grosser Geschwindigkeit sieht wuchtig aus (gehaltene Lande-Pose), und wer mit Schwung landet,
rutscht sichtbar aus, bevor er normal weiterläuft.

## Umfang
- **Signal `Land`** mit Aufprall-Tempo (Betrag der Geschwindigkeit im letzten Frame vor dem Aufsetzen):
  senden in `MovementState`/`GroundMovement` beim Wechsel `Descent`/Fall/`Flight` → `Ground`.
  Fremde Clients nehmen das Aufprall-Tempo aus dem Signal (`FxLandSpeed`, T-108; nicht neu ableiten).
  **Kein `Land` bei Teleport/Korrektur (T-012):** Der Server-Teleport setzt den Zustand auf `Ground` und das Tempo
  auf 0 – das ist keine Landung. Der Wechsel nach `Ground`, den eine `MovementCorrection` auslöst, sendet kein `Land`
  (Erkennung über die Art `Teleport` aus `MovementSignals`, die im selben Frame vor dem Zustandswechsel kommt –
  Reihenfolge im PR #65-Code prüfen und unter „Umsetzung“ dokumentieren).
- **Weich** (Aufprall < `HardLandSpeed`): Lande-Feder aus T-126 (Einfedern nach Aufprall-Tempo); für fremde Spieler
  mit dem Aufprall-Tempo aus `FxLandSpeed` statt aus der Abtastung, falls vorhanden.
- **Hart** (≥ `HardLandSpeed`): Impact-Halt: `PlayOneShot("LandHard", ImpactHoldSeconds, { blendIn = 0.03 s })` – die
  Pose wird gehalten und danach weich (`OneShotBlendOut`) in `Slide`/Stand ausgeblendet; die Bewegung läuft normal
  weiter (kein Einfrieren der Physik). Die Lande-Feder wird dabei nicht zusätzlich angestossen.
- **Rutschen:** im Zustand `Ground`, `grounded` und `horizontalSpeed > SlideSpeedFactor × Walk.Speed` → Pose
  `Slide` (zurückgelehnt, ein Bein vorn), ein- und ausgeblendet über `Smoothing.StateBlend`. Ende mit Hysterese bei
  `SlideSpeedFactor × Walk.Speed − 3`, dann weich in den Lauf-Zyklus (Phase aus T-126 läuft weiter).
  Gilt nach Landung, nach Flug → Bodengang und nach Boden-Haken (Boden-Schub hat ab T-113 eine eigene Pose, die Vorrang hat).
  `Walk.Speed` in dieser Schwelle ist das **skalierte** Lauftempo (× `speedMultiplier`, T-014), damit ein
  verlangsamter Spieler nicht dauerhaft „rutscht“.
- **Absolut bleiben:** `HardLandSpeed` (Aufprall-Wucht ist echte Physik; die Sinkraten skaliert T-014 ebenfalls nicht).
- **Nicht** Teil dieses Tasks: Staub (T-119), Impact-Bildakzent (T-121).

## Betroffene Dateien (geplant)
- `src/client/Animation/States/GroundPoses.luau`
- `src/client/Movement/MovementState.luau` bzw. `src/client/Movement/GroundMovement.luau` (nur `Emit("Land", …)`)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B, Baseplate + 60-Studs-Turm)
- [ ] Normaler Sprung (Aufprall ≈ 53 Studs/s): weiche Landung (Lande-Feder wie in T-126), keine `LandHard`.
- [ ] Landung aus vollem Sturzflug (Aufprall ≈ 100): `LandHard` 0,17 ±0,03 s gehalten (Overlay), danach weich in `Slide`; kein Frame mit Gelenkschritt > 20° ausser beim Einblenden des Impact-Halts (≤ 0,03 s); B sieht dieselbe Folge, Billboard zeigt `Land` mit Tempo 100 ±5.
- [ ] Während des gehaltenen Impact-Halts bewegt sich A weiter (waagrechtes Tempo laut Overlay ≥ 72 Studs/s im ersten Frame, wie in T-105).
- [ ] Nach der Sturz-Landung ohne Eingabe: `Slide`, bis das Tempo unter 21 Studs/s fällt, dann Stand-/Laufpose; kein Flackern zwischen `Slide` und Lauf (höchstens 1 Wechsel).
- [ ] Landung aus dem Segeln (≈ 20 Studs/s waagrecht): kein `Slide` (unter 24 Studs/s).
- [ ] Absturz unter `ArenaConfig.MinHeight` aus vollem Sturzflug (Rücksetzung auf den Spawn, T-012): **kein** `Land`-Ereignis (Billboard auf B), keine `LandHard`/`LandSoft`, kein `Slide`; A steht in Standpose.
- [ ] Multiplikator 0,5: Lauftempo 8 Studs/s → kein `Slide`; Landung aus Sturzflug (≤ 50 Studs/s) → `LandSoft` (unter `HardLandSpeed` 70), danach `Slide` nur, solange das Tempo über 12 Studs/s liegt.
- [ ] Messwerte aus T-105 unverändert; Sprung-Zähler 0.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| HardLandSpeed | 70 Studs/s | Planner (Sprung ≈ 53 bleibt weich, Sturz 100 ist hart) |
| SlideSpeedFactor | 1,5 × Walk.Speed (= 24 Studs/s), Hysterese 3 | Planner |
| ImpactHoldSeconds / Einblendung | 0,17 s / 0,03 s (ersetzt ImpactHoldTicks 2) | Planner (2026-12-19, T-126) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
