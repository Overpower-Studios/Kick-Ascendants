# T-010: Touch – Aktions-Buttons für Laufen und Flug

- **Status:** umgesetzt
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
Stand 2026-12-16, implementer. **Nicht im Studio getestet** (kein Studio-MCP laut Auftrag): geprueft wurde nur statisch und mit
`rojo build`. Kein Akzeptanzkriterium ist als erfuellt abgehakt; die Pruefanleitung unten ist der offene Test fuer Emulator und Handy.

### Geaenderte Dateien
- `src/client/Movement/TouchButtons.luau` (neu): GUI, Layout, Abdunklung, Aufraeumen.
- `src/client/Movement/FlightInput.luau`: `SetTouchAction(action, down)` und `ClearTouchActions()`; `isActionHeld` kennt gehaltene Touch-Buttons. Verlassen der Quelle Touch und Fensterfokus-Verlust leeren sie.
- `src/client/Movement/Dash.luau`: nur Getter `Dash.GetCooldownLeft()` (Anzeige). `src/client/Movement/BrakeAndTurn.luau`: nur Getter `BrakeAndTurn.GetTurnCooldownLeft()`. Keine Logikaenderung.
- `src/client/init.client.luau`: `TouchButtons.Start()` vor `FlightController.Start()` (Session-Rueckruf sieht die erste Session).
- `src/shared/Data/InputConfig.luau` (shared, siehe PR-Text): Layout- und Groessenwerte, Asserts (keine Ueberlappung, Mindestgroesse).
- Fabians Dateien unveraendert.

### Funktionsweise
- Ein Druck ruft `FlightInput.SetTouchAction(action, true)`: Aktion gilt als gehalten (`IsActionDown`/`GetMove`, also Steigen, Sinken, Bremse) und geht durch `NotifyActionPressed` (Ascend/Boost/Dash/Turn). Doppeltipp (T-101), Ausklinken (T-102/T-103), Schub/Haken/Kehre laufen damit ueber dieselben Wege wie Tastatur und Controller; es gibt keine zweite Logik. Loslassen: `SetTouchAction(action, false)`.
- Buttons sind `TextButton` mit `Active = true`, `Selectable = false` (sonst setzt Gamepad-Auswahl `GuiService.SelectedObject` und sperrt die Flug-Eingabe). Roblox meldet ihre Touches mit `gameProcessed = true`: der TouchJoystick ignoriert sie, die Kamera dreht nicht. Je Button wird der `InputObject` des Fingers gemerkt und beim globalen `InputEnded` losgelassen (auch wenn der Finger den Button verlaesst). Multitouch: Joystick links, Button und Kamera-Ziehen rechts gleichzeitig.
- Bremse und "runter": nur im Zustand Flight, sonst abgedunkelt und ein Druck wird ignoriert; wechselt der Zustand waehrend des Haltens, wird der Button losgelassen. Haken: abgedunkelt in der Abklingzeit (`Dash.Cooldown` 1,0 s) oder bei Energie < `Dash.EnergyCost`. Kehre: abgedunkelt in `Turn.Cooldown` (0,5 s). Schub: abgedunkelt bei Energie < `Boost.Cost` (25). Haken/Kehre/Schub melden den Druck trotzdem, die Module lehnen selbst ab (keine zweite Regel).
- Sichtbarkeit: GUI wird nur angelegt, wenn die aktive Quelle "Touch" ist oder ein reines Touch-Geraet (keine Maus, keine Tastatur) ohne aktiven Controller vorliegt. Quellenwechsel zu Tastatur/Controller zerstoert die GUI und laesst alle Buttons los. Am PC entsteht nie eine GUI.
- Aufraeumen: `releaseAll` bei Tod/Respawn (Ende der Session), Roblox-Menue, Fensterfokus-Verlust, Quellenwechsel; `TouchButtons.Stop()` trennt alle Verbindungen und zerstoert die GUI.

### Layout und Bezug zum HUD
Einheit u = 0,15 x kuerzere Bildschirmseite, begrenzt auf 44 bis 80 px (Querformat: Hoehe; iPhone 14 quer ca. 58 px, 44 pt Minimum). Masse von Rand rechts/unten (zusaetzlich `TouchButtonEdgeInset` 0,5 u Randstreifen):

| Button | Aktion | Groesse | Mitte (X, Y von rechts/unten, u) |
|---|---|---|---|
| S | Schub | 1,6 u | 1,0 / 1,0 |
| H | Haken | 1,0 u | 1,0 / 2,5 |
| UP | hoch (Springen/Steigen/Ausklinken, doppelt = Flug) | 1,0 u | 2,45 / 0,7 |
| DN | runter | 1,0 u | 2,45 / 1,85 |
| B | Vollbremsung | 1,0 u | 3,6 / 0,7 |
| K | Kehre | 1,0 u | 3,6 / 1,85 |
| (frei) | 2 Kampf-Plaetze, `TouchReservedSlots` | 1,0 u | 2,45 / 3,0 und 3,6 / 3,0 |

Cluster belegt (inkl. Randstreifen 0,5 u) X bis 4,6 u vom rechten Rand und Y bis 3,5 u (Buttons) bzw. 4,0 u (mit Kampf-Plaetzen) vom unteren Rand. Bezug zu Fabians HUD (aus `origin/main` gelesen, nichts geaendert):
- Lebensleiste, Schubleiste, Einlager-Hinweis, Trage-Anzeige (Stapel unten Mitte, `CrystalHud.Layout`): liegen um die Bildmitte; der Cluster beginnt bei Querformat ab ca. 4,6 u (iPhone 14: 270 px) vom rechten Rand, die Mitte liegt bei 422 px: kein Kontakt. Im Hochformat reicht der Cluster bei 44 px-Minimum etwas ueber die Mitte, die Leisten sind dort schmaler als der Cluster ist hoch (nicht ausgemessen, Pruefschritt 4).
- Minimap (oben rechts, hoechstens 0,35 x Hoehe + 8 px) und CrystalHud-Kopf (oben mittig): Buttons reichen von unten hoechstens 3,5 u hoch (iPhone 14 quer: Oberkante bei 185 px), mit den Kampf-Plaetzen 4,0 u (Oberkante 156 px); die Minimap endet dort bei 145 px. Auf flacheren Bildschirmen (Hoehe unter ca. 330 px) wird es knapp (Pruefschritt 4).
- Respawn-Anzeige, Punktetafel, Teamscores (oben mittig) und Einlager-Prompt (Mitte): nicht betroffen. Die Buttons haben `DisplayOrder` 2 (unter dem HUD 3 bis 6); nichts wird verdeckt.
- Lock-Button und Ziel-Icons am Rand (GDD U2, Kampf-Feature): nicht gebaut. Reserviert sind (a) die zwei Plaetze `TouchReservedSlots` direkt ueber Abwaerts/Kehre, (b) ein Randstreifen von 0,5 u (ca. 29 px) rechts und unten, in dem kein Button liegt. Der linke/obere Rand und die linke Haelfte (Joystick) bleiben frei. Teamscores (U4, Tipp) liegen oben mittig und kollidieren nicht.

### Annahmen
- `InputObject`/GUI-Koordinaten wie in T-009 (`IgnoreGuiInset = false`); seitliche Safe-Area-Insets (Notch, Home-Indikator) sind nicht gesondert beruecksichtigt, nur die 0,5 u Randstreifen puffern sie teilweise.
- Platzhalter-Optik: Kreise mit Buchstaben (S, H, UP, DN, B, K); finale Icons ueber Brief A-002.
- Die Buttons zeigen sich auf einem Touch-Geraet mit Maus (Touch-Laptop, Emulator mit Maus) erst nach dem ersten echten Touch. Auf reinen Touch-Geraeten sofort.
- `FlightController.OnSession` meldet den laufenden Zustand nicht nach; deshalb wird `TouchButtons.Start()` vor `FlightController.Start()` aufgerufen.
- Ein Druck auf einen abgedunkelten Brems-/Runter-Button wird verworfen (kein spaeteres Aktivieren durch Weiterhalten).

### Pruefanleitung (manuell, mit Erwartungswerten)
Voraussetzung: Rojo laeuft, Dev-Place verbunden, Debug-Overlay (Tempo) und Console offen. Werte: Boden 16 +-1, Flug Grundtempo 60 +-2, Steigen +45 +-2 Studs/s, Schub/Haken/Bremse/Kehre wie T-004/T-006/T-007.

**A. Studio-Geraete-Emulator** (Test, Device, "iPhone 14" quer; danach Hochformat und ein Tablet; Play)
1. Vor dem ersten Touch: Auf dem Emulator (Maus vorhanden) keine Buttons, Console leer. Erste Beruehrung irgendwo: Cluster erscheint rechts unten, 6 Kreise, kein Roblox-Standard-Joystick/-Sprungbutton.
2. Mass: jeder kleine Button mindestens 44 x 44 (Explorer, PlayerGui, KickAscendantsTouchButtons, AbsoluteSize), Schub 1,6x. Kein Button ueberlappt Lebens-/Schubleiste (unten Mitte) oder Minimap (oben rechts); kein Button liegt in der linken Haelfte (quer).
3. Boden: UP einmal tippen: ein Sprung (Hoehe wie Leertaste). UP zweimal innerhalb 0,3 s: Abheben in den Flug. Bremse und DN sind abgedunkelt; Tippen darauf: keine Wirkung (Debug-Overlay zeigt Bremse "nein").
4. Flug: UP halten: Steigen +45 +-2 Studs/s; loslassen: stoppt. DN halten: sinken. B halten: Verzoegerung auf 0 (T-006), loslassen: Bremse weg. UP zweimal innerhalb 0,3 s: Segelabstieg (wie T-102). B und DN jetzt abgedunkelt.
5. Segelabstieg: Joystick voll nach oben: Sturzflug, voll nach unten: Anbremsen (Messwerte T-103). UP einmal tippen frueher als 0,35 s nach Eintritt: kein Ausklinken; spaeter: Ausklinken mit Schwung (auch aus Sturzflug, T-102).
6. Schub S: Tempo wie T-004, Energie-Leiste sinkt um 25; bei Energie unter 25 ist S abgedunkelt und ohne Wirkung. Auch am Boden und im Segelabstieg wirksam.
7. Haken H: Dash wie T-007, danach 1,0 s abgedunkelt, dann wieder hell (Stoppuhr). Joystick nach links halten, dann H tippen: Dash nach links. K: Kehre (180 Grad, 0,5 s Abkling., danach hell).
8. Multitouch (Emulator mit Multitouch-Eingabe, sonst Handy): Joystick links halten und S tippen: beide wirken. Finger auf B halten (Flug) und mit zweitem Finger rechts die Kamera ziehen: Bremse bleibt, Kamera dreht. Ein Finger, der auf einem Button beginnt und weiterwandert, dreht die Kamera nie.
9. Kein Haengen: Finger auf UP/B halten, Roblox-Menue oeffnen oder sterben: nach Schliessen/Respawn steigt/bremst nichts mehr; Buttons waehrend des Respawns abgedunkelt.
10. Quellenwechsel: Auf dem Emulator Leertaste druecken: Cluster verschwindet sofort; Touch auf den Bildschirm: Cluster erscheint wieder. Gamepad (wenn vorhanden): Button druecken, Cluster weg.
11. Console: keine Errors/Warnings. Ausserdem Maus-Echo (T-009 3d): Buttons bleiben sichtbar und wirksam, auch wenn der Emulator MouseButton1 mitsendet.

**B. Echtes Handy** (Roblox-Studio-Test ueber Team Test/Studio-Mobil oder veroeffentlichte Testfassung durch einen Menschen)
1. Beim Start sind die Buttons sofort sichtbar (reines Touch-Geraet). Alle sechs mit dem rechten Daumen erreichbar (Querformat, Standardhaltung), Notch/Home-Indikator verdeckt keinen Button; sonst `TouchButtonEdgeInset` erhoehen und notieren.
2. Schritte 3 bis 9 aus A auf dem Geraet, besonders 8 (echtes Multitouch) und die 0,3-s-Doppeltipp-Sicherheit mit dem Daumen.
3. Hochformat: Cluster ueberdeckt weder Lebens- noch Schubleiste (Position Pruefen); Wert notieren.

### Ergebnis pro Akzeptanzkriterium
Alle Kriterien sind **ungeprueft** (kein Studio-Zugriff in diesem Lauf); statisch nur: `rojo build` fehlerfrei, Merge-Test mit `origin/main` ohne Konflikt, Konfigurations-Asserts (Mindestgroesse 1 u >= 44 px, keine Ueberlappung der Buttons und Reserve-Plaetze) laufen beim Laden von InputConfig. Fuer jedes Kriterium gilt: offen, Prueffolge siehe oben (Kriterium 1: A2/B1, 2: A3, 3: A4, 4: A4/A6/A7, 5: A3/A4/A5, 6: A7, 7: A5, 8: A8, 9: A6/A7, 10: A8, 11: A1/A10, 12: A11).

### Hinweise fuer den PR-Text
- Shared-Aenderung: `src/shared/Data/InputConfig.luau` bekommt `TouchButtonDisplayOrder`, `TouchButtonSizeFraction`, `TouchButtonMinSize`, `TouchButtonMaxSize`, `TouchButtonEdgeInset`, `TouchButtons`, `TouchReservedSlots` und den Typ `TouchButtonSlot`, dazu Asserts.
- Neue kleine APIs: `FlightInput.SetTouchAction`/`ClearTouchActions`, `Dash.GetCooldownLeft`, `BrakeAndTurn.GetTurnCooldownLeft` (nur Anzeige).
- Fabians HUD unveraendert; Buttons liegen mit DisplayOrder 2 unter dem HUD.

## Notizen für Planner
- Kampf-Feature: Lock-Button und die zwei Kampf-Buttons nutzen `InputConfig.TouchReservedSlots` (Einheit u, gleiche Layout-Funktion); neue Buttons als `TextButton` mit `Active = true`, `Selectable = false`, Druck ueber `FlightInput.SetTouchAction`-Muster. Ziel-Icons am Rand: Randstreifen `TouchButtonEdgeInset` (0,5 u) rechts/unten bleibt frei.
- Offen: Emulator- und Geraetetest (Pruefanleitung oben); Safe-Area-Insets (Notch) nicht gesondert behandelt.

## Review
<!-- reviewer -->
