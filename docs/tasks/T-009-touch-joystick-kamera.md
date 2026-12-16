# T-009: Touch – dynamischer Joystick und Kamera-Ziehen

- **Status:** umgesetzt
- **Owner:** Patrick
- **Branch:** feature/T-009-touch-joystick
- **Abhängig von:** T-003, T-101 (Bodengang; Standard-Controls dort bereits deaktiviert)
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-pro-plattform-vorschlag--siehe-offene-entscheidung-f4

## Ziel
Auf Handy/Tablet kann der Spieler mit dem linken Daumen laufen bzw. fliegen und mit dem rechten die Kamera drehen.
Keine Wischgesten – nur Joystick und Ziehen.

## Umfang
- Roblox-Standard-Touchsteuerung (Standard-Thumbstick, Sprung-Button) ist seit T-101 deaktiviert; sicherstellen,
  dass sie auch auf Touch-Geräten nicht sichtbar ist. Den Sprung übernimmt unser „hoch“-Button aus T-010.
- **Dynamischer Joystick** in der linken Bildschirmhälfte (neuer Wert `InputConfig.TouchLeftZoneWidth`): erscheint dort,
  wo der Daumen aufsetzt, Radius `InputConfig.TouchJoystickRadius`; Auslenkung → Bewegungsvektor in `FlightInput`
  (analog wie Controller-Stick, gleiche Totzone). Wirkt in allen Zuständen (Laufen, Flug, Segelabstieg).
  Verschwindet beim Loslassen.
- **Kamera-Ziehen** in der rechten Hälfte: Ziehen dreht die Kamera um Delta × `CameraConfig.TouchSensitivity`;
  Touches, die auf einem Button (T-010) starten, drehen die Kamera nicht.
- Multitouch: Joystick und Kamera gleichzeitig nutzbar; jeder Touch wird seiner Zone beim Aufsetzen fest zugeordnet.
- Joystick-Optik: Platzhalter (zwei halbtransparente Kreise aus Frames + `UICorner`), keine Bild-Assets.
- Springen, Steigen/Sinken und Flug an/aus auf Touch: in T-010 (Buttons).
- **Nicht** Teil dieses Tasks: Aktions-Buttons (T-010), finale Optik (Brief A-002).

## Betroffene Dateien (geplant)
- `src/client/Movement/TouchJoystick.luau` (neu)
- `src/client/Movement/FlightInput.luau`
- `src/client/Camera/FlightCamera.luau` (Touch-Delta einspeisen)
- `src/shared/Data/InputConfig.luau` (`TouchLeftZoneWidth` neu – shared, im PR erwähnen)
- Hinweis: Die Joystick-GUI liegt bewusst in `Movement/` (Eingabe, nicht HUD). Zonen-Masse stehen in
  `InputConfig`, damit Fabians HUD (T-005) sie meiden kann.

## Akzeptanzkriterien (im Playtest prüfbar, Studio-Device-Emulator „iPhone“ und echtes Gerät per Team Test)
- [ ] Roblox-Standard-Thumbstick und -Sprungbutton sind nicht sichtbar.
- [ ] Daumen links aufsetzen: Joystick erscheint zentriert am Aufsetzpunkt; voll nach oben ziehen = Bodengang 16 ±1 Studs/s vorwärts.
- [ ] Im Flug (Zustand per `StartState = "Flight"` lokal herstellen, solange T-010 fehlt): voll nach oben = 60 ±2 Studs/s.
- [ ] Loslassen: Joystick verschwindet, Spieler verhält sich wie bei Tastatur (Flug: gleitet aus, 60 → < 1 Stud/s in 3,0 ±0,3 s, sobald T-106 gemerged ist; davor < 1 Stud/s in ≤ 0,7 s).
- [ ] Ziehen in der rechten Hälfte dreht die Kamera; 360° sind mit 2–3 Zügen über die Bildschirmbreite möglich.
- [ ] Gleichzeitig links Joystick und rechts Kamera ziehen funktioniert ohne Springen oder Vertauschen.
- [ ] Ein Touch, der links startet und nach rechts wandert, bleibt Joystick (dreht nicht die Kamera).
- [ ] Am PC (ohne Touch) erscheint kein Joystick.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| InputConfig.TouchJoystickRadius | 60 px | Planner (Tuning) |
| InputConfig.TouchLeftZoneWidth | 0,5 (Bildschirmanteil) | Planner (Tuning, neu) |
| CameraConfig.TouchSensitivity | 0,4 °/Pixel | Planner (Tuning) |

---
## Umsetzung
**Stand:** umgesetzt (Implementer, 2026-12-16). Ohne Studio-MCP: Verifikation nur statisch und per `rojo build`; **kein Kriterium per Playtest geprüft** (siehe Prüfanleitung unten, die manuell durchzuführen ist).

### Geänderte Dateien
- `src/client/Movement/TouchJoystick.luau` (neu): liest Touches, Zonen-Zuordnung, Joystick-GUI; meldet an FlightInput.
- `src/client/Movement/FlightInput.luau`: dritte Quelle "Touch" (`SetTouchStick`, `AddTouchLook`, `ConsumeTouchLook`, `GetActiveSource`, `OnSourceChanged`, `export type Source`).
- `src/client/Camera/FlightCamera.luau`: +6 Zeilen, liest `ConsumeTouchLook()` und ruft `addLook` (Pixel x `TouchSensitivity`).
- `src/client/init.client.luau`: `TouchJoystick.Start()`.
- `src/shared/Data/InputConfig.luau` (shared): neu `TouchLeftZoneWidth`, `TouchKnobFraction`, `TouchEdgeMargin`, `TouchDisplayOrder` plus Asserts. `TouchJoystickRadius` und `CameraConfig.TouchSensitivity` existierten schon.

### Kernentscheidungen
- **Aktive Quelle:** `FlightInput.setSource("Touch")` passiert nur bei `InputBegan` mit `UserInputType.Touch` (auch auf einem Button, auch wenn `gameProcessed`). Bewegung, Beschleunigungssensor, Mausbewegung wechseln nie. Tasten/Mausbuttons -> Keyboard, Gamepad-Button/Stick >= `StickActivation`/Trigger -> Gamepad. Beim Verlassen von Touch werden Joystick- und Ziehwerte in FlightInput geleert, und `OnSourceChanged` lässt TouchJoystick alle Touch-Rollen verwerfen und die GUI verstecken.
- **GetMove:** genau eine Stick-Quelle: bei Touch der Joystick (gleiche `StickDeadzone`, kein Umskalieren, Länge <= 1), sonst der Controller-Stick wie in T-008. Der Controller-Pfad ist unverändert (Tastatur-Achsen addieren sich wie bisher). Ein driftender Controller (< `StickActivation`) wird auch unter Touch ignoriert, ein Touch-Wert zählt nie bei Tastatur/Gamepad. Y (Steigen/Sinken) bleibt Tasten/Buttons (T-010).
- **Kamera-Ziehen:** Pixeldeltas (`input.Delta`) werden in FlightInput aufsummiert und von FlightCamera einmal pro Render-Schritt per `ConsumeTouchLook()` abgeholt (frameratenunabhängig, wie Mausdelta; Vorzeichen wie Maus: rechts = Yaw +, Finger runter = Blick runter). `ConsumeTouchLook` leert immer und liefert 0 ohne Touch als Quelle oder bei Chat/Menü. Unabhängig von Mausfreigabe.
- **Zonen:** `X < TouchLeftZoneWidth x ViewportSize.X` = Joystick, sonst Kamera; Rolle bleibt bis zum Loslassen (links gestartet, nach rechts gewandert = bleibt Joystick). Je Rolle ein Touch. `gameProcessed`-Touches (Buttons aus T-010, Chat, Roblox-Menü) werden ignoriert -> drehen die Kamera nicht.
- **Joystick:** erscheint am Aufsetzpunkt (Mittelpunkt wird um Radius + `TouchEdgeMargin` nach innen geschoben, damit der Kreis im Bild bleibt; Auslenkung relativ zum geschobenen Mittelpunkt), Radius `TouchJoystickRadius` = 60, Griff bewegt sich begrenzt auf den Radius. GUI wird erst beim ersten Touch angelegt (am PC entsteht nie etwas), `ResetOnSpawn = false`, `Active = false`.
- **Aufräumen:** `releaseAll()` bei Tod/Respawn (`CharacterRemoving`), Roblox-Menü (`MenuOpened`), Fensterfokus-Verlust und Quellenwechsel. `TouchJoystick.Stop()` trennt alle Verbindungen und zerstört die GUI. Nach Respawn muss der Finger einmal neu aufsetzen (aufliegende Finger werden verworfen).
- **Standard-Touch-Steuerung:** nichts Neues nötig. `MovementState.disableDefaultControls` (T-101) ruft `GetControls():Disable()` beim Start und bei jedem Wechsel der Geräteklasse (Touch eingeschlossen) auf; das blendet Standard-Thumbstick und -Sprungbutton aus.

### Annahmen zum Layout (Bezug zu Fabians HUD, nicht verändert)
- Fabians HUD-ScreenGuis haben `DisplayOrder` 3 (Lebensleiste), 4 (Schub), 5 (Minimap), 6 (CrystalHud). Der Joystick liegt bei 2 (`InputConfig.TouchDisplayOrder`), **unter** allen HUD-Elementen: er verdeckt nie ein HUD-Element, höchstens liegt der halbtransparente Kreis dahinter.
- Das HUD-Layout (GDD "Game-UI im Match") hält "Joystick links unten und Aktionsknöpfe rechts unten" frei. Die untere Mittelspalte (Trage-Anzeige, Schub, Leben) liegt um die Bildmitte; die linke Zone endet bei 0,5, überlappt sie also nur mit der linken Hälfte der Spalte. Ein dort aufgesetzter Daumen bleibt Joystick (HUD-Frames sind nicht `Active`). Bei Bedarf `TouchLeftZoneWidth` senken, ohne Code zu ändern.
- Kamera-Zone = rechte Hälfte inkl. Minimap (oben rechts) und dem Platz für T-010-Buttons. Minimap/Frames sind nicht `Active`: Ziehen darüber dreht die Kamera. Tippen auf Teamscores (T-036, Button, `gameProcessed`) dreht die Kamera nicht. **Sollte Fabian die Minimap oder andere HUD-Elemente `Active`/anklickbar machen, werden Touches darauf automatisch ausgeklammert.**
- Annahme: `InputObject.Position` für Touches liegt im Raum einer ScreenGui mit `IgnoreGuiInset = false` (wie die HUD-GUIs). Muss im Emulator bestätigt werden (Prüfschritt 3: Kreis erscheint exakt unter dem Finger).
- Annahme: Der Emulator sendet für Klicks nur `Touch` und keine `MouseButton1`-Ereignisse. Sonst würde ein Klick die Quelle auf Tastatur setzen und den Joystick sofort wieder verwerfen; dann am echten Gerät prüfen und den Befund melden.

### Prüfanleitung (manuell, mit Erwartungswerten)
Voraussetzung: Rojo läuft, Dev-Place verbunden. Debug-Overlay (Tempo) und Console offen. Für Flug-Prüfungen lokal `States.StartState = "Flight"` setzen (T-010 fehlt noch), Werte Boden 16 ±1, Flug 60 ±2 Studs/s.

**A. Studio-Geräte-Emulator** (Test -> Device -> z. B. "iPhone 14", Querformat; zusätzlich Hochformat und ein Tablet; Play starten)
1. Kein Roblox-Standard-Thumbstick und kein Sprungbutton sichtbar (auch nicht nach dem Wechsel des Geräts im Emulator mitten im Spiel). Erwartung: nur HUD.
2. Ohne Berührung: kein Joystick-Kreis sichtbar.
3. Links in die Mitte der linken Hälfte tippen/halten. Erwartung: Kreis (Durchmesser 120 px) erscheint genau unter dem Finger, kleiner Griff in der Mitte. Nahe am linken/unteren Rand aufsetzen: Kreis wird nach innen geschoben, bleibt ganz im Bild.
4. Am Boden: Maus (Finger) bis zum Radius nach oben ziehen. Erwartung: Charakter läuft vorwärts (Kamerarichtung) mit 16 ±1 Studs/s; halber Ausschlag (30 px) = 8 ±1 (Totzone 15 % = 9 px: darunter keine Bewegung). Griff bleibt am Kreisrand, auch bei weiterem Ziehen.
5. Loslassen: Kreis verschwindet sofort; Charakter ist in <= 0,7 s unter 1 Stud/s (Boden). Flug (StartState Flight): voll nach oben = 60 ±2; Loslassen = gleitet aus wie bei Tastatur (60 -> < 1 in 3,0 ±0,3 s, sobald T-106 gemerged ist).
6. Seitlich/rückwärts ziehen: Charakter läuft nach rechts/links/hinten relativ zur Kamera (Flug: wie WASD).
7. Rechts ziehen (Finger von rechts nach links über die rechte Hälfte): Kamera dreht sich mit; 0,4 °/px, also ca. 160° je Zug über 400 px. Erwartung: 360° in 2–3 Zügen. Finger nach unten = Blick nach unten, begrenzt bei 80°. Beim Kameraziehen erscheint kein Joystick.
8. Beide Daumen gleichzeitig (Emulator: Multitouch mit Alt/Strg+Klick je nach Version; sonst nur am echten Gerät prüfbar): links halten und rechts ziehen. Erwartung: Charakter läuft weiter, Kamera dreht, kein Sprung, keine Vertauschung.
9. Touch links starten und weit nach rechts über die Mitte hinaus ziehen. Erwartung: bleibt Joystick (Griff am Rand in Richtung rechts), die Kamera dreht sich nicht.
10. Touch rechts starten und nach links über die Mitte ziehen. Erwartung: bleibt Kamera-Ziehen, kein Joystick.
11. Auf Tippen von Teamscores/HUD-Buttons (Punktetafel, T-036 sobald auf main) tippen: dreht nicht die Kamera, kein Joystick (nur wenn Element `Active`/Button ist; sonst siehe Annahme).
12. Quellenwechsel: Joystick halten und dazu W drücken (Emulator-PC-Tastatur). Erwartung: Joystick verschwindet, Bewegung folgt nur der Tastatur; nach Loslassen von W läuft nichts weiter (kein Touch-Drift). Danach erneut links berühren: Joystick wirkt wieder, Tastatur zählt nur additiv beim Drücken.
13. Mit angeschlossenem Controller (falls vorhanden): während Touch aktiv ist, linken Stick locker liegen lassen (< 50 %): keine Wirkung. Stick > 50 % bewegen: Quelle wird Gamepad, Joystick-Kreis verschwindet. Danach Touch: wird wieder Touch.
14. Tod/Respawn (Lebenspunkte auf 0, z. B. per Befehlsleiste `game.Players.LocalPlayer.Character.Humanoid.Health = 0`) bei gehaltenem Finger: Joystick verschwindet, nach Respawn keine Fremdbewegung; Finger loslassen, neu aufsetzen: Joystick und Kamera funktionieren wieder (kein doppelter ScreenGui "KickAscendantsTouchJoystick" im PlayerGui: genau 1).
15. Roblox-Menü (Esc/Menü-Button) bei gehaltenem Finger öffnen: Joystick verschwindet, kein Drehen/Laufen im Menü.
16. PC ohne Emulator (normaler Play): kein Joystick, kein Zugriff auf Touch, Tastatur und Maus unverändert (WASD 16/60, Maus dreht), Controller wie in T-008. Im Explorer kein `KickAscendantsTouchJoystick` im PlayerGui, solange nie getippt wurde.
17. Console: keine Errors/Warnings über die gesamte Sitzung.

**B. Echtes Handy/Tablet** (Team Test oder Veröffentlichung im Dev-Place, "Play on phone")
18. Schritte 1–10, 12, 14, 15, 17 wiederholen. Zusätzlich: Hochformat/Querformat drehen (Zone folgt der Bildschirmbreite); Daumen am unteren/linken Rand (Kreis bleibt komplett sichtbar, nicht von Notch/Home-Indikator abgeschnitten); beide Daumen gleichzeitig mehrere Sekunden (Schritt 8) ohne Hängenbleiben; App in den Hintergrund und zurück (kein hängender Joystick); Drei-Finger-Berührung (dritter Finger wird ignoriert); Gefühl: Sensibilität 0,4 °/px passend? (Befund als Tuning-Notiz).
19. Standard-Roblox-Steuerung: kein sichtbarer Thumbstick/Sprungbutton auch nach Respawn und nach Wechsel Quer/Hoch.

### Statische Prüfung (durchgeführt)
- `rojo build -o ...\scratchpad\t009.rbxlx`: erfolgreich.
- `git merge-tree --write-tree origin/main HEAD`: konfliktfrei (Tree `0c92de4b...` ohne Konfliktmeldung, vor dem Commit; Ergebnis nach dem Commit siehe Meldung).
- Keine Luau-Analyse (kein luau-analyze/Studio), daher Typfehler zur Laufzeit nicht ausgeschlossen.

### Ergebnis pro Kriterium
Alle Kriterien sind **nicht per Playtest geprüft** (kein Studio-MCP, kein Gerät). Statisch gilt:
- Standard-Thumbstick/Sprungbutton unsichtbar: statisch ok (T-101-Mechanismus deckt Touch ab), ungeprüft.
- Joystick am Aufsetzpunkt, Boden 16 / Flug 60 / Loslassen: statisch ok (analoger Wert, Verbraucher unverändert), ungeprüft.
- Kamera 360° in 2–3 Zügen: rechnerisch ok (0,4 °/px; 400 px = 160° bei ca. 800 px Breite), ungeprüft.
- Multitouch, Zonenbindung, PC ohne Joystick: statisch ok, ungeprüft.
- Console ohne Fehler: ungeprüft.

### Hinweise für den PR-Text
- **Shared:** `src/shared/Data/InputConfig.luau` ergänzt um `TouchLeftZoneWidth` (0,5), `TouchKnobFraction` (0,45), `TouchEdgeMargin` (12 px), `TouchDisplayOrder` (2) und Asserts. `TouchJoystickRadius` unverändert.
- Fabians Dateien unverändert; der Joystick liegt per `DisplayOrder` unter dem HUD.
- `FlightInput` bekommt die öffentliche API `GetActiveSource`, `OnSourceChanged`, `SetTouchStick`, `AddTouchLook`, `ConsumeTouchLook` (T-010 kann `GetActiveSource` nutzen, um Buttons nur bei Touch einzublenden).

## Notizen für Planner
- T-010 (Buttons): Buttons muessen `Active` bzw. TextButton/ImageButton sein, damit ihre Touches als `gameProcessed` gelten und nicht die Kamera drehen; `FlightInput.GetActiveSource()` zeigt, ob Touch aktiv ist (Buttons nur dann einblenden).
- Kampf (Lock-Button, Ziel-Icons am Rand, U2): ebenfalls als Buttons anlegen; tippbare Ziel-Icons duerfen die Kamera-Zone nicht stoeren.
- Offen: Emulator-/Geraetetest steht aus (siehe Pruefanleitung), v. a. Touch-Koordinatenraum (Topbar-Inset) und ob der Emulator zusaetzlich MouseButton-Ereignisse sendet.

## Review
<!-- reviewer -->
