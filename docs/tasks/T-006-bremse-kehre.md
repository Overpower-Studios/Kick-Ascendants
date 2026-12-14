# T-006: Vollbremsung und Kehre

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-006-bremse-kehre
- **Abhängig von:** T-003 (Kehre dreht die Kamera), T-004 (Bremse muss laufenden Schub abbrechen)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-unsere-namen

## Ziel
Der Spieler kann aus vollem Tempo sofort anhalten (Vollbremsung) und sich blitzschnell um 180° drehen (Kehre),
um z. B. einem Verfolger entgegenzufliegen.

## Umfang
- **Vollbremsung** (Taste X): Tempo → 0 in `Brake.StopTime`, bricht laufenden Schub ab. Solange die Taste
  gehalten wird, bleibt der Spieler stehen (Bewegungseingabe ignoriert); Loslassen gibt die Steuerung frei.
- **Kehre** (Taste R): Kamera-Yaw und Charakter drehen sich in `Turn.Duration` um 180° um die Hochachse
  (gleichmässig interpoliert, Neigung bleibt). Aktuelles Tempo bleibt erhalten und zeigt danach in die neue
  Richtung. Abklingzeit `Turn.Cooldown`.
- Beide Aktionen als Aktionen in `FlightInput` („Brake“, „Turn“).
- **Nicht** Teil dieses Tasks: Controller/Touch-Belegung, Effekte/Sounds.

## Betroffene Dateien (geplant)
- `src/client/Movement/BrakeAndTurn.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/client/Camera/FlightCamera.luau` (nur Nutzung der Dreh-Schnittstelle aus T-003, falls Anpassung nötig)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Aus 60 Studs/s: X → Overlay zeigt < 1 Stud/s nach ≤ 0,3 s.
- [ ] Während eines Schubs (110 Studs/s): X → < 1 Stud/s nach ≤ 0,3 s, `IsBoosting` wird `false`.
- [ ] X gehalten + W gedrückt: Spieler bleibt stehen; X loslassen bei gehaltenem W: Spieler beschleunigt normal.
- [ ] R: Blickrichtung ist nach 0,2 ±0,05 s um 180 ±2° gedreht (Debug-Overlay oder Kamera-Yaw im Overlay), Neigung unverändert.
- [ ] R während Flug mit 60 Studs/s nach Norden: danach fliegt der Spieler mit ~60 Studs/s nach Süden, ohne merklich anzuhalten.
- [ ] R zweimal innerhalb 0,5 s: zweiter Druck wird ignoriert; nach > 0,5 s funktioniert er wieder.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Brake.StopTime | 0,25 s | Recherche-Vorschlag (Tuning) |
| Turn.Duration | 0,2 s | Recherche-Vorschlag (Tuning) |
| Turn.Cooldown | 0,5 s | Planner (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
