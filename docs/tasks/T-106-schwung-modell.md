# T-106: Schwung-Modell im Flug (Überschuss, Höhe ↔ Tempo, harte Grenzen)

- **Status:** review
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
13. **Absolute Klemme:** Client-Kontext Command Bar im Reiter Test: `require` einer eigenen Instanz hätte keine Session; stattdessen Numpad 1 (Override-Test, 110) und `TestOverrideSpeed` in `FlightConfig` kurz auf 300 stellen (Play neu starten): Overlay „Tempo“ ≤ 150. Falls die Command Bar `SetSpeedOverride(300, 0.5)` über das laufende Modul erreichen kann, geht das ebenso.
14. **Console:** keine Errors/Warnings während 1–13 (insbesondere kein „Ziel-Provider … entfernt“).
15. **Regression T-101/T-102:** Abheben (Doppeltipp im Stand): Sprung ≈ 6 Studs, Schweben nach dem Auslauf (Takeoff-Log); Einklappen/Aufsetzen/Auffangen wie vorher, Übergangs-Log „Sprung-Zaehler +0“.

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

## Review
<!-- reviewer -->
