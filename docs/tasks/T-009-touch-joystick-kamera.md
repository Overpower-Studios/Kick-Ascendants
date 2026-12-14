# T-009: Touch – dynamischer Joystick und Kamera-Ziehen

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-009-touch-joystick-kamera
- **Abhängig von:** T-003
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-pro-plattform-vorschlag--siehe-offene-entscheidung-f4

## Ziel
Auf Handy/Tablet kann der Spieler mit dem linken Daumen fliegen und mit dem rechten die Kamera drehen.
Keine Wischgesten – nur Joystick und Ziehen.

## Umfang
- Roblox-Standard-Touchsteuerung (Standard-Thumbstick, Sprung-Button) im Flug ausgeblendet/deaktiviert.
- **Dynamischer Joystick** in der linken Bildschirmhälfte (`InputConfig.Touch.LeftZoneWidth`): erscheint dort,
  wo der Daumen aufsetzt, Radius `Touch.JoystickRadius`; Auslenkung → Bewegungsvektor in `FlightInput`
  (analog wie Controller-Stick, gleiche Totzone). Verschwindet beim Loslassen.
- **Kamera-Ziehen** in der rechten Hälfte: Ziehen dreht die Kamera um Delta × `CameraConfig.TouchSensitivity`;
  Touches, die auf einem Button (T-010) starten, drehen die Kamera nicht.
- Multitouch: Joystick und Kamera gleichzeitig nutzbar; jeder Touch wird seiner Zone beim Aufsetzen fest zugeordnet.
- Joystick-Optik: Platzhalter (zwei halbtransparente Kreise aus Frames + `UICorner`), keine Bild-Assets.
- Steigen/Sinken auf Touch: in T-010 (Buttons).
- **Nicht** Teil dieses Tasks: Aktions-Buttons (T-010), finale Optik (Brief A-002).

## Betroffene Dateien (geplant)
- `src/client/Movement/TouchJoystick.luau` (neu)
- `src/client/Movement/FlightInput.luau`
- `src/client/Camera/FlightCamera.luau` (Touch-Delta einspeisen)
- Hinweis: Die Joystick-GUI liegt bewusst in `Movement/` (Eingabe, nicht HUD). Zonen-Masse stehen in
  `InputConfig.Touch`, damit Fabians HUD (T-005) sie meiden kann.

## Akzeptanzkriterien (im Playtest prüfbar, Studio-Device-Emulator „iPhone“ und echtes Gerät per Team Test)
- [ ] Roblox-Standard-Thumbstick und -Sprungbutton sind nicht sichtbar.
- [ ] Daumen links aufsetzen: Joystick erscheint zentriert am Aufsetzpunkt; voll nach oben ziehen = 60 ±2 Studs/s vorwärts.
- [ ] Loslassen: Joystick verschwindet, Spieler bremst wie bei Tastatur (< 1 Stud/s in ≤ 0,7 s).
- [ ] Ziehen in der rechten Hälfte dreht die Kamera; 360° sind mit 2–3 Zügen über die Bildschirmbreite möglich.
- [ ] Gleichzeitig links Joystick und rechts Kamera ziehen funktioniert ohne Springen oder Vertauschen.
- [ ] Ein Touch, der links startet und nach rechts wandert, bleibt Joystick (dreht nicht die Kamera).
- [ ] Am PC (ohne Touch) erscheint kein Joystick.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| InputConfig.Touch.JoystickRadius | 60 px | Planner (Tuning) |
| InputConfig.Touch.LeftZoneWidth | 0,5 (Bildschirmanteil) | Planner (Tuning) |
| CameraConfig.TouchSensitivity | 0,4 °/Pixel | Planner (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
