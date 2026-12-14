# T-008: Controller-Steuerung für den Flug

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-008-controller
- **Abhängig von:** T-003, T-004, T-006, T-007
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-pro-plattform-vorschlag--siehe-offene-entscheidung-f4

## Ziel
Alle Flugfunktionen sind mit einem Gamepad (Xbox-/PlayStation-Layout) spielbar.

## Umfang
- `FlightInput` um Gamepad1 erweitern, Belegung aus `InputConfig.Gamepad`:
  linker Stick = Bewegen (analog, Tempo skaliert mit Auslenkung), rechter Stick = Kamera,
  A = Steigen, B = Sinken, R2 = Schub, R1 = Haken, L2 = Vollbremsung, L1 = Kehre.
- Totzone `InputConfig.StickDeadZone` auf beiden Sticks (radial).
- Kamera-Drehung = Stick-Auslenkung × `CameraConfig.GamepadLookSpeed` × dt, eingespeist über die
  Schnittstelle aus T-003.
- Roblox-Standardbelegungen, die kollidieren (Springen auf A, Kamera-Standardsteuerung), sind im Flug deaktiviert.
- Wechsel Tastatur ↔ Controller während des Spiels funktioniert ohne Neustart.
- X/Y/R3 bleiben unbelegt (reserviert für Kampf).
- **Nicht** Teil dieses Tasks: Vibration, Button-Hinweise im UI, Belegung durch den Spieler ändern.

## Betroffene Dateien (geplant)
- `src/client/Movement/FlightInput.luau`
- `src/client/Camera/FlightCamera.luau` (nur falls Einspeise-Schnittstelle angepasst werden muss)

## Akzeptanzkriterien (im Playtest prüfbar, mit angeschlossenem Controller)
- [ ] Linker Stick voll nach vorn: 60 ±2 Studs/s; halb ausgelenkt: 30 ±5 Studs/s.
- [ ] Sticks losgelassen: kein Driften (Tempo < 1 Stud/s, Kamera dreht sich nicht).
- [ ] Rechter Stick voll zur Seite: Kamera dreht 360° in 2,0 ±0,2 s.
- [ ] A/B: Steigen/Sinken mit 45 ±2 Studs/s; A löst keinen Roblox-Sprung aus.
- [ ] R2, R1, L2, L1 lösen Schub, Haken, Vollbremsung, Kehre mit denselben Messwerten aus wie in T-004/T-006/T-007.
- [ ] Haken mit linkem Stick nach links: Dash nach links.
- [ ] Während des Spielens Maus bewegen → Tastatur/Maus funktioniert sofort, danach Controller wieder sofort.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| InputConfig.StickDeadZone | 0,15 | Planner (Tuning) |
| CameraConfig.GamepadLookSpeed | 180 °/s | Planner (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
