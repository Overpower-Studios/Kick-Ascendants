# T-004: Schub und Schubenergie (Flug, Bodengang, Segelabstieg)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-004-schub
- **Abhängig von:** T-105 (Boden-Schwung und waagrechter Boden-Impuls; bringt T-101–T-104 und T-106 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-je-zustand

## Ziel
Der Spieler kann per Tastendruck einen kurzen Tempostoss („Schub“) auslösen, der Schubenergie kostet – im Flug
in Flugrichtung, am Boden und im Segelabstieg als horizontaler Stoss. Die Energie füllt sich nach einer kurzen
Pause langsam wieder auf.

## Umfang
- Schub = Stoss fester Dauer (Annahme GDD F2) mit `Boost.Duration`.
- **Schwung (GDD, entschieden; Annahme F25):** Der **Start** ist ein als Impuls markierter Sprung auf das Schub-Tempo.
  Das **Ende** ist weich: Das Tempo läuft von 110 aus über die normale Rate des jeweiligen Zustands zurück –
  nie ein abruptes Abschneiden.
- **Flug:** Tempo `max(Boost.Speed, Schwung-Tempo + Boost.MomentumBonus)` (Schwung-Modell T-106; höchstens 115),
  Richtung = aktuelle Bewegungseingabe (3D, kamerarelativ); ohne Eingabe Blickrichtung der Kamera. Nutzt
  `FlightController.SetSpeedOverride` (Impuls-Start aus T-104). Während des Schubs ist der Überschuss-Verfall
  pausiert; danach läuft das Tempo über die Flug-Rampe zurück auf das **gespeicherte Schwung-Tempo** (nicht auf 60,
  aber auch nie darüber). Schub erzeugt **keinen** dauerhaften Überschuss (GDD F27).
- **Bodengang** (entschieden, GDD F11): waagrechter Impuls mit `Boost.GroundSpeed` in Laufrichtung (ohne Eingabe:
  horizontale Kamerarichtung) über die Boden-Impuls-Schnittstelle aus T-105; danach Abbau über `Walk.OverspeedDecel`.
  Der Spieler bleibt im Zustand `Ground`, Schwerkraft wirkt weiter (kein Abheben). Läuft man dabei über eine Kante,
  greift das Auffangen aus T-102 (mit Schwung).
- **Segelabstieg** (Annahme GDD F11a/b): waagrechter Impuls mit `Boost.GroundSpeed`; die aktuelle Sinkrate
  (Segeln/Sturzflug/Anbremsen) bleibt, Zustand bleibt `Descent`. Ende: zurück auf das aktuelle Segel-Ziel mit der
  Rate von `Dive.RecoverTime` (≈ 75 Studs/s²).
- Ein Zustandswechsel während des Schubs oder seines Auslaufs (z. B. Doppeltipp, Ausklinken) übernimmt **nicht** das Schub-Tempo als
  Schwung, sondern nur den gespeicherten Schwung (ohne Schub-Anteil): Der Schub läuft stetig (ohne Ruck) auf `60 + gespeicherter
  Überschuss` aus, mit der Schub-Rate des neuen Zustands; danach gelten die normalen Regeln des neuen Zustands (Entscheidung
  Orchestrator 2026-12-15, **von Patrick zu bestätigen**; ersetzt „Tempo als Schwung übernehmen“ aus F25/F27).
- Kosten `Boost.Cost` in allen Zuständen; bei zu wenig Energie passiert nichts (kein Teil-Schub).
- Regeneration `Boost.RegenPerSecond`, beginnt erst `Boost.RegenDelay` nach dem letzten Schub (in allen Zuständen).
- Zustand für andere Systeme als Attribute am **LocalPlayer** (nur lokal, Namen aus `FlightConfig.Attributes`):
  `BoostEnergy` (Zahl 0..Max), `IsBoosting` (bool). Fabians HUD (T-005) und der FOV-Effekt (T-013) lesen nur diese.
- Debug-Overlay zeigt zusätzlich die Energie.
- Taste: Linke Shift (aus `InputConfig`), Aktion „Boost“ in `FlightInput`.
- Neuer Config-Wert `Boost.GroundSpeed` (shared, im PR erwähnen).
- **Nicht** Teil dieses Tasks: HUD-Anzeige (T-005), visuelle Effekte (T-013), Controller/Touch-Belegung, Server-Prüfung.

## Betroffene Dateien (geplant)
- `src/client/Movement/Boost.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/shared/Data/FlightConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
Sprung-Zähler aus T-104 vor jedem Test zurücksetzen; er muss bei allen Kriterien 0 bleiben (Schub-Start ist als Impuls markiert).
- [ ] Flug, Shift während W: Overlay zeigt im ersten Frame 110 ±3 Studs/s, für 0,6 ±0,05 s; danach stetiger Abbau auf 60 ±2 in 0,3 ±0,1 s (kein Sprung).
- [ ] **Kein Aufbau durch Spammen:** Waagrecht fliegend 4 Schübe so schnell wie möglich hintereinander: 0,4 s nach dem letzten Schub-Ende ist das Tempo 60 ±2 (kein Überschuss übrig).
- [ ] **Schub auf Schwung:** Mit 85 Studs/s Schwung (z. B. nach Sturz + Ausklinken) Shift: 110 ±3 für 0,6 s, danach stetig zurück auf ≈ 85 (nicht auf 60, nicht darüber). Mit 100 Schwung: 115 ±3.
- [ ] Flug, Shift im Stand: Schub geht in Kamera-Blickrichtung (auch schräg nach oben); danach stetig auslaufen bis Schweben.
- [ ] Bodengang, Shift während W: waagrechtes Tempo 110 ±5 Studs/s für 0,6 ±0,05 s, danach stetiger Abbau auf 16 ±1 in 0,95 ±0,15 s; Zustand bleibt `Ground`, Höhe ändert sich auf ebenem Boden um < 1 Stud.
- [ ] Bodengang, Shift mit Kamera steil nach oben: Stoss bleibt waagrecht (kein Abheben).
- [ ] Segelabstieg (Segeln, ohne W/S), Shift: waagrecht 110 ±5 Studs/s für 0,6 s, Vertikaltempo bleibt −12 ±1 Studs/s, danach stetig zurück auf 20 in 1,5 ±0,2 s (Rate `Dive.RecoverRate` = 60 Studs/s²: (110 − 20) / 60; die Annahme „≈ 75“ im Umfang gilt für den früheren Wert); Zustand bleibt `Descent`.
- [ ] Einzeltipp Leertaste (Ausklinken) direkt nach einem Schub im Segelabstieg: Schub endet, Übergang in den Flug mit Schwung wie in T-102.
- [ ] Energie startet bei 100; jeder Schub (egal in welchem Zustand) senkt sie um genau 25.
- [ ] Nach 4 Schüben in Folge (Energie 0) löst ein 5. Shift-Druck nichts aus.
- [ ] Energie steigt erst 0,8 s nach dem letzten Schub; von 0 auf 100 in 6,7 ±0,2 s (+0,8 s Pause).
- [ ] Attribut `BoostEnergy` am LocalPlayer ist im Explorer (Client-Ansicht) sichtbar und entspricht dem Overlay; `IsBoosting` ist genau während des Stosses `true`.
- [ ] Doppeltipp Leertaste während eines Schubs im Flug (hoch oben): Schub endet, `IsBoosting` = `false`, Segelabstieg startet mit ≥ 100 Studs/s (Schwung, T-102).
- [ ] Nach Respawn ist die Energie wieder 100.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Boost.Speed | 110 Studs/s | Recherche-Vorschlag (Tuning) |
| Boost.GroundSpeed | 110 Studs/s | Planner (Tuning, neu) |
| Boost.MomentumBonus | +15 Studs/s (Schub = max(110, Schwung + 15)) | Planner (Tuning; Schub bleibt nützlich, vervielfacht aber keinen Vorteil) |
| Boost.Duration | 0,6 s | Planner (Tuning) |
| Boost.Cost | 25 | Recherche-Vorschlag (Tuning) |
| Boost.MaxEnergy | 100 | Recherche-Vorschlag (Tuning) |
| Boost.RegenPerSecond | 15 | Recherche-Vorschlag (Tuning) |
| Boost.RegenDelay | 0,8 s | Recherche-Vorschlag (Tuning) |

---
## Umsetzung
Branch `feature/T-004-schub` (gestapelt auf T-105, Commit db0874a). **Nicht im Studio getestet** (kein Studio-MCP, Vorgabe);
verifiziert wurde statisch (Code gegen Config/Schnittstellen gelesen, `rojo build` fehlerfrei). Alle Akzeptanzkriterien
sind daher **offen** und brauchen den manuellen Playtest nach der Anleitung unten.

### Geänderte Dateien
- `src/client/Movement/Boost.luau` (neu): Energie, Auslösung je Zustand, Regeneration, Attribute `BoostEnergy`/`IsBoosting`.
- `src/client/Movement/FlightController.luau`: `SetSpeedOverride(..., endRate?, endExcess?)` (neu: Rückkehr auf gehaltenen
  Schwung), `GetHeldMomentum()`, `GetInputDirection()`; K5-Vertrag im Kommentar.
- `src/client/Movement/FlightInput.luau`: `OnActionPressed(action, callback)`; Boost-Taste (Tastatur) meldet `NotifyActionPressed("Boost")`.
- `src/client/Movement/FlightDebugOverlay.luau`: `AddExtraProvider` (Zeile „Schub: Energie x/100 aktiv: ja/nein“).
- `src/client/Movement/FlightDebugTools.luau`: Schub startet eine Messung („Schub“), Numpad 8/9/0 (siehe unten).
- `src/client/init.client.luau`: `Boost.Start()` (zwischen `MovementState.Start()` und `FlightController.Start()`).
- `src/shared/Data/FlightConfig.luau` (shared): `Boost.GroundSpeed`, `Boost.MomentumBonus`, `Debug.TestDiveSpeed`, Asserts.
- `src/shared/Data/InputConfig.luau` (shared): Debug-Tasten `TestBoostOnMomentum` (Numpad 8), `TestBoostOnDive` (Numpad 9), `RefillBoostEnergy` (Numpad 0).
- Nicht angefasst: `GroundMovement`, `Descent`, `MovementState`, `Momentum`, HUD (`BoostEnergyBar` ist Fabians Bereich).

### Kernentscheidungen
- **K5 (Override-Vertrag):** Schub ruft `SetSpeedOverride` immer mit `endRate` auf (Flug: `Move.BaseSpeed / Move.AccelTime` = 171 Studs/s²,
  Segelabstieg: `Dive.RecoverRate`). Damit läuft der Override nie ins Überschuss-Regime aus (kein ≈ 5 s Schwung).
  Für „zurück auf den gespeicherten Schwung“ gibt es den neuen Parameter `endExcess`: Der Auslauf läuft mit `endRate` auf
  `BaseSpeed + endExcess` in Schub-Richtung (statt auf das Eingabeziel) und geht dann ins Schwung-Modell über. `endExcess = 0` =
  altes Verhalten (Eingabeziel). Das ist abwärtskompatibel (Haken T-007 kann dasselbe Muster nutzen).
- **Gehaltener Schwung ohne Schub-Anteil:** `GetHeldMomentum()` liefert während des Schubs und seines Auslaufs den *gespeicherten*
  Überschuss, nicht das aktuelle Tempo. Spammen (Schub während des Auslaufs des vorigen) startet daher nie auf einem Schub-Rest.
- **Flug-Tempo:** `min(max(Boost.Speed, 60 + gehaltener Überschuss + MomentumBonus), MaxDiveSpeed + MomentumBonus)`: 110 ohne
  Schwung, 110 bei 85, 115 bei 100. Der Deckel 115 ist aus bestehenden Werten abgeleitet (kein neuer Config-Wert).
- **Richtungswechsel kostet Schwung:** Zeigt die Schub-Richtung anders als der gehaltene Schwung, wird der gespeicherte Überschuss mit
  `exp(−TurnExcessLossPerRad × Winkel)` gemindert (wie eine Kurve). Sonst wäre Schub eine kostenlose Kehrtwende mit vollem Schwung.
- **Segelabstieg:** waagrechter Stoss in Segel-Richtung (Kamera + A/D, W/S ändern sie nicht), Sinkrate bleibt (aus dem Soll-Vektor).
  Das Gesamttempo bleibt ≤ `MaxDiveSpeed + MomentumBonus` (115): im Sturz (64 Studs/s sinken) wird der waagrechte Anteil auf
  ≈ 95 begrenzt statt 110 (Gesamt 127 wäre über dem Sturz-Deckel). Nie langsamer als das aktuelle waagrechte Tempo.
  Ende: `Dive.RecoverRate` (60 Studs/s²) statt der im Task genannten ≈ 75 → Rückkehr 110 → 20 dauert 1,5 s statt 1,2 s
  (Kriterium oben entsprechend angepasst). Ein Wert 75 wäre `Dive.RecoverRate` anzuheben, nicht Teil dieses Tasks.
- **Bodengang:** `GroundMovement.SetImpulse(max(GroundSpeed, aktuelles Soll), Eingaberichtung | horizontale Kamera, Duration, nil)`; Abbau
  mit `Walk.OverspeedDecel` (100 → 94 / 100 = 0,94 s). Zustand und Schwerkraft unverändert; Kante → Auffangen (T-102).
- **Energie/Regeneration:** Kosten beim Start (Flanke Shift), kein Teil-Schub, keine Auslösung während eines Schubs. Regeneration
  beginnt `RegenDelay` nach dem **Ende** des Stosses (Annahme: „nach dem letzten Schub“ = Ende), nicht währenddessen. Respawn setzt
  voll. Zustandswechsel beendet den Schub (kein Erstatten); das Schub-Tempo wird nicht als Schwung übernommen, sondern läuft stetig auf den
  gespeicherten Schwung aus (`ClearSpeedOverride` wandelt einen Schub-Override mit gemerktem Schwung in einen Auslauf um,
  `Boost` stellt per `RetargetBoostExit` die Rate des neuen Zustands ein; Bodengang-Override räumt `GroundMovement.Exit` auf).
- **Absolute Klemme** 150 gilt unverändert (`Momentum.ClampAbsolute` in Flug und Boden).

### Exploit-Überlegungen (Balance 4v4)
- **Schub-Ketten:** nie Aufbau: gehaltener Schwung wird ohne Schub-Anteil gelesen; Start nur nach Ende des Stosses; 4 Schübe leeren die
  Energie, Regeneration 15/s (Schub-Uptime ≈ 36 %).
- **Deckel:** Flug max. 115 (nur auf Schwung 100), Segelabstieg Gesamttempo ≤ 115, danach Verfall `FastExcessDecay` (25/s²) über 100.
  Der Verfall pausiert nur während der 0,6 s des Stosses (GDD: „pausiert den Verfall“); danach geht es auf den gespeicherten Wert, nicht darüber.
- **Zustandswechsel als „Waschen“ des Schub-Tempos** (Schub, dann Doppeltipp/Ausklinken; Review-Mängel 1 und R2-1): ursprünglich blieb das 110er-Tempo als Überschuss (≈ 6 s Schwung). **Behoben:** Der Schub läuft beim Wechsel stetig auf `60 + gespeicherter Schwung` aus (Rate des neuen Zustands: Flug 171, Segelabstieg `Dive.RecoverRate`); der Segel-Schub speichert den Überschuss vor dem Stoss. Das gilt auch über den Boden: Boden-Schub (oder sein Abbau) → Abheben/Auffangen startet im FlightController einen Schub-Auslauf (`StartBoostExit`) auf den waagrechten Schwung vor dem Stoss (über `Walk.Speed` hinaus nur ein vorhandener Landeschwung); Flug-/Segel-Schub → Landen → Abheben begrenzt das übernommene Tempo auf `60 + gespeicherter Schwung`, solange es noch darüber liegt. Ohne Schub bleiben T-101 (Abheben), T-102 (Auffangen), T-105 (Landen) unverändert. Das Verhalten hängt nicht vom Timing um das Stoss-Ende ab. Eine falsche Aussage aus Runde 1 ist damit korrigiert: Abheben rampte ohne W nicht mit 171 (nur `inputMaxRate` ≈ 100) und Auffangen nutzt den Blend `Descent.BlendTime` (1,0 s), nicht `Dive.RecoverRate`; beides ist mit dem Auslauf abgefangen.
- **Energie-Exploit:** clientseitig manipulierbar (Attribut, Code) – Server-Prüfung fehlt bewusst bis T-012 (siehe Notizen). Die
  absolute Klemme (150) und die T-012-Tempoprüfung begrenzen den Schaden eines Cheaters unabhängig von der Energie.

### Manuelle Prüfanleitung (Studio, Overlay an; Rojo läuft; vor jedem Test **P** = Sprung-Zähler zurücksetzen)
Jeder Schub startet im Output eine Messung `[Messung Schub]` (t = 0 ist der Schub-Start, Soll/Ist alle 0,1 s). Overlay-Zeile
„Schub: Energie x/100 aktiv: ja/nein“. Numpad: **8** = Schwung-Impuls 85 in Blickrichtung + sofort Schub, **9** = Impuls 100 + sofort
Schub (beide nur im Flug), **0** = Energie voll. Hilfen: Numpad 6/7 (Impuls 85), Numpad 5 (Schwung-Log).

| # | Vorgehen | Erwartung |
|---|---|---|
| 1 | Doppeltipp Leertaste (Flug), W halten bis Tempo 60, P, Shift | Soll t=0,0: 110 ±3; bis t=0,5 konstant 110; ab ≈ 0,6 stetig runter, bei t ≈ 0,9 = 60 ±2; Sprünge 0; Energie 75; `IsBoosting` während 0–0,6 s |
| 2 | Flug, W halten, Shift 4× so schnell wie möglich (nach jedem Ende sofort wieder) | Energie 0 nach dem 4. Schub; 0,4 s nach dessen Ende Tempo 60 ±2 und Überschuss-Zeile 0 |
| 3 | Numpad 0, Flug, W halten, Kamera waagrecht, **Numpad 8** | Soll 110 ±3 für 0,6 s, danach in ≈ 0,15 s auf ≈ 85 (Überschuss ≈ 25, wird dann wie normaler Schwung abgebaut, nie darüber) |
| 4 | Numpad 0, **Numpad 9** (W halten, Kamera waagrecht) | Soll 115 ±3 für 0,6 s, danach auf ≈ 100, dann mit 25 Studs/s² Richtung 85 |
| 5 | Flug im Stand (keine Taste), Kamera schräg nach oben, Shift | Richtung der Messung `v=(x,y,z)` schräg nach oben (y > 0), Tempo 110, danach stetig auf 0 (≈ 0,65 s), schwebt; Sprünge 0 |
| 6 | Bodengang (Spawn), W halten bis 16, P, Shift | Soll 110 ±5 für 0,6 s, dann Abbau auf 16 ±1 in 0,95 ±0,15 s (Messung „Boden“-Zeile `t(Tempo <= 17)`); Zustand `Ground`; Höhe ±< 1; Sprünge 0 |
| 7 | Bodengang, Kamera steil nach oben, Shift | Stoss waagrecht (`Vertikal` ≈ 0, Höhe konstant), kein Abheben |
| 8 | Bodengang, Shift in Richtung Kante (Lauf über eine Kante > `Descent.MinHeight`) | Auffangen in den Segelabstieg mit Schwung (kein Stopp) |
| 9 | Hoch fliegen (≥ 100 Studs), Doppeltipp (Segeln), **≥ 1,2 s warten (Overlay Vertikal −12 und Horizontal 20, Einklapp-Blend `Descent.BlendTime` 1,0 s)**, ohne W/S Shift | Soll waagrecht 110 ±5, Vertikal −12 ±1 für 0,6 s; danach stetig zurück auf (20, −12) in 1,5 ±0,2 s; `MovementState` bleibt `Descent` |
| 10 | Segelabstieg, W halten (Sturz) bis ≈ 100, Shift | Gesamttempo (Overlay „Tempo“) ≤ 115, danach in < 1 s zurück Richtung 100; Sinkrate bleibt während des Stosses |
| 11 | Segelabstieg, Shift, dann sofort (nach ≥ 0,35 s Eintritts-Sperre) einmal Leertaste | `IsBoosting` → false, `MovementState` = `Flight`, Tempo stetig (Sprünge 0) |
| 12 | Flug **hoch oben (Bodenabstand ≥ `Descent.MinHeight`, sonst landet der Doppeltipp)**, Shift, innerhalb von 0,6 s Doppeltipp Leertaste | `IsBoosting` → false, Segelabstieg startet mit ≥ 100 Studs/s Soll (Schwung) |
| 13 | Energie: Explorer → Players → LocalPlayer (Attribute, Client-Ansicht) | `BoostEnergy` = Overlay-Wert (±0,5), beginnt bei 100, −25 pro Schub in allen drei Zuständen |
| 14 | Nach 4 Schüben 5. Shift | nichts: Energie bleibt 0, `IsBoosting` false |
| 15 | Regeneration nach dem 4. Schub: Overlay beobachten (Stoppuhr ab `IsBoosting` → false) | 0,8 s keine Änderung, danach +15/s, 100 nach 6,7 ±0,2 s (+0,8 s Pause) |
| 16 | Respawn (ESC → Reset Character) nach einem Schub | Energie wieder 100, `IsBoosting` false |
| 17 | Output | keine Errors/Warnings |
| 18 | Chat öffnen (Textfeld aktiv), Shift | kein Schub |
| 19 | Segelabstieg (≥ 100 Studs hoch), ≥ 1,2 s segeln, **W halten** (Flug nach dem Ausklinken soll auf 60 laufen; ohne W läuft der Auslauf auf 0), Shift, noch im Stoss einmal Leertaste (Ausklinken) | `IsBoosting` → false, Flug; 1 s danach Soll-Tempo ≤ 60 + gespeicherter Schwung + 2 (hier 60 ±2; Gesamtverlauf ohne Ruck, Sprünge 0) |
| 20 | Wie 19, aber Ausklinken 0,3 s **nach** dem Stoss-Ende (Auslauf läuft noch) | Gleiches Ergebnis wie 19 (kein Unterschied durch das Timing) |
| 21 | Flug, Shift, Doppeltipp (Einklappen) 0,1 s vor bzw. 0,1 s nach dem Stoss-Ende | Beide Male Segelabstieg ohne Ruck, Tempo sinkt mit `Dive.RecoverRate` auf das Segel-Ziel; kein Unterschied durch das Timing |
| 22 | Sitzen (Sitz) oder Leiter, Shift | kein Schub, keine Energiekosten, `IsBoosting` bleibt false |
| 23 | Energie beim Regenerieren im Explorer beobachten | Attribut ändert sich in Schritten von ≈ 0,5 (`Boost.AttributeStep`), HUD-Leiste wirkt flüssig; Overlay-Wert und Attribut weichen höchstens um 0,5 ab |
| 24 | Bodengang: Shift, **W loslassen**, Doppeltipp (Abheben), danach W halten | 1 s nach dem Abheben Soll-Tempo ≤ 62 (kein 85er-Rest, kein Überschuss-Regime); Sprünge 0 |
| 25 | Bodengang: Shift, Doppeltipp (Abheben), **sofort** Shift (Flug-Schub im Hop) | Nach dem zweiten Stoss Rückkehr auf 60 ±2 (nicht auf ≈ 110); `Ueberschuss` im Overlay danach 0 |
| 26 | Boden-Schub über eine Kante laufen (Auffangen), 0,4 s später einmal Leertaste (Ausklinken), W halten | 1 s danach Tempo ≤ 62; kein Überschuss-Rest |
| 27 | Flug-Schub (W), Doppeltipp **knapp über dem Boden** (Landen, < `Descent.MinHeight`), sofort Doppeltipp (Abheben), W halten | 1 s später Tempo ≤ 62 (kein Schub-Rest als Schwung); Landen/Abheben ohne vorherigen Schub verhalten sich wie in T-105/T-101 |

### Ergebnis pro Kriterium
Alle 15 Kriterien oben: **nicht im Studio geprüft** (Playtest steht aus, siehe Prüfanleitung; Zuordnung: 1 → #1; Kein Aufbau → #2;
Schub auf Schwung → #3/#4; Stand → #5; Boden → #6/#7; Segeln → #9; Ausklinken → #11; Energie → #13/#14; Regeneration → #15;
Attribute → #13; Doppeltipp → #12; Respawn → #16; Console → #17). Statisch geprüft: `rojo build` fehlerfrei; Config-Asserts
(Boost-Werte, Tempi ≤ `AbsoluteMaxSpeed`); keine Magic Numbers im neuen Code (nur `DIRECTION_EPSILON`).

### Nacharbeit nach Review Runde 1
Weiterhin **nicht im Studio getestet** (kein Studio-MCP); `rojo build` fehlerfrei.
1. **Schub über Zustandswechsel (Mangel 1):** Entscheidung Orchestrator (Patrick bestätigt später, **Annahme**): Ein Zustandswechsel
   während des Schubs oder seines Auslaufs übernimmt nur den gespeicherten Schwung (`GetHeldMomentum`, ohne Schub-Anteil). Der Override
   wird nicht gelöscht, sondern in einen stetigen Auslauf auf `60 + gespeicherter Überschuss` umgewandelt (`ClearSpeedOverride`
   behält einen Override mit `endExcess` als Auslauf, `Boost.onStateChanged` ruft `FlightController.RetargetBoostExit(rate)`). Danach
   gelten die normalen Regeln des neuen Zustands. Der Segel-Schub übergibt `endExcess` = Überschuss vor dem Stoss. Der Ausklink-Übergang
   T-103 ohne Schub ist unverändert (ohne Hold läuft derselbe Code wie vorher). Exploit-Text oben korrigiert.
2. **Auslauf-Rate über Zustandswechsel (Mangel 2):** Beim Wechsel wird die Auslauf-Rate eines laufenden Schub-Auslaufs auf die Rate
   des neuen Zustands gesetzt (`RetargetBoostExit`), `BlendFromCurrent` löscht einen Schub-Auslauf nicht mehr (der Blend wartet,
   Rate hat Vorrang). Ergebnis hängt nicht vom Timing um das Stoss-Ende ab (Prüfschritte 19–21).
3. **Prüfschritt 9 (Mangel 3):** ≥ 1,2 s Wartezeit (Einklapp-Blend 1,0 s).
4. **Schub-Tempo mit `stored` (Mangel 4):** `speed = min(max(Speed, 60 + stored + MomentumBonus), 115)`; Schub gegen die Flugrichtung bei
   Schwung 100 ergibt jetzt ≈ 110 statt 115.
5. **Boden-Schub nur wirksam (Mangel 5):** `GroundMovement.CanImpulse()` (nur lesend, gleiche Bedingung wie in `step`); Sitzen/Klettern/Ragdoll:
   kein Schub, keine Kosten, kein `IsBoosting` (Prüfschritt 22).
6. **Prüfschritt 3 (Mangel 6):** ≈ 0,15 s. **Prüfschritt 12 (Mangel 7):** Bedingung „hoch oben (≥ `Descent.MinHeight`)“ ergänzt.
7. **1,5 s Segel-Rückkehr (Mangel 8):** `Dive.RecoverRate` 60 (GDD/T-103); Bestätigung des Orchestrators (2026-12-15), 1,5 ±0,2 s gelten.
8. **Attribut-Drosselung (Mangel 9):** Neuer Config-Wert `Boost.AttributeStep` = 0,5 (shared): Während der Regeneration wird `BoostEnergy` erst
   ab 0,5 Änderung gesetzt (≈ 30 statt 60 Updates/s; bei 25 Energie pro HUD-Segment ≪ 1 Pixel-Stufe), Kosten/Auffüllen/Respawn/Leer/Voll sofort.

### Nacharbeit nach Review Runde 2
Weiterhin **nicht im Studio getestet** (kein Studio-MCP); `rojo build` fehlerfrei.
- **R2-1 (Schub-Tempo über Boden-Übergänge):** `Boost.luau` merkt sich pro Boden-Schub das waagrechte Tempo vor dem Stoss (`carry.limit` = max(Tempo davor, `Walk.Speed`); ein laufender Schub-Rest ersetzt die Grenze nicht) und nach einer Landung aus einem Schub die Grenze `60 + gespeicherter Schwung`. Wechselt der Spieler Boden → Flug/Segelabstieg, während das waagrechte Tempo noch über der Grenze liegt (Boden-Schub oder Abbau; Landung aus Schub), startet `FlightController.StartBoostExit(rate, excess)` einen Schub-Auslauf auf `excess` = Grenze − Grundtempo (≥ 0) mit der Schub-Rate des Zielzustands (Flug 171, Segelabstieg `Dive.RecoverRate`). `GetHeldMomentum` liefert dadurch im Fall (b) den gespeicherten Wert statt des Hop-Überschusses. Ohne Schub-Anteil (Tempo ≤ Grenze, kein Schub gelaufen) wird nichts gestartet: T-101 Abheben, T-102 Auffangen und T-105 Landeschwung bleiben exakt unverändert. Neue Prüfschritte 24–27 (24/25 verlangt, 26 Auffangen, 27 Landen → Abheben).
- **K-R2-1:** `RetargetBoostExit` setzt die Hold-Richtung auf das aktuelle Tempo und mindert den Überschuss mit `exp(−TurnExcessLossPerRad × Winkel)` (wie eine Kurve).
- **K-R2-2:** `exitHold` wird in `SetActive` (Landen, Eintritt mit Startgeschwindigkeit) und im Nicht-Schub-Zweig von `ClearSpeedOverride` mitgelöscht.
- **K-R2-3:** Kommentar in `BlendFromCurrent` korrigiert (der Blend wird scharf und verfällt, er „wartet“ nicht).
- **K-R2-4:** Prüfschritt 19 mit „W halten“. **K-R2-5:** Task-Text (Exploit-Notiz, Zeile zum Zustandswechsel) korrigiert: Abheben ohne W rampt mit `inputMaxRate` ≈ 100, Auffangen nutzt den Blend `Descent.BlendTime`.

## Notizen für Planner
- **GDD-Abgleich (Annahme zu bestätigen, Patrick):** Zustandswechsel während des Schubs übernehmen nur den gespeicherten Schwung, nicht das
  Schub-Tempo (Orchestrator-Entscheidung, Review Runde 1, Mangel 1). Der GDD-Text zu F25/F27 / „Übergänge“ („aktuelles Tempo bleibt als Schwung“)
  braucht dafür eine Ausnahme für Schub; ebenso gilt die Segel-Rückkehr 1,5 s (RecoverRate 60) als bestätigt.
- **T-012 (Server-Prüfung):** Die Schubenergie ist rein clientseitig und manipulierbar. Der Server begrenzt per Tempo-Prüfung
  (`Momentum.AbsoluteMaxSpeed` × Toleranz); die höchsten legalen Schub-Tempi sind 115 (Flug/Segel) bzw. 110 (Boden). Optional in T-012:
  Attribut `IsBoosting`/`BoostEnergy` nicht replizieren (sind nur lokal), Server zählt Schub-Starts nicht – wenn Schub-Missbrauch
  ein Thema wird, braucht es einen Remote „Boost“ mit Server-Energie (nicht Teil von T-004, hier bewusst nicht gebaut).
- **T-014 (Tempo-Modifikator):** Zu skalieren sind `Boost.Speed`, `Boost.GroundSpeed`, `Boost.MomentumBonus` und die in `Boost.luau`
  abgeleitete Obergrenze (`MaxDiveSpeed + MomentumBonus`, dort `maxBoostSpeed()`), damit der Abzug nicht durch Schub umgangen wird.
- **T-007 (Haken):** kann `SetSpeedOverride(..., endRate, endExcess)` und `FlightController.GetHeldMomentum()` direkt nutzen
  (Haken kostet 10 % Überschuss: `endExcess = held × 0,9`); `FlightInput.OnActionPressed("Dash", ...)` ist vorhanden.
- **T-008/T-010 (Controller/Touch):** Boost-Eingabe meldet `FlightInput.NotifyActionPressed("Boost")`; eine Tastenbelegung für Gamepad/Touch fehlt hier bewusst.
- **`Dive.RecoverRate`** ist 60 (nicht 75 wie im Task-Umfang); Segel-Schub braucht daher 1,5 s zurück. Soll die Rückkehr schneller
  sein, ist das ein Balancing-Wert (neuer `Boost`-Wert oder `Dive.RecoverRate` anheben).
- **Hinweise für den PR-Text (shared):** `FlightConfig.Boost.GroundSpeed`/`MomentumBonus`, `Debug.TestDiveSpeed` und Asserts;
  `InputConfig.Debug` Tasten Numpad 8/9/0; Fabians HUD (`BoostEnergyBar`) liest unverändert `Attributes.BoostEnergy` (Werte-Namen
  `Boost.MaxEnergy`/`Cost` unverändert). Zusätzlich eine Zeile in `src/client/init.client.luau` (`Boost.Start()`).

## Review
<!-- reviewer -->

## Review Runde 1 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Grundlage: `git diff db0874a 47a3d5e` (jede Datei gelesen), statische Rechnung gegen `FlightConfig`, `rojo build` fehlerfrei
(`t004r.rbxlx`), Probe-Merge `git merge-tree origin/main 47a3d5e` **ohne Konflikt**. Kein Studio-MCP (Vorgabe): kein Kriterium ist
im Playtest bestätigt. Die Einstufung unten ist eine Code- und Rechenprüfung.

### Akzeptanzkriterien (statisch)
| Kriterium | Ergebnis | Begründung |
|---|---|---|
| Flug W+Shift 110 / 0,6 s / 0,3 s auf 60 | rechnerisch erfüllt | Override mit Impuls-Start, `endRate` 171 → (110 − 60)/171 = 0,29 s |
| Kein Aufbau durch Spammen | rechnerisch erfüllt | `GetHeldMomentum` liest im Override und im Auslauf `hold.excess` (0), nicht das Ist-Tempo |
| Schub auf Schwung 85 → 110 → 85, 100 → 115 | rechnerisch erfüllt | `min(max(110, 60+held+15), 115)`; Rückkehr auf `60 + stored` in 0,15 s bzw. 0,09 s |
| Flug im Stand: Kamerarichtung, auslaufen | rechnerisch erfüllt | Richtung `LookVector`, danach 110/171 = 0,64 s auf 0 |
| Boden 110 / 0,6 s / 0,94 s auf 16, Ground, Höhe | rechnerisch erfüllt | `SetImpulse` + `OverspeedDecel` 100: 94/100 = 0,94 s; nur Ebene beschrieben |
| Boden, Kamera steil oben: waagrecht | rechnerisch erfüllt | `horizontalUnit`; senkrecht → Fallback in `SetImpulse` |
| Segeln 110 / −12 / 1,5 s auf 20 | Code erfüllt, **Prüfschritt 9 falsch** (Mangel 3) | (110 − 20)/60 = 1,5 s; Sinkrate wird beim Start eingefroren |
| Ausklinken direkt nach Segel-Schub mit Schwung wie T-102 | **nicht erfüllt im Auslauf-Fenster** (Mangel 2) | Während des Stosses erfüllt; bis 1,5 s danach greift die alte `exitRate` 60 statt des T-102-Übergangs |
| Energie 100, −25 je Schub | rechnerisch erfüllt | Kosten nur bei erfolgreichem Start |
| 5. Shift bei Energie 0 nichts | rechnerisch erfüllt | `energy < Cost` → false |
| Regeneration 0,8 s Pause, 0 → 100 in 6,7 s | rechnerisch erfüllt | Annahme „Pause ab Stoss-Ende“ dokumentiert; 100/15 = 6,67 s |
| Attribute `BoostEnergy`/`IsBoosting` | rechnerisch erfüllt | Am LocalPlayer, Namen aus `FlightConfig.Attributes`; kompatibel mit `BoostEnergyBar` auf main (Zahl, 0..MaxEnergy, fehlend = voll) |
| Doppeltipp im Schub → Segelabstieg ≥ 100 | rechnerisch erfüllt | Override wird gelöscht, `currentVelocity` 110 bleibt, Blend 1,0 s |
| Respawn → Energie 100 | rechnerisch erfüllt | `onSession(true)` setzt voll; Tod/Entfernen → `IsBoosting` false |
| Keine Errors/Warnings | nicht prüfbar | `rojo build` ok, kein Typecheck, kein Playtest |
| Sprung-Zähler 0 | rechnerisch erfüllt | Start als Impuls markiert (Override `fresh`, Boden `fresh`), Auslauf-Raten 171/60/100 < 600 |

**Bestätigt unverändert:** A1 (Ascend-Pfad in `FlightInput` nur umsortiert, Verhalten gleich), W2–W5 und K1 (W4-Zweig, `StepExcess`,
Rampenziel-Deckel unangetastet). Die neue Abbruch-Bedingung `currentVelocity == rampTarget` ändert alte Aufrufer nicht, weil
`momentumMode` bei gesetzter `exitRate` immer false ist (`rampTarget == target`, ausser mit `hold`). `Descent.luau`,
`MovementState.luau`, `GroundMovement.luau` (T-105-Bodenlogik) und `Momentum.luau` sind nicht geändert. Der T-103-Ausklink-Übergang
ist im Code unverändert, wird aber durch die neue Schub-`exitRate` im Auslauf-Fenster übersteuert (Mangel 2).
**K5:** `endExcess` ist optional, wird nur mit `endRate` angenommen und ist sonst ein No-op. Bestehende Aufrufer (Debug Numpad 1,
T-104) sind abwärtskompatibel. **RecoverRate 60 statt ≈ 75:** begründet. GDD-Balancing-Tabelle und T-103 legen 60 fest; der Name
`Dive.RecoverTime` im Umfang existiert nicht. **Merge mit main:** `init.client.luau` mischt sauber. `Boost.Start()` steht vor
`FlightController.Start()` und vor `BoostEnergyBar.Start()`. **IP:** keine Original-Namen oder -Inhalte. **Sicherheit:** keine
neuen Remotes. Die Energie ist nur am Client (bekannt, F6/T-012, in den Notizen festgehalten).

### Mängel

**Wichtig**

1. `src/client/Movement/Boost.luau:221-227` mit `MovementState.luau:273-288`: **Schub wird über das Ausklinken zu dauerhaftem
   Überschuss.** Das verletzt GDD F27 und „Manöver bauen keinen Schwung auf“. Ablauf: im Segelabstieg Shift (waagrecht 110,
   Gesamt ≈ 110,6), noch im Stoss einmal Leertaste. `onStateChanged` löscht den Override, der Flug übernimmt 110,6 und
   `StepExcess` läuft über das Überschuss-Regime: 110 → 85 in ≈ 1 s (25 Studs/s²), danach 85 → 60 in 5 s (5 Studs/s²). Ein
   Schub für 25 Energie bringt so ≈ 6 s Überschuss und ≈ 100 Studs Zusatzweg. Ein normaler Flug-Schub bringt ≈ 37 Studs. Höhe
   kostet das kaum (0,35 s Sperre ≈ 4 Studs Sinken). Der Ablauf lässt sich wiederholen: Einklappen, 0,35 s, Shift, Ausklinken.
   Mit 4 Schüben plus Regeneration fliegt man fast dauernd mit 85+ statt 60, ohne die Höhe, die F27 verlangt. Abgeschwächt gilt
   das auch für Flug-Schub → Einklappen → Ausklinken (≈ 78 beim Ausklinken, ≈ 3,5 s Überschuss). Die Aussage in „Exploit-Überlegungen“
   (Zeile 128-129: „Gewinn auf wenige Zehntelsekunden begrenzt“, „im Flug über 100 mit 25 Studs/s²“) ist **falsch**: Unter 85 gilt
   `SlowExcessDecay` 5 Studs/s². Boden-Schub → Abheben ist harmlos, weil der Hop mit 171 Studs/s² rampt (Rest ≈ 7).
   **Lösung (Entscheidung Patrick/Planner, weil der Umfang „Tempo als Schwung übernehmen“ verlangt):** Beim Zustandswechsel
   während eines Schubs bleibt das Tempo stetig, aber nur `Grundtempo + gespeicherter Schwung` (Segel-Schub: Tempo vor dem Stoss)
   darf als Überschuss gelten. Der Rest baut sich mit der Schub-Auslaufrate ab, im Flug 171 und im Segelabstieg über den Blend.
   Technisch zum Beispiel: `FlightController.EndOverrideToHold()` statt `ClearSpeedOverride`. Das wandelt den laufenden Override in
   `exitRate`/`exitHold` um. Der Segel-Schub übergibt dafür `endExcess = max(Tempo vor dem Stoss − BaseSpeed, 0)`. Kriterium
   „Doppeltipp → Segelabstieg ≥ 100“ bleibt erfüllt (Startwert). Exploit-Text korrigieren und ein Kriterium „Segel-Schub +
   Ausklinken: 1 s danach Tempo ≤ 60 + gespeicherter Schwung + 2“ ergänzen.

2. `src/client/Movement/Boost.luau:222` (`if not boosting then return`) mit `FlightController.luau:296/324` und
   `SetActive` (`FlightController.luau:688-697`): **Die Auslauf-Rate des Schubs überlebt Zustandswechsel.** `SetActive(true, …)`
   ohne `initialVelocity` (Einklappen, Ausklinken) setzt `exitRate` nicht zurück. Ist der Stoss vorbei und der Auslauf läuft noch,
   gilt im neuen Zustand die Schub-Rate statt des vorgesehenen Übergangs (Rate-Vorrang `exitRate` > Blend):
   (a) Segel-Schub, danach innerhalb von 1,5 s Ausklinken: `momentumMode` ist false, der Flug rampt mit 60 Studs/s² auf das
   Eingabeziel (60). Der T-102/T-103-Übergang mit Schwung (`ExitToFlightTime` 0,8 s, danach Überschuss-Regime) entfällt, was
   Kriterium 8 im Fenster nach dem Stoss widerspricht.
   (b) Flug-Schub, danach innerhalb von 0,3 s Einklappen: Der Segelabstieg rampt mit 171 statt über `BlendTime` 1,0 s (GDD-Tabelle
   Übergänge). Das Verhalten hängt also davon ab, ob man 0,1 s vor oder nach dem Stoss-Ende tippt.
   **Lösung:** In `onStateChanged` auch den laufenden Auslauf des eigenen Schubs beenden (z. B. `FlightController.IsOverrideExiting()`
   abfragen oder ein Schub-eigenes Flag „Auslauf läuft“ führen). Mit Mangel 1 zusammen lösen: dann Auslauf in Hold umwandeln statt
   verwerfen. Prüfschritt ergänzen: Ausklinken 0,3 s **nach** Stoss-Ende.

3. `docs/tasks/T-004-schub.md` Prüfschritt 9 (Zeile 148): „Doppeltipp (Segeln), **0,5 s** warten, Shift“ ergibt nicht −12 ±1.
   Der Einklapp-Blend dauert `Descent.BlendTime` = 1,0 s. Nach 0,5 s (aus dem Schweben) liegt das Soll bei ≈ (10, −6), und
   `triggerDescent` friert diese Sinkrate (−6) für den Stoss ein. Die Rückkehr läuft dann mit 60 zu (20, −12). Der Schritt würde
   also fälschlich scheitern. **Lösung:** „≥ 1,2 s warten (Overlay Vertikal −12)“. Da es keinen Studio-Test gab, ist die
   Prüfanleitung der einzige Nachweis, deshalb „wichtig“.

**Kosmetisch**

4. `src/client/Movement/Boost.luau:98`: Das Schub-Tempo rechnet mit dem ungeminderten `held`, die Rückkehr mit dem kurvengeminderten
   `stored`. Schub gegen die Flugrichtung bei Schwung 100 ergibt 115 statt 110. Das ist klein, aber inkonsequent. **Lösung:**
   `stored` auch für `speed` verwenden.
5. `src/client/Movement/Boost.luau:116` mit `GroundMovement.luau:197-208`: Boden-Schub in einem nicht erlaubten Humanoid-Zustand
   (Sitz, Klettern) liefert `true`. Er kostet 25 und setzt `IsBoosting` für 0,6 s, aber der Override wird im nächsten Schritt
   verworfen. **Lösung:** Zustand vor `SetImpulse` prüfen (z. B. `GroundMovement.CanImpulse()`) oder hinnehmen und notieren.
6. Prüfschritt 3 (Zeile 142): „in ≈ 0,1 s auf ≈ 85“. Richtig ist (110 − 85)/171 ≈ **0,15 s**.
7. Prüfschritt 12 (Zeile 151): Die Bedingung „hoch oben (≥ `Descent.MinHeight`)“ aus dem Kriterium fehlt. Knapp über dem Boden
   landet der Doppeltipp statt einzuklappen.
8. Kriterium „Segelabstieg“: Der implementer hat das Akzeptanzkriterium selbst von 1,2 auf 1,5 s geändert. Fachlich ist das
   richtig (RecoverRate 60, GDD), es braucht aber die Bestätigung von Planner/Patrick (wie T-106 W5).
9. `src/client/Movement/Boost.luau:205-206`: Während der Regeneration wird das Attribut in jedem Frame gesetzt (≈ 60 Änderungen/s,
   jedes Mal ein HUD-Refresh). Das funktioniert, könnte aber auf eine Nachkommastelle oder auf Änderungen ≥ 0,1 gedrosselt werden.

### Für die nächste Runde
Mangel 1 braucht vorher eine Design-Entscheidung, weil er gegen den Umfangs-Text „aktuelles Tempo als Schwung übernehmen“ steht.
Mängel 2 und 3 sind unabhängig davon zu beheben. Danach weiterhin: manueller Playtest aller Kriterien nach der Prüfanleitung.

## Review Runde 2 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Grundlage: `git diff 0e1e68b 42dfbd3` (Boost, FlightController, GroundMovement, FlightConfig, Task-Datei), statische Rechnung,
`rojo build` fehlerfrei (`t004r2.rbxlx`), Probe-Merge mit origin/main ohne Konflikt. Weiterhin ohne Studio-Playtest. Geprüft gegen
die Orchestrator-Entscheidung: Ein Zustandswechsel während des Schubs oder seines Auslaufs übernimmt nur den gespeicherten Schwung.
Der Schub läuft stetig auf `60 + gespeicherter Überschuss` aus, mit der Schub-Rate des Zielzustands.

### Mängel aus Runde 1
| # | Ergebnis | Begründung |
|---|---|---|
| 1 Waschen über Ausklinken | **behoben für Flug ↔ Segelabstieg**, offen für Wege über den Boden (neuer Mangel R2-1) | Segel-Schub + Ausklinken: `RetargetBoostExit(171)` mit `hold.excess` = Überschuss vor dem Stoss (Segeln: 0) → Rampe auf das Eingabeziel 60 in 0,3 s, kein Überschuss-Regime. Flug-Schub + Einklappen: Auslauf mit 60 auf das Segel-Ziel. Im Segelabstieg zählt also das Segel-Ziel statt `60 + stored`. Das ist entscheidungskonform, weil der Segelabstieg Überschuss ohnehin über RecoverRate/Blend abbaut. |
| 2 Auslauf-Rate über Zustandswechsel | behoben | `RetargetBoostExit` setzt Override wie Auslauf auf die Rate des neuen Zustands. Vor und nach dem Stoss-Ende gleiches Verhalten (Prüfschritte 20/21 rechnerisch stimmig). |
| 3 Prüfschritt 9 | behoben | ≥ 1,2 s Wartezeit |
| 4 `held`/`stored` | behoben | `Boost.luau:108` nutzt `stored` |
| 5 Boden-Schub ohne Wirkung | behoben | `GroundMovement.CanImpulse()` (`GroundMovement.luau:406-417`) prüft dieselbe Bedingung wie `step` (aktiv, Health, SeatPart, erlaubter Zustand, PlatformStanding-Übergang). Rein lesend. |
| 6, 7 Prüfschritte 3/12 | behoben | |
| 8 AK 1,5 s | erledigt | Bestätigung des Orchestrators vermerkt |
| 9 Attribut je Frame | behoben | `AttributeStep` 0,5: bei 15/s ≈ 30 Updates/s, das HUD bleibt flüssig (25 Energie je Segment). Leer (Kosten, ungedrosselt) und Voll (Klemme auf Max, ausserhalb der Drossel-Bedingung) werden exakt veröffentlicht, Respawn und Auffüllen ebenfalls. |

### Neue Logik, Nebenwirkungen
- **Ohne Schub keine Änderung:** `ClearSpeedOverride` behandelt nur Overrides mit `hold` anders (nur Schub setzt `endExcess`).
  `BlendFromCurrent` lässt `exitRate` nur bei gesetztem `exitHold` stehen, `RetargetBoostExit` ist ohne Hold ein No-op. Die
  Übergänge aus T-102/T-103 (Einklappen, Auffangen, Ausklinken) und T-105 (Landen, Abheben) laufen ohne Schub durch denselben Code
  wie vorher. Debug-Override Numpad 1 (`endRate` ohne Hold) wird weiter vollständig gelöscht. **Keine Regression gefunden.**
- **Endet der Auslauf immer?** Ja. Im Flug ist das Rampenziel mit Hold fest und wird exakt erreicht (`moveToward` liefert `to`).
  Ohne Hold oder im Segelabstieg folgt das Ziel Eingabe/Kamera. Bei sehr schnellem Dauerdrehen der Kamera (> ≈ 3 rad/s) läuft es
  hinterher, endet aber, sobald die Drehung aufhört. Das ist dasselbe Verhalten wie die bestehende `endRate`-Logik.
- **Blend blockiert?** Nein. Der Blend wird während des Auslaufs scharf und verfällt nach seiner Dauer. Er „wartet“ also nicht, wie
  der Kommentar in `FlightController.luau:654` sagt, sondern wird vom Auslauf verbraucht. Das ist ohne Folgen, weil der Auslauf
  selbst stetig zum Ziel führt (siehe K-R2-3).
- **Restwirkung Boden-Schub → Abheben:** **Das ist ein Exploit**, siehe R2-1.

### Mängel

**Wichtig**

R2-1. **Schub-Tempo wird über Übergänge mit dem Boden weiter als Schwung übernommen.** Das widerspricht der Orchestrator-Entscheidung
und F27. Betroffen sind `Boost.luau:237-249` (`onStateChanged` tut bei Ground → Flight/Descent nichts) sowie `MovementState.luau:205-214`
(Abheben übernimmt das waagrechte Ist-Tempo) und `MovementState.luau:234` (Auffangen übernimmt das Ist-Tempo). Die Notiz in der
Task-Datei (Zeile 131: „Abheben rampt mit 171“) stimmt nur mit gehaltenem W:
   - **(a) Boden-Schub, W loslassen, Doppeltipp, dann W:** Der Hop rampt ohne Eingabe mit `inputMaxRate` = 60/0,6 = **100** Studs/s²,
     über 0,25 s also nur 110 → ≈ 85. Danach greift das Überschuss-Regime (ohne Eingabe 10, mit W 5 Studs/s²). Das ergibt ≈ 4,5 s
     mit 85 → 60 für 25 Energie, ohne Höhe zu verlieren.
   - **(b) Boden-Schub, Doppeltipp, sofort Shift (Flug-Schub im Hop):** `GetHeldMomentum` liest das Ist-Tempo des Hops (Überschuss
     bis ≈ 50) als „gespeicherten Schwung“. Der Flug-Schub läuft dann auf `60 + 50` zurück, danach 1 s bis 85 und 5 s bis 60. Für
     50 Energie entsteht so dasselbe Waschen wie in Runde 1.
   - **(c) Boden-Schub über eine Kante (Auffangen, Blend 1,0 s):** Nach 0,35 s ausklinken ergibt Flug mit ≈ 78 (≈ 3,5 s Überschuss).
     Mit Segel-Schub direkt beim Eintritt liest `triggerDescent` (`Boost.luau:157`) den Überschuss 50 des Auffang-Tempos als `held`.
     Ausklinken führt dann zurück auf 110 im Flug.
   - Gleiches gilt abgeschwächt für Flug-/Segel-Schub → Landen (`SetActive(false)` übergibt 110 an den Boden) → Abheben. Betroffen
     ist das Zeitfenster aus Stoss plus `OverspeedDecel`-Auslauf (≈ 1,5 s).
   **Lösung:** Beim Wechsel Ground → Flight/Descent während des Boden-Schubs oder seines Abbaus (Boost merkt sich das Boden-Tempo vor
   dem Stoss und das Ende des Abbaus) einen Schub-Auslauf im FlightController starten. Zum Beispiel
   `FlightController.StartBoostExit(rate, excess = max(Tempo vor dem Stoss − BaseSpeed, 0))` nach `SetActive`, das `exitRate`/`exitHold`
   setzt. Dann liefert `GetHeldMomentum` den gespeicherten Wert, und Hop wie Auffangen laufen stetig ohne Überschuss-Regime aus.
   Beim Landen während eines Flug- oder Segel-Schubs analog den Boden-Abbau ab `60 + stored` begrenzen, oder mit einem Prüfschritt
   bewusst akzeptieren. Neue Prüfschritte: „Boden-Schub, W los, Doppeltipp, W: 1 s nach dem Abheben ≤ 62“ und „Boden-Schub,
   Doppeltipp, sofort Shift: Rückkehr auf 60 ±2“.

**Kosmetisch**

K-R2-1. `FlightController.luau:567/585/333`: Die Hold-Richtung ist die Richtung beim Schub-Start. Ein Ablauf aus Flug-Schub
   (gespeicherter Schwung > 0), Einklappen und Ausklinken noch im Auslauf (≤ 1,5 s) rampt mit 171 zurück auf die **alte** Flugrichtung,
   auch wenn die Kamera inzwischen woanders hinzeigt. Die Kurvenkosten auf `stored` entfallen dabei. Das ist klein (Zeitfenster,
   Überschuss ≤ 40). Lösung: In `RetargetBoostExit` beim Ziel Flug die Richtung auf das aktuelle Tempo setzen und
   `exp(−TurnExcessLossPerRad · Winkel)` anwenden.
K-R2-2. `exitHold` wird bei `SetActive(false)` (Landen) nicht gelöscht, sondern erst im nächsten aktiven `step`. Aktuell ist das
   harmlos, weil `SetActive(true, initial)` die `exitRate` zurücksetzt. Für die Robustheit (z. B. für T-007) trotzdem in `SetActive`
   und `ClearSpeedOverride` (Nicht-Schub-Zweig) mitlöschen.
K-R2-3. `FlightController.luau:654`: Der Kommentar „der Blend wartet“ ist ungenau. Der Blend wird scharf und verfällt nach seiner Dauer.
   Kommentar anpassen.
K-R2-4. Prüfschritt 19: Die Erwartung „hier 60 ±2“ gilt nur mit gehaltenem W. Ohne Eingabe läuft der Auslauf auf 0 (Schweben).
   „W halten“ ergänzen.
K-R2-5. Task-Datei Zeile 131: „Auffangen mit `Dive.RecoverRate`“ ist falsch. Auffangen nutzt den Blend `Descent.BlendTime` (1,0 s),
   und ein anschliessendes Ausklinken übernimmt den Rest als Überschuss. Text mit R2-1 zusammen korrigieren.

### Neue Prüfschritte 19–23
19–21 sind rechnerisch stimmig (siehe K-R2-4). 22 (Sitz/Leiter) passt zu `CanImpulse`. 23 ist stimmig (Abweichung ≤ 0,5).
Es fehlen Prüfschritte für R2-1.

## Review Runde 3 (2026-12-15)
Urteil: **FREIGEGEBEN (mit Auflagen)**

Grundlage: `git diff 37b4f30 dd538be` (Boost, FlightController, Task-Datei), statische Rechnung, `rojo build` fehlerfrei
(`t004r3.rbxlx`), Probe-Merge mit origin/main ohne Konflikt. Weiterhin ohne Studio-Playtest.

### R2-1 (Schub-Tempo über Boden-Übergänge): behoben
- **(a) Boden-Schub, W los, Abheben, W:** `takeoff` setzt `currentVelocity` = 110 waagrecht + Hop. `onStateChanged(Flight, Ground)`
  sieht `carry` (Grenze 16) und startet `StartBoostExit(171, 0)`. Die Rate 171 hat Vorrang vor der Hop-Rate 100. Nach dem Hop läuft
  das Tempo weiter auf das Eingabeziel, `momentumMode` bleibt bis dahin aus, und das Überschuss-Regime greift nicht. Prüfschritt 24
  ist rechnerisch erfüllt.
- **(b) Flug-Schub im Hop:** `GetHeldMomentum` liefert `exitHold.excess` = 0 statt des Hop-Überschusses. Der Flug-Schub läuft auf 60
  zurück. Prüfschritt 25 ist erfüllt.
- **(c) Auffangen:** `StartBoostExit(60, 0)`. Die Rate hat Vorrang vor dem Auffang-Blend, das Tempo läuft auf das Segel-Ziel.
  `GetHeldMomentum` liefert 0, also auch ein Segel-Schub ohne Schwung. Ausklinken im Auslauf löst `RetargetBoostExit(171)` aus und
  führt auf das Eingabeziel. Prüfschritt 26 ist erfüllt.
- **Abgeschwächter Fall (Schub → Landen → Abheben):** Bei der Landung ist `boosting` gesetzt oder `now < tailUntil`, daher
  `carry` = 60 + `lastStored`. Ein Abheben bei Bodentempo > Grenze + 1 startet den Auslauf. Prüfschritt 27 ist erfüllt.
- **`tailUntil`:** `Duration + speed/rate` (Flug 1,24 s, Segel 2,43 s) ist eine obere Schranke für den Auslauf im **gleichen**
  Zustand und daher konservativ. Zu früh kann sie nur nach einem Wechsel in einen langsameren Zustand ablaufen (siehe K-R3-1).
- **Mehrfach Landen und Abheben:** Ein zweites Landen während eines `StartBoostExit`-Auslaufs setzt kein `carry` mehr
  (`tailUntil` ist bei der ersten Landung auf −∞ gesetzt). Das übernommene Tempo liegt dann aber höchstens bei ≈ 60–70, und der
  nächste Hop (Rate 100/171 über 0,25 s) bringt es unter das Grundtempo. **Kein Überschuss**, kein Exploit.
- **Schub-Kette Boden/Luft:** Ein zweiter Boden-Schub ersetzt die Grenze nicht (`carry == nil`-Prüfung). Ein Flug-Schub im Auslauf
  liest `exitHold`. Alle Ketten enden bei `60 + gespeicherter Schwung`.

### K-R2-1 bis K-R2-5: alle behoben
K-R2-1: `RetargetBoostExit` zielt auf die aktuelle Richtung und zieht Kurvenkosten ab. K-R2-2: `exitHold` wird in `SetActive`
(beide Zweige) und in `ClearSpeedOverride` gelöscht. K-R2-3: Kommentar korrigiert. K-R2-4 und K-R2-5: Text korrigiert.

### Unverändert ohne Schub
Der Flug-Schritt im FlightController (A1, W2–W5, K1) ist in dieser Runde nicht geändert. `Descent`, `MovementState`,
`GroundMovement` und `Momentum` sind ebenfalls nicht geändert, der T-103-Ausklink-Übergang auch nicht. Ohne Schub ist `carry` nil,
`tailUntil` −∞ und `exitHold` nil. Damit sind `onStateChanged`, `RetargetBoostExit` und der `BlendFromCurrent`-Sonderfall No-ops.
T-101 Abheben, T-102 Auffangen/Einklappen/Ausklinken und T-105 Landen laufen unverändert. Das zusätzliche Löschen von `exitHold` in
`SetActive` hat ohne Schub keine Wirkung.

### Prüfschritte 24–27
Rechnerisch stimmig (siehe oben). Für 26 ist eine Kante ≥ `Descent.MinHeight` nötig, wie in Prüfschritt 8.

### Verbleibende Punkte (kosmetisch / Playtest)
- **K-R3-1** `Boost.luau:279ff` mit `:121/:182`: `RetargetBoostExit` verlängert `tailUntil` nicht. Bei Flug-Schub → Einklappen
  läuft der Segel-Auslauf (60 Studs/s²) bis ≈ 2 s, `tailUntil` endet aber nach 1,24 s. Eine Landung in diesem Fenster setzt
  kein `carry`. Wirkung: Bodentempo ≤ ≈ 75, das der Hop beim Abheben unter 60 bringt. **Kein Überschuss.** Sauberer wäre:
  `tailUntil` bei `RetargetBoostExit` bzw. `StartBoostExit` neu schätzen.
- **K-R3-2** `FlightController.luau:615ff` (`StartBoostExit`): Lag vor dem Boden-Schub ein Landeschwung > 60 vor (Grenze z. B. 77),
  rampt der Auslauf nach dem Hop mit 171 wieder **hoch** auf 77, statt beim kleineren Ist-Tempo zu bleiben. Das ist gespeicherter,
  aus Höhe verdienter Schwung (GDD: Schub kehrt zum gespeicherten Schwung zurück), aber man spürt eine kurze Beschleunigung ohne
  Eingabe. Der Vorteil ist ≈ 17 Überschuss für ≈ 3 s und nur mit vorherigem Landeschwung möglich. Vorschlag: `excess` auf
  `max(|v_waagrecht| − 60, 0)` am Hop-Ende begrenzen (Rampenziel nie über dem Ist-Tempo). Im Playtest beobachten.
- **K-R3-3** Hop nach Boden-Schub: Die Auslauf-Rate 171 ersetzt im Hop die Rate 100 (ohne Eingabe). `hopSpec` rechnet den
  Nachlauf aber mit `inputMaxRate`, der Hop fällt daher etwas flacher aus als `Takeoff.HopHeight`. Nur mit vorausgehendem Schub.
  Im Playtest prüfen (Prüfschritt 24: Hop sichtbar, kein Ruck).
- `CARRY_SPEED_EPSILON` (1 Studs/s) ist eine benannte numerische Toleranz, kein Balancing-Wert. In Ordnung.

### Auflagen für den Merge
1. Manueller Playtest aller Kriterien nach der Prüfanleitung (Schritte 1–27). Bisher ist kein Kriterium in Studio bestätigt.
2. Patrick bestätigt die Orchestrator-Entscheidung (Zustandswechsel übernimmt nur gespeicherten Schwung) und den GDD-Abgleich
   F25/F27/Übergänge (siehe Notizen für Planner).
3. PR-Text: shared-Änderungen nennen (`FlightConfig.Boost.GroundSpeed`/`MomentumBonus`/`AttributeStep`, `Debug.TestDiveSpeed`,
   Asserts, `InputConfig.Debug` Numpad 8/9/0) sowie die eine Zeile in `src/client/init.client.luau`. T-004 ist auf T-105 gestapelt:
   T-105 zuerst mergen.
4. K-R3-1 bis K-R3-3 nach dem Playtest entscheiden (beheben oder als akzeptiert vermerken).

## Nachtrag nach Merge-Freigabe (Orchestrator, 2026-12-15)
Im Review von T-006 (Runde 2, R2-1) gefunden: Ein Schub-Auslauf mit gemerktem Schwung 0 zielte auf das ungeklemmte Eingabeziel. Mit W + Leertaste waren das 75 bis ≈ 105 Studs/s, der Rest blieb danach bis zu ≈ 45 als Überschuss. Fix in `FlightController.luau`: Auch im Auslauf wird das Eingabeziel auf `Move.BaseSpeed` geklemmt (Commit „T-004: Schub-Auslauf klemmt Eingabeziel auf BaseSpeed“, identisch auch auf dem T-006-Branch). Zusätzlicher Prüfschritt: Schub ohne Schwung, W + Leertaste halten → nach dem Auslauf Tempo ≤ 62, kein Überschuss.
