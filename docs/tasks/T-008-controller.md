# T-008: Controller-Steuerung für den Flug

- **Status:** geplant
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

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
