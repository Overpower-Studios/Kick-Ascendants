# T-010: Touch – Aktions-Buttons für Flugmanöver

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-010-touch-buttons
- **Abhängig von:** T-009, T-004, T-006, T-007
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-pro-plattform-vorschlag--siehe-offene-entscheidung-f4

## Ziel
Auf Touch-Geräten löst jedes Flugmanöver über einen eigenen Button aus – ohne Wischgesten.

## Umfang
- Button-Cluster rechts unten: Schub (grösster Button), Haken, Vollbremsung, Kehre, Steigen, Sinken.
- Buttons speisen dieselben Aktionen in `FlightInput` wie Tastatur/Controller (keine eigene Manöver-Logik).
  Steigen/Sinken/Bremse wirken, solange gedrückt; Schub/Haken/Kehre beim Antippen.
- Haken-Richtung = aktuelle Joystick-Auslenkung (T-009), ohne Auslenkung nach hinten.
- Abklingzeit-Rückmeldung: Haken- und Kehre-Button sind während der Abklingzeit sichtbar abgedunkelt;
  Schub-Button abgedunkelt bei zu wenig Energie.
- Platz für **2 weitere Buttons** (Kampf) frei lassen; Layout-Positionen/Grössen in `InputConfig.Touch.Buttons`.
- Platzhalter-Optik (Kreise + Kurzsymbol aus Formen oder einzelnem Buchstaben als TextLabel); finale Icons über Brief A-002.
- Nur auf Touch-Geräten sichtbar.
- **Nicht** Teil dieses Tasks: Kampf-Buttons, finale Icons, Layout-Editor für Spieler.

## Betroffene Dateien (geplant)
- `src/client/Movement/TouchButtons.luau` (neu)
- `src/client/Movement/FlightInput.luau`
- `src/shared/Data/InputConfig.luau` (Button-Layout ergänzen – shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar, Device-Emulator „iPhone“ + „iPad“, idealerweise echtes Gerät)
- [ ] Alle 6 Buttons sind mit dem rechten Daumen erreichbar, jeder mindestens 44×44 pt gross, keine Überlappung mit Joystick-Zone oder Schubenergie-Leiste.
- [ ] Schub-, Haken-, Bremse-, Kehre-Button erzeugen dieselben Messwerte wie in T-004/T-006/T-007.
- [ ] Steigen gedrückt halten: +45 ±2 Studs/s vertikal; Loslassen stoppt das Steigen.
- [ ] Joystick nach links + Haken-Button: Dash nach links.
- [ ] Joystick halten und gleichzeitig Schub tippen funktioniert (Multitouch).
- [ ] Haken-Button ist nach Benutzung 1,0 s abgedunkelt; Schub-Button ist bei Energie < 25 abgedunkelt.
- [ ] Ein Touch, der auf einem Button beginnt, dreht nie die Kamera.
- [ ] Am PC/Controller sind die Buttons nicht sichtbar.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/InputConfig.luau`: Button-Grössen und -Positionen (Scale-Werte) – Startwerte legt der
implementer fest und dokumentiert sie unter „Umsetzung“ (Tuning).

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
