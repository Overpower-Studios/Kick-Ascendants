# T-008: Controller-Steuerung für den Flug

- **Status:** umgesetzt
- **Owner:** Patrick
- **Branch:** feature/T-008-controller
- **Abhängig von:** T-003, T-004, T-006, T-007, T-103 (Zustände, Doppeltipp-Logik aus T-101, Sturzflug/Anbremsen)
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-pro-plattform-vorschlag--siehe-offene-entscheidung-f4

## Ziel
Alle Lauf- und Flugfunktionen sind mit einem Gamepad (Xbox-/PlayStation-Layout) spielbar.

## Umfang
- `FlightInput` um Gamepad1 erweitern, Belegung aus `InputConfig.Gamepad`:
  linker Stick = Laufen/Bewegen (analog, Tempo skaliert mit Auslenkung), rechter Stick = Kamera,
  A = Springen (Bodengang) / Steigen (Flug), B = Sinken, R2 = Schub, R1 = Haken, L2 = Vollbremsung, L1 = Kehre.
- **A doppelt = Flug an/aus** (entschieden, GDD F13): A meldet nur die Aktion `Ascend`; die Doppeltipp-Erkennung
  aus T-101 gilt dadurch automatisch (gleiches Zeitfenster `InputConfig.DoubleTapWindow`).
- **A einmal im Segelabstieg/Sturzflug/Anbremsen = Ausklinken** (entschieden, Freigabe 2026-12-14): kommt automatisch
  aus T-102/T-103 (Einzeltipp nach `Descent.ExitLockTime`), da A nur `Ascend` meldet – hier nur prüfen.
- Totzone `InputConfig.StickDeadzone` auf beiden Sticks (radial).
- Kamera-Drehung = Stick-Auslenkung × `CameraConfig.GamepadTurnSpeed` × dt, eingespeist über
  `FlightCamera.AddRotation` (T-003).
- Roblox-Standard-Controls sind seit T-101 deaktiviert; prüfen, dass auch Gamepad-Standardbelegungen (Sprung auf A,
  Kamera-Standardsteuerung) nicht doppelt wirken.
- Wechsel Tastatur ↔ Controller während des Spiels funktioniert ohne Neustart.
- X/Y/R3 bleiben unbelegt (reserviert für Kampf).
- **Nicht** Teil dieses Tasks: Vibration, Button-Hinweise im UI, Belegung durch den Spieler ändern.

## Betroffene Dateien (geplant)
- `src/client/Movement/FlightInput.luau`
- `src/client/Camera/FlightCamera.luau` (nur falls Einspeise-Schnittstelle angepasst werden muss)

## Akzeptanzkriterien (im Playtest prüfbar, mit angeschlossenem Controller)
- [ ] Bodengang, linker Stick voll nach vorn: 16 ±1 Studs/s; Flug: 60 ±2 Studs/s; Flug halb ausgelenkt: 30 ±5 Studs/s.
- [ ] Sticks losgelassen: Flug gleitet aus wie mit Tastatur (60 → < 1 Stud/s in 3,0 ±0,3 s, T-106); danach kein Driften durch Stick-Rauschen (Schweben: Tempo bleibt < 1 Stud/s, Kamera dreht sich nicht).
- [ ] Rechter Stick voll zur Seite: Kamera dreht 360° in 2,0 ±0,2 s.
- [ ] Bodengang, A einmal: ein normaler Sprung (7,2 ±1 Studs), genau einer.
- [ ] Bodengang, A doppelt (< 0,3 s): Abheben wie in T-101; Flug, A doppelt: Segelabstieg/Bodengang wie in T-102.
- [ ] Segelabstieg und Sturzflug: A **einmal** (≥ 0,35 s nach Eintritt) = Ausklinken in den Flug mit Schwung wie in T-102/T-103; A dreimal schnell beim Einklappen = bleibt im Segelabstieg.
- [ ] Flug, A/B halten: Steigen/Sinken mit 45 ±2 Studs/s.
- [ ] Segelabstieg: linker Stick voll vorwärts = Sturzflug, voll rückwärts = Anbremsen, seitlich = lenken – gleiche Messwerte wie W/S/A/D in T-102/T-103.
- [ ] R2, R1, L2, L1 lösen Schub, Haken, Vollbremsung, Kehre mit denselben Messwerten aus wie in T-004/T-006/T-007 (inkl. Schub/Haken am Boden).
- [ ] Haken mit linkem Stick nach links: Dash nach links.
- [ ] Während des Spielens Maus bewegen → Tastatur/Maus funktioniert sofort, danach Controller wieder sofort.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| InputConfig.StickDeadzone | 0,15 | Planner (Tuning) |
| CameraConfig.GamepadTurnSpeed | 180 °/s | Planner (Tuning) |
| InputConfig.DoubleTapWindow | 0,3 s (aus T-101) | Planner (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
### Geänderte Dateien
- `src/client/Movement/FlightInput.luau`: Gamepad1 als zweite Quelle neben der Tastatur (immer aktiv, Werte addiert und je Achse auf [-1, 1] begrenzt, daher kein Umschalter beim Geräte-Wechsel).
  - `GetMove()`: X/Z = Tastatur + linker Stick (analog, radiale Totzone `InputConfig.StickDeadzone`, **kein** Umskalieren, Länge auf 1 begrenzt); Y = Ascend/Descend (Tastatur oder A/B).
  - `IsActionDown(action)`: Tastatur-Taste **oder** Gamepad-Button (`IsGamepadButtonDown(Gamepad1, …)`) aus `InputConfig.Gamepad[action]`. Die Ascend-Sperre (`SuppressAscendUntilRelease`) gilt für die Aktion, nicht für eine Taste: sie wirkt auf Leertaste und A gleich.
  - `Start()`: `InputBegan` meldet Ascend/Boost/Dash/Turn über `NotifyActionPressed`, für Tastatur und für Gamepad1 (A, R2, R1, L1). Doppeltipp (T-101), Ausklinken (T-102/T-103) und Boost/Dash/Turn-Rückrufe laufen dadurch unverändert. `InputChanged` hält die Stickpositionen (Thumbstick1/2); Reset bei `GamepadDisconnected` und `WindowFocusReleased` (kein hängender Stick).
  - Neu: `GetCameraStick(): Vector2` (rechter Stick nach Totzone; Null bei offenem Textfeld/Menü).
- `src/client/Camera/FlightCamera.luau`: pro Render-Schritt `GetCameraStick() × CameraConfig.GamepadTurnSpeed × dt` auf Yaw/Pitch (gleiche Einspeisung wie `AddRotation`, Stick rechts = nach rechts, Stick oben = Blick nach oben, keine Invertierung). Nur bei gesperrter Maus/ohne Menü, wie die Mausdrehung.
- `src/shared/Data/*`: **nicht geändert** (`InputConfig.Gamepad` und `CameraConfig.GamepadTurnSpeed` existierten schon). Dadurch keine Merge-Kollision mit Fabians `InputConfig`-Änderungen (Interact, FreeMouse, Scoreboard).

### Belegung (Gamepad1)
| Funktion | Xbox | PlayStation | Wert in `InputConfig.Gamepad` | Wirkung |
|---|---|---|---|---|
| Laufen/Fliegen | linker Stick | linker Stick | `MoveStick` = Thumbstick1 | analog, Tempo ∝ Auslenkung; Segelabstieg: vor = Sturzflug, zurück = Anbremsen, seitlich = lenken |
| Kamera | rechter Stick | rechter Stick | `CameraStick` = Thumbstick2 | 180 °/s bei vollem Ausschlag |
| Springen / Steigen / Flug an-aus (doppelt) / Ausklinken (einmal) | A | Kreuz | `Ascend` = ButtonA | Aktion `Ascend` |
| Sinken | B | Kreis | `Descend` = ButtonB | Aktion `Descend` |
| Schub | RT | R2 | `Boost` = ButtonR2 | `NotifyActionPressed("Boost")` |
| Haken | RB | R1 | `Dash` = ButtonR1 | `NotifyActionPressed("Dash")` |
| Vollbremsung (halten) | LT | L2 | `Brake` = ButtonL2 | `IsActionDown("Brake")` |
| Kehre | LB | L1 | `Turn` = ButtonL1 | `NotifyActionPressed("Turn")` |
| frei (Kampf) | X, Y, R3 | Quadrat, Dreieck, R3 | – | unbelegt |

### Kollisionsprüfung mit Fabians Belegung (nur gelesen, nicht übernommen)
Stand `origin/main`: `InputConfig.Gamepad.Interact = DPadUp` (F34), `Keyboard.Interact = G`, `Keyboard.FreeMouse = LeftAlt`. GDD: Punktetafel `DPadDown` (halten, T-036, noch nicht im Code), Lock-on R3 (U2).
- Keine Überschneidung: T-008 nutzt weder DPad noch X/Y/R3, und auf der Tastatur ändert sich nichts.
- **Offener Punkt für das Kampf-Feature (nicht in T-008 lösbar):** U2 sieht Zielwechsel per „rechter Stick kurz schnippen“ vor, der rechte Stick dreht aber die Kamera. Beides gleichzeitig führt dazu, dass ein Zielwechsel die Kamera mitdreht. Lösung gehört in den Kampf-Task (z. B. Zielwechsel nur während Lock-on, dann Stick nicht an die Kamera; oder anderer Button). `FlightInput.GetCameraStick()` ist der Ansatzpunkt.
- Beim Merge muss `InputConfig` von Fabian mit unserem Branch zusammenpassen: wir ändern die Datei nicht, es entsteht kein Konflikt.

### Entscheidungen / Annahmen
- **Totzone ohne Umskalieren:** Das Kriterium „halb ausgelenkt = 30 ±5“ verlangt rohes 0,5 → 30 Studs/s (mit Umskalieren wären es ca. 25). Nachteil: Tempo springt beim Verlassen der Totzone von 0 auf ca. 9 Studs/s (0,15 × 60). Wenn das stört, später auf Umskalieren umstellen (dann Kriterium neu fassen).
- **Beide Quellen immer aktiv:** Ein abgenutzter Stick mit Drift > 0,15 würde auch beim Spielen mit der Tastatur mitzählen (Tastatur wird addiert). Falls das in der Praxis auftritt: Stick nur lesen, wenn `GetLastInputType` ein Gamepad ist.
- **Nur Gamepad1.** Mehrere Controller werden nicht unterschieden.
- Stick-Y (Segelabstieg vor/zurück) ist durch `Descent.InputThreshold` 0,5 binär; Seiten-Anteil im Segelabstieg ist analog (stärker lenken bei voller Auslenkung).
- Haken: `pureForward` nutzt `Dash.InputDeadzone` 0,3; ein Stick „nur vorwärts“ mit Quer-Rauschen unter 0,3 zählt als reiner Vorwärts-Haken (ForwardFactor 0, T-007).
- Standard-Controls: `PlayerModule:GetControls():Disable()` (T-101) deckt Gamepad-Sprung (A) und Stick-Laufen ab und wird bei Geräteklassenwechsel (Keyboard/Gamepad/Touch) wiederholt. Dabei nicht geändert, nicht per Playtest geprüft.

### Wie getestet
- `rojo build -o …/scratchpad/t008.rbxlx`: fehlerfrei (Build erfolgreich, 266 KB).
- Kein Studio-MCP, kein Controller, kein Playtest (Vorgabe). **Kein Akzeptanzkriterium ist per Playtest geprüft.** Verifiziert nur durch Lesen des Codes und der betroffenen Verbraucher (`FlightController.computeTarget`, `GroundMovement.inputDirection`, `Descent.Provider`, `Dash`, `Boost`, `MovementState`), die alle über `GetMove()`/`IsActionDown()`/`NotifyActionPressed()` laufen.
- Nicht gelaufen: Luau-Typprüfung (`luau-lsp`/`selene` nicht installiert).

### Manuelle Prüfanleitung (Xbox- oder PS-Controller, Studio-Playtest, Overlay an für Tempo-Werte)
Vorbereitung: Controller per USB/Bluetooth anschließen, Rojo läuft, Dev-Place verbunden, Play (F5). Overlay `FlightConfig.Debug.ShowOverlay` an (zeigt „Horizontal/Vertikal“). Maus nicht bewegen (sonst wechselt nur die Geräteklasse, schadet aber nicht).

| Nr. | Schritt | Erwartung |
|---|---|---|
| 1 | Bodengang, linker Stick voll nach vorn (bis zum Anschlag halten) | Horizontal 16 ±1; kamerarelativ |
| 2 | Bodengang, Stick halb (ca. 50 %) | ca. 8 Studs/s (analog) |
| 3 | Rechter Stick voll nach rechts halten, Stoppuhr | volle Drehung in 2,0 ±0,2 s; nach links entgegengesetzt; Stick oben = Blick nach oben, Pitch bei ±80° geklemmt |
| 4 | Sticks loslassen | Kamera steht still, Charakter steht still (kein Driften) |
| 5 | Bodengang, A **einmal** | genau ein Sprung, ca. 7,2 ±1 Studs |
| 6 | Bodengang, A **doppelt** schnell (< 0,3 s) | Abheben in den Flug wie mit Leertaste (Hop, danach Schweben) |
| 7 | Flug, linker Stick voll vor | Horizontal 60 ±2 |
| 8 | Flug, Stick halb | 30 ±5 |
| 9 | Flug aus 60: Stick loslassen | gleitet aus, nach 3,0 ±0,3 s < 1 Stud/s; danach Schweben, Tempo bleibt < 1, Kamera still |
| 10 | Flug, A halten / B halten | Steigen / Sinken je 45 ±2 Studs/s; nach Doppeltipp-Abheben erst nach Loslassen von A Steigen (Ascend-Sperre) |
| 11 | Flug, A doppelt | Einklappen in den Segelabstieg (wie Leertaste doppelt) |
| 12 | Segelabstieg, A **einmal** nach > 0,35 s | Ausklinken in den Flug mit Schwung |
| 13 | A dreimal schnell beim Einklappen (Tipp 3 vor 0,35 s) | bleibt im Segelabstieg |
| 14 | Segelabstieg: Stick voll vor / voll zurück / seitlich | Sturzflug / Anbremsen / Lenken, Werte wie W/S/A/D (T-102/T-103) |
| 15 | R2/RT im Flug, am Boden, im Segelabstieg | Schub wie Leertaste-Variante: T-004-Werte; am Boden/Segeln horizontal |
| 16 | R1/RB mit Stick nach links | Haken nach links; Stick nur vor (leicht zur Seite < 0,3): Haken wie „nur vorwärts“ (ForwardFactor 0, T-007) |
| 17 | L2/LT im Flug halten | Vollbremsung (T-006, ca. 0,25 s); im Bodengang/Segelabstieg ohne Wirkung |
| 18 | L1/LB (auch im Stand) | Kehre: Kamera/Charakter drehen in Turn.Duration um 180° |
| 19 | X, Y, R3, Steuerkreuz drücken | keine Reaktion im Flug (X/Y/R3 frei; Steuerkreuz gehört Fabian) |
| 20 | Während des Spielens Maus bewegen / WASD/Leertaste/Shift drücken, danach wieder Controller | Tastatur/Maus sofort wirksam; danach Controller sofort wieder (ohne Neustart); kein Doppel-Sprung bei A (nur 1 Sprung) |
| 21 | Chat öffnen (Tastatur, Controller-Stick dabei auslenken) | Stick/Buttons wirken nicht, solange das Textfeld Fokus hat |
| 22 | Controller abziehen, während der Stick ausgelenkt ist | Figur stoppt, Kamera dreht nicht weiter |
| 23 | Console | keine Errors/Warnings |

## Hinweise für den PR-Text
- **Shared geändert:** nichts (`src/shared/` unverändert). `InputConfig.Gamepad` und `CameraConfig.GamepadTurnSpeed` waren bereits vorhanden; keine Kollision mit Fabians `Interact`-Einträgen (DPadUp) und der geplanten Punktetafel (DPadDown).
- **Für Fabian:** T-008 belegt keine Steuerkreuz-Tasten und kein X/Y/R3. Beim Merge von `InputConfig` entsteht kein Konflikt, weil dieser Branch die Datei nicht anfasst. Offen für Kampf: Zielwechsel per rechtem Stick (U2) kollidiert mit der Kamera-Drehung durch denselben Stick.
- Gestapelt auf T-011 (inkl. T-101–T-106, T-004, T-006, T-007).


## Notizen für Planner
- Kampf-Feature: Zielwechsel per rechtem Stick (GDD U2) vs. Kamera-Stick klären (siehe Umsetzung).
- Optional später: Totzone mit Umskalieren, Stick nur bei Gamepad als letzter Eingabe lesen, Invertierung der Kamera-Y (Option).
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
