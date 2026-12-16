# T-009: Touch – dynamischer Joystick und Kamera-Ziehen

- **Status:** freigegeben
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
- Plan B (Review M2): Falls Emulator/Gerät zum Touch zusätzlich `MouseButton1` melden, schaltet das nicht von Touch weg, solange `TouchEnabled and not MouseEnabled` gilt, ein Finger aufliegt oder das letzte Touch-Ereignis höchstens `InputConfig.TouchMouseEchoWindow` (0,5 s) her ist. Echte Tasten schalten weiter um.

### Prüfanleitung (manuell, mit Erwartungswerten)
Voraussetzung: Rojo läuft, Dev-Place verbunden. Debug-Overlay (Tempo) und Console offen. Für Flug-Prüfungen lokal `States.StartState = "Flight"` setzen (T-010 fehlt noch), Werte Boden 16 ±1, Flug 60 ±2 Studs/s.

**A. Studio-Geräte-Emulator** (Test -> Device -> z. B. "iPhone 14", Querformat; zusätzlich Hochformat und ein Tablet; Play starten)
1. Kein Roblox-Standard-Thumbstick und kein Sprungbutton sichtbar (auch nicht nach dem Wechsel des Geräts im Emulator mitten im Spiel). Erwartung: nur HUD.
2. Ohne Berührung: kein Joystick-Kreis sichtbar.
3. Links in die Mitte der linken Hälfte tippen/halten. Erwartung: Kreis (Durchmesser 120 px) erscheint genau unter dem Finger, kleiner Griff in der Mitte. Nahe am linken/unteren Rand aufsetzen: Kreis wird nach innen geschoben, bleibt ganz im Bild.
3b. Randfall (Review M1): Daumen in der Ecke unten links (z. B. 20 px vom linken und unteren Rand) aufsetzen und nicht ziehen. Erwartung: Kreis erscheint ganz im Bild (nach innen geschoben, Griff liegt dann zum Aufsetzpunkt versetzt), aber der Charakter bewegt sich NICHT (Tempo 0), bis der Finger mindestens 9 px zieht. Ziehen 60 px nach oben vom Aufsetzpunkt aus = volle Auslenkung (16 ±1 am Boden).
3c. Zeiger (Review M3): Im Emulator nach dem ersten Touch die Maus ohne Klick bewegen. Erwartung: Zeiger ist frei beweglich (nicht in der Bildmitte gesperrt), die Kamera dreht sich dadurch nicht. Danach W drücken: Quelle Tastatur, Zeiger wieder gesperrt, Maus dreht wie gewohnt.
3d. Maus-Echo (Review M2): Falls der Emulator pro Tipp zusätzlich MouseButton1 meldet: Joystick bleibt trotzdem sichtbar und wirksam (kein sofortiges Verschwinden). Eine echte Tastatur-Taste schaltet weiterhin um.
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
14. Tod/Respawn (Lebenspunkte auf 0, z. B. per Befehlsleiste `game.Players.LocalPlayer.Character.Humanoid.Health = 0`) bei gehaltenem Finger: Joystick verschwindet sofort beim Tod (Humanoid.Died, nicht erst beim Respawn), nach Respawn keine Fremdbewegung; Finger loslassen, neu aufsetzen: Joystick und Kamera funktionieren wieder (kein doppelter ScreenGui "KickAscendantsTouchJoystick" im PlayerGui: genau 1).
15. Roblox-Menü (Esc/Menü-Button) bei gehaltenem Finger öffnen: Joystick verschwindet, kein Drehen/Laufen im Menü.
16. PC ohne Emulator (normaler Play): kein Joystick, kein Zugriff auf Touch, Tastatur und Maus unverändert (WASD 16/60, Maus dreht), Controller wie in T-008. Im Explorer kein `KickAscendantsTouchJoystick` im PlayerGui, solange nie getippt wurde.
17. Console: keine Errors/Warnings über die gesamte Sitzung.

**B. Echtes Handy/Tablet** (Team Test oder Veröffentlichung im Dev-Place, "Play on phone")
18. Schritte 1–10, 12, 14, 15, 17 wiederholen. Zusätzlich: Hochformat/Querformat drehen (Zone folgt der Bildschirmbreite); Daumen am unteren/linken Rand (Kreis bleibt komplett sichtbar, nicht von Notch/Home-Indikator abgeschnitten); beide Daumen gleichzeitig mehrere Sekunden (Schritt 8) ohne Hängenbleiben; App in den Hintergrund und zurück (kein hängender Joystick); Drei-Finger-Berührung (dritter Finger wird ignoriert); Gefühl: Sensibilität 0,4 °/px passend? (Befund als Tuning-Notiz).
19. Standard-Roblox-Steuerung: kein sichtbarer Thumbstick/Sprungbutton auch nach Respawn und nach Wechsel Quer/Hoch.

### Statische Prüfung (durchgeführt)
- `rojo build -o ...\scratchpad\t009.rbxlx`: erfolgreich.
- `git merge-tree --write-tree origin/main HEAD`: nach Review Runde 1 erneut geprüft, Ergebnis siehe Commit-Meldung (Koordinator hatte ce2df7f konfliktfrei bestätigt; `TouchJoystick.Start()` steht am Ende der Start-Liste).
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
- T-036 (U4): "Tipp auf Teamscores" muss ein `TextButton`/`Active`-Element sein, sonst startet ein Tipp auf der linken Hälfte der Teamscores einen Joystick und auf der rechten ein Kamera-Ziehen.
- Safe-Area (Review M6): seitliche/untere Insets (Notch, Home-Indikator) sind nicht gesondert berücksichtigt, betrifft nur die Optik; im Emulator "iPhone quer" prüfen (Schritt 3).
- Offen: Emulator-/Geraetetest steht aus (siehe Pruefanleitung), v. a. Touch-Koordinatenraum (Topbar-Inset) und ob der Emulator zusaetzlich MouseButton-Ereignisse sendet.

## Review
<!-- reviewer -->

### Review Runde 1 (2026-12-16)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff 095d622 ce2df7f` (alle 6 Dateien), `rojo build` (erfolgreich), GDD auf Branch und `origin/main`
(Kamera/Steuerung pro Plattform, Game-UI im Match, U1–U4), HUD-Module auf `origin/main` (DisplayOrder, `Active`).
Ohne Studio-MCP und ohne Gerät: **kein Kriterium per Playtest geprüft**. `git merge-tree` fällt unter die
git-merge-Sperre und wurde nicht ausgeführt. Der Merge wurde statisch aus den drei Dateiständen eingeschätzt.

#### Akzeptanzkriterien
| Kriterium | Ergebnis | Begründung |
|---|---|---|
| Standard-Thumbstick/-Sprungbutton unsichtbar | nicht prüfbar (statisch ok) | `MovementState.disableDefaultControls` läuft beim Start und bei jedem Wechsel der Geräteklasse, Touch eingeschlossen (`deviceClass`). Unverändert seit T-101 |
| Joystick zentriert am Aufsetzpunkt, voll oben = 16 ±1 | **nicht erfüllt am Rand**, sonst statisch ok | In der Bildmitte ok. Im 72-px-Randstreifen links und unten wird der Mittelpunkt verschoben und der Stick sofort ausgelenkt, siehe M1 |
| Flug voll oben = 60 ±2 | nicht prüfbar (statisch ok) | Gleicher `GetMove`-Pfad wie beim Controller-Stick. Auslenkung auf 1 begrenzt |
| Loslassen: verschwindet, gleitet aus wie Tastatur | nicht prüfbar (statisch ok) | `onInputEnded` setzt Zero und blendet aus. Die Verbraucher sind unverändert |
| Kamera-Ziehen, 360° in 2–3 Zügen | nicht prüfbar (rechnerisch ok) | 0,4 °/px, 360° = 900 px. Bei 844 px Breite (iPhone quer) sind das ca. 1,1 Züge über die volle Breite bzw. ca. 2,1 über die rechte Hälfte. Vorzeichen wie bei der Maus |
| Joystick und Kamera gleichzeitig | nicht prüfbar (statisch ok) | Zuordnung über die InputObject-Identität, je Rolle ein Touch |
| Touch links → rechts bleibt Joystick | nicht prüfbar (statisch ok) | Rolle wird nur in `onInputBegan` vergeben |
| PC ohne Touch: kein Joystick | nicht prüfbar (statisch ok) | GUI entsteht erst in `beginJoystick`. Ohne Touch läuft kein Code |
| Keine Errors/Warnings | nicht prüfbar | Keine Luau-Analyse verfügbar. Kein offensichtlicher Typfehler gefunden (`FlightInput.Source` ist exportiert) |

#### Unverändert geblieben (geprüft)
A1, W2–W5, K1, T-103, T-105 sowie die Regeln aus T-004/T-006/T-007/T-011: Der Diff berührt weder FlightController
noch MovementState, Boost, Dash, BrakeAndTurn, Descent oder FlightConfig. Die Tastatur- und Gamepad-Pfade aus T-008 sind
unverändert. `GetMove` nimmt bei Nicht-Touch weiterhin `readStick(moveStick)`, Trigger/Stick-Aktivierung/`hasAnalog`
sind unangetastet. Neu ist nur, dass `setSource` die Touch-Werte leert und die Listener ruft.
Ownership ok (Movement/Camera = Patrick). `src/shared/Data/InputConfig.luau` ist im PR-Hinweis erwähnt.
`--!strict`, Services via `GetService` und keine deprecated APIs eingehalten. Balancing-Werte stehen in `InputConfig`.
Die Optik-Konstanten in TouchJoystick sind als benannte Konstanten akzeptabel. Kein Remote, also keine Server-Angriffsfläche.
IP: keine Original-Namen oder -Inhalte.

#### Schwerpunkte
- **Touch als dritte Quelle:** Die Umschaltung ist korrekt: Touch-Beginn → Touch, Taste/Maustaste → Tastatur,
  Button/Stick ab `StickActivation`/Trigger → Gamepad. Beim Verlassen von Touch wird geleert. Bewegung und
  Beschleunigungssensor schalten nicht um. Ein Touch auf einem Button macht Touch zwar aktiv, verschluckt aber nichts.
  Tasten addieren sich unter Touch weiter. **MouseButton1 zusätzlich zum Touch:** Dann setzt `FlightInput` auf
  Tastatur, und `OnSourceChanged` verwirft den Joystick sofort. Das ist reihenfolgeunabhängig, weil es in beiden
  Connection-Reihenfolgen passiert. Einen Plan B gibt es nicht, nur eine Annahme (Zeile 78), siehe M2.
- **Zonen und Rollen:** In Ordnung. Feste Zuordnung beim Aufsetzen, dritter Finger wird ignoriert (und übernimmt auch später
  keine frei werdende Rolle, das ist akzeptabel). `gameProcessed` wird nur beim Beginn ausgewertet, Changed/Ended laufen
  weiter (richtig: ein Joystick-Finger über einem Button bleibt Joystick).
- **Koordinatenraum:** Die Annahme „InputObject.Position = Raum von `IgnoreGuiInset = false`“ ist plausibel, und
  `clampOrigin` zieht `inset.Y` konsequent ab. Offen bleibt der seitliche bzw. untere Safe-Area-Inset (Notch,
  Home-Indikator): Bei `IgnoreGuiInset = false` gilt `ScreenInsets = CoreUISafeInsets`, und das kann den GUI-Ursprung quer
  verschieben, siehe M6. Prüfschritt 3 deckt das ab.
- **Aufräumen:** Bei Quellenwechsel, Menü, Fokusverlust und `Stop()` vollständig (Connections, Listener, GUI). Respawn
  wird erst bei `CharacterRemoving` aufgeräumt, nicht beim Tod, siehe M4. Kein Leak gefunden.
- **Kamera:** `ConsumeTouchLook` leert pro Render-Schritt, ist frameratenunabhängig und liefert bei Menü/Chat und ohne
  Touch-Quelle 0. Zwischen Tod und Respawn ist FlightCamera nicht gebunden. Was sich in der Zeit ansammelt, leert
  `releaseAll` bei `CharacterRemoving`, deshalb dreht die Kamera nach dem Respawn nicht nach. Der Mauspfad
  (LockCenter/GetMouseDelta) läuft unter Touch aber unverändert weiter, siehe M3.
- **Fabians HUD:** Die DisplayOrder-Angaben stimmen mit `origin/main` überein (HealthBar 3, BoostEnergyBar 4, Minimap 5,
  CrystalHud 6). Der Joystick mit 2 liegt darunter. Kein HUD-Modul auf main setzt `Active` oder nutzt Buttons, deshalb
  dreht Ziehen über der Minimap die Kamera, wie im GDD vorgesehen („ausserhalb von Buttons“). Die Teamscore-Tipps aus
  U4/T-036 müssen ein Button werden. Das steht in den Annahmen, sollte aber auch in den Planner-Notizen für T-036 stehen,
  siehe M8.
- **Doppeltipp/Sprung:** Sauber abgegrenzt. `pressedAction` kennt kein Touch, und T-009 löst keine Aktion aus. Ohne T-010
  kann ein Touch-Spieler weder springen noch abheben. Das ist so im Task angekündigt (Flugprüfung per `StartState`).
- **Merge mit main:** Bei `FlightCamera.luau` statisch voraussichtlich konfliktfrei. Die Hunks von main (Requires
  Zeile 13–14, `freeMouse` ab Zeile 111, Offset ab Zeile 128) sind jeweils durch unveränderte Zeilen von den Branch-Hunks
  getrennt. Semantisch passt das: Alt-Toggle und Touch-Ziehen sind unabhängig. Bei `init.client.luau` gibt es einen
  **sicheren Konflikt**, siehe M5.
- **Prüfanleitung:** Gut gegliedert, mit Erwartungswerten. Es fehlen der Eck-/Randfall aus M1 und die Prüfung des
  Mauspfads (M3), und Schritt 14 erwartet ein falsches Ergebnis (M4).

#### Mängel
**Wichtig**
- **M1** – `src/client/Movement/TouchJoystick.luau:109-131` – Im Randstreifen (Radius + `TouchEdgeMargin` = 72 px links
  und unten, also da, wo der Daumen typischerweise liegt) wird der Mittelpunkt nach innen geschoben, die Auslenkung aber
  relativ zum geschobenen Mittelpunkt gerechnet. Ein Daumen bei (30, H−30) ergibt schon beim Aufsetzen
  `offset ≈ (−0,7, +0,7)`, also fast volle Auslenkung. Der Charakter läuft bzw. fliegt sofort rückwärts-links, ohne dass
  gezogen wurde. Alles über 9 px (Totzone) wirkt bereits. Das verletzt auch das Kriterium „Joystick erscheint zentriert am
  Aufsetzpunkt“. **Lösung:** Die Auslenkung immer relativ zum echten Aufsetzpunkt rechnen (neutral beim Aufsetzen) und nur
  die Optik in den Bildbereich klemmen (Kreis am geklemmten Punkt, Griff = Kreismitte + Auslenkung × Radius). Alternativ
  ganz auf das Verschieben verzichten. Prüfschritt 3 um „Aufsetzen in der Ecke unten links: keine Bewegung, bis gezogen
  wird“ ergänzen.
- **M2** – `src/client/Movement/FlightInput.luau:418` – Es gibt keinen Plan B, falls der Emulator oder ein Gerät zum Touch
  auch `MouseButton1` meldet. Dann würde jeder Tipp die Quelle auf Tastatur stellen, und `OnSourceChanged` verwirft den
  Joystick sofort: Touch wäre komplett unbenutzbar. Die Annahme (Taskdatei Zeile 78) wird nur dokumentiert, nicht
  abgesichert. **Lösung:** `MouseButton*` schaltet **nicht** von Touch weg, solange
  `UserInputService.TouchEnabled and not UserInputService.MouseEnabled` gilt (Handy/Emulator) oder ein Touch-Finger aufliegt.
  Alternativ nur innerhalb eines kurzen Fensters nach dem letzten Touch-Beginn ignorieren (neuer Wert in `InputConfig`).
  Echte Tastatur-Tasten schalten weiter um. Der Tastaturpfad aus T-008 bleibt unberührt.
- **M3** – `src/client/Camera/FlightCamera.luau:116-121` – Unter Touch setzt FlightCamera weiter `MouseBehavior =
  LockCenter` und addiert `GetMouseDelta()`. Auf echten Geräten ist das vermutlich wirkungslos. Im Studio-Emulator ist
  unklar, ob der emulierte Zeiger dann in der Bildmitte festsitzt. Falls ja, lägen alle Tipps bei X = 0,5 × Breite und
  damit in der Kamera-Zone, der Joystick erschiene nie, und Mausbewegung dreht zusätzlich mit 0,3 °/px. Statisch nicht
  entscheidbar, aber das AC verlangt den Emulator. **Lösung:** Bei `FlightInput.GetActiveSource() == "Touch"` (oder
  `not UserInputService.MouseEnabled`) den Zeiger nicht sperren und `GetMouseDelta` nicht lesen. Das ändert den Tastatur-
  und Gamepad-Pfad nicht. Mindestens einen Prüfschritt ergänzen: „Emulator: Zeiger frei beweglich, Mausbewegung ohne
  Klick dreht die Kamera nicht“.
- **M5** – `src/client/init.client.luau:12` / Taskdatei Zeile 108 – Mit `origin/main` gibt es einen sicheren Textkonflikt.
  Branch (`local TouchJoystick = …`) und main (Leerzeile + `local DepositPromptVisibility = …`) fügen beide direkt nach
  `local MovementState = …` ein. Die Angabe „merge-tree konfliktfrei“ stammt laut Text von **vor** dem Commit und galt
  damit nur für den T-008-Stand, für T-009 sagt sie nichts. **Lösung:** Vor dem PR main einarbeiten bzw. rebasen und den
  Konflikt auflösen (beide Zeilen behalten). `TouchJoystick.Start()` kommt ans Ende nach den UI-Starts. Die Statuszeile in
  der Taskdatei korrigieren.

**Kosmetisch**
- **M4** – `src/client/Movement/TouchJoystick.luau:226` und Prüfschritt 14 (Taskdatei Zeile 97) – `releaseAll` läuft erst
  bei `CharacterRemoving`, also nach `RespawnDelay` (5 s, laut main-GDD 10 s) beim `LoadCharacter`. Bis dahin bleibt der
  Joystick nach dem Tod sichtbar und kann neu gestartet werden. Schritt 14 erwartet aber „Joystick verschwindet“ bei
  Health = 0 und schlägt deshalb fehl. **Lösung:** Zusätzlich `Humanoid.Died` des aktuellen Charakters verbinden (bei
  `CharacterAdded` neu, alte Verbindung trennen) und `releaseAll` rufen. Oder Schritt 14 auf „verschwindet spätestens beim
  Respawn“ ändern.
- **M6** – `src/client/Movement/TouchJoystick.luau:74,109-115` – Seitlicher und unterer Safe-Area-Inset (Notch quer,
  Home-Indikator) werden nicht berücksichtigt. Bei `IgnoreGuiInset = false` (`ScreenInsets = CoreUISafeInsets`) kann der
  Kreis um die Notch-Breite neben dem Finger erscheinen. Das ist nur optisch, weil die Auslenkung in einem einzigen
  Koordinatenraum gerechnet wird. **Lösung:** Im Emulator „iPhone 14 quer“ (Schritt 3) bestätigen. Bei Versatz die
  Touch-Position über `gui.AbsolutePosition` in den GUI-Raum umrechnen oder `ScreenInsets = None` verwenden und den
  Inset explizit addieren.
- **M7** – `src/client/Movement/TouchJoystick.luau:122,126-132` – In `beginJoystick` wird der Griff doppelt gesetzt, und die
  Auslenkungsrechnung ist ein Duplikat von `updateJoystick`. Zeilen 78 und 132 sind über 120 Zeichen lang. **Lösung:**
  In `beginJoystick` nach dem Anlegen `updateJoystick(joystick, position)` aufrufen. Das erledigt sich mit M1 ohnehin.
- **M8** – `src/client/Movement/FlightInput.luau:12` und Planner-Notizen – Der Kopfkommentar „Folge-Tasks (Touch, T-010, …)“
  ist veraltet. In den Planner-Notizen fehlt der Hinweis für Fabian (T-036, U4), dass „Tipp auf Teamscores“ ein
  `TextButton`/`Active` sein muss, sonst startet der Tipp auf der linken Hälfte der Teamscores einen Joystick und auf der
  rechten ein Kamera-Ziehen. **Lösung:** Kommentar auf „T-010, …“ kürzen und die Notiz ergänzen.

### Review Runde 2 (2026-12-16)
Urteil: **FREIGEGEBEN mit Auflagen** (Playtest im Emulator und am Gerät steht aus, siehe Auflagen)

Geprüft: `git diff ce2df7f 5168581` (alle 5 Dateien) und `rojo build` (erfolgreich). `git merge-tree --write-tree origin/main HEAD`
(origin/main = 0f8dcad) ergibt rc=0, Tree 817eeac. Das Merge-Ergebnis von `init.client.luau` und `FlightCamera.luau` habe ich
mir angesehen. Weiterhin kein Playtest möglich (kein Studio-MCP, kein Gerät).

#### Mängel aus Runde 1
| Mangel | Ergebnis | Begründung |
|---|---|---|
| M1 Rand-Auslenkung | behoben | Die Auslenkung wird jetzt gegen `touchOrigin` (echter Aufsetzpunkt) gerechnet. Nur `visualOrigin` wird geklemmt, der Griff liegt bei `visualOrigin + offset × radius`. Beim Aufsetzen ist die Auslenkung 0. Die doppelte Rechnung ist entfallen, `beginJoystick` ruft `updateJoystick`. Prüfschritt 3b ist ergänzt |
| M2 Maus-Echo | behoben | `MouseButton*` schaltet nur dann nicht von Touch weg, wenn Touch schon aktiv ist und außerdem gilt: Gerät ohne Maus, oder ein Finger liegt auf, oder das letzte Touch-Ereignis ist höchstens `TouchMouseEchoWindow` (0,5 s, in InputConfig, mit Assert) her. Bei Quelle Tastatur oder Gamepad liefert `isTouchEcho` false, der T-008-Pfad ist also unverändert. Echte Tasten schalten immer um. `touchesDown` wird in Began und Ended gezählt, unabhängig von `gameProcessed` und damit symmetrisch, und bei Fokusverlust zurückgesetzt. Prüfschritt 3d ist ergänzt |
| M3 Zeiger unter Touch | behoben | `isMouseNeededByUi` gibt bei Touch true zurück. Dadurch bleibt der Zeiger frei, es wird kein `GetMouseDelta` gelesen und `settleFrames` wird zurückgesetzt, also kein Sprung beim Wechsel zurück zur Tastatur. **Nach dem Merge mit main:** `update` prüft `current.freeMouse or isMouseNeededByUi(...)`. Der Touch-Zweig greift damit unabhängig von `freeMouse` (ODER-Verknüpfung), und Alt-Toggle und Touch stören sich nicht. Im Merge-Ergebnis steckt der Touch-Zweig unverändert in `isMouseNeededByUi` (Zeile 71). Die Requires (CameraConfig, InputConfig, FlightConfig, FlightInput) sind vollständig und nicht doppelt. Prüfschritt 3c ist ergänzt |
| M4 Tod | behoben | `watchDeath` verbindet bei `CharacterAdded` (und einmal für den aktuellen Charakter) `Humanoid.Died` mit `releaseAll`. Die alte Verbindung wird getrennt, `Stop()` trennt ebenfalls. Der Guard `started and player.Character == character` greift nach dem Warten. Prüfschritt 14 ist korrigiert |
| M5 Merge-Konflikt | **meine Fehleinschätzung, zurückgezogen** | `git merge-tree` meldet rc=0. Im Merge-Ergebnis von `init.client.luau` stehen alle Requires und Starts beider Seiten, `TouchJoystick.Start()` als letzte Zeile. Meine statische Einschätzung aus Runde 1 war falsch |
| M6 Safe-Area | dokumentiert | Steht im Modulkopf und in Prüfschritt 3. Die Auslenkung ist davon nicht betroffen, nur die Optik |
| M7 Doppelung/Zeilenlänge | behoben | Der Code ist entdoppelt. Zwei Kommentarzeilen sind noch über 120 Zeichen lang (siehe N4) |
| M8 Kommentar/Planner-Notiz | behoben | Der Kopfkommentar ist gekürzt, die Notiz zu T-036/U4 steht in den Planner-Notizen |

#### Bewertung Echo-Fenster auf dem Touch-Laptop (M2)
Auf einem Gerät mit Touch und Maus gilt `TouchEnabled and not MouseEnabled` nicht, dort entscheiden nur der Fingerzähler und
das Fenster. Blockiert wird lediglich der **Quellenwechsel** durch einen Mausklick in den ersten 0,5 s nach dem letzten Touch
oder während ein Finger aufliegt. Der Klick selbst geht nicht verloren (`pressedAction` läuft weiter, die Maustasten sind ohnehin
für den Kampf reserviert). Mausbewegung schaltet die Quelle nie um. Bis zum nächsten Klick nach Ablauf des Fensters oder bis
zum ersten Tastendruck bleibt der Zeiger deshalb frei und die Maus dreht die Kamera nicht. Wer vom Touchscreen zur Maus
greift, braucht dafür kaum weniger als 0,5 s. Im schlimmsten Fall ist ein zweiter Klick nötig. Das ist **vertretbar und nur
kosmetisch**. Ein echtes Risiko entstünde nur, wenn ein `InputEnded` für einen Touch ausbliebe, dann bliebe `touchesDown` > 0. Das fängt
nur der Fokusverlust ab. Tastatur und Gamepad schalten trotzdem um, deshalb gibt es kein Festsitzen.

#### Regressionen
Keine gefunden. Die Tastatur- und Gamepad-Pfade aus T-008 sind unverändert: `Keyboard` schaltet direkt um,
`MouseButton` schaltet von Tastatur und Gamepad aus wie bisher um, Trigger und Sticks sind unangetastet. Das neue
`InputEnded`-Early-Return gilt nur für `Touch`. FlightCamera ändert sich bei Quelle Tastatur oder Gamepad nicht. A1, W2–W5,
K1, T-103, T-105 und die Regeln aus T-004/T-006/T-007/T-011 sind nicht berührt (keine Änderung an FlightController,
MovementState, Boost, Dash, BrakeAndTurn, Descent, FlightConfig. Es wird nur `FlightConfig.Setup.CharacterWaitTimeout` gelesen,
und das existiert). `--!strict`, keine Magic Numbers, Ownership und IP sind in Ordnung.

#### Offene Punkte (nur kosmetisch)
- **N1** – `src/client/Movement/FlightInput.luau:127-136` – Touch-Laptop: Ein Mausklick innerhalb von 0,5 s nach einem Touch
  schaltet nicht auf Tastatur um (siehe Bewertung oben). Optional `TouchMouseEchoWindow` nach dem Gerätetest senken.
- **N2** – `src/client/Movement/TouchJoystick.luau:198-208,247-250` – Theoretischer Wettlauf: Laufen der erste `watchDeath`
  (per `task.spawn`) und der von `CharacterAdded` für denselben Charakter gleichzeitig durch das Warten, entstehen zwei
  Died-Verbindungen, von denen nur eine in `diedConnection` steht. Die zweite ruft nur zusätzlich das idempotente `releaseAll`
  auf und verschwindet mit dem Humanoid. Harmlos. Optional nach dem Warten noch einmal `diedConnection` trennen.
- **N3** – `src/client/Movement/TouchJoystick.luau:152` – Zwischen Tod und Respawn kann ein neuer Touch wieder einen Joystick
  einblenden, und Kamera-Ziehen sammelt sich an, wird aber bei `CharacterRemoving` geleert. Optional `onInputBegan` bei
  totem Humanoid ignorieren.
- **N4** – `src/client/Movement/TouchJoystick.luau:12,197` – Zwei Kommentarzeilen über 120 Zeichen.
- **N5** – `src/client/Camera/FlightCamera.luau:71` – Der Name `isMouseNeededByUi` passt für den Touch-Fall nicht mehr ganz.
  Optional in `isMouseFreeNeeded` umbenennen.

#### Auflagen
1. Vor dem Merge (oder als erste Prüfung danach) die Prüfanleitung im Studio-Emulator durchgehen, vor allem 3, 3b, 3c, 3d, 7, 12
   und 14. Auch die Grundannahmen klären: Koordinatenraum, MouseButton-Echo, Zeigersperre im Emulator.
2. Am echten Gerät Schritt 18 und 19 prüfen (Multitouch, Notch, Hintergrund, dritter Finger) und den Befund zur
   Empfindlichkeit von 0,4 °/px als Tuning-Notiz festhalten.
3. Im PR-Text die shared-Änderung an `InputConfig.luau` nennen, inklusive des neuen `TouchMouseEchoWindow`.
