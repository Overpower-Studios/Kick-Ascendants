# T-103: Sturzflug (W) und Anbremsen (S) im Segelabstieg

- **Status:** freigegeben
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

## Akzeptanzkriterien (im Playtest prüfbar; Start jeweils ≥ 250 Studs über dem Boden im Segelabstieg, „Ausklinken ohne Eingabe“ ≥ 450 Studs)
Übergänge (Sprung-Zähler aus T-104 vor jedem Test zurücksetzen, er muss 0 bleiben):
- [ ] **Segeln → Sturzflug:** W halten: Tempo steigt stetig, erreicht 100 ±3 Studs/s nach 3,0 ±0,3 s und einem Höhenverlust von 118 ±15 Studs; danach nie mehr als 100; Verhältnis Sinkrate/Horizontaltempo dann 0,84 ±0,05 (40°).
- [ ] **Sturzflug → Segeln:** W loslassen bei 100: nach 1,3 ±0,2 s wieder 20 ±1 / 12 ±1 Studs/s.
- [ ] **Sturzflug → Segeln mitten im Aufbau:** W nur 1,5 s halten (≈ 60 Studs/s), dann loslassen: Tempo fällt von dort aus stetig (kein Sprung).
- [ ] **Segeln → Anbremsen und zurück:** S halten → nach 0,5 ±0,1 s 5 ±1 / 6 ±1 Studs/s, nie rückwärts; S loslassen → nach 0,5 ±0,1 s Segel-Werte.
- [ ] **Anbremsen → Sturzflug direkt:** S los + W halten: Tempo steigt stetig von ≈ 8 Studs/s an, erreicht 100 nach ≈ 3,6 s.
- [ ] **Sturzflug → Anbremsen direkt:** bei 100 W los + S halten: Tempo fällt stetig, erst mit 60 Studs/s² bis ≈ 23, dann auf 5 ±1 waagrecht.
- [ ] **Sturzflug → Flug (Ausklinken) mit W:** bei 100 Leertaste **einmal** tippen, W gehalten: Zustand `Flight` ≤ 0,1 s nach dem Tipp; im Flug zuerst ≥ 95, nach ≈ 0,65–0,75 s 85 ±2 (Kurvenverlust aus dem 40°-Winkel, Rand der Toleranz ist ok), danach langsamer Verfall (5 Studs/s²).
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
7. **Ausklinken mit W:** Kamera waagrecht halten (Flug folgt der Kamera-Neigung; bei Blick nach unten bleibt man auf 100). Bei 100 Leertaste einmal tippen, W halten: Zustand `Flight` ≤ 0,1 s; Tempo erst ≥ 95, nach ≈ 0,65–0,75 s 85 ±2 (Kurvenverlust aus dem 40°-Winkel ≈ 7–8 Studs/s; Rand der Toleranz ist kein Fehler), dann ≈ −5 Studs/s². Zähler 0.
8. **Ausklinken ohne Eingabe** (Start **≥ 450 Studs** über dem Boden – Sturz ≈ 118 + Ausgleiten ≈ 210 Studs): bei 100 tippen, nichts halten: schneller Abbau auf 85, dann Ausgleiten (85 → 60 mit ≈ 10, 60 → 0 mit ≈ 20 Studs/s²), Schweben nach 6 ±1 s; kein Ruck nach oben; Zähler 0.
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

## Review (2026-12-15, Runde 1)
Urteil: **FREIGEGEBEN** (Auflagen: Prüfanleitung-Korrekturen W1/W2 vor dem manuellen Playtest, nur Text; manueller Playtest aller Kriterien durch einen Menschen vor dem Merge)

Grundlage: `git diff 1918a93 8cccf4c`, statische Prüfung aller geänderten Dateien plus der unveränderten Aufrufer
(`FlightController.step`, `MovementState.tryExitDescent/landFromDescent/watchStep`, `Momentum.StepExcess`). `rojo build` läuft durch.
**Kein Playtest möglich (kein Studio-MCP):** alle Kriterien unten sind nur rechnerisch oder aus dem Code abgeleitet.

### Akzeptanzkriterien
| Kriterium | Bewertung | Begründung |
|---|---|---|
| Segeln → Sturzflug | statisch erfüllt | `DiveSpeed` mit Rate 40 × sin 40° = 25,7 → 23,3 → 100 in 2,98 s, Höhenverlust sin40·(100²−23,3²)/(2·25,7) ≈ 118. Deckel `math.min(.., MaxDiveSpeed)`. Ziel-Richtung fester 40°-Vektor, unabhängig von der Kamera-Neigung (`horizontal()`) → Verhältnis 0,84. Erster Frame: Richtungswechsel 31° → 40° ≈ 3,7 Studs/s bei Rate 211 → 1–2 Frames, unter 600 → Zähler bleibt 0. |
| Sturzflug → Segeln | statisch erfüllt | Abstand (76,6/−64,3) → (20/−12) = 77,1 bei 60 → 1,29 s; der Betrag fällt auf der Geraden monoton (kein vorzeitiges Umschalten von `aboveSail`). |
| Mitten im Aufbau loslassen | statisch erfüllt | gleiche Rampe ab dem Ist-Vektor (`moveToward`). |
| Segeln ↔ Anbremsen | statisch erfüllt | Rate \|(15/−6)\|/0,5 = 32,3, beide Achsen kommen gleichzeitig nach 0,5 s an; Ziel horizontal immer `direction × 5`, also nie rückwärts. Rückweg über `releasingBrake` mit derselben Rate (ohne den Merker würde die Segel-Rate 20 gelten → 0,8 s; richtig gelöst). |
| Anbremsen → Sturzflug | statisch erfüllt | Start bei 7,8; actual/speed = 0,77 > sin 40° → volle Rate; (100−7,8)/25,7 ≈ 3,6 s. |
| Sturzflug → Anbremsen | statisch erfüllt | `aboveSail` → Rate 60 bis zum Segel-Tempo, dann das Minimum mit 32 (die Rate sinkt, das Tempo springt nicht). |
| Ausklinken mit W | statisch plausibel, siehe W2 | `tryExitDescent` unverändert. Im Flug übernimmt `StepExcess`, der Blend ruht. Bei waagrechter Kamera kostet die 40°-Kurve (0,41 s) etwa 7–8 Studs/s Überschuss, Schätzung 85 nach ≈ 0,65–0,75 s, also am oberen Rand der Toleranz. Bei nach unten geneigter Kamera bleibt das Tempo bei 100 (T-106-Gefälle), das Kriterium scheitert dann scheinbar. |
| Ausklinken ohne Eingabe | statisch erfüllt, aber **mit 250 Studs Start nicht prüfbar** (W1) | ohne Eingabe kein Gewinn (`effectiveDown = 0`), 25 → 85 in 0,6 s, 10 → 60 in 2,5 s, Rampe 20 → 0 in 3 s, zusammen ≈ 6,1 s. |
| Ausklinken aus Anbremsen | statisch erfüllt | Tempo 7,8 unter dem Grundtempo → Rampe mit Blend ab dem Ist-Vektor, kein Sprung. |
| Aufsetzen aus dem Sturz | statisch erfüllt (Risiko bewertet, K5) | `landFromDescent` unverändert, Y verworfen, Horizontale 76,6 an T-105. |
| W + S | erfüllt | `GetMove().Z = 0` → Segeln. |
| D im Sturz | erfüllt | Richtung `(f + r)`, auf 1 begrenzt, Neigung bleibt 40°. Wie in T-102 dreht D die Bahn um bis zu 45° (keine reine Seitendrift). Konform mit T-102. |
| Kamera steil nach unten | erfüllt | Neigung aus der Config, nicht aus der Kamera. |
| Console | nicht prüfbar | Statisch keine Warn-Pfade, Provider-Fehler würden einmal gewarnt. |

**Entscheidungen T-102/T-106 unverändert:** `MovementState.luau` und `FlightInput` sind nicht angefasst, also bleibt A1 (`SuppressAscendUntilRelease`, ein Tipp, Sperrzeit) gleich. `FlightController.step` ist unverändert, damit auch W4 (Leertaste/Strg nur vertikal), K1 (Rampenziel ≤ 60 im Schwung-Modus) und der Blend-Vorrang. `Momentum.StepExcess` ist unverändert: W2 (kein Gewinn beim Ausgleiten), W3 (Bremsen bei Winkel > 120°) und W5 (Kurvenkriterium). `ApplyHeightGain` ist nur auf `HeightGainRate` umgestellt und rechnet identisch (min(kommandiert, actual/speed) × 40, ≤ 0 → unverändert).

**Exploit-Prüfung Höhe → Tempo:** Der Gewinn im Sturz hängt an `AssemblyLinearVelocity.Y` (echte Physik). Am Boden oder Hindernis ist actualDown ≈ 0, also kein Gewinn. Am Boden setzt außerdem `IsGroundContact` → `Ground` ein. An einer senkrechten Wand ist der Höhenverlust echt. Wer über das Einklappen mit Flugtempo in den Sturz geht, bringt nur das Tempo mit, das er vorher hatte (danach ≤ 100). Einen Zugewinn ohne Höhenverlust habe ich nicht gefunden.

### Mängel
**Kritisch:** keine.

**Wichtig**
1. `docs/tasks/T-103-sturzflug-anbremsen.md:122` (Prüfanleitung 8) und Akzeptanzkriterium „Ausklinken ohne Eingabe“: Die Höhe reicht nicht. Der Sturz auf 100 kostet ≈ 118 Studs. Ohne Eingabe behält `StepExcess` und danach die Rampe die 40°-Abwärtsrichtung bei, das Ausgleiten bis zum Schweben kostet also weitere ≈ 210 Studs (100 → 85: 36, 85 → 60: 117, 60 → 0: 58). Ab 250 Studs schlägt man vor dem Schweben auf. Lösung: In der Prüfanleitung für Schritt 8 einen Start ≥ 450 Studs über dem Boden vorschreiben. Der Planner passt die Start-Höhe im AK für dieses Kriterium an. Hinweis für den Planner: Ob das Ausklinken ohne Eingabe weiter steil abwärts gleiten soll, ist eine T-106-Designfrage, nicht Teil von T-103.
2. `docs/tasks/T-103-sturzflug-anbremsen.md:121` (Prüfanleitung 7): Die Kamera-Neigung ist nicht vorgegeben. Mit `Move.FollowCameraPitch = true` und Blick nach unten bleibt man im Flug bei 100 (T-106-Gefälle), das Kriterium scheitert dann scheinbar. Lösung: „Kamera waagrecht“ ergänzen und als Erwartung „85 nach ≈ 0,6–0,75 s (die 40°-Kurve kostet ≈ 7–8 Studs/s)“ notieren, damit ein Wert am Toleranzrand nicht als Fehler gilt.

**Kosmetisch**
3. `src/client/Movement/Momentum.luau:173-175`: Die Umsetzung nennt `HeightGainRate` die „einzige Stelle“. `StepExcess` rechnet den Gewinn aber weiterhin selbst (`min(commandedDown, actualDownSpeed / speed)` × HeightToSpeed). Das stammt aus T-106 und wurde in T-103 nicht neu dupliziert, die Task-Anforderung ist also erfüllt. Vorschlag: Den Gewinnzweig von `StepExcess` (hasInput, commandedDown > 0) bei Gelegenheit über `HeightGainRate` führen (die Steigkosten bleiben separat) und die Aussage im Kommentar richtigstellen.
4. `src/client/Movement/FlightController.luau:292` und `:720`: `GetActualDownSpeed()` dupliziert die `actualDown`-Berechnung in `step()`. Vorschlag: `step()` nutzt eine gemeinsame lokale Hilfsfunktion.
5. `src/client/Movement/Momentum.luau:98-105` (`DiveSpeed`): Ohne echten Höhenverlust (actualDown ≈ 0, etwa wenn man an einer Kante hängt, ohne dass der Bodenkontakt erkannt wird) bleibt das Tempo stehen, statt zu verfallen. Das bringt keinen Zugewinn, also kein Exploit. Optional später: bei Rate ≈ 0 ein Verfall wie im Flug.
6. Bewertung der gemeldeten Risiken:
   - **Blend beim Sturzstart:** Wer innerhalb von 1 s nach dem Einklappen W drückt, steigt nur dann langsamer, wenn die Blend-Rate unter 26 liegt. Das ist praktisch nur aus dem Schweben der Fall (Rate 23,3), also ≤ 10 % für < 1 s. `DiveSpeed` rechnet vom Ist-Tempo aus, es baut sich kein Rückstand auf. Unkritisch, keine API-Änderung nötig.
   - **Aufsetzen bei 64 Studs/s:** 1,07 Studs pro Frame bei 60 FPS. Die Physik rechnet mit 240 Hz (≈ 0,27 Studs pro Schritt), die Kollision stoppt den Charakter, und im nächsten Heartbeat liegt der Abstand bei ≤ 1, also `Ground`. ≤ 0,2 s ist erfüllt. Ein Durchtunneln ist nur bei sehr dünnen Teilen (< 0,3 Studs) denkbar. Im Playtest auf normalem Boden prüfen, `ContactDistance` vorerst nicht ändern.
   - **`Descent.InputThreshold`:** Der neue Wert ist begründet (Stick-Totzone statt Magic Number), steht im Typ, hat einen Assert und ist für den PR vermerkt. Der Sturz ist damit binär (Stick halb gedrückt = voller Sturz). Der GDD legt das nicht fest, das ist ein Hinweis für T-008.

**Regeln:** `--!strict` vorhanden, keine deprecated APIs, keine neuen Magic Numbers (`SPEED_EPSILON` ist eine benannte Toleranz), Ownership eingehalten (Movement + shared Config, im PR zu erwähnen). Der Scope bleibt im Task, `FlightDebugOverlay` muss nicht geändert werden (zeigt den Provider-Zustand). Kein Netzwerk- oder Remote-Anteil. Die Zustands-Merker werden in `Reset`/`NotifyEntered` zurückgesetzt (Respawn über `onSession`). Keine neuen Connections. IP: keine Original-Namen.
