# T-007: Haken (Ausweich-Dash) in allen Zuständen

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-007-haken
- **Abhängig von:** T-004 (Zusammenspiel mit Schub-Zustand; bringt T-104/T-105 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-je-zustand

## Ziel
Der Spieler kann mit einem kurzen, sehr schnellen Dash ausweichen – im Flug in jede Richtung, am Boden und im
Segelabstieg zur Seite/nach vorn/hinten.

## Umfang
- Taste Q (Aktion „Dash“ in `FlightInput`), Dauer `Dash.Duration`, Abklingzeit `Dash.Cooldown`.
- **Schwung (GDD, entschieden; Annahme F25):** Start = als Impuls markierter Sprung auf das Haken-Tempo
  (`SetSpeedOverride` bzw. Boden-Impuls aus T-104/T-105). Ende = weich: Das Tempo läuft mit der eigenen
  Auslauf-Rate `Dash.EndDecel` auf das Ziel des Zustands zurück (Flug-Eingabeziel, Lauftempo bzw. Segel-Ziel),
  in **allen** Zuständen gleich, damit der Haken kurz und knackig bleibt. Kein abruptes Abschneiden.
- **Schwung-Modell (T-106):** Im Flug kehrt das Tempo nach dem Haken zur vorherigen Schwung-Richtung und zum
  Schwung-Tempo zurück; der Überschuss schrumpft dabei um `Dash.ExcessLoss` (über `ScaleExcess`). Der Haken baut
  keinen Überschuss auf. Das Haken-Tempo zählt zur absoluten Klemme (150).
- **Flug:** Tempo `Dash.Speed` in Richtung der aktuellen Bewegungseingabe (kamerarelativ, inkl. Steigen/Sinken);
  ohne Eingabe nach hinten (von der Kamera weg).
- **Bodengang** (entschieden, GDD F11): nur waagrecht mit `Dash.GroundSpeed`, Steigen-Eingabe wird ignoriert;
  Zustand bleibt `Ground`. Nutzt die Boden-Impuls-Schnittstelle aus T-105.
- **Segelabstieg** (Annahme GDD F11a/b): wie Bodengang waagrecht; die aktuelle Sinkrate (Segeln/Sturzflug/
  Anbremsen) bleibt, Zustand bleibt `Descent`.
- Energiekosten `Dash.EnergyCost` (Start 0, GDD F3) – Code muss Kosten > 0 korrekt behandeln (zu wenig Energie → kein Dash).
- Dash unterbricht einen laufenden Schub (neuer Impuls); danach weich zurück wie oben.
- Neuer Config-Wert `Dash.EndDecel` (shared, im PR erwähnen).
- Lokales Attribut `IsDashing` am LocalPlayer (Name aus `FlightConfig.Attributes`) plus Zeitstempel des letzten
  Dash-Starts, damit das Kampf-Feature später den Konter-Haken prüfen kann.
- Neuer Config-Wert `Dash.GroundSpeed` (shared, im PR erwähnen).
- **Nicht** Teil dieses Tasks: Unverwundbarkeit, Konter-Haken (kommen mit dem Kampf-Feature), Effekte, Controller/Touch.

## Betroffene Dateien (geplant)
- `src/client/Movement/Dash.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/shared/Data/FlightConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
Sprung-Zähler aus T-104 vor jedem Test zurücksetzen; er muss bei allen Kriterien 0 bleiben (Haken-Start ist Impuls).
- [ ] Flug, Q + D: im ersten Frame 140 ±5 Studs/s; in der Impulsphase (0,2 ±0,05 s) 28 ±4 Studs nach rechts; danach stetiger Auslauf: ohne weitere Eingabe < 1 Stud/s nach weiteren 0,31 ±0,08 s (Zusatzweg ≈ 22 Studs).
- [ ] Flug mit 85 Studs/s Schwung vorwärts (W gehalten), Q + D: nach dem Auslauf fliegt man wieder vorwärts mit 82,5 ±2 (Überschuss 25 → 22,5), nicht schneller als vorher.
- [ ] Flug, Q ohne Bewegungseingabe: Dash geht nach hinten (weg von der Bildmitte).
- [ ] Flug, Q + Leertaste: Dash geht nach oben.
- [ ] Bodengang, Q + D: Impulsphase 28 ±4 Studs nach rechts, danach stetiger Auslauf auf das Lauf-Ziel in ≤ 0,35 s; Höhe auf ebenem Boden ±1 Stud, Zustand bleibt `Ground`.
- [ ] Bodengang, Q + Leertaste: kein Dash nach oben (höchstens horizontal bzw. normaler Sprung durch die Leertaste).
- [ ] Segelabstieg (Segeln), Q + A: ca. 28 ±4 Studs nach links (zusätzlich zur Vorwärts-Gleitbewegung), Vertikaltempo bleibt −12 ±1 Studs/s, Zustand bleibt `Descent`.
- [ ] Q zweimal innerhalb 1,0 s: zweiter Druck wird ignoriert; nach > 1,0 s funktioniert er wieder (in jedem Zustand).
- [ ] Mit `Dash.EnergyCost` testweise auf 25 gesetzt: Dash senkt `BoostEnergy` um 25 und ist bei < 25 Energie gesperrt (danach Wert zurück auf 0, nicht committen).
- [ ] Q während eines Schubs: `IsBoosting` wird `false`, Dash wird ausgeführt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Dash.Speed | 140 Studs/s | Planner (Tuning) |
| Dash.GroundSpeed | 140 Studs/s | Planner (Tuning, neu) |
| Dash.Duration | 0,2 s | Planner (Tuning) |
| Dash.Cooldown | 1,0 s | Planner (Tuning) |
| Dash.EndDecel | 450 Studs/s² (140 → 0 in ≈ 0,31 s) | Planner (Tuning, GDD F25) |
| Dash.ExcessLoss | 10 % des Überschusses | Planner (Tuning; Ketten halten das Tempo, kosten aber ein wenig) |
| Dash.EnergyCost | 0 | Planner (Tuning, GDD F3) |
| Dash.InvulnerableTime | 0,2 s | Recherche-Vorschlag – in diesem Task ungenutzt |
| Dash.CounterWindow | 0,15 s | Recherche-Vorschlag – in diesem Task ungenutzt |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
