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
- `src/client/Movement/FlightInput.luau`: Gamepad1 als zweite Quelle neben der Tastatur (Tastatur und Gamepad addiert und je Achse auf [-1, 1] begrenzt; Sticks nur bei aktiver Quelle Gamepad (Runde 1)).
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
- **Aktive Quelle (Runde 1):** Sticks zählen nur bei aktivem Gamepad (Aktivierung per Button, Trigger oder Stick >= `StickActivation`), siehe Nacharbeit Runde 1.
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
| 2 | Bodengang, Stick halb (ca. 50 %) | 8 ±1 Studs/s (analog) |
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
| 24 | Tastatur: W halten und gleichzeitig linken Stick voll seitlich | Horizontal ≤ 60 (kein Mehrtempo, Planarlänge auf 1 begrenzt); danach zählt das Gamepad als aktiv |
| 25 | Controller angeschlossen und liegend (Stick nicht anfassen), nur Tastatur/Maus spielen, 30 s | Kein Kriechen (Horizontal 0 im Schweben/Stand), Kamera dreht nicht von selbst; bei verschlissenem Stick mit Ruherauschen < 0,5 ebenso |
| 26 | Respawn (z. B. Reset über Menü) bei gehaltenem Stick | Kein Fehler in der Console; Stickwert gilt weiter bzw. nach Loslassen 0 |
| 27 | Nach Merge mit main: Alt drücken (Maus frei), dann rechter Stick | Kamera dreht trotzdem (volle Drehung 2,0 ±0,2 s) |
| 28 | Stick leicht schräg rechts-vorn (ca. 0,25 rechts, 0,10 vor, also > 0,15 Totzone) + R1 | Haken nach rechts, nicht nach hinten |
| 29 | R2 halb durchdrücken und langsam hin- und herbewegen um den Schwellenbereich | Genau ein Schub je Durchdrücken (kein Prellen); Loslassen unter ca. 40 % erlaubt einen neuen Schub |

### Nacharbeit Review Runde 1
- **M1 (Dash.luau):** `pureForward` prüft relativ zur Auslenkung: `abs(X) < Dash.InputDeadzone × |Planareingabe|` (Bodengang/Segelabstieg) bzw. zusätzlich `abs(Y) < … × |Eingabe|` (Flug). Tastatur unverändert (W: X = 0; W+D: 0,707 > 0,3; W+Leertaste: 1 > 0,42). Stick (0,25 rechts, 0,10 vor): 0,25 > 0,3 × 0,27 → kein "nur vorwärts" → Haken nach rechts.
- **M2 (FlightInput.luau, InputConfig):** Eine aktive Quelle `Keyboard`/`Gamepad`. Gamepad wird aktiv durch einen Gamepad-Button, einen Trigger über der Press-Schwelle oder einen Stick mit Auslenkung ≥ `InputConfig.StickActivation` (0,5). Tastatur wird aktiv durch jeden Tasten- oder Maustasten-Druck. Sticks (Bewegung und Kamera) zählen nur bei aktivem Gamepad; unter der Schwelle wird bei aktiver Tastatur der Stickwert gar nicht übernommen. Buttons/Tasten beider Quellen lösen weiter direkt aus (und schalten dabei um). Der Wechsel setzt die Sticks auf 0. Startquelle: Gamepad nur, wenn `GetLastInputType` ein Gamepad ist.
- **M3 (FlightCamera.luau):** Stick-Block aus dem `else`-Zweig genommen, steht jetzt hinter der Maus-If/Else-Struktur und gilt unabhängig von der Mausfreigabe. Auf main (`freeMouse`, Alt-Toggle) ist die Maus-Bedingung `current.freeMouse or isMouseNeededByUi(...)`; der Stick-Block liegt ausserhalb davon, funktioniert also auch bei freier Maus. Änderung an FlightCamera bleibt klein (Require + Block).
- **K1:** Zusätzlich `InputEnded` für Thumbstick1/2 setzt den Wert auf 0.
- **K2:** `isTextInputActive` enthält `GuiService.SelectedObject ~= nil` (A/B zählen dann nicht als Ascend/Descend, Doppeltipp aus, Schub/Haken/Kehre aus; Stick-Bewegung ebenso 0).
- **K3:** Trigger (R2/L2) werden über `InputChanged` (Position.Z) mit Hysterese ausgewertet: gedrückt ab `InputConfig.TriggerPressThreshold` (0,6), losgelassen unter `TriggerReleaseThreshold` (0,4), Flanke nur beim Übergang. Beide mit Assert (0 < Release < Press ≤ 1). Roblox-InputBegan/Ended der Trigger werden ignoriert.
- **K4:** Prüfanleitung ergänzt (Schritte 2, 16, 24–29), Toleranz in Schritt 2.
- **K5:** merge-tree-Ergebnis im PR-Abschnitt.
- Build: `rojo build` fehlerfrei. Weiterhin kein Playtest/Controller, keine Luau-Typprüfung (nicht installiert). Die Trigger-Hysterese und die Quellen-Umschaltung sind nur statisch geprüft; Annahme: Roblox liefert für R2/L2 `InputChanged` mit `Position.Z` (nicht auf Hardware verifiziert, Prüfschritt 15/17 zeigt es).

## Hinweise für den PR-Text
- **Shared geändert (Runde 1):** `src/shared/Data/InputConfig.luau`: neue Werte `StickActivation` 0,5 (Assert > StickDeadzone, <= 1), `TriggerPressThreshold` 0,6 und `TriggerReleaseThreshold` 0,4 (Assert 0 < Release < Press <= 1), je am Ende von Typ und Tabelle ergänzt. Fabians Einträge (`Interact`, `FreeMouse`, `Scoreboard`) werden nicht berührt; Belegung (DPadUp/DPadDown, R3, X/Y) bleibt frei.
- **Merge-Prüfung:** `git merge-tree --write-tree origin/main HEAD` läuft konfliktfrei (Stand nach Runde 1; Ausgabe nur der Tree-Hash). Beim Merge von FlightCamera trotzdem auf die `update()`-Umgebung achten (main: `current.freeMouse or isMouseNeededByUi(...)`; der Stick-Block steht hinter dem If/Else, unabhängig davon).
- **Für Fabian:** T-008 belegt keine Steuerkreuz-Tasten und kein X/Y/R3. Offen für Kampf: Zielwechsel per rechtem Stick (U2) kollidiert mit der Kamera-Drehung durch denselben Stick.
- Gestapelt auf T-011 (inkl. T-101–T-106, T-004, T-006, T-007).


## Notizen für Planner
- Kampf-Feature: Zielwechsel per rechtem Stick (GDD U2) vs. Kamera-Stick klären (siehe Umsetzung).
- Optional später: Totzone mit Umskalieren, Stick nur bei Gamepad als letzter Eingabe lesen, Invertierung der Kamera-Y (Option).
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->

## Review Runde 1 (2026-12-16)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff d719768 66580e2` (nur `FlightInput.luau`, `FlightCamera.luau`, Task-Datei; `src/shared/` und `src/server/` unverändert), alle Verbraucher von `GetMove`/`IsActionDown`/`NotifyActionPressed` (FlightController.computeTarget, GroundMovement.inputDirection, Descent.Provider, Dash, Boost, BrakeAndTurn, MovementState), GDD „Steuerung pro Plattform“ (Branch und `origin/main`, inkl. U2/F34/T-036), `rojo build` (fehlerfrei). Kein Studio-MCP, kein Controller: **kein Kriterium ist per Playtest geprüft**, alle Urteile sind statisch.

### Akzeptanzkriterien
| # | Kriterium | Urteil | Begründung |
|---|---|---|---|
| 1 | Boden 16 / Flug 60 / halb 30 | statisch erfüllt | Stick ohne Umskalieren; computeTarget und GroundMovement klemmen die Länge auf 1 und skalieren mit dem Betrag (Walk.Speed 16, BaseSpeed 60). |
| 2 | Ausgleiten, kein Driften | statisch erfüllt, mit Einschränkung | Unter 0,15 liefert der Stick exakt 0, das Ausgleiten bleibt unverändert. Rauschen über 0,15 wirkt aber auch auf Tastaturspieler (M2). |
| 3 | Kamera 360° in 2,0 s | statisch erfüllt | 180 °/s × dt über addLook. Nur bei gesperrter Maus (M3). |
| 4 | A einmal = genau ein Sprung | statisch erfüllt, nicht playtestbar | `humanoid.Jump = IsActionDown("Ascend")` umfasst A. Der Gamepad-Sprung des ControlModule ist per `Disable()` aus, auch beim Wechsel der Geräteklasse (MovementState:418). |
| 5 | A doppelt = Abheben/Einklappen | statisch erfüllt | A geht über `NotifyActionPressed("Ascend")`, nutzt also dieselbe Doppeltipp-Logik und dasselbe Fenster. Die Ascend-Sperre gilt für die Aktion, also auch für A. |
| 6 | Ausklinken mit A einmal, dreimal = bleibt | statisch erfüllt | Läuft über dieselben pressHandlers (T-102/T-103), unverändert. |
| 7 | A/B halten 45 | statisch erfüllt | `actionAxis("Ascend","Descend")`, VerticalSpeed 45. |
| 8 | Segelabstieg mit Stick | statisch erfüllt | Z hat die Schwelle `Descent.InputThreshold` 0,5 (binär), X ist analog, voller Ausschlag = A/D. |
| 9 | R2/R1/L2/L1 | statisch erfüllt | Dieselben Rückrufe bzw. `IsActionDown("Brake")`. LT ist binär (Schwelle von Roblox). |
| 10 | Haken mit Stick nach links | statisch erfüllt für vollen Ausschlag, **nicht erfüllt bei kleinem Ausschlag** | M1 |
| 11 | Wechsel Maus ↔ Controller | statisch erfüllt | Beide Quellen sind immer aktiv, es gibt keinen Umschalter. |
| 12 | Keine Errors/Warnings | nicht prüfbar | Der Build ist fehlerfrei. Laufzeit und Typprüfung sind nicht gelaufen. |

Unverändert geblieben (statisch geprüft): A1, W2–W5, K1, T-103, T-105 sowie die Regeln aus T-004/T-006/T-007/T-011. Kein Verbraucher wurde geändert. Für die Tastatur liefert `GetMove`/`IsActionDown` dieselben Werte wie vorher.
- **K1-Diagonale und Tempo:** Tastatur plus Stick bringen kein Mehrtempo. Jede Achse wird auf [-1, 1] geklemmt, und alle Verbraucher (computeTarget:171, GroundMovement:142, Descent:127, Dash/Boost über `.Unit`) begrenzen die Planarlänge auf 1. W plus Stick nach rechts ergibt (1, 1), normiert also 60. Das liegt nicht über dem Wert, den die Tastatur allein erreicht.
- **Konventionen:** `--!strict`, Services oben, `task.*`, keine Magic Numbers (alle Werte stehen in InputConfig/CameraConfig), keine Remotes. Die Ownership ist eingehalten (nur Patrick-Bereiche). Kein Scope-Überhang. Kein IP-Problem.
- **Kollisionen mit Fabian:** keine. DPadUp (Interact), DPadDown (Punktetafel, T-036) und R3 (Lock-on, U2) sind nicht belegt, X/Y bleiben frei. Den Konflikt zwischen dem U2-Flick auf dem rechten Stick und der Kamera hat die Umsetzung korrekt als offenen Punkt notiert.
- **Totzone ohne Umskalieren:** vertretbar. Das Soll springt zwar auf 9 (Flug) bzw. 2,4 Studs/s (Boden), das Ist folgt aber über die Rampe (AccelTime). Spürbar ist das nur als „toter Bereich“ am Stick, das ist Tuning.

### Mängel

**Wichtig**

1. **M1 – Haken: `pureForward` misst absolut statt relativ zur Auslenkung** – `src/client/Movement/Dash.luau:110` und `:148` (seit T-007 vorhanden, erst mit T-008 analog erreichbar). `math.abs(move.X) < Dash.InputDeadzone and move.Z > 0` gilt auch für eine kleine, überwiegend seitliche Auslenkung, z. B. Stick (0,25 rechts, 0,10 vor): Betrag 0,27, also über der Totzone. Der Haken zählt dann als „nur vorwärts“, und wegen ForwardFactor 0 geht er nach **hinten** statt nach rechts. Mit der Tastatur kann das nicht passieren. **Lösung:** auf die normierte Planareingabe prüfen, z. B. `local planar = Vector2.new(move.X, move.Z); pureForward = move.Z > 0 and math.abs(move.X) < deadzone * planar.Magnitude` (im Flug ebenso für `move.Y`). Für die Tastatur bleibt alles gleich: W gibt X = 0, W+D gibt 0,707 > 0,3. Prüfschritt 16 um „Stick leicht schräg nach rechts-vorn + R1 → Haken nach rechts“ ergänzen.
2. **M2 – Stick-Drift wirkt auf Tastaturspieler** – `src/client/Movement/FlightInput.luau:121-126` (Bewegung) und `:109-114` (Kamera). Beide Quellen werden immer addiert. Ein angeschlossener, aber ungenutzter Controller mit Ruherauschen über 0,15 (bei abgenutzten Sticks häufig, die Roblox-Standardtotzone liegt bei 0,2) lässt die Figur dauerhaft mit ≥ 9 Studs/s kriechen, verhindert das Ausgleiten/Schweben (T-106) und dreht die Kamera mit ≥ 27 °/s. Der Spieler sieht dafür keine Ursache. Die Umsetzung nennt das Risiko, sichert aber nicht dagegen ab. **Lösung:** eine aktive Quelle mitführen. Gamepad wird aktiv bei einem Gamepad-Button oder einem Stickbetrag über einer Aktivierungsschwelle (neuer Wert in `InputConfig`, z. B. 0,5), Tastatur bei jedem Tastatur-/Maus-InputBegan bzw. jeder Mausbewegung. Die Sticks nur lesen, solange das Gamepad aktiv ist. Kriterium 11 bleibt erfüllt, weil der Wechsel mit der ersten echten Eingabe passiert. Hinweis: `LastInputType` allein reicht nicht, wenn das Rauschen selbst InputChanged auslöst.
3. **M3 – Kamera-Stick hängt an der Mausfreigabe** – `src/client/Camera/FlightCamera.luau:125-130` (im `else`-Zweig von `isMouseNeededByUi`). Auf diesem Branch tritt das nur bei Menü/Chat auf, und dort liefert `GetCameraStick()` ohnehin 0. Auf `origin/main` erweitert Fabian die Bedingung aber zu `current.freeMouse or isMouseNeededByUi(...)` (Alt-**Toggle**, F-Tabelle: auf dem Controller „–“). Nach dem Merge gilt: Wer einmal Alt gedrückt hat (oder später eine UI freischaltet) und dann zum Controller greift, kann die Kamera nicht drehen, und auf dem Controller gibt es keinen Weg zurück. **Lösung:** den Stick-Block aus dem `else`-Zweig herausnehmen und nur über `GetCameraStick()` (Menü/Chat → 0) steuern. Die Mausdrehung bleibt an die Sperre gebunden.

**Kosmetisch**

4. **K1 – Thumbstick-Ende nicht behandelt** – `src/client/Movement/FlightInput.luau:267-283`. Die Stickwerte kommen nur aus InputChanged. Ein `InputEnded`/Cancel mit veraltetem Wert (das ControlModule behandelt Cancel ausdrücklich) würde den Wert stehen lassen. Nach `WindowFocusReleased` liest ein weiter gehaltener Stick 0, bis er bewegt wird. **Lösung:** zusätzlich bei `InputEnded` für Thumbstick1/2 auf 0 setzen, oder robust pro Abfrage `UserInputService:GetGamepadState(Gamepad1)` lesen statt Ereignisse zu cachen.
5. **K2 – Gamepad-Eingaben trotz UI-Auswahl** – `src/client/Movement/FlightInput.luau:25-31`. `gameProcessed` wird bewusst ignoriert. Wählt der Spieler mit dem Gamepad einen GUI-Knopf aus (`GuiService.SelectedObject`, z. B. bei späteren Menüs von Fabian), löst A gleichzeitig Klick und Sprung/Doppeltipp aus, B Zurück und Sinken. **Lösung:** `GuiService.SelectedObject ~= nil` in `isTextInputActive` aufnehmen (betrifft nur die Gamepad-Navigation). Spätestens mit dem ersten Gamepad-Menü nötig.
6. **K3 – Trigger ohne Hysterese** – `FlightInput.luau:236-250` und `:34-37`. R2/L2 (analog) werden über die Roblox-Schwelle zu Flanken bzw. `IsGamepadButtonDown`. Ein Prellen an der Schwelle kann einen zweiten Schub auslösen (Boost hat nach 0,6 s keinen eigenen Cooldown, nur Energiekosten). Haken (1,0 s) und Kehre (0,5 s) sind durch ihren Cooldown geschützt. Nicht prüfbar ohne Controller. **Lösung:** im Playtest einen halb gedrückten R2 testen. Falls es prellt, die Trigger über `InputChanged` (Position.Z) mit Ein-/Aus-Schwelle in `InputConfig` auswerten. LT als Bremse binär ist designkonform.
7. **K4 – Prüfanleitung unvollständig** – Task-Datei, Tabelle „Manuelle Prüfanleitung“. Sie ist grundsätzlich tauglich (Schritte 1–23 decken alle Kriterien ab, mit klaren Sollwerten). Es fehlen: (a) Tastatur W + Stick voll seitlich → Horizontal ≤ 60 (kein Mehrtempo); (b) Haken mit kleiner Schrägauslenkung (M1); (c) Controller angeschlossen, aber liegend, Spiel nur mit Tastatur → kein Kriechen, keine Kameradrehung (M2); (d) Respawn bei gehaltenem Stick (Wert bleibt, kein Fehler); (e) nach dem Merge mit main: Alt drücken, dann rechter Stick (M3); (f) Schritt 2 „ca. 8“ ohne Toleranz → „8 ±1“.
8. **K5 – Merge-Hinweis FlightCamera** – `src/client/Camera/FlightCamera.luau:13-16`. `origin/main` verschiebt die `CameraConfig`-Zeile und fügt `InputConfig` hinzu, dieser Branch fügt direkt daneben `FlightInput` hinzu. Dazu kommen die benachbarten Änderungen in `update()`. Mit einem Textkonflikt beim Rebase/Merge rechnen und M3 dabei gleich mitlösen. Im PR-Text erwähnen.

### Für Runde 2
M1–M3 beheben und K1/K2 nach Ermessen. Danach Playtest mit Controller nach der ergänzten Prüfanleitung, mindestens die Schritte 1, 3, 4, 6, 9, 12, 16 und die neuen Schritte (a)–(c).
