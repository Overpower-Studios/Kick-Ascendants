# T-103: Sturzflug (W) und Anbremsen (S) im Segelabstieg

- **Status:** umgesetzt
- **Owner:** Patrick
- **Branch:** feature/T-103-sturzflug-anbremsen
- **Abhängig von:** T-106 (Schwung-Modell; bringt T-102/T-104 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-im-segelabstieg-entschieden-patrick-2026-12-14-details-als-annahmen-markiert

## Ziel
Im Segelabstieg kann der Spieler mit W in einen Sturzflug gehen, der durch den Höhenverlust immer schneller wird
(bis zu einer Grenze), und mit S anbremsen (langsamer, flacher Sinkflug). Zusammen mit dem Ausklinken aus T-102
ist das die wichtigste lernbare Technik: Höhe in Schwung umwandeln.

## Umfang
- **Sturzflug** (entschieden GDD F10, Schwung-Modell GDD): W halten →
  - Richtung: horizontale Kamerarichtung, fester Neigungswinkel `Dive.Angle` (40°, Annahme GDD F21) – nicht die
    Kamera-Neigung. Der Wechsel vom Segel-Winkel (≈ 31°) zum Sturz-Winkel ist stetig.
  - Tempo-Betrag wächst durch den Höhenverlust: Rate `Momentum.HeightToSpeed × sin(Dive.Angle)` (≈ 26 Studs/s²),
    Start beim aktuellen Tempo, Obergrenze `Momentum.MaxDiveSpeed`. Nutzt die Höhe→Tempo-Logik aus T-106 (eine
    Stelle im Code, nicht doppelt implementieren).
  - W loslassen → zurück zum Segeln mit Rate `Dive.RecoverRate`; der Schwung geht dabei verloren (wer ihn behalten
    will, klinkt sich aus – Annahme GDD F31).
- **Anbremsen** (entschieden GDD F10): S halten → Horizontaltempo sinkt auf `Descent.MinHorizontalSpeed` (weiter
  vorwärts, kein Rückwärtsfliegen), Sinkrate auf `Descent.MinSinkSpeed` (Annahme GDD F20), Rate aus
  `Descent.SlowRampTime` (≈ 30 / 12 Studs/s²). Liegt das Tempo über dem Segel-Tempo (aus einem Sturz), bremst
  S zuerst mit `Dive.RecoverRate` bis zum Segel-Tempo. S loslassen → zurück zu den Segel-Werten.
- W und S gleichzeitig: heben sich auf (normales Segeln).
- **Stetigkeit** (GDD „Schwung bleibt erhalten“): alle Änderungen als Raten vom aktuellen Tempo aus über die
  Ziel/Rate-Schnittstelle aus T-104; Wechsel mitten in einer Rampe sind dadurch automatisch stetig.
- A/D lenken weiter seitlich wie in T-102, auch während Sturzflug/Anbremsen.
- **Ausklinken** (T-102, entschieden Freigabe 2026-12-14): auch aus dem Sturzflug und dem Anbremsen mit **einem**
  Tipp auf `Ascend` (Leertaste/Controller-A/Touch „hoch“), gleiche Sperrzeit `Descent.ExitLockTime` und gleiche
  Logik wie in T-102 (keine zweite Implementierung). Übernimmt das Sturz-Tempo; im Flug gelten danach die
  Schwung-Regeln aus T-106 (mit W gehalten: über 85 schneller Verfall, darunter langsam; ohne Eingabe: Ausgleiten, GDD F29).
- Aufsetzen aus dem Sturzflug: wie in T-102 (Abwärtstempo verwerfen, kein Zurückprallen, kein Schaden).
- Debug-Overlay zeigt „Sturzflug“/„Anbremsen“ als Unterzustand.
- Neue Config-Werte (shared, im PR erwähnen): `Dive.Angle`, `Dive.RecoverRate`, `Descent.MinHorizontalSpeed`,
  `Descent.MinSinkSpeed`, `Descent.SlowRampTime`. (Die früher geplanten `Dive.MaxHorizontalSpeed`/`MaxSinkSpeed`/
  `RampTime` entfallen – ersetzt durch das Schwung-Modell.)
- **Nicht** Teil dieses Tasks: Effekte/Sound für den Sturzflug, Controller-/Touch-Belegung (Stick/Joystick wirken über
  `FlightInput` automatisch wie W/S – in T-008/T-010 geprüft).

## Betroffene Dateien (geplant)
- `src/client/Movement/Descent.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/shared/Data/FlightConfig.luau` (shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar; Start jeweils ≥ 250 Studs über dem Boden im Segelabstieg)
Übergänge (Sprung-Zähler aus T-104 vor jedem Test zurücksetzen, er muss 0 bleiben):
- [ ] **Segeln → Sturzflug:** W halten: Tempo steigt stetig, erreicht 100 ±3 Studs/s nach 3,0 ±0,3 s und einem Höhenverlust von 118 ±15 Studs; danach nie mehr als 100; Verhältnis Sinkrate/Horizontaltempo dann 0,84 ±0,05 (40°).
- [ ] **Sturzflug → Segeln:** W loslassen bei 100: nach 1,3 ±0,2 s wieder 20 ±1 / 12 ±1 Studs/s.
- [ ] **Sturzflug → Segeln mitten im Aufbau:** W nur 1,5 s halten (≈ 60 Studs/s), dann loslassen: Tempo fällt von dort aus stetig (kein Sprung).
- [ ] **Segeln → Anbremsen und zurück:** S halten → nach 0,5 ±0,1 s 5 ±1 / 6 ±1 Studs/s, nie rückwärts; S loslassen → nach 0,5 ±0,1 s Segel-Werte.
- [ ] **Anbremsen → Sturzflug direkt:** S los + W halten: Tempo steigt stetig von ≈ 8 Studs/s an, erreicht 100 nach ≈ 3,6 s.
- [ ] **Sturzflug → Anbremsen direkt:** bei 100 W los + S halten: Tempo fällt stetig, erst mit 60 Studs/s² bis ≈ 23, dann auf 5 ±1 waagrecht.
- [ ] **Sturzflug → Flug (Ausklinken) mit W:** bei 100 Leertaste **einmal** tippen, W gehalten: Zustand `Flight` ≤ 0,1 s nach dem Tipp; im Flug zuerst ≥ 95, nach 0,6 ±0,15 s 85 ±2, danach langsamer Verfall (5 Studs/s²).
- [ ] **Sturzflug → Flug (Ausklinken) ohne Eingabe:** bei 100 einmal tippen, keine Taste halten: über 85 schneller Abbau (wie oben), dann Ausgleiten (GDD F29): 85 → 60 mit ≈ 10 Studs/s², 60 → 0 mit ≈ 20 Studs/s²; Schweben erst nach 6,0 ±1,0 s nach dem Tipp; kein Ruck nach oben; Zähler 0.
- [ ] **Ausklinken aus dem Anbremsen:** S gehalten, einmal tippen: Zustand `Flight`, Tempo startet bei ≈ 8 Studs/s (kein Sprung); Zähler 0.
- [ ] **Sturzflug → Bodengang (Aufsetzen):** Zustand `Ground` ≤ 0,2 s nach Bodenkontakt, kein Zurückprallen > 1 Stud, keine HP verloren (waagrechter Lande-Schwung: T-105).

Weitere:
- [ ] W + S gleichzeitig: Segel-Werte (20 / 12 Studs/s).
- [ ] Während des Sturzflugs D halten: Spieler driftet zusätzlich nach rechts, Sturzflug bleibt bestehen.
- [ ] Kamera beim Sturzflug steil nach unten richten: Winkel bleibt 40° (Verhältnis wie oben).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte (alle Tuning)
In `src/shared/Data/FlightConfig.luau`:
| Wert | Start | Begründung |
|---|---|---|
| Dive.Angle | 40° | Steiler als Segeln (31°), flach genug zum Zielen (GDD F21) |
| Dive.RecoverRate | 60 Studs/s² | 100 → 23 in ≈ 1,3 s; W loslassen soll Schwung spürbar kosten (Ausklinken lohnt sich) |
| Momentum.HeightToSpeed / MaxDiveSpeed | aus T-106 (40 Studs/s², 100 Studs/s) | Schwung-Modell |
| Descent.MinHorizontalSpeed | 5 Studs/s | Planner |
| Descent.MinSinkSpeed | 6 Studs/s | Planner (GDD F20) |
| Descent.SlowRampTime | 0,5 s | Planner |

---
## Umsetzung
Kein Studio-MCP verfügbar: **kein Playtest durchgeführt**. Geprüft wurde nur statisch (Code-Durchsicht, Rechenprobe) und
`rojo build` (läuft durch). Alle Akzeptanzkriterien stehen daher als **nicht im Playtest geprüft** (siehe Prüfanleitung).

### Geänderte Dateien
- `src/client/Movement/Descent.luau` – `Descent.Provider` kennt Segeln / Sturzflug (W) / Anbremsen (S); Zustandsname im Overlay
  (`Segeln`, `Sturzflug`, `Anbremsen`); Merker `releasingBrake` (Rückkehr nach S mit `SlowRampTime`).
- `src/client/Movement/Momentum.luau` – neue Hilfsfunktionen `HeightGainRate` und `DiveSpeed`; `ApplyHeightGain` nutzt jetzt `HeightGainRate`.
- `src/client/Movement/FlightController.luau` – neue Funktion `GetActualDownSpeed()` (Physik-Sinkgeschwindigkeit für den Provider).
- `src/shared/Data/FlightConfig.luau` – neue Werte + Asserts (siehe PR-Hinweise).
- Nicht geändert: `MovementState.luau` (Ausklinken), `FlightDebugOverlay.luau` (zeigt den Provider-Zustandsnamen ohnehin an).

### Wie Höhe → Tempo wiederverwendet wird
`Momentum.HeightGainRate(commandedDown, speed, actualDownSpeed)` ist die einzige Stelle für die Regel
`HeightToSpeed × min(kommandierter Abwärtsanteil, tatsächliche Sinkgeschwindigkeit / Tempo)` (T-106 „nur echter Höhenverlust“).
`ApplyHeightGain` (Rampen-Regime im Flug) und `Momentum.DiveSpeed` (Sturzflug) rufen sie auf. `DiveSpeed` addiert `rate × dt`,
deckelt bei `MaxDiveSpeed` (liegt das Tempo darüber, Abbau mit `FastExcessDecay`). `StepExcess` (Flug > 60) bleibt unverändert.

### Verhalten (Entwurf)
- **Sturzflug (W):** Provider liefert pro Frame Ziel = Richtung (horizontal Kamera + A/D, 40° Neigung) × `DiveSpeed(...)`, Rate =
  `MaxLateralAccel + HeightToSpeed` (≈ 211, nur Obergrenze für Richtungswechsel). Rechenprobe: 23,3 → 100 bei ≈ 26 Studs/s² ≈ 2,95 s,
  Höhenverlust ≈ 119 Studs.
- **Loslassen / Tempo über Segel-Tempo ohne W:** Ziel = Segel-Werte, Rate `Dive.RecoverRate` (60) → 100 → 23 in ≈ 1,3 s, stetig.
- **Anbremsen (S):** unter Segel-Tempo Ziel = Minimum-Werte, Rate `|Segel − Minimum| / SlowRampTime` (≈ 32 Studs/s², je Achse ≈ 30 / 12).
  Über Segel-Tempo zuerst `RecoverRate` bis zu den Segel-Werten, dann Minimum. S loslassen → mit gleicher Rate zurück auf Segel-Werte.
- **W + S:** Achse = 0 → normales Segeln. A/D: seitlicher Anteil im Horizontalvektor (Betrag auf 1 begrenzt), Neigung bleibt 40°.
- **Ausklinken:** unverändert `tryExitDescent` (A1: `SuppressAscendUntilRelease`, `BlendFromCurrent(ExitToFlightTime)`), gilt für alle
  Unterzustände, da der Zustand weiter `Descent` heißt. Das Tempo bleibt in `currentVelocity`; im Flug übernimmt `Momentum.StepExcess`
  (Überschuss über 60 bis max. `MaxDiveSpeed` – im Sturz nie höher; ein höheres Tempo würde mit `FastExcessDecay` auf 100 fallen).
- **Aufsetzen:** unverändert (`landFromDescent`).

### Prüfanleitung (manuell, Studio, Rojo verbunden, Overlay an)
Vorbereitung: Spieler auf ≥ 250 Studs Höhe (Flug, Doppeltipp Leertaste → Segeln, 1 s warten). Overlay zeigt Zustand (`Segeln` /
`Sturzflug` / `Anbremsen`), Tempo, Horizontal/Vertikal, Höhe, Sprünge. Vor jedem Test **P** (Zähler zurücksetzen). Für Zeitreihen
Numpad 4 (Messung scharf, startet beim nächsten Eingabewechsel) oder Numpad 5 (Schwung-Log) nutzen, Output lesen; die
Zustandswechsel-Aufzeichnung (3 s) startet automatisch.
1. **Segeln → Sturzflug:** W halten. Erwartung: Tempo 100 ±3 nach 3,0 ±0,3 s, Höhenverlust 118 ±15, danach konstant 100; Vertikal/Horizontal = 0,84 ±0,05.
2. **Sturzflug → Segeln:** bei 100 W loslassen: nach 1,3 ±0,2 s Horizontal 20 ±1 / Vertikal −12 ±1.
3. **Mitten im Aufbau:** W 1,5 s halten (≈ 60), loslassen: Tempo fällt stetig, Sprünge 0.
4. **Anbremsen:** S halten: nach 0,5 ±0,1 s Horizontal 5 ±1 / Vertikal −6 ±1, nie rückwärts; S loslassen: nach 0,5 ±0,1 s 20 / 12.
5. **Anbremsen → Sturz:** S halten, dann S los + W: Tempo steigt stetig ab ≈ 8, 100 nach ≈ 3,6 s.
6. **Sturz → Anbremsen:** bei 100 W los + S: Tempo fällt mit ≈ 60 Studs/s² bis ≈ 23, dann waagrecht auf 5.
7. **Ausklinken mit W:** bei 100 Leertaste einmal tippen, W halten: Zustand `Flight` ≤ 0,1 s; Tempo erst ≥ 95, nach 0,6 ±0,15 s 85 ±2, dann ≈ −5 Studs/s². Zähler 0.
8. **Ausklinken ohne Eingabe:** bei 100 tippen, nichts halten: schneller Abbau auf 85, dann Ausgleiten (85 → 60 mit ≈ 10, 60 → 0 mit ≈ 20 Studs/s²), Schweben nach 6 ±1 s; kein Ruck nach oben; Zähler 0.
9. **Ausklinken aus Anbremsen:** S halten, einmal tippen: `Flight`, Tempo startet ≈ 8, kein Sprung.
10. **Aufsetzen im Sturz:** `Ground` ≤ 0,2 s nach Bodenkontakt, kein Zurückprallen > 1 Stud, HP unverändert.
11. W + S gleichzeitig: 20 / 12. Im Sturz D halten: driftet nach rechts, Neigung bleibt. Kamera steil nach unten: Verhältnis bleibt 0,84.
12. Console: keine Errors/Warnings.
13. Regression (nicht verändern!): Einklappen aus dem Flug (Blend 1 s) und Ausklinken ohne W/S wie in T-102; Flug mit S (bremst Überschuss, W3), W + Leertaste (60, K1).

### Ergebnis pro Kriterium
Alle Akzeptanzkriterien: **nicht im Playtest geprüft** (kein Studio-MCP). Statisch plausibel: Segeln→Sturz (Rechenprobe 2,95 s / 119 Studs),
Sturz→Segeln (77 / 60 = 1,3 s), Anbremsen-Rampe (0,5 s), Ausklinken (bestehende Logik, Zustand bleibt `Descent`). `rojo build` ok.

### Hinweise für den PR-Text (Änderungen in `src/shared/`)
`src/shared/Data/FlightConfig.luau`: neu `Dive.Angle` (40°), `Dive.RecoverRate` (60), `Descent.MinHorizontalSpeed` (5), `Descent.MinSinkSpeed` (6),
`Descent.SlowRampTime` (0,5), `Descent.InputThreshold` (0,5; Stick-Totzone für W/S), Typ `DiveConfig`, zwei neue Asserts. Keine anderen shared-Änderungen.

### Eigene Annahmen/Entscheidungen
- `FlightController.GetActualDownSpeed()` ergänzt (Movement-Ownership, kleine öffentliche Funktion) statt den Root im Descent-Modul zu halten.
- Rate im Sturz ist nur eine Obergrenze (`MaxLateralAccel + HeightToSpeed`), keine neue Config.
- Läuft beim Einklappen/Ausklinken ein Blend, hat dessen Rate Vorrang vor der Provider-Rate (Controller-Vertrag); Sturz direkt nach dem Einklappen (< 1 s) kann daher etwas gedämpft starten. Die Prüfanleitung startet nach 1 s Wartezeit.
- Aufsetzen im Sturz bei ≈ 64 Studs/s Sinkrate (≈ 1,1 Studs/Frame): `ContactDistance` = 1; Verhalten nur im Playtest prüfbar.

## Notizen für Planner
- Sturz → Flug-Übergang und Aufsetzen sind nur im Playtest zu bewerten; ggf. `ContactDistance` bei hohem Sturztempo nachziehen.
- Blend-Vorrang (siehe oben) könnte beim Sturz direkt nach dem Einklappen spürbar sein – bei Bedarf Blend im Sturz verwerfen (kleine API in FlightController).

## Review
<!-- reviewer -->
