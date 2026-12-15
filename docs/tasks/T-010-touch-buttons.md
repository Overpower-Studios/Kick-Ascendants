# T-010: Touch – Aktions-Buttons für Laufen und Flug

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-010-touch-buttons
- **Abhängig von:** T-009, T-004, T-006, T-007, T-103
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-pro-plattform-vorschlag--siehe-offene-entscheidung-f4

## Ziel
Auf Touch-Geräten löst jedes Manöver über einen eigenen Button aus – ohne Wischgesten. Der Sprung-Button
schaltet per Doppeltipp zwischen Boden und Flug um.

## Umfang
- Button-Cluster rechts unten: Schub (grösster Button), Haken, Vollbremsung, Kehre, „hoch“ (Springen/Steigen), „runter“ (Sinken).
- Buttons speisen dieselben Aktionen in `FlightInput` wie Tastatur/Controller (keine eigene Manöver-Logik).
  Hoch/Runter/Bremse wirken, solange gedrückt; Schub/Haken/Kehre beim Antippen.
- **„hoch“-Button = Sprung-Button** (entschieden, GDD F13): meldet die Aktion `Ascend`. Am Boden einmal tippen =
  Springen, im Flug halten = Steigen, **doppelt tippen = Flug an/aus** über die Doppeltipp-Erkennung aus T-101;
  im Segelabstieg/Sturzflug/Anbremsen **einmal tippen = Ausklinken** (Einzeltipp nach `Descent.ExitLockTime`, Logik
  aus T-102/T-103, entschieden Freigabe 2026-12-14). Kein eigener Flug-Button.
- Verfügbarkeit je Zustand (`MovementState`, GDD „Manöver je Zustand“): Schub, Haken, Kehre und „hoch“ in allen
  Zuständen aktiv; Vollbremsung und „runter“ nur im Flug, sonst sichtbar abgedunkelt und wirkungslos.
- Abklingzeit-Rückmeldung: Haken- und Kehre-Button sind während der Abklingzeit abgedunkelt;
  Schub-Button abgedunkelt bei zu wenig Energie.
- Platz für **2 weitere Buttons** (Kampf) frei lassen; Layout-Positionen/Grössen in `InputConfig` (neue Werte).
- Platzhalter-Optik (Kreise + Kurzsymbol aus Formen oder einzelnem Buchstaben als TextLabel); finale Icons über Brief A-002.
- Nur auf Touch-Geräten sichtbar.
- **Nicht** Teil dieses Tasks: Kampf-Buttons, finale Icons, Layout-Editor für Spieler.

## Betroffene Dateien (geplant)
- `src/client/Movement/TouchButtons.luau` (neu)
- `src/client/Movement/FlightInput.luau`
- `src/shared/Data/InputConfig.luau` (Button-Layout ergänzen – shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar, Device-Emulator „iPhone“ + „iPad“, idealerweise echtes Gerät)
- [ ] Alle 6 Buttons sind mit dem rechten Daumen erreichbar, jeder mindestens 44×44 pt gross, keine Überlappung mit Joystick-Zone oder Schubenergie-Leiste.
- [ ] Bodengang: „hoch“ einmal tippen = ein normaler Sprung; zweimal innerhalb 0,3 s = Abheben wie in T-101.
- [ ] Flug: „hoch“ zweimal innerhalb 0,3 s = Segelabstieg bzw. Bodengang wie in T-102; „hoch“ halten = +45 ±2 Studs/s.
- [ ] Schub-, Haken-, Bremse-, Kehre-Button erzeugen dieselben Messwerte wie in T-004/T-006/T-007, Schub und Haken auch am Boden.
- [ ] Im Bodengang und Segelabstieg sind Bremse und „runter“ abgedunkelt und ohne Wirkung; im Flug aktiv.
- [ ] Joystick nach links + Haken-Button: Dash nach links.
- [ ] Segelabstieg: Joystick voll nach oben = Sturzflug, voll nach unten = Anbremsen (Messwerte wie T-103); „hoch“ **einmal** tippen (≥ 0,35 s nach Eintritt) = Ausklinken mit Schwung wie in T-102, auch aus dem Sturzflug.
- [ ] Joystick halten und gleichzeitig Schub tippen funktioniert (Multitouch).
- [ ] Haken-Button ist nach Benutzung 1,0 s abgedunkelt; Schub-Button ist bei Energie < 25 abgedunkelt.
- [ ] Ein Touch, der auf einem Button beginnt, dreht nie die Kamera.
- [ ] Am PC/Controller sind die Buttons nicht sichtbar.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/InputConfig.luau`: Button-Grössen und -Positionen (Scale-Werte) – Startwerte legt der
implementer fest und dokumentiert sie unter „Umsetzung“ (Tuning). Doppeltipp-Fenster: `DoubleTapWindow` (0,3 s, aus T-101).

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
