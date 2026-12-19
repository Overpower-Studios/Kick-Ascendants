# T-114: Manöver-Posen Vollbremsung und Kehre

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17; 2026-12-19 auf flüssige Posen umgestellt, siehe T-126)
- **Owner:** Patrick
- **Branch:** feature/T-114-posen-bremse-kehre
- **Abhängig von:** T-113 (Manöver-Pose-Modul; bringt T-126 und T-108 mit); **T-126** (One-Shots in Sekunden, Manöver-Blendzeiten). T-006 (Vollbremsung/Kehre) ist gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Wer voll bremst, stemmt sich sichtbar gegen die Fahrt; wer eine Kehre macht, dreht sich mit einem kurzen,
verwundenen Smear in die neue Richtung.

## Umfang
- **Signale senden** in `BrakeAndTurn.luau` über `MovementSignals.Emit` (T-108): Art `Brake` an beim Drücken (nur
  wenn die Bremse wirkt, also im Flug), `Brake` aus beim Loslassen oder Abbruch (Zustandswechsel, Teleport), `Turn`
  beim Start einer Kehre. Server: `FxBraking` bzw. `FxTurnAt`.
- Erweiterung `src/client/Animation/Maneuvers/` (neues Modul oder in `BoostDashPoses` – implementer entscheidet):
  - **Vollbremsung:** solange aktiv `BrakeBrace` (aufgerichtet, Beine und Hände nach vorn; Einblendung
    `Smoothing.ManeuverBlendIn`). Erreicht das Tempo `< Brake.StopSpeed`, `BrakeStop` für `Brake.StopSeconds`, dann weich
    ins Schweben (auch wenn die Taste weiter gehalten wird).
  - **Kehre:** `TurnSmear` für `Turn.SmearSeconds` (Rumpf verwunden, Arme ziehen nach, `overshoot = SmearOvershoot`),
    dann weich zur normalen Auswahl. Im Bodengang und Segelabstieg dieselbe Folge.
- Fremde Clients: Falls „Bremse aus“ nicht ankommt (z. B. vom Rate-Limit aus T-108 verworfen), endet `BrakeBrace`
  als Sicherheitsnetz zusätzlich bei Zustandswechsel, bei `Teleport`, wenn das abgeleitete Tempo wieder steigt, oder
  nach `Brake.MaxPoseTime`. Beim Tod setzt der Server `FxBraking` selbst zurück (T-108); nach
  `Effects.Net.BrakeMaxSeconds` ebenfalls.
- **Tempo-Multiplikator (T-014):** `Brake.StopSpeed` bleibt absolut (Stillstand ist Stillstand).
- **Nicht** Teil dieses Tasks: Effekte (T-120).

## Betroffene Dateien (geplant)
- `src/client/Animation/Maneuvers/*.luau`
- `src/client/Movement/BrakeAndTurn.luau` (nur `Emit`-Aufrufe über `MovementSignals`)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] Aus 60 Studs/s X: `BrakeBrace` ab demselben Frame als Ziel (Gewicht ≥ 0,9 nach ≤ 0,1 s), nach Stillstand (≈ 0,25 s) `BrakeStop` 0,08 ±0,02 s, dann weich Schwebe-Posen. B sieht dieselbe Folge ≤ 0,5 s später.
- [ ] X im Bodengang/Segelabstieg (Bremse ohne Wirkung): keine Brems-Pose, kein Signal.
- [ ] R im Flug, im Bodengang und im Segelabstieg: `TurnSmear` 0,17 ±0,03 s; B sieht ihn.
- [ ] X während eines Schubs: Schub-Pose endet sofort, `BrakeBrace` beginnt.
- [ ] Bremse per Controller (L2 halten, T-008) und Touch-Button „Bremse“ halten (T-010): gleiche Folge wie X; Loslassen → `FxBraking` auf dem Server `false` ≤ 0,2 s.
- [ ] A bremst mit gehaltenem X und wird dabei vom Server versetzt (Server-Command-Bar `ServerTeleport.teleport`, T-012): `BrakeBrace` endet auf A und B, `FxBraking` wird `false`.
- [ ] Messwerte aus T-006 unverändert; Sprung-Zähler 0.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Brake.StopSpeed | 1 Stud/s | Planner |
| Brake.MaxPoseTime | 2 s (Sicherheitsnetz für fremde Spieler) | Planner |
| Turn.SmearSeconds | 0,17 s (ersetzt SmearTicks 2) | Planner (2026-12-19, T-126) |
| Brake.StopSeconds | 0,08 s (früher 1 Takt) | Planner (2026-12-19, T-126) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
