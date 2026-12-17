# T-114: Manöver-Posen Vollbremsung und Kehre

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-114-posen-bremse-kehre
- **Abhängig von:** T-006 (Vollbremsung/Kehre), T-113 (Manöver-Pose-Modul)
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Wer voll bremst, stemmt sich sichtbar gegen die Fahrt; wer eine Kehre macht, dreht sich mit einem kurzen,
verwundenen Smear in die neue Richtung.

## Umfang
- **Signale senden** in `BrakeAndTurn.luau`: `BrakeOn` beim Drücken (nur wenn die Bremse wirkt, also im Flug),
  `BrakeOff` beim Loslassen oder Abbruch (Zustandswechsel), `Turn` beim Start einer Kehre.
- Erweiterung `src/client/Animation/Maneuvers/` (neues Modul oder in `BoostDashPoses` – implementer entscheidet):
  - **Vollbremsung:** solange aktiv `BrakeBrace` (aufgerichtet, Beine und Hände nach vorn). Erreicht das Tempo
    `< Brake.StopSpeed`, 1 Takt `BrakeStop`, dann Schweben (auch wenn die Taste weiter gehalten wird).
  - **Kehre:** 2 Takte `TurnSmear` (Rumpf verwunden, Arme nachgezogen), dann normale Auswahl. Im Bodengang und
    Segelabstieg dieselbe Folge.
- Fremde Clients: Falls `BrakeOff` nicht ankommt (z. B. vom Rate-Limit aus T-108 verworfen, Spieler stirbt), endet
  `BrakeBrace` als Sicherheitsnetz zusätzlich bei Zustandswechsel, wenn das abgeleitete Tempo wieder steigt, oder
  nach `Brake.MaxPoseTime`.
- **Nicht** Teil dieses Tasks: Effekte (T-120).

## Betroffene Dateien (geplant)
- `src/client/Animation/Maneuvers/*.luau`
- `src/client/Movement/BrakeAndTurn.luau` (nur `Emit`-Aufrufe)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] Aus 60 Studs/s X: `BrakeBrace` ab dem nächsten Takt, nach Stillstand (≈ 0,25 s) 1 Takt `BrakeStop`, dann Schwebe-Posen. B sieht dieselbe Folge ≤ 0,5 s später.
- [ ] X im Bodengang/Segelabstieg (Bremse ohne Wirkung): keine Brems-Pose, kein Signal.
- [ ] R im Flug, im Bodengang und im Segelabstieg: `TurnSmear` genau 2 Takte; B sieht ihn.
- [ ] X während eines Schubs: Schub-Pose endet sofort, `BrakeBrace` beginnt.
- [ ] Messwerte aus T-006 unverändert; Sprung-Zähler 0.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Brake.StopSpeed | 1 Stud/s | Planner |
| Brake.MaxPoseTime | 2 s (Sicherheitsnetz für fremde Spieler) | Planner |
| Turn.SmearTicks | 2 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
