# T-106: Schwung-Modell im Flug (Überschuss, Höhe ↔ Tempo, harte Grenzen)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-106-schwung-modell
- **Abhängig von:** T-102 (Zustände + Ausklinken; bringt T-101/T-104 mit). Muss vor T-103 gemerged sein.
- **GDD-Abschnitt:** docs/design/GDD.md#schwung-modell--balance-entschieden-patrick-2026-12-14--zahlen-und-details-sind-tuningannahmen

## Ziel
Im Flug entsteht Schwung durch Höhenverlust und hält lange; Steigen, Kurven und Bremsen kosten ihn. Bis zum
Grundtempo fliegt sich alles wie bisher. Harte Grenzen deckeln den Vorteil (Schwung-Deckel, Sturz-Höchsttempo,
absolutes Höchsttempo).

## Umfang
- **Schwung-Zustand im `FlightController`:** Tempo-Betrag und Richtung werden getrennt geführt, alles weiter über
  `currentVelocity` und die Ziel/Rate-Logik aus T-104 (keine Sprünge). Überschuss = Tempo − `Move.BaseSpeed` (≥ 0).
  Öffentliche Abfrage `GetExcessSpeed()` (für HUD/Effekte/Kampf später) und Funktion zum Skalieren des Überschusses
  (`ScaleExcess(factor)`, für Haken, Kehre, später Treffer/Kick).
- **Bis Grundtempo unverändert:** Anfahren, Abbremsen, Kurven, Steigen/Sinken verhalten sich exakt wie in T-002/T-104
  (Messwerte aus T-002 bleiben gültig). Anfänger-Komfort ist Abnahmekriterium.
- **Höhe → Tempo:** Bewegt man sich im Flug abwärts, steigt der Tempo-Betrag mit `Momentum.HeightToSpeed × (Abwärtsanteil
  der Flugrichtung)`; auch unter Grundtempo erlaubt. Bis `Momentum.CruiseCap` frei, darüber bis `Momentum.MaxDiveSpeed`
  nur solange das Gefälle anhält.
- **Tempo → Höhe:** Bewegt man sich aufwärts **und** hat Überschuss, sinkt der Überschuss mit derselben Rate. Ohne
  Überschuss steigt man wie bisher mit Grundtempo (Antrieb, kostenlos).
- **Verfall:** Überschuss bis `CruiseCap` sinkt mit `SlowExcessDecay`, darüber ohne Gefälle mit `FastExcessDecay`.
- **Ausgleiten ohne Eingabe (entschieden GDD F29, Freigabe 2026-12-14 – bewusste Änderung gegenüber T-002):**
  Lässt man im Flug alle Bewegungstasten los, behält man Richtung und Schwung und wird langsam langsamer:
  Überschuss über `CruiseCap` weiter mit `FastExcessDecay`, Überschuss bis `CruiseCap` mit `Momentum.IdleExcessDecay`,
  unter Grundtempo mit `Move.CoastDecel` bis 0 → Schweben. Die T-002-Regel „Loslassen < 1 Stud/s in ≤ 0,7 s“ gilt
  damit nicht mehr (auch in T-104 vermerkt). Schnell anhalten geht weiter über Gegenrichtung (S, normale
  Richtungswechsel-Rate wie in T-002) und die Vollbremsung (T-006).
  Höhe ↔ Tempo wirkt beim Ausgleiten weiter (wer abwärts gleitet, bleibt schneller); Leertaste/Strg ohne W/A/S/D
  zählen als Bewegungseingabe nur für die Vertikale.
- **Kurven:** Bei Überschuss dreht die Flugrichtung höchstens mit seitlicher Beschleunigung `MaxLateralAccel`; pro
  Radiant Richtungsänderung schrumpft der Überschuss um den Faktor `exp(−TurnExcessLossPerRad × Winkel)`.
- **Vollbremsung** (T-006) vernichtet den Überschuss vollständig (nur Hinweis; T-006 nutzt die Rate).
- **Absolute Klemme:** Der Betrag des Gesamtvektors (inkl. Impulse, Arena-Rückdruck, vertikaler Anteile) wird nie
  grösser als `Momentum.AbsoluteMaxSpeed` (× Tempo-Multiplikator, sobald T-014 existiert). Einzige Quelle für T-012.
- **Ausklinken** (T-102) übernimmt den Überschuss unverändert; mit gehaltenem W bleibt er erhalten und verfällt
  langsam, ohne Eingabe gleitet man aus (F29).
- Debug-Overlay: zusätzlich Überschuss und aktive Verfallsrate.
- Neue Config-Werte (shared, im PR erwähnen): `FlightConfig.Momentum.*` (siehe Tabelle).
- **Nicht** Teil dieses Tasks: Sturzflug im Segelabstieg (T-103 nutzt diese Logik), Schub/Haken-Regeln (T-004/T-007),
  Treffer/Kick-Verlust (Kampf-Feature, Werte liegen schon in der Config), HUD für Schwung.

## Betroffene Dateien (geplant)
- `src/client/Movement/Momentum.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/shared/Data/FlightConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; Sprung-Zähler aus T-104 bleibt bei allen Tests 0)
- [ ] **Anfänger-Komfort:** Messwerte aus T-002 gelten unverändert (W 60 ±2 in ≤ 0,4 s; Leertaste 45 ±2; Richtungswechsel W→S in 0,7 ±0,1 s) – **ausser** Loslassen (bewusst geändert, F29, siehe nächste Kriterien).
- [ ] **Ausgleiten aus Grundtempo:** waagrecht mit 60, alle Tasten los: Tempo sinkt stetig, < 1 Stud/s nach 3,0 ±0,3 s, Strecke bis zum Stillstand 90 ±15 Studs; danach Schweben (Höhe 3 s ±1 Stud).
- [ ] **Schnell anhalten bleibt möglich:** waagrecht mit 60, W los und sofort S halten: Vorwärtstempo 0 nach 0,35 ±0,1 s (danach fliegt man rückwärts).
- [ ] **Anfänger-Stopp:** mit 60 auf eine Wand zufliegen, 40 Studs davor alles loslassen und S antippen (≥ 0,4 s halten): Spieler berührt die Wand nicht.
- [ ] **Höhe → Tempo:** In 250 Studs Höhe senkrecht nach unten schauen und W halten: Tempo steigt stetig über 60 hinaus und erreicht 100 ±3 (nie mehr), bevor man 120 Studs Höhe verloren hat.
- [ ] **Deckel:** Danach waagrecht weiterfliegen (W): Tempo fällt in 0,6 ±0,15 s auf 85 ±2, danach langsam (85 → 65 in 4 ±0,5 s).
- [ ] **Tempo → Höhe:** Mit 85 waagrecht, dann senkrecht nach oben + W: Tempo sinkt auf 60, nachdem man ≈ 45 ±8 Studs gestiegen ist; danach steigt man mit 60 weiter (kein weiterer Verlust).
- [ ] **Steigen ohne Schwung:** Mit 60 senkrecht nach oben + W: Tempo bleibt 60 ±2.
- [ ] **Kurve:** Mit 85 eine 90°-Kurve (Maus) fliegen: danach Überschuss 25 → ≈ 11,7 ±2 (Tempo ≈ 72); *Anpassung implementer:* 15,5 gilt nur ohne Verfall, während der ≈ 0,77 s langen Kurve läuft der langsame Verfall (5 Studs/s²) mit, ≈ −3,9; der Kurvenradius ist grösser als bei 60 (sichtbar weiterer Bogen).
- [ ] **Loslassen mit Schwung:** waagrecht mit 85 alle Tasten loslassen: 85 → 60 in 2,5 ±0,3 s, dann < 1 Stud/s nach insgesamt 5,5 ±0,5 s (Strecke ≈ 270 ±30 Studs); Richtung bleibt gleich.
- [ ] **W wieder drücken beim Ausgleiten:** bei ≈ 70 W drücken: Tempo verfällt ab dann mit 5 Studs/s² (langsamer als beim Ausgleiten), kein Sprung.
- [ ] **Ausklinken mit Schwung:** Aus Flug mit 85 einklappen (T-102) und sofort wieder ausklinken mit W gehalten: Tempo danach ≥ 80 % des Tempos im Moment des Ausklinkens (*Anpassung implementer:* nicht des Tempos vor dem Einklappen – im Segelabstieg baut sich das Tempo über `Descent.BlendTime` ab, nach der Sperrzeit von 0,35 s sind aus 85 nur noch ≈ 63 übrig), danach langsamer Verfall.
- [ ] **Anhalten mit 85 per S:** mit 85 waagrecht (Numpad 6) S halten: 60 nach <= 0,6 s (Rechnung 0,15 s), Stillstand nach <= 0,7 s / ca. 21 Studs (Rechnung 0,52 s), keine seitliche Kurve.
- [ ] **Kein Schwung ohne Höhenverlust:** am Boden bzw. dicht über einem Dach senkrecht nach unten schauen + W 2 s halten: Überschuss bleibt 0 (Tempo <= 60); Loslassen im Sinkflug: Tempo sinkt bis Schweben, nie darüber.
- [ ] **Strg/Leertaste im Überschuss:** mit 85 waagrecht Strg halten: Flugrichtung dreht nicht, Tempo steigt nicht über 85, Strg bei 60: Sinkflug mit 45, nie 100.
- [ ] **Absolute Klemme:** Test über die Client-Command-Bar: `SetSpeedOverride(300, 0.5)` → Overlay zeigt höchstens 150.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte (alle Tuning, Begründung im GDD „Schwung-Modell & Balance“)
| Wert | Start | Begründung |
|---|---|---|
| Momentum.HeightToSpeed | 40 Studs/s² | 60 → 100 kostet ≈ 80 Studs Höhe, passt zu 300 Studs Arena-Höhe |
| Momentum.CruiseCap | 85 Studs/s | max. 29 % Zeitgewinn auf 150 Studs |
| Momentum.MaxDiveSpeed | 100 Studs/s | Sturz-Rausch, Profi-Vorteil direkt nach Sturz ≈ 30 % |
| Momentum.SlowExcessDecay | 5 Studs/s² | Schwung hält ≈ 5 s |
| Momentum.FastExcessDecay | 25 Studs/s² | 100 → 85 in 0,6 s ohne Gefälle |
| Momentum.IdleExcessDecay | 10 Studs/s² | Ausgleiten 85 → 60 in 2,5 s; doppelt so schnell wie mit W (W halten lohnt sich) |
| Move.CoastDecel | 20 Studs/s² | Ausgleiten 60 → 0 in 3 s / ≈ 90 Studs; S/Vollbremsung stoppen weiter schnell |
| Momentum.TurnExcessLossPerRad | 0,3 | 90° kostet 38 % des Überschusses |
| Momentum.MaxLateralAccel | 171 Studs/s² | = Grundtempo / AccelTime; Radius bei 85 ≈ 42 Studs |
| Momentum.AbsoluteMaxSpeed | 150 Studs/s | einziger Wert für T-012 |
| Momentum.HitExcessFactor / KickExcessFactor | 0 / 0,5 | für das Kampf-Feature, hier ungenutzt |

---
## Umsetzung
**Wichtig: Nichts davon ist im Studio gelaufen.** Es gab kein Studio-MCP; verifiziert ist nur `rojo build default.project.json` (baut ohne Fehler) und eine ausserhalb von Roblox nachgerechnete Simulation (Perl, 60 Hz, gleiche Formeln wie `Momentum.luau`). Luau-Syntax/Typen wurden NICHT per Analyzer geprüft. Alle Kriterien unten brauchen den manuellen Playtest.

### Geänderte Dateien
- `src/client/Movement/Momentum.luau` (neu) – reine Rechenfunktionen: `GetExcess`, `HasExcess`, `ScaleExcess`, `ClampAbsolute`, `ApplyHeightGain`, `StepExcess`, Debug-Werte (`GetStats`).
- `src/client/Movement/FlightController.luau` – Schwung-Modus in `step()`, Klemme, `GetExcessSpeed()`, `ScaleExcess(factor)`, `GetMomentumStats()`, Overlay-Zeilen; Zustandsname „Ausgleiten“ (Eingabe los, Tempo > 0,5).
- `src/client/Movement/MovementState.luau` (nur `hopSpec`): nach dem Abheb-Sprung `BlendFromCurrent(rampTime)`, damit der Sprung-Rest wie in T-101 ausläuft (sonst würde der Sprung wegen `CoastDecel` weit über `HopHeight` steigen).
- `src/client/Movement/FlightDebugOverlay.luau` – zwei Zeilen: „Ueberschuss / Verfall“, „Hoehe->Tempo / Kurve“.
- `src/client/Movement/FlightDebugTools.luau` – Schwung-Log (Numpad 5), Schwung-Impuls (Numpad 6/7).
- `src/shared/Data/FlightConfig.luau` (**shared, im PR-Text erwähnen**) – neu `Momentum.*`, `Move.CoastDecel`, `Debug.TestMomentumSpeed`, `Debug.MomentumLogSeconds`, zwei Asserts auf die Reihenfolge der Grenzwerte.
- `src/shared/Data/InputConfig.luau` (**shared**) – `Debug.MomentumLog`, `TestMomentumHorizontal`, `TestMomentumLook`.

### Modell (Kurzfassung)
- Tempo ≤ Grundtempo: unverändert die Rampe aus T-002/T-104 (Anfahren `BaseSpeed/AccelTime`, Richtungswechsel). Neu nur: ohne Eingabe `Move.CoastDecel` statt `BaseSpeed/DecelTime`; nur Leertaste/Strg: Vertikale folgt der Eingabe, waagrecht gleitet man aus; Sinken erhöht das Tempo (`ApplyHeightGain`).
- Tempo > Grundtempo: `Momentum.StepExcess` führt Betrag und Richtung getrennt. Reihenfolge je Frame: Kurve (Richtung dreht höchstens `MaxLateralAccel · dt / Tempo`, Überschuss × `exp(−0,3 · Winkel)`), Höhe ↔ Tempo (`40 · Abwärtsanteil`, signiert; Gewinn nur bis `MaxDiveSpeed`), Verfall (über `CruiseCap` ohne Gefälle `FastExcessDecay`, im Gefälle proportional weniger; darunter `SlowExcessDecay` mit Eingabe bzw. `IdleExcessDecay` ohne). Rampe und Blend ruhen in diesem Regime; bei Überschuss 0 übernimmt wieder die Rampe (stetig).
- Kein Schwung-Modell (altes Verhalten): wenn ein Zustands-Provider ein Ziel vorgibt (Abheb-Hop, Segelabstieg) oder eine Auslauf-Rate (`endRate` nach Override) läuft.
- Klemme `Momentum.ClampAbsolute` auf `AbsoluteMaxSpeed` (150) am Ende von `step()`, vor Beschleunigungsmessung und `VectorVelocity`, gilt für jeden Weg (Override, Impuls, Provider).

### Rechnerische Prüfung (Simulation, nicht Roblox)
Ausgleiten 60: Stillstand nach 2,95 s / 89,5 Studs. W→S aus 60: Vorwärtstempo 0 nach 0,37 s. Sturz senkrecht aus 60: 97 nach 80 Studs Höhenverlust, Deckel 100. 100 waagrecht + W: 85 nach 0,57 s, 65 nach ≈ 4,0 s später. 85 senkrecht hoch + W: 60 nach 0,57 s / 40,7 Studs. Ausgleiten ab 85: 60 nach 2,50 s, Stillstand 5,45 s / 270 Studs. 90°-Kurve bei 85: Tempo ≈ 72 (siehe Abweichung).

### Ergebnis pro Kriterium (alle UNVERIFIZIERT im Studio; „Rechnung“ = nur Simulation)
- [ ] Anfänger-Komfort (W 60 in ≤ 0,4 s, Leertaste 45, W→S 0,7 s): unverändert programmiert (gleiche Rampe/Rate); nicht getestet.
- [ ] Ausgleiten aus Grundtempo: Rechnung 2,95 s / 89,5 Studs; Schweben danach ungeprüft.
- [ ] Schnell anhalten: Rechnung 0,37 s.
- [ ] Anfänger-Stopp an der Wand: nicht getestet (Rechnung: Anhalteweg ≈ 11 Studs ab Druck auf S).
- [ ] Höhe → Tempo: Rechnung 97 nach 80 Studs, Deckel 100.
- [ ] Deckel: Rechnung 0,57 s bis 85, danach 5/s.
- [ ] Tempo → Höhe: Rechnung 40,7 Studs (Soll 45 ±8: knapp im Bereich).
- [ ] Steigen ohne Schwung: nicht getestet.
- [ ] Kurve: Rechnung ≈ 72 (Überschuss ≈ 11,7), Kriterium angepasst (siehe oben).
- [ ] Loslassen mit Schwung: Rechnung 60 nach 2,50 s, Stillstand 5,45 s / 270 Studs.
- [ ] W wieder drücken beim Ausgleiten: nicht getestet (Code: Verfall dann `SlowExcessDecay`).
- [ ] Ausklinken mit Schwung: nicht getestet; Kriterium angepasst (siehe Abweichungen).
- [ ] Absolute Klemme: nicht getestet.
- [ ] Keine Errors/Warnings in der Console: nicht geprüft.

### Manuelle Prüfanleitung (Studio, Rojo verbunden, Spiel NEU starten wegen Config-Änderung; Overlay zeigt oben links u. a. „Ueberschuss“, „Verfall“, „Hoehe->Tempo“, „Kurve“, „Sprünge“; Taste P setzt den Sprung-Zähler zurück)
Für Messungen: Numpad 5 startet/beendet das Schwung-Log (Output: Zeile alle 0,1 s mit Tempo, Überschuss, Verfall, Höhe→Tempo, Kurvenverlust, ΔHöhe, Strecke; am Ende Auswertung mit Zeit/Strecke/ΔHöhe bis Überschuss 0 und bis Tempo < 1, Hoechsttempo + Höhe, Kurvenverlust gesamt, Sprung-Zähler-Zuwachs). Numpad 6 gibt `TestMomentumSpeed` (85) waagrecht in Blickrichtung (Impuls), Numpad 7 in Kamera-Blickrichtung inkl. Neigung. Zuerst im Flug stehen (Doppeltipp Leertaste), Overlay „Sprünge: 0“.
1. **Anfänger-Komfort:** Numpad 4 (Messung scharf), dann W drücken → Output „t(Tempo ≥ 58)“ ≤ 0,4 s. Leertaste allein: Tempo 45 ±2. Mit 60 W→S: Numpad 4, dann W loslassen und S drücken (Auswertung: Zeit des Minimums ≈ 0,35 s, Gesamtwechsel ≈ 0,7 s).
2. **Ausgleiten aus 60:** W halten bis 60, Numpad 5, alle Tasten los → Auswertung: „Tempo < 1 nach“ 3,0 ±0,3 s, Strecke 90 ±15; danach 3 s weiterloggen (Log läuft max. 10 s): Höhe ±1.
3. **Schnell anhalten:** wie 2, aber W loslassen und sofort S halten; Numpad 4 vor dem Loslassen scharf stellen: Vorwärtstempo 0 nach 0,35 ±0,1 s.
4. **Anfänger-Stopp:** auf eine Wand zufliegen (60), 40 Studs davor alles loslassen und S ≥ 0,4 s antippen; Wand nicht berühren.
5. **Höhe → Tempo:** auf ≥ 250 Studs steigen, Kamera senkrecht nach unten, Numpad 5, W halten → „Hoechsttempo“ 100 ±3, bei ΔHöhe < −120 (Zeile `dHoehe`).
6. **Deckel:** direkt danach Kamera waagrecht ziehen (Maus) und W halten: das Tempo fällt in ≈ 0,6 s auf 85 (der Kamerawechsel kostet zusätzlich Überschuss durch die Kurve, daher ist es eher schneller); danach 85 → 65 in ≈ 4 s. Reproduzierbarer ohne Kurve: Numpad 6 mit `TestMomentumSpeed = 100` (Config kurz ändern, Play neu starten) und W halten.
7. **Tempo → Höhe:** Kamera senkrecht nach oben, Numpad 7 (85 nach oben), W halten, Numpad 5 zuvor: Auswertung „Ueberschuss 0 nach … Hoehe …“ ≈ 45 ±8 (Rechnung 41), danach bleibt das Tempo 60.
8. **Steigen ohne Schwung:** Schweben, Kamera senkrecht nach oben, W: Tempo 60 ±2 (Overlay).
9. **Kurve:** Numpad 6 (85 waagrecht), W halten, Kamera um 90° nach links drehen (Maus). Numpad 5 für den Kurvenverlust („Kurve“, „Kurvenverlust gesamt“); Überschuss danach ≈ 11,7 ±2, Tempo ≈ 72. Zum Vergleich mit 60 (W halten, gleiche Kamerabewegung): engerer Bogen, Radius bei 85 ≈ 42 Studs.
10. **Loslassen mit Schwung:** Numpad 6 und gleichzeitig alle Tasten los (oder Impuls, dann Tasten los), Numpad 5: 85 → 60 in 2,5 ±0,3 s, Tempo < 1 nach 5,5 ±0,5 s, Strecke 270 ±30; Richtung bleibt.
11. **W beim Ausgleiten:** wie 10, bei ≈ 70 W drücken: `Verfall` im Overlay springt von 10,0 auf 5,0/s², Tempo ohne Sprung (Sprung-Zähler 0).
12. **Ausklinken mit Schwung:** Numpad 6, Doppeltipp (einklappen), nach > 0,35 s einmal Leertaste (Ausklinken) und W halten: Tempo nach dem Ausklinken ≈ Tempo im Moment davor (Overlay/Übergangs-Log), danach Verfall 5/s². Beim Einklappen aus 85 baut sich das Tempo in 1,0 s auf Segelwerte ab (Descent.BlendTime), das ist unverändert.
13. **Absolute Klemme:** `Debug.TestOverrideSpeed` in `FlightConfig.luau` kurz auf 300 setzen, Play neu starten, Numpad 1 (Override 0,5 s): Overlay "Tempo" zeigt höchstens 150 (Command-Bar-Aufruf `SetSpeedOverride(300, 0.5)` ist nicht gangbar, eigene Modul-Instanz ohne Session). Danach den Wert zurück auf 110.
12b. **Neue Prüfungen (Review):** (a) am Boden nach unten schauen + W 2 s: "Ueberschuss" bleibt 0; (b) Numpad 6, S halten: 60 nach <= 0,6 s, Stillstand ca. 0,5 s; (c) Numpad 6, Strg halten: Richtung bleibt, Tempo <= 85; (d) im Sinkflug loslassen: Tempo sinkt bis Schweben; (e) W + Leertaste waagrecht: Tempo bleibt 60.
14. **Console:** keine Errors/Warnings während 1–13 (insbesondere kein „Ziel-Provider … entfernt“).
15. **Regression T-101/T-102:** Abheben (Doppeltipp im Stand): Sprung ≈ 6 Studs, Schweben nach dem Auslauf (Takeoff-Log); Einklappen/Aufsetzen/Auffangen wie vorher, Übergangs-Log „Sprung-Zaehler +0“.

### Nachbesserung Review Runde 1 (nicht im Studio getestet, nur Rechnung; Simulation Perl 60 Hz)
- **C1 behoben:** Höhe → Tempo nutzt nur echten Höhenverlust: Anteil = min(kommandierter Abwärtsanteil, `root.AssemblyLinearVelocity.Y` abwärts / Tempo), in `StepExcess` und `ApplyHeightGain` (neuer Parameter `actualDownSpeed`). Steigen kostet weiter nach der kommandierten Neigung. Rechnung Exploit (Boden, tatsächliche Sinkrate 0): Tempo bleibt 60, Gewinn 0. Normaler Sturz: 97 nach 79,7 Studs, Deckel 100.
- **W1 behoben:** über `MaxDiveSpeed` immer `FastExcessDecay` (auch senkrecht). Rechnung: Impuls 150 senkrecht + W: 125 nach 1 s, 100 nach 2 s, danach bleibt 100.
- **W2 (Entscheidung Orchestrator):** ohne Eingabe kein Gewinn; Ausgleiten bremst immer. Rechnung: Loslassen im 45°-Sinkflug mit 60 → 40 nach 1 s, 0 nach 3 s.
- **W3 (Entscheidung Orchestrator):** S bremst mit Überschuss (Eingabe > `Momentum.BrakeAngleDegrees` = 120° gegen die Flugrichtung): Überschuss sinkt mit `BaseSpeed/AccelTime` (171/s), keine Kurve, dann Rampe. Rechnung aus 85: 60 nach 0,15 s, Stillstand 0,52 s, Strecke 20,6 Studs. Neues Kriterium siehe oben.
- **W4 (Entscheidung Orchestrator):** Leertaste/Strg ohne W/A/S/D steuern nur die Vertikale, auch mit Überschuss (waagrecht `CoastDecel`, vertikal Rampe auf ±45), keine Richtungsdrehung, kein Höhe→Tempo-Gewinn (exploitfrei und einfachste Variante); Tempo darf dabei nicht über max(Tempo davor, Grundtempo) steigen. Rechnung Strg bei 60 waagrecht: max 60, endet bei 45 abwärts, kein Sturz.
- **K1 (Entscheidung Orchestrator):** Rampenziel im Schwung-Modus auf `BaseSpeed` begrenzt (W+Leertaste = 60 statt 75, kein Sägezahn, framerate-unabhängig). Rechnung: max 60,00.
- **K3:** Hop-Blend nur ohne Eingabe (`inputTarget == Vector3.zero`), Kommentar korrigiert (mit W gilt die normale Rampenrate).
- **K4:** Prüfschritt 13 umformuliert (Config-Variante).
- **K5 Override-Vertrag:** `SetSpeedOverride` ohne `endRate` läuft über das Überschuss-Regime aus (110 → 85 in 1 s, dann ≈ 5 s Schwung bis 60). Das ist für Schub nicht gewollt (F27); T-004 muss `endRate` nutzen oder den Schwung selbst sichern/zurücksetzen (siehe Notizen).

### Entscheidungen Orchestrator (von Patrick zu bestätigen)
- W2 Ausgleiten bremst immer; Höhe→Tempo-Gewinn nur bei aktiver Bewegungseingabe (W/A/S/D) und echtem Höhenverlust.
- W3 S bremst auch mit Überschuss (normale Rampenrate, keine Kehrtwende), Schwelle 120°.
- W4 Leertaste/Strg nur Vertikale, kein Gewinn aus Strg-Sinken.
- K1 Diagonale W+Leertaste auf Grundtempo 60 begrenzt.
- W5 vorläufig akzeptiert: Kurve 11,7 ±2 (Verfall läuft in der Kurve mit; Review-Rechnung 12,7) und Ausklinken "im Moment des Ausklinkens". Offene Frage für T-103: soll der Segelabstieg den Überschuss speichern?

### Abweichungen und Hinweise (für Review/Planner)
- **T-002/T-104 bewusst geändert (GDD F29):** Loslassen gleitet aus (CoastDecel 20) statt in 0,6 s zu stoppen. Das T-002-Kriterium „Loslassen < 1 Stud/s in ≤ 0,7 s“ gilt nicht mehr; Richtungswechsel W→S, Anfahren und Leertaste bleiben unverändert.
- **T-104-Override-Auslauf:** Nach `SetSpeedOverride` ohne `endRate` (z. B. Debug-Override mit 110) läuft das Tempo nicht mehr über die lineare Rampe auf das Eingabeziel, sondern über das Überschuss-Regime (schnell bis 85 mit 25/s², dann 5/s²). Mit `endRate` (Haken, T-007) bleibt die alte Rampe.
- **Kurven-Kriterium angepasst:** 15,5 ±2 ignoriert den Verfall während der Kurve (≈ −3,9); erwartet ≈ 11,7. Planner bitte bestätigen oder den Verfall in der Kurve aussetzen.
- **Ausklink-Kriterium angepasst:** „≥ 80 % des Tempos vor dem Einklappen“ ist mit der Sperrzeit 0,35 und BlendTime 1,0 nicht erreichbar (≈ 74 % schon beim frühesten Ausklinken aus 85, ohne Eingabe weniger). Geändert auf „≥ 80 % des Tempos im Moment des Ausklinkens“ (dort geht nichts verloren, solange > Grundtempo). Wenn das Einklappen den Überschuss behalten soll, müsste Descent (T-103) ihn getrennt führen – Entscheidung nötig.
- **Ausklink-Tipp (A1) unverändert:** er lässt nicht steigen (`SuppressAscendUntilRelease`).
- **`Move.DecelTime` bleibt** (T-002-Rate für Zustands-Module/Hop); fürs Loslassen im freien Flug gilt `CoastDecel`.
- **Tempo-Multiplikator (T-014)** existiert noch nicht; die Klemme nutzt nur `AbsoluteMaxSpeed`. T-014 muss `ClampAbsolute` mit dem Multiplikator verknüpfen.
- Nur Leertaste/Strg: waagrecht Ausgleiten, vertikal folgt die Eingabe (Auslegung von „nur für die Vertikale“); im Überschuss-Regime zählt Leertaste allein als Eingabe und dreht die Flugrichtung nach oben (mit Kurvenkosten).
- Zustandsname im Overlay: neu „Ausgleiten“ (zwischen „Flug“ und „Schweben“).

## Notizen für Planner
- **T-103:** Sturzflug-Provider soll nicht mit `providerActive` das Schwung-Modell umgehen. Entweder die Funktionen `Momentum.StepExcess`/`ApplyHeightGain` über den Controller nutzen oder eine Schwung-Hülle im Segeln einführen; `FlightController.GetExcessSpeed()`/`ScaleExcess()` stehen bereit. Beim Ausklinken aus dem Sturz (Tempo > 85) greift automatisch das Überschuss-Regime (Blend ruht).
- **T-103/T-102:** Einklappen aus Überschuss verliert den Schwung über `Descent.BlendTime` (siehe Abweichung); Entscheidung, ob Descent den Überschuss speichern soll.
- **T-004 (Schub):** Schub setzt aktuell nur über `SetSpeedOverride`; `max(110, Schwung+15)` und „kehrt zum gespeicherten Schwung zurück“ muss dort mit `GetExcessSpeed()` umgesetzt werden (Override-Auslauf läuft jetzt über das Überschuss-Regime).
- **T-007/T-006:** Haken `ScaleExcess(0.9)`, Kehre/Vollbremsung `ScaleExcess(0.39 bzw. 0)`; Raten stehen in der Config (`Momentum.*`), Haken/Kehre-Werte (`Dash.ExcessLoss`, `Turn.ExcessLoss`) fehlen noch.
- **T-105:** Bodengang-Landung gibt weiter nur den waagrechten Anteil ab; `GetExcessSpeed()` ist im Bodengang 0.
- **T-012:** `Momentum.AbsoluteMaxSpeed` (150) ist die Quelle für die Server-Prüfung.
- **Tuning:** Kurvenradius/Verlust beim Wechsel S im Überschuss (180°-Drehung kostet 61 % und dauert ≈ 1,5 s) fühlt sich evtl. träge an; im Playtest prüfen.

- Maus-Kamera/Zeigersperre sind keine KeyCodes; der Kamera-Task behandelt sie ohne InputConfig-Eintrag.
- Kriterien 1–3 und 6 brauchen einen Studio-Playtest durch Reviewer/Mensch.
- **GDD-Anpassung (Planner):** (1) Z. 65-66 "ohne Eingabe läuft er mit der normalen Abbremsrate aus" widerspricht F29 und `IdleExcessDecay` (10/s²) - angleichen. (2) "Gewinn nur durch echten Höhenverlust und nur mit aktiver Bewegungseingabe; Ausgleiten bremst immer". (3) "S bremst auch mit Überschuss (normale Rampenrate)", neue Config `Momentum.BrakeAngleDegrees` 120. (4) "Leertaste/Strg steuern nur die Vertikale". (5) Diagonale W+Leertaste = Grundtempo 60 (T-002 hatte 75). (6) Kurvenkriterium 11,7 und Ausklink-Kriterium "im Moment des Ausklinkens" bestätigen.
- **T-004 Vertrag (K5):** `SetSpeedOverride` ohne `endRate` erzeugt nach dem Ende ≈ 5 s Schwung bis 60. Schub muss mit `endRate` aufrufen oder `GetExcessSpeed()` vorher sichern und danach per `ScaleExcess` wiederherstellen (F27: "kehrt zum gespeicherten Schwung zurück, nie darüber").
- **T-103 offen:** Soll der Segelabstieg den Überschuss speichern (Ausklinken "≥ 80 % des Tempos vor dem Einklappen")?

## Review
<!-- reviewer -->

## Review (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff origin/feature/T-102-segelabstieg...origin/feature/T-106-schwung-modell` (da7ab1b), jede Datei.
**Kein Studio-MCP verfügbar, kein Playtest.** Die Prüfung ist statisch: Code gelesen und Formeln aus `Momentum.StepExcess`
in einer eigenen Simulation nachgerechnet (Perl, 30/60/240 FPS), Ergebnisse unten. Fabians Bereiche (`src/server/Match`,
`Modes`, `Guardians`, `src/client/UI`) sind unverändert. Es gibt keine neuen Remotes und damit keine Server-Angriffsfläche.
`--!strict`, `task.*`, Services oben und benannte Konstanten sind eingehalten. Im Repo stehen keine Namen oder Inhalte des Originals.

### Akzeptanzkriterien
Alle sind im Studio **nicht geprüft**. „Rechnung“ heisst: per Code und Simulation nachvollzogen.
- Anfänger-Komfort (W 60 ≤ 0,4 s, Leertaste 45, W→S 0,7 s): Rechnung erfüllt, die Rampe ist unverändert (171/s). Ausnahme: Direkt nach dem Abheben kann W wegen des neuen Hop-Blends mit bis zu ≈ 250/s anfahren (klein, siehe K3).
- Ausgleiten aus 60: Rechnung erfüllt (3,0 s / 90 Studs), aber nur waagrecht. Wer in einer Neigung von mehr als 30° loslässt, schwebt nie (siehe W2).
- Schnell anhalten aus 60: Rechnung erfüllt (60/171 = 0,35 s). Mit Überschuss bremst S **nicht** (siehe W3).
- Anfänger-Stopp an der Wand (mit 60): Rechnung erfüllt (Anhalteweg ≈ 10,5 Studs). Nicht prüfbar ohne Playtest.
- Höhe → Tempo: Rechnung erfüllt (100 nach ≈ 87 Studs Höhenverlust, nicht darüber). Das gilt **nur ohne Hindernis darunter** (siehe C1).
- Deckel: Rechnung erfüllt (100 → 85 in 0,6 s, 85 → 65 in 4,0 s).
- Tempo → Höhe: Rechnung 40,3 Studs. Das liegt im Toleranzband 45 ±8, aber am Rand, weil der Verfall mitläuft. F28 nennt 45 ohne Verfall.
- Steigen ohne Schwung: Rechnung erfüllt (W allein, Blick nach oben: 60). Mit W+Leertaste entsteht ein Sägezahn von 60–63 (siehe K1).
- Kurve 90° bei 85: Rechnung **12,7** Überschuss (Tempo 72,7), über 30/60/240 FPS gleich (±0,1), also framerate-unabhängig. Das liegt im angepassten Band 11,7 ±2, aber nicht im Original-Kriterium 15,5 ±2. Die Anpassung des Kriteriums braucht eine Entscheidung (siehe W5).
- Loslassen mit Schwung (85, waagrecht): Rechnung erfüllt (2,5 s bis 60, 5,5 s und ≈ 271 Studs bis zum Stillstand).
- W beim Ausgleiten: Rechnung erfüllt (Verfall 10 → 5, stetig).
- Ausklinken mit Schwung: Nur das **angepasste** Kriterium ist erfüllbar, das Original nicht. Entscheidung nötig (siehe W5).
- Absolute Klemme: Code erfüllt (`ClampAbsolute` steht am Ende von `step()` hinter Override, Impuls und Provider). Der Prüfweg „Command Bar `SetSpeedOverride(300, 0.5)`“ ist laut Prüfanleitung nicht gangbar, Ersatzweg ist eine Config-Änderung (klein, siehe K4).
- Keine Errors/Warnings: nicht prüfbar. Der Luau-Analyzer ist nicht gelaufen, im Code ist kein Typfehler erkennbar.

### Mängel
**Kritisch**
- **C1** `src/client/Movement/Momentum.luau:126-131` und `:78`, Aufruf in `FlightController.luau:289-319`: Schwung entsteht ohne echten Höhenverlust. Höhe → Tempo rechnet mit der **kommandierten** Richtung (`currentVelocity.Y`), nicht mit der tatsächlichen Bewegung. Im Zustand Flight gibt es kein Aufsetzen, das gibt es nur aus Descent (`MovementState.luau:297ff`). Das ergibt einen Exploit: Man steht am Boden oder schwebt dicht über einem Dach, schaut senkrecht nach unten und hält W. Der Charakter wird in den Boden gedrückt und bewegt sich nicht, trotzdem steigt das Tempo in ≈ 1,1 s auf 100. Kamera waagrecht ziehen ergibt ≈ 90 Studs/s horizontal (Simulation, bei allen FPS gleich). Das ist beliebig oft wiederholbar und kostet keine Höhe. Es verletzt F27 („nur durch Höhenverlust“) und die Balance-Rechnung („vom Stillstand kein Vorteil“): Ein Profi hätte jederzeit 25 % Vorsprung. Dazu kommt mit W2: Wer im Sturz loslässt, liegt am Boden fest, ist dauerhaft mit 100 abwärts kommandiert und schiesst beim nächsten W mit ≈ 90 los.
  **Lösung:** Den Gewinn auf den echten Höhenverlust begrenzen, z. B. `actualDown = max(-root.AssemblyLinearVelocity.Y, 0) / speed` (oder ΔY der Root-Position pro Frame). Für den Gewinn `min(down, actualDown)` verwenden, für die Kosten beim Steigen weiter die kommandierte Richtung (konservativ). Das gilt für `StepExcess` und `ApplyHeightGain`. Ergänzend die kommandierte Abwärtskomponente bei Bodenkontakt verwerfen. Dazu ein Prüfschritt in der Anleitung: „am Boden nach unten schauen + W 2 s → Überschuss bleibt 0“.

**Wichtig**
- **W1** `Momentum.luau:131-139`: Tempo über `MaxDiveSpeed` bleibt im senkrechten Sturz unbegrenzt erhalten. Bei Überschuss > 40 und `down = 1` gilt `decay = 25·(1−1) = 0`, der Gewinn-Deckel lässt den alten Wert stehen. Ein Impuls oder Override auf 150 (später Schub `Schwung+15` = 115) bleibt dann beim senkrechten Sturz für immer bei 150 bzw. 115. Das widerspricht der harten Grenze „Sturz-Höchsttempo 100“.
  **Lösung:** Oberhalb von `MaxDiveSpeed − BaseSpeed` immer mit `FastExcessDecay` verfallen lassen (ohne Gefälle-Abschlag), höchstens bis `maxExcess`.
- **W2** `FlightController.luau:296-320` / `Momentum.luau:126-142`: Loslassen in einer Abwärtsbewegung führt nie zum Schweben. Ohne Eingabe gewinnt man `40·down`. Unter Grundtempo überwiegt das ab `down > 0,5` (30°) gegen `CoastDecel 20`, mit Überschuss ab `down > 0,25` (14,5°) gegen `Idle 10`. Wer im Sinkflug loslässt, beschleunigt also weiter auf 85 bzw. 100 und schlägt am Boden auf (dort greift C1). F29 sagt „bremst nur langsam ab … bis zum Schweben“, der Task sagt „wer abwärts gleitet, bleibt schneller“. Die heutige Umsetzung macht daraus ein „wird schneller“. Das ist ein Anfänger-Komfort-Risiko.
  **Lösung, Entscheidung Patrick/Planner:** Ohne Eingabe den Gewinn höchstens den Verfall ausgleichen lassen (netto ≤ 0, „bleibt schneller“), oder die Flugrichtung beim Ausgleiten langsam waagrecht ziehen.
- **W3** `Momentum.luau:94-101` (`rotateToward`): Gegenrichtung (S) bremst mit Überschuss nicht. S wird bei Überschuss eine Kehrtwende mit Radius ≈ 40 Studs zu einer **festen Seite** (Hilfsachse `Cross(yAxis)`). Simulation aus 85: 1,37 s und ≈ 63 Studs seitlicher Versatz, dann ≈ 65 rückwärts. F29 verspricht „Gegenrichtung drücken: S bremst mit der normalen Rate“, das gilt aber nur ohne Überschuss. Wer nach einem Sturz S drückt, fliegt einen Bogen statt anzuhalten. Der implementer nennt das nur unter „Tuning“.
  **Lösung, Entscheidung nötig:** Bei einer Zielrichtung mit `dot < 0` (oder Winkel > ≈ 120°) den Überschuss mit Bremsrate abbauen (z. B. Rampe 171/s auf den Betrag) und erst unter Grundtempo per Rampe wenden. Zusätzlich ein Akzeptanzkriterium „Anhalten mit 85 per S“ aufnehmen.
- **W4** `FlightController.luau:289-292` und `:306-311`: Leertaste oder Strg allein ist im Überschuss-Regime eine volle Richtungseingabe. Mit Strg allein und Tempo ≥ ≈ 60 waagrecht ergibt der Sonderzweig sofort einen Betrag über 60 (waagrecht gleitet man aus, senkrecht −45). Dann dreht `StepExcess` die Flugrichtung senkrecht nach unten und beschleunigt bis 100. Aus dem Schweben sinkt man dagegen mit 45. Das ist widersprüchlich, und der Task fordert „Leertaste/Strg zählen nur für die Vertikale“. Die Energie stimmt (echter Höhenverlust), die Steuerlogik nicht.
  **Lösung:** Im Überschuss-Regime ohne W/A/S/D die Richtung nicht zur Vertikalen drehen. Stattdessen die bisherige Richtung behalten und nur die vertikale Komponente mit Rate auf ±Vertikaltempo führen (mit Höhe↔Tempo), oder Patrick entscheiden lassen.
- **W5** Task-Datei, Akzeptanzkriterien „Kurve“ und „Ausklinken mit Schwung“: Der implementer hat die Kriterien selbst umgeschrieben. Akzeptanzkriterien gehören dem Planner bzw. Patrick, sie gelten erst nach deren Bestätigung (siehe unten). Die Begründungen sind fachlich korrekt.
- **W6** Nicht im Studio gelaufen, kein Analyzer: Es gibt nur Rechnungen. Für die Freigabe braucht es mindestens den manuellen Playtest der Schritte 1–15 und zusätzlich C1, W1–W4.

**Klein**
- **K1** `FlightController.luau:296-316`: Liegt das Ziel über 60 (W+Leertaste: 75, W+Leertaste mit Blick nach oben: 105), schiebt die Rampe pro Frame um `171·dt` über 60, danach verbrennt `StepExcess` den Rest. Das ergibt einen Sägezahn zwischen 60 und ≈ 63 mit ständigem Regimewechsel. Die Amplitude hängt von der Framerate ab (30 FPS ≈ 5,7, 240 FPS ≈ 0,7). Das ist ein kleiner Gratis-Überschuss beim Steigen, und W+Leertaste fliegt jetzt 60 statt 75 (T-002 hatte 75). **Lösung:** Das Rampenziel im Schwung-Modus auf den Betrag `BaseSpeed` begrenzen, oder den Regimewechsel erst ab Betrag > `max(BaseSpeed, |target|)` zulassen. Die Diagonale bewusst festlegen.
- **K2** GDD Z. 65–66 („ohne Eingabe läuft er mit der normalen Abbremsrate aus“) widerspricht F29 und `IdleExcessDecay`. Das GDD anpassen (Planner).
- **K3** `MovementState.luau:101-105`: Der Hop-Blend ist mit `rampTime` (≈ 0,24 s) kürzer als die T-104-Annahme „duration ≥ 0,4 s“. Drückt man in diesem Fenster W, hebt das Retargeting die Rate auf ≈ 60/0,24 = 250/s (statt 171, unter dem Sprung-Grenzwert 600). Der Kommentar „Arming im nächsten Frame“ stimmt nicht, der Blend wird im selben `step()` scharf, weil der Provider vor dem Blend-Block läuft. **Lösung:** Den Blend nur ohne Eingabe setzen (`inputTarget == Vector3.zero`) und den Kommentar korrigieren.
- **K4** Prüfanleitung Schritt 13: Das Kriterium nennt die Command Bar, die Anleitung weicht auf eine Config-Änderung aus. **Lösung:** Das Kriterium auf „Numpad 1 mit `TestOverrideSpeed = 300`“ umformulieren oder eine eigene Debug-Taste vorsehen. Schritt 6/9 („Kamera um 90° drehen“) ist per Maus kaum reproduzierbar. Ein Debug-Impuls mit fester Drehung wäre messbarer, das ist optional.
- **K5** Override ohne `endRate` läuft jetzt über das Überschuss-Regime aus (110 → 85 in 1 s, dann 5 s Schwung). Das ändert den T-104-Vertrag und steht im Widerspruch zu F27 („Schub hebt nur kurz an“), sobald T-004 ohne `endRate` aufruft. Heute ruft nur das Debug-Tool so auf. Akzeptabel, wenn T-004 verpflichtend `GetExcessSpeed()` sichert bzw. `endRate` nutzt. Das bitte als Vertrag in T-004 eintragen (Planner).

### Bewertung der Abweichungen
1. F29-Änderung gegenüber T-002: vom GDD gedeckt, ok.
2. Override-Auslauf über das Überschuss-Regime: technisch ok, braucht aber einen Vertragseintrag für T-004 (K5).
3. Kurve 11,7 statt 15,5: fachlich richtig (meine Rechnung ergibt 12,7). **Planner/Patrick muss entscheiden**, ob der Verfall in der Kurve mitlaufen soll. F30 („90° kostet ≈ 10 Studs/s“) meint nur die Kurve.
4. Ausklink-Kriterium: Das Original-Kriterium ist mit GDD-Zeile „Einklappen baut über BlendTime ab“ nicht vereinbar, die Umdeutung ist plausibel. **Patrick muss entscheiden**, ob Descent (T-103) den Überschuss speichern soll.
5. „Nur Leertaste/Strg“-Auslegung: im Überschuss-Regime nicht taskkonform (W4).
6. `DecelTime` bleibt für Provider, Klemme ohne T-014-Multiplikator: ok.

Scope: Die Debug-Tools (Numpad 5–7) und der Hop-Blend gehen über die geplante Dateiliste hinaus, sind aber zur Messung bzw. für die T-101-Kompatibilität begründet. Kein Mangel.

### Runde 2 (2026-12-15)
Urteil: **FREIGEGEBEN** mit Auflagen: manueller Studio-Playtest der Schritte 1–15 und 12b vor dem Merge, Patrick bestätigt die Orchestrator-Entscheidungen, Planner gleicht das GDD ab.

Geprüft: `git diff 425e545..a9f6bd2`. Erneut **ohne Studio-MCP und ohne Playtest**, also statisch und per Rechnung.
W2, W3, W4, W5 und K1 sind Orchestrator-Entscheidungen. Bewertet habe ich nur, ob sie korrekt und exploitfrei umgesetzt sind.

**C1 (Schwung ohne Höhenverlust): behoben.**
- Der Gewinn ist `min(Soll-Abwärtsanteil, Ist-Sinkrate / Tempo)`, in `StepExcess` und `ApplyHeightGain`. Ohne Bewegungseingabe gibt es keinen Gewinn (`effectiveDown = 0`, `ApplyHeightGain` nur mit `planarInput`).
- Damit gilt `d(v²) = 80 · (echter Höhenverlust)`, also energietreu, auch wenn die Physik dem Soll hinterherhinkt.
- Rückkopplung (die eigene LinearVelocity erzeugt die Ist-Sinkrate): Im freien Sturz ist Ist ≈ Soll. Das ist gewollt, denn es entspricht echtem Höhenverlust. Durch das `min` kann es nie über das Soll hinauswachsen, ein Aufschaukeln ist nicht möglich.
- Am Boden oder Dach ist die Ist-Sinkrate ≈ 0, also gibt es keinen Gewinn. Auf Rampen oder an Wänden gibt es Gewinn nur, soweit man tatsächlich abgleitet, das ist energietreu.
- Fallen ohne Eingabe (nach dem Ausklinken, durch Knockback): Ohne Eingabe gibt es keinen Gewinn, und das Soll begrenzt ihn auch mit Eingabe. Im Flug-Zustand fällt man wegen PlatformStand und LinearVelocity nicht frei.
- Strg+W: Die Rampe begrenzt auf 60, Gewinn gibt es nur bei echtem Sinken. Schnelles Wechseln zwischen W und S bringt keinen Gewinn, weil der Bremszweig keine Höhenrechnung hat.
- Steigen kostet nach der Soll-Neigung, auch an einer Decke. Das ist konservativ.
- Leertaste allein mit Überschuss ist kein Exploit: Man steigt mit 45 (der kostenlose Grundantrieb wie ohne Überschuss), und der waagrechte Überschuss läuft dabei mit 20/s aus (schneller als `Idle`). `Strg` allein: kein Gewinn, der Betrag ist auf `max(vorher, 60)` gedeckelt.

**W1 (Grenze 100): behoben.** Über `MaxDiveSpeed` gilt immer `FastExcessDecay`, und der Gewinn-Deckel lässt nichts mehr wachsen. Über 100 kommt man nur noch kurz per Impuls oder Override, danach in ≈ 25 Studs/s² zurück auf 100.

**Stetigkeit und Sprung-Zähler (Grenzwert 600):**
- S-Bremse: Die Richtung bleibt, der Betrag ändert sich mit 171/s. Die Übergänge bei 60 und an der Schwelle von 120° haben kein Flattern, weil man ohne Drehung über 120° bleibt.
- W4-Vertikalzweig: ≤ (171 + 20)·dt pro Frame plus die Kappung am Deckel, zusammen ≲ 380/s. Der Wechsel in den Überschuss-Zweig oder in die Rampe und zurück erfolgt vektorstetig.
- Rampenziel auf 60 begrenzt: Die Interpolation zwischen zwei Vektoren der Länge 60 hat einen Betrag ≤ 60. Damit gibt es keinen Sägezahn mehr, und das Verhalten ist framerate-unabhängig.

**Regressionen:**
- T-101: Der Hop-Blend wird nur noch ohne Eingabe gesetzt. Mit W gilt die normale Rate, damit ist K3 erledigt.
- T-102: Der Provider ist aktiv, also bleibt das alte Verhalten. Nach dem Ausklinken greift das Überschuss-Regime ohne Gewinn, wenn keine Eingabe da ist.
- T-104: Der Blend ruht im Überschuss wie dokumentiert. Den Override-Vertrag hält K5 als Auflage für T-004 fest.

**Akzeptanzkriterien:** Alle weiterhin **nicht im Studio geprüft**. Die Rechnungen des implementers für die neuen Kriterien habe ich nachvollzogen und sie sind plausibel:
- S aus 85: 0,15 s bis 60, 0,52 s bis Stillstand
- Boden: Überschuss 0
- Strg bei 60: Sinken mit 45

**Verbleibende Mängel (alle klein, keine Freigabe-Hürde)**
- **R2-K1** `FlightController.luau` (Bedingung `not blendArmed` vor dem W4-Zweig): Solange ein Blend scharf ist (z. B. `ExitToFlightTime` nach dem Ausklinken), fällt Strg allein mit Überschuss noch in `StepExcess`. Die Flugrichtung dreht dann nach unten, und echtes Sinken bringt Gewinn. Energetisch ist das korrekt, aber es widerspricht W4. **Lösung:** Den W4-Zweig auch bei scharfem Blend nutzen und für die Vertikale die Blend-Rate verwenden.
- **R2-K2** `FlightController.luau` (Blend-Arming vor der Begrenzung von `rampTarget`): Blend-Abstand und -Rate werden zum unbegrenzten Ziel (75 bzw. 105) berechnet, gefahren wird aber das auf 60 begrenzte Ziel. Der Blend endet dadurch etwas früher, der Effekt ist vernachlässigbar. **Lösung:** Beim Arming das begrenzte Ziel verwenden.
- **R2-K3** Prüfanleitung: Schritt „12b“ steht hinter 13. Rein kosmetisch.
- **Auflage:** Playtest im Studio durch einen Menschen. Bis dahin ist kein Kriterium tatsächlich verifiziert.
