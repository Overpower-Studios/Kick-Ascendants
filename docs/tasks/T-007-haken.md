# T-007: Haken (Ausweich-Dash)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-007-haken
- **Abhängig von:** T-004 (Zusammenspiel mit Schub-Zustand)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-unsere-namen

## Ziel
Der Spieler kann mit einem kurzen, sehr schnellen Dash in jede Richtung ausweichen.

## Umfang
- Taste Q (Aktion „Dash“ in `FlightInput`): Dash mit `Dash.Speed` für `Dash.Duration` in Richtung der
  aktuellen Bewegungseingabe (kamerarelativ, inkl. Steigen/Sinken); ohne Eingabe nach hinten (von der Kamera weg).
- Abklingzeit `Dash.Cooldown`. Energiekosten `Dash.EnergyCost` (Start 0, GDD F3) – Code muss Kosten > 0
  korrekt behandeln (zu wenig Energie → kein Dash).
- Dash unterbricht einen laufenden Schub; nach dem Dash Rückkehr zum normalen Gleitflug.
- Lokales Attribut `IsDashing` am LocalPlayer (Name aus `FlightConfig.Attributes`, angelegt in T-001)
  plus Zeitstempel des letzten Dash-Starts, damit das Kampf-Feature später den Konter-Haken prüfen kann.
- **Nicht** Teil dieses Tasks: Unverwundbarkeit, Konter-Haken (kommen mit dem Kampf-Feature), Effekte, Controller/Touch.

## Betroffene Dateien (geplant)
- `src/client/Movement/Dash.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Q + D: Spieler legt in 0,2 ±0,05 s 28 ±4 Studs nach rechts zurück (Positionsdifferenz im Overlay oder per Messpart prüfen); Spitzentempo 140 ±5 Studs/s.
- [ ] Q ohne Bewegungseingabe: Dash geht nach hinten (weg von der Bildmitte).
- [ ] Q + Leertaste: Dash geht nach oben.
- [ ] Q zweimal innerhalb 1,0 s: zweiter Druck wird ignoriert; nach > 1,0 s funktioniert er wieder.
- [ ] Mit `Dash.EnergyCost` testweise auf 25 gesetzt: Dash senkt `BoostEnergy` um 25 und ist bei < 25 Energie gesperrt (danach Wert zurück auf 0).
- [ ] Q während eines Schubs: `IsBoosting` wird `false`, Dash wird ausgeführt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Dash.Speed | 140 Studs/s | Planner (Tuning) |
| Dash.Duration | 0,2 s | Planner (Tuning) |
| Dash.Cooldown | 1,0 s | Planner (Tuning) |
| Dash.EnergyCost | 0 | Planner (Tuning, GDD F3) |
| Dash.InvulnTime | 0,2 s | Recherche-Vorschlag – in diesem Task ungenutzt |
| Dash.PerfectWindow | 0,15 s | Recherche-Vorschlag – in diesem Task ungenutzt |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
