# T-008: Controller-Steuerung für den Flug

- **Status:** freigegeben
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
  - `IsActionDown(action)`: Tastatur-Taste **oder** Gamepad-Button (`IsGamepadButtonDown(Gamepad1, …)`) aus `InputConfig.Gamepad[action]`; R2/L2 gelten nur als gehalten, wenn die Trigger-Hysterese "gedrückt" meldet **und** `IsGamepadButtonDown` den Trigger als unten meldet. Die Ascend-Sperre (`SuppressAscendUntilRelease`) gilt für die Aktion, nicht für eine Taste: sie wirkt auf Leertaste und A gleich.
  - `Start()`: `InputBegan` meldet Ascend/Boost/Dash/Turn über `NotifyActionPressed`, für Tastatur und für Gamepad1 (A, R2, R1, L1). Doppeltipp (T-101), Ausklinken (T-102/T-103) und Boost/Dash/Turn-Rückrufe laufen dadurch unverändert. `InputChanged` hält die Stickpositionen (Thumbstick1/2); Reset bei `GamepadDisconnected` und `WindowFocusReleased` (kein hängender Stick).
  - Neu: `GetCameraStick(): Vector2` (rechter Stick nach Totzone; Null bei offenem Textfeld/Menü).
- `src/client/Camera/FlightCamera.luau`: pro Render-Schritt `GetCameraStick() × CameraConfig.GamepadTurnSpeed × dt` auf Yaw/Pitch (gleiche Einspeisung wie `AddRotation`, Stick rechts = nach rechts, Stick oben = Blick nach oben, keine Invertierung). Nur bei gesperrter Maus/ohne Menü, wie die Mausdrehung.
- `src/shared/Data/InputConfig.luau`: ab Runde 1 neue Werte `StickActivation`, `TriggerPressThreshold`, `TriggerReleaseThreshold` (siehe PR-Hinweise); `CameraConfig` unverändert. `Dash.luau` (Runde 1, M1) ebenfalls geändert.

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
| 30 | Mit Fabians HUD: per Gamepad-Navigation (Select bzw. Taste "\") eine GUI auswählen, dann wieder verlassen | Solange ein GUI-Objekt ausgewählt ist, sind Flug-Eingaben (auch Tastatur) aus; nach dem Verlassen wirken sie sofort wieder, nichts bleibt hängen |
| 31 | L2/LT im Flug sehr kurz antippen und schnell loslassen (mehrfach), danach R2 und R1 | Die Vollbremsung endet sofort mit dem Loslassen (kein Hängenbleiben); danach sind Schub und Haken wieder möglich. Mit digitalem Controller (falls vorhanden): Schub und Bremse funktionieren ebenfalls |
| 32 | Flug mit Stick voll vor (>= 0,5) halten, währenddessen kurz eine Maustaste klicken | Flug läuft weiter (Rohwert bleibt gespeichert), kein Anhalten. Bei einem Stick unter 0,5 (z. B. 0,4) bleibt das Tempo dagegen nur, bis die Tastatur/Maus aktiv wird: erwartetes Verhalten, mit dem nächsten Stickereignis oder Button wieder aktiv |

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

### Nacharbeit Review Runde 2
- **R2-W1 (Trigger-Fallback, FlightInput.luau):**
  - `InputEnded` gibt R2/L2 immer frei (`triggerDown = false`), auch wenn der letzte Analogwert über der Release-Schwelle lag.
  - `InputBegan` auf einem Trigger zählt als digitaler Druck, wenn `Position.Z >= TriggerPressThreshold` ist **oder** der Trigger noch nie einen Zwischenwert (0 < Z < 1, Merker `hasAnalog`, gesetzt in `InputChanged`) geliefert hat. Digitale Controller/Treiber-Mappings haben damit Schub und Bremse.
  - `isActionHeld` für Trigger: `triggerDown[code] and IsGamepadButtonDown(Gamepad1, code)`. Die Bremse hängt in keinem Pfad (Ended, Disconnect, Fokusverlust, Roblox meldet "nicht unten").
- **R2-K1:** Stick-Rohwerte werden immer gespeichert (kein Verwerfen unter der Schwelle, kein Zurücksetzen beim Quellenwechsel). `readStick` wendet die Aktivierungsschwelle beim Lesen an: bei aktiver Tastatur zählt ein Stick erst ab `StickActivation`; ein Stick ab der Schwelle schaltet in `InputChanged` auf Gamepad. Ein Mausklick bei gehaltenem Stick lässt den Flug weiterlaufen.
- **R2-K2:** Prüfschritt 30 (SelectedObject mit Fabians HUD).
- **R2-K3:** Beschreibung oben nachgezogen; Prüfschritte 31 (L2 kurz antippen) und 32 (Mausklick bei gehaltenem Stick).
- Build: `rojo build` fehlerfrei. Kein Playtest/Controller, keine Luau-Typprüfung.

## Hinweise für den PR-Text
- **Shared geändert (Runde 1):** `src/shared/Data/InputConfig.luau`: neue Werte `StickActivation` 0,5 (Assert > StickDeadzone, <= 1), `TriggerPressThreshold` 0,6 und `TriggerReleaseThreshold` 0,4 (Assert 0 < Release < Press <= 1), je am Ende von Typ und Tabelle ergänzt. Fabians Einträge (`Interact`, `FreeMouse`, `Scoreboard`) werden nicht berührt; Belegung (DPadUp/DPadDown, R3, X/Y) bleibt frei.
- **Merge-Prüfung:** `git merge-tree --write-tree origin/main HEAD` läuft konfliktfrei (erneut geprüft nach Runde 2, Exit 0, Tree 15eafadc…; vorher nach Runde 1; Ausgabe nur der Tree-Hash). Beim Merge von FlightCamera trotzdem auf die `update()`-Umgebung achten (main: `current.freeMouse or isMouseNeededByUi(...)`; der Stick-Block steht hinter dem If/Else, unabhängig davon).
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

## Review Runde 2 (2026-12-16)
Urteil: **ÄNDERUNGEN NÖTIG**. Es fehlt nur noch eine kleine, defensive Ergänzung bei den Triggern (R2-W1). Alles andere ist erledigt oder Kosmetik bzw. eine Playtest-Auflage.

Geprüft: `git diff 6b9ddc8 1a797ff` (FlightInput, FlightCamera, Dash, InputConfig, Task-Datei). `rojo build` ist fehlerfrei. Den merge-tree gegen `origin/main` habe ich nicht selbst ausgeführt. Statisch passt die Angabe: Die neuen InputConfig-Einträge stehen am Ende von Typ und Tabelle, Fabians Einträge liegen in den Keyboard-/Gamepad-Blöcken. Weiterhin kein Playtest und kein Controller.

### Runde-1-Mängel
| Mangel | Urteil | Begründung |
|---|---|---|
| M1 Haken relativ | behoben | `Dash.luau:111` und `:150-152` prüfen relativ zur Planar- bzw. Gesamtlänge. Die Tastatur bleibt identisch: Die Werte sind 0/±1, W ist rein, W+D (0,707) und W+Leertaste (1 > 0,42) nicht, genau wie vorher. Stick (0,25/0,10) ergibt einen Haken nach rechts. |
| M2 Stick-Drift | behoben, Restrisiko R2-K1 | Sticks zählen nur bei aktivem Gamepad. Ein liegender Controller mit Rauschen unter 0,5 bewegt und dreht nichts. Tasten und Buttons beider Quellen lösen weiter immer aus, die Tastatur wird nie gesperrt. |
| M3 Kamera-Stick | behoben | `FlightCamera.luau:126-131` steht hinter dem Maus-If/Else. Nach dem Merge gilt das auch bei Fabians `freeMouse`. Menü und Chat liefern über `GetCameraStick` weiter 0. |
| K1 Thumbstick-Ende | behoben | `InputEnded` setzt Thumbstick1/2 auf 0 (`FlightInput.luau:375-384`). |
| K2 GUI-Auswahl | behoben, Hinweis R2-K2 | `isTextInputActive` enthält `GuiService.SelectedObject` (`:37`). |
| K3 Trigger-Hysterese | umgesetzt, **nicht robust** | siehe R2-W1 |
| K4 Prüfanleitung | behoben | Schritte 24–29 sind ergänzt, Schritt 2 hat eine Toleranz. Zwei Schritte fehlen noch (R2-K3). |
| K5 Merge-Hinweis | behoben | im PR-Abschnitt |

**Regressionen:** keine gefunden.
- Doppeltipp und Ausklinken laufen unverändert über `NotifyActionPressed("Ascend")`. `pressedAction` nimmt für Tastatur und A dieselben Pfade wie in Runde 1. `setSource` setzt nur Stickwerte zurück, nicht `lastAscendTap`/`ascendSuppressed`.
- A1, W2–W5, K1, T-103, T-105, T-004, T-006 und T-011 sind unverändert, weil kein Verbraucher außer Dash angefasst wurde. Für die Tastatur ist Dash (T-007) wertgleich.
- Kein Mehrtempo durch Tastatur plus Stick (Klemme je Achse plus Längenbegrenzung bei den Verbrauchern, wie in Runde 1).

### Zu den Schwerpunkten
- **Trigger nur über Position.Z:** Roblox dokumentiert `Position.Z` als Analogwert für ButtonL2/R2 in InputChanged, der Normalfall funktioniert also. Robust ist es trotzdem nicht. Siehe R2-W1.
- **Quellenwechsel Tastatur → Gamepad über den Stick:** Das Ereignis, das 0,5 überschreitet, wird übernommen (`setSource` und danach `moveStick = position`), die Bewegung geht in diesem Frame nicht verloren. Verloren geht nur der Bereich 0,15–0,5 vor dem Wechsel. Das ist so gewollt und kostet ein paar Frames Anlauf. Ein zweiter, ruhig gehaltener Stick unter 0,5 bleibt bis zur nächsten Änderung bei 0. Das ist vernachlässigbar.
- **Mausklick während des Controller-Spiels:** verschluckt Eingaben, siehe R2-K1.

### Mängel

**Wichtig**

1. **R2-W1 – Trigger: InputBegan/InputEnded ignoriert, kein Fallback** – `src/client/Movement/FlightInput.luau:312-325`, `:371`, `:375-384`. Trigger werden nur dann gedrückt oder losgelassen, wenn InputChanged einen Z-Wert jenseits der Schwellen liefert. Zwei Fehlerfälle:
   - (a) Beim schnellen Loslassen ist das letzte InputChanged z. B. 0,5 (über 0,4), das eigentliche Ende kommt als InputEnded und wird ignoriert. Dann bleibt `triggerDown[L2]` auf true: **Die Vollbremsung hängt** (BrakeAndTurn bremst dauerhaft, Schub und Haken werden im Flug verweigert, weil `IsActionDown("Brake")`). Ein neuer Schub mit R2 ist erst nach einem erneuten Durchdrücken über 0,6 und dem Fallen unter 0,4 möglich.
   - (b) Geräte oder Plattformen, die R2/L2 digital melden (manche generischen bzw. DirectInput-Controller, Treiber-Mappings), liefern kein oder nur 0/1-Z. Ohne Z geht am Controller weder Schub noch Bremse.

   Der Fehler bricht Kriterium 9 und ist ohne Controller nicht auszuschließen. **Lösung**, wenige Zeilen:
   - In `InputEnded` für `isTrigger(code)` `triggerDown[code] = false` setzen.
   - In `InputBegan` für einen Trigger: Liegt `input.Position.Z >= TriggerPressThreshold` vor oder hat dieser Trigger noch nie einen Analogwert geliefert (Merker `hasAnalog[code]`, gesetzt beim ersten InputChanged mit 0 < Z < 1), dann `onTriggerChanged(code, 1)` als digitalen Druck werten.
   - Alternativ bzw. zusätzlich in `isActionHeld` für Trigger: `triggerDown[code] == true and UserInputService:IsGamepadButtonDown(GAMEPAD, code)` (gedrückt nur, solange auch Roblox „unten“ meldet). Das hebt (a) sicher auf.

**Kosmetisch / Auflagen**

2. **R2-K1 – Wechsel zur Tastatur verwirft gehaltene Sticks** – `FlightInput.luau:85-87` (`setSource` → `resetSticks`), `:342`, `:359-363`. Ein Mausklick oder Tastendruck mitten im Controller-Spiel (z. B. versehentlich, später Kampf-Maustasten, Tab für die Punktetafel) setzt beide Sticks auf 0. Sie zählen erst wieder ab einem InputChanged mit ≥ 0,5. Ein ruhig am Anschlag gehaltener Stick kann dann ohne neue Ereignisse stehen bleiben, und ein Stick bei 0,4 (langsamer Flug) bleibt tot, bis er weiter ausgelenkt wird. Das ist selten und durch Bewegen des Sticks behebbar. **Vorschlag:** Rohwerte immer speichern (nicht beim Wechsel löschen, nicht unter der Schwelle verwerfen) und nur beim Lesen begrenzen: `readStick` liefert bei aktiver Tastatur 0, wenn `raw.Magnitude < StickActivation`, sonst den Wert nach Totzone. Prüfschritt ergänzen: Flug mit Stick voll vor, kurz Maustaste klicken → Flug läuft weiter.
3. **R2-K2 – `SelectedObject` sperrt auch die Tastatur** – `FlightInput.luau:37`. Bleibt eine GUI-Auswahl stehen (Gamepad-Navigation, „\“-Taste auf der Tastatur), sind auch Tastatur-Flug und Doppeltipp aus. Das ist als UI-Modus vertretbar, sollte aber im Playtest mit Fabians HUD einmal geprüft werden (ButtonSelect bzw. „\“ drücken und wieder verlassen).
4. **R2-K3 – Prüfanleitung und Doku** – Task-Datei. In der Umsetzung (Abschnitt „Geänderte Dateien“, `IsActionDown` mit `IsGamepadButtonDown`, Zeile 60, und die `Start()`-Beschreibung) ist der Trigger- und Quellenpfad veraltet, das bitte nachziehen. In der Prüfanleitung fehlen: (a) L2 kurz und schnell antippen bzw. loslassen → Bremse endet sofort, danach sind Schub und Haken wieder möglich (R2-W1a); (b) Mausklick bei gehaltenem Stick (R2-K1).

### Für Runde 3
R2-W1 beheben. R2-K1 bis R2-K3 nach Ermessen. Danach ist eine Freigabe mit der Auflage Controller-Playtest (Schritte 9, 15, 17, 29 und die neuen Schritte) zu erwarten.

## Review Runde 3 (2026-12-16)
Urteil: **FREIGEGEBEN, mit Auflage Controller-Playtest**

Geprüft: `git diff 2d1ab2c 3dc3d30` (nur `FlightInput.luau` und die Task-Datei). `rojo build` ist fehlerfrei. Weiterhin kein Playtest und kein Controller, alle Urteile sind statisch.

### Runde-2-Mängel
| Mangel | Urteil | Begründung |
|---|---|---|
| R2-W1 Trigger-Fallback | behoben | `InputEnded` gibt R2/L2 frei (`FlightInput.luau:396-397`). `InputBegan` zählt als digitaler Druck, wenn Z ≥ 0,6 ist oder der Trigger noch keinen Zwischenwert geliefert hat (`:342-349`). `isActionHeld` verlangt zusätzlich `IsGamepadButtonDown` (`:94-96`). |
| R2-K1 Stick-Rohwerte | behoben | Die Rohwerte werden immer gespeichert, `readStick` wendet `StickActivation` nur bei aktiver Tastatur an (`:146-155`), `setSource` setzt nichts mehr zurück. Drift unter 0,5 bleibt bei Tastaturspielern wirkungslos. Ein Mausklick bei gehaltenem Stick (≥ 0,5) unterbricht den Flug nicht. |
| R2-K2 SelectedObject | als Prüfschritt 30 übernommen | Das Verhalten ist so gewollt. |
| R2-K3 Doku/Prüfanleitung | behoben | Die Beschreibung ist nachgezogen, die Schritte 31 und 32 sind ergänzt. |

### Hängen und Doppelauslösung (statisch durchgespielt)
- **Bremse hängt:** in keinem Pfad. „Gehalten“ verlangt immer auch `IsGamepadButtonDown`. Die Bremse endet bei Ended, Disconnect, Fokusverlust oder wenn Roblox „nicht unten“ meldet.
- **Schub hängt:** nicht möglich. Der Schub ist flankenbasiert, Boost liest `IsActionDown("Boost")` nicht. Ein stehengebliebenes `triggerDown` würde höchstens die nächste Flanke verzögern. Das ist durch InputEnded abgedeckt, ersatzweise auch durch den nächsten Wert unter 0,4.
- **InputBegan und InputChanged im selben Frame:**
  - InputBegan (digitaler Druck) und danach InputChanged mit Z ≥ 0,4: kein zweiter Druck (`wasDown`).
  - InputChanged mit einem Zwischenwert zuerst: `hasAnalog` ist gesetzt, InputBegan unter 0,6 löst nicht aus.
  - Digitaler Controller (Z nur 0 oder 1): `hasAnalog` bleibt false, die Hysterese arbeitet mit 0 und 1 korrekt.
- **Doppelauslösung beim ersten Druck eines analogen Triggers:** einmal pro Sitzung möglich, siehe R3-K1. Folgenlos für den Schub, weil Boost während eines laufenden Schubs (0,6 s) verweigert wird.

**Regressionen:** keine. Doppeltipp, Ausklinken und Ascend-Sperre sind unverändert (A geht weiter über `pressedAction`). Tastaturpfade sind nicht berührt. Keine weiteren Verbraucher geändert. A1, W2–W5, K1, T-103, T-105, T-004, T-006, T-007 und T-011 sind unverändert. Konventionen sind eingehalten, alle neuen Werte stehen in InputConfig mit Assert.

### Mängel (nur Kosmetik)
1. **R3-K1 – Erster Druck eines analogen Triggers kann früh und doppelt auslösen** – `src/client/Movement/FlightInput.luau:342-349`. Kommt InputBegan vor dem ersten InputChanged mit niedrigem Z (z. B. 0,1), wird der Druck digital gewertet. Der Schub löst also schon bei leichtem Antippen aus. Das folgende InputChanged mit 0,3 gibt den Trigger frei, Z ≥ 0,6 drückt ihn erneut. Für den Schub ist das folgenlos (Boost läuft gerade), die Bremse flackert einen Frame. **Vorschlag:** In InputBegan bei 0 < Z < 1 `hasAnalog[code] = true` setzen und nicht digital werten. Digital werten nur, wenn Z ≥ Press oder (`not hasAnalog` und Z ≤ 0 oder Z ≥ 1).
2. **R3-K2 – `hasAnalog` überlebt einen Controllerwechsel** – `FlightInput.luau:76-79`. `resetGamepad` leert `triggerDown`, aber nicht `hasAnalog`. Wird in derselben Sitzung ein analoger Controller gegen einen digitalen ohne InputChanged getauscht, gehen dessen R2/L2 nicht. Das ist sehr selten. **Vorschlag:** `table.clear(hasAnalog)` bei `GamepadDisconnected`.

### Auflage (vor dem Merge)
Controller-Playtest nach der Prüfanleitung, mindestens die Schritte 1, 3, 4, 6, 9, 12, 15, 16, 17 und 24–32. Besonders prüfen:
- dass Roblox für R2/L2 `Position.Z` liefert,
- ab welcher Tiefe `IsGamepadButtonDown` „unten“ meldet (sie muss bei ≤ 0,6 liegen, sonst braucht die Bremse tieferes Drücken),
- Schritt 31 (L2 kurz antippen).

Ergebnisse in der Task-Datei nachtragen. R3-K1 und R3-K2 nach Ermessen beheben, gern zusammen mit Playtest-Befunden.
