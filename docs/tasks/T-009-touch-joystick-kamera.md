# T-009: Touch – dynamischer Joystick und Kamera-Ziehen

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-009-touch-joystick-kamera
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
