# T-010: Touch – Aktions-Buttons für Laufen und Flug

- **Status:** freigegeben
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
Einheit u = 0,15 x kuerzere Bildschirmseite, begrenzt auf 44 bis 72 px (Querformat: Hoehe; iPhone 14 quer ca. 58 px, 44 pt Minimum). Masse von Rand rechts/unten (zusaetzlich `TouchButtonEdgeInset` 0,5 u Randstreifen):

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
- Lebensleiste, Schubleiste, Einlager-Hinweis, Trage-Anzeige (Stapel unten Mitte, `CrystalHud.Layout`): liegen um die Bildmitte; der Cluster beginnt im Querformat ab ca. 4,6 u vom rechten Rand (iPhone 14: 270 px, Mitte bei 422 px; iPad mit u = 72: 331 px von rechts, Bremse ab x ca. 693, der Einlager-Hinweis endet bei ca. 678): kein Kontakt. **Das Spiel laeuft nur im Querformat** (Entscheidung Orchestrator, M1, siehe PR-Text); fuer das Hochformat ist das Layout nicht ausgelegt und wird nicht unterstuetzt.
- Minimap (oben rechts, hoechstens 0,35 x Hoehe + 8 px) und CrystalHud-Kopf (oben mittig): Buttons reichen von unten hoechstens 3,5 u hoch (iPhone 14 quer: Oberkante bei 185 px), mit den Kampf-Plaetzen 4,0 u (Oberkante 156 px); die Minimap endet dort bei 145 px. Auf flacheren Bildschirmen (Hoehe unter ca. 330 px) wird es knapp (Pruefschritt A2).
- Respawn-Anzeige, Punktetafel, Teamscores (oben mittig) und Einlager-Prompt (Mitte): nicht betroffen. Die Buttons haben `DisplayOrder` 2 (unter dem HUD 3 bis 6); nichts wird verdeckt.
- Lock-Button und Ziel-Icons am Rand (GDD U2, Kampf-Feature): nicht gebaut. Reserviert sind (a) die zwei Plaetze `TouchReservedSlots` direkt ueber Abwaerts/Kehre, (b) ein Randstreifen von 0,5 u (ca. 29 px) rechts und unten, in dem kein Button liegt. Der linke/obere Rand und die linke Haelfte (Joystick) bleiben frei. Teamscores (U4, Tipp) liegen oben mittig und kollidieren nicht.

### Annahmen
- `InputObject`/GUI-Koordinaten wie in T-009 (`IgnoreGuiInset = false`). Voraussichtlich sparen die ScreenInsets (CoreUISafeInsets) Notch und Home-Indikator schon aus; das ist im Geraetetest B1 zu bestaetigen. Der 0,5-u-Randstreifen puffert zusaetzlich.
- Platzhalter-Optik: Kreise mit Buchstaben (S, H, UP, DN, B, K); finale Icons ueber Brief A-002.
- Die Buttons zeigen sich auf einem Touch-Geraet mit Maus (Touch-Laptop, Emulator mit Maus) erst nach dem ersten echten Touch. Auf reinen Touch-Geraeten sofort.
- `FlightController.OnSession` meldet den laufenden Zustand nicht nach; deshalb wird `TouchButtons.Start()` vor `FlightController.Start()` aufgerufen.
- Ein Druck auf einen abgedunkelten Brems-/Runter-Button wird verworfen (kein spaeteres Aktivieren durch Weiterhalten).

### Pruefanleitung (manuell, mit Erwartungswerten)
Voraussetzung: Rojo laeuft, Dev-Place verbunden, Debug-Overlay (Tempo) und Console offen. Werte: Boden 16 +-1, Flug Grundtempo 60 +-2, Steigen +45 +-2 Studs/s, Schub/Haken/Bremse/Kehre wie T-004/T-006/T-007.

**A. Studio-Geraete-Emulator** (Test, Device, "iPhone 14" quer; danach ein Tablet, z. B. "iPad" quer; Play. Kein Hochformat: nicht unterstuetzt)
1. Vor dem ersten Touch: Zwei Ergebnisse sind korrekt: meldet der Emulator `MouseEnabled`/`KeyboardEnabled` = true, sind noch keine Buttons da; meldet er beides als false, erscheinen sie sofort (dann Schritt 10 pruefen). Beide Werte im Ergebnis notieren (Command-Leiste: `print(game:GetService("UserInputService").MouseEnabled, game:GetService("UserInputService").KeyboardEnabled)`). Console leer. Erste Beruehrung irgendwo: Cluster erscheint rechts unten, 6 Kreise, kein Roblox-Standard-Joystick/-Sprungbutton.
2. Mass: jeder kleine Button mindestens 44 x 44 (Explorer, PlayerGui, KickAscendantsTouchButtons, AbsoluteSize), Schub 1,6x. Auf dem Tablet bei sichtbarem Einlager-Hinweis (Kristalle tragen) beruehrt kein Button den Hinweis. Kein Button ueberlappt Lebens-/Schubleiste (unten Mitte) oder Minimap (oben rechts); kein Button liegt in der linken Haelfte (quer).
3. Boden: UP einmal tippen: ein Sprung (Hoehe wie Leertaste). UP zweimal innerhalb 0,3 s: Abheben in den Flug. Bremse und DN sind abgedunkelt; Tippen darauf: keine Wirkung (Debug-Overlay zeigt Bremse "nein").
4. Flug: UP halten: Steigen +45 +-2 Studs/s; loslassen: stoppt. DN halten: sinken. B halten: Verzoegerung auf 0 (T-006), loslassen: Bremse weg. UP zweimal innerhalb 0,3 s: Segelabstieg (wie T-102). B und DN jetzt abgedunkelt.
5. Segelabstieg: Joystick voll nach oben: Sturzflug, voll nach unten: Anbremsen (Messwerte T-103). UP einmal tippen frueher als 0,35 s nach Eintritt: kein Ausklinken; spaeter: Ausklinken mit Schwung (auch aus Sturzflug, T-102).
6. Schub S: Tempo wie T-004, Energie-Leiste sinkt um 25; bei Energie unter 25 ist S abgedunkelt und ohne Wirkung. Auch am Boden und im Segelabstieg wirksam.
7. Haken H: Dash wie T-007, danach 1,0 s abgedunkelt, dann wieder hell (Stoppuhr). Joystick nach links halten, dann H tippen: Dash nach links. K: Kehre (180 Grad, 0,5 s Abkling., danach hell).
8. Multitouch (Emulator mit Multitouch-Eingabe, sonst Handy): Joystick links halten und S tippen: beide wirken. Finger auf B halten (Flug) und mit zweitem Finger rechts die Kamera ziehen: Bremse bleibt, Kamera dreht. Ein Finger, der auf einem Button beginnt und weiterwandert, dreht die Kamera nie.
9. Kein Haengen: Finger auf UP/B halten, Roblox-Menue oeffnen oder sterben: nach Schliessen/Respawn steigt/bremst nichts mehr; Buttons waehrend des Respawns abgedunkelt.
10. Quellenwechsel: Auf dem Emulator Leertaste druecken: Cluster verschwindet sofort; Touch auf den Bildschirm: Cluster erscheint wieder. Gamepad (wenn vorhanden): Button druecken, Cluster weg.
11. Console: keine Errors/Warnings. Ausserdem Maus-Echo (T-009 3d): Buttons bleiben sichtbar und wirksam, auch wenn der Emulator MouseButton1 mitsendet.

**B. Echtes Handy** (ein Mensch veroeffentlicht einen privaten Testplace und tritt vom Handy bei; Querformat)
1. Beim Start sind die Buttons sofort sichtbar (reines Touch-Geraet). Alle sechs mit dem rechten Daumen erreichbar (Querformat, Standardhaltung), Notch/Home-Indikator verdeckt keinen Button; sonst `TouchButtonEdgeInset` erhoehen und notieren.
2. Schritte 3 bis 9 aus A auf dem Geraet, besonders 8 (echtes Multitouch) und die 0,3-s-Doppeltipp-Sicherheit mit dem Daumen.
3. (entfaellt: Hochformat wird nicht unterstuetzt, `StarterGui.ScreenOrientation = LandscapeSensor`.) Stattdessen: Geraet drehen, das Spiel bleibt im Querformat; Notch/Home-Indikator und Safe-Area-Annahme (B1) notieren.

### Ergebnis pro Akzeptanzkriterium
Alle Kriterien sind **ungeprueft** (kein Studio-Zugriff in diesem Lauf); statisch nur: `rojo build` fehlerfrei, Merge-Test mit `origin/main` ohne Konflikt, Konfigurations-Asserts (Mindestgroesse 1 u >= 44 px, keine Ueberlappung der Buttons und Reserve-Plaetze) laufen beim Laden von InputConfig. Fuer jedes Kriterium gilt: offen, Prueffolge siehe oben (Kriterium 1: A2/B1, 2: A3, 3: A4, 4: A4/A6/A7, 5: A3/A4/A5, 6: A7, 7: A5, 8: A8, 9: A6/A7, 10: A8, 11: A1/A10, 12: A11).

### Hinweise fuer den PR-Text
- Shared-Aenderung: `src/shared/Data/InputConfig.luau` bekommt `TouchButtonDisplayOrder`, `TouchButtonSizeFraction`, `TouchButtonMinSize`, `TouchButtonMaxSize` (72), `TouchButtonTextFraction`, `TouchButtonEdgeInset`, `TouchButtons`, `TouchReservedSlots` und den Typ `TouchButtonSlot`, dazu Asserts.
- Neue kleine APIs: `FlightInput.SetTouchAction`/`ClearTouchActions`, `Dash.GetCooldownLeft`, `BrakeAndTurn.GetTurnCooldownLeft` (nur Anzeige).
- Fabians HUD unveraendert; Buttons liegen mit DisplayOrder 2 unter dem HUD.
- **Querformat-Entscheidung (Orchestrator, betrifft das ganze Spiel und damit auch Fabians UI):** Das Spiel laeuft auf Mobilgeraeten nur im Querformat. `default.project.json` setzt dafuer `StarterGui` mit `"ScreenOrientation": "LandscapeSensor"` (neuer Eintrag, bestehende Eintraege unveraendert; `rojo build` akzeptiert die Property). Fabians HUD muss nur im Querformat passen; Hochformat-Pruefungen entfallen.
- Review Runde 1: `TouchButtonMaxSize` 80 auf 72 (iPad: Bremse beruehrte sonst den Einlager-Hinweis), neuer Wert `TouchButtonTextFraction` 0,4 statt Literal, `releaseAll()` bei Wechsel weg von Touch, Doku zu Hochformat/Safe-Area/Prueffolge korrigiert.

## Notizen für Planner
- Kampf-Feature: zwei Plaetze sind reserviert (`InputConfig.TouchReservedSlots`, Einheit u, gleiche Layout-Funktion). Ein dritter Button fuer den Lock-Button (GDD U2) ist offen; der Planner entscheidet, z. B. links neben Bremse/Kehre bei X 4,75 u im Querformat. Neue Buttons als `TextButton` mit `Active = true`, `Selectable = false`, Druck ueber das `FlightInput.SetTouchAction`-Muster. Ziel-Icons am Rand: Randstreifen `TouchButtonEdgeInset` (0,5 u) rechts/unten bleibt frei.
- Offen: Emulator- und Geraetetest (Pruefanleitung oben); Safe-Area-Annahme im Geraetetest B1 bestaetigen.

## Review
<!-- reviewer -->

## Review Runde 1 (2026-12-16)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff 294bce9 6848bf0` (alle 7 Dateien). Statisch geprüft, weil es kein Studio-MCP gibt: `rojo build` lief fehlerfrei. `git merge-tree --write-tree origin/main HEAD` lief ohne Konflikt (Tree `22d19e3`). Das GDD wurde auf dem Branch und auf `origin/main` gelesen (U1–U4), dazu Fabians HUD auf `origin/main` (CrystalHud, BoostEnergyBar, HealthBar, Minimap). Die Layout-Masse sind von Hand nachgerechnet. Code-Logik ohne kritischen Mangel. Nötig ist eine Nacharbeit an Layout und Doku im Hochformat (M1). Alle Akzeptanzkriterien sind erst nach dem Emulator- und Gerätetest abhakbar.

### Akzeptanzkriterien
| # | Kriterium | Ergebnis | Begründung |
|---|---|---|---|
| 1 | 6 Buttons erreichbar, ≥ 44×44, keine Überlappung mit Joystick-Zone und Schubleiste | **teilweise / nicht erfüllt (Hochformat)** | Querformat nachgerechnet: iPhone 14 hat 1 u ≈ 53 px, der Cluster liegt rechts von x ≈ 600, die Schubleiste bei 373–471 px. iPad quer hat 1 u = 80 px. Beide frei. Die Mindestgrösse sichert der Clamp auf `TouchButtonMinSize` 44. Im Hochformat überdecken Kehre und „runter“ die Schubleiste, und der Cluster ragt in die Joystick-Hälfte (M1). |
| 2 | Boden: „hoch“ einmal = Sprung, doppelt = Abheben | statisch erfüllt, Playtest offen | `SetTouchAction` setzt `touchHeld` und ruft danach `NotifyActionPressed("Ascend")` auf. Das ist derselbe Weg wie bei Leertaste und A. `MovementState.groundStep` liest `IsActionDown("Ascend")`. |
| 3 | Flug: doppelt = Segelabstieg/Boden, halten = +45 | statisch erfüllt, Playtest offen | Der Doppeltipp läuft über dieselbe Logik. Steigen läuft über `GetMove().Y`, also `actionAxis` und `isDown`, inklusive `ascendSuppressed`. |
| 4 | Schub/Haken/Bremse/Kehre wie T-004/T-006/T-007, Schub und Haken auch am Boden | statisch erfüllt, Playtest offen | Es gibt keine eigene Manöver-Logik. Die Module lehnen selbst ab. Die Bremse wirkt über `IsActionDown("Brake")` (BrakeAndTurn:51, Boost:210, Dash:141). |
| 5 | Bremse und „runter“ im Boden und im Segelabstieg abgedunkelt und ohne Wirkung | statisch erfüllt | `FLIGHT_ONLY` mit `MovementState.Is("Flight")`. Ein Druck wird verworfen, gehaltene Buttons werden beim Zustandswechsel losgelassen (`updateEntries`). |
| 6 | Joystick links + Haken = Dash links | statisch erfüllt, Playtest offen | Dash liest `GetMove`, der Touch-Joystick aus T-009 bleibt unverändert. |
| 7 | Segelabstieg: Sturzflug/Anbremsen, Einzeltipp ≥ 0,35 s = Ausklinken | statisch erfüllt, Playtest offen | Der Einzeltipp läuft über `OnAscendPressed` von MovementState, wie bei der Tastatur. |
| 8 | Joystick + Schub gleichzeitig (Multitouch) | statisch erfüllt, nur auf dem Gerät prüfbar | Je Button wird der eigene `InputObject` gemerkt. TouchJoystick ignoriert Touches mit `gameProcessed`. |
| 9 | Haken 1,0 s abgedunkelt, Schub bei Energie < 25 abgedunkelt | statisch erfüllt | Die Getter rechnen mit derselben Uhr wie die Module (`os.clock`, `lastDashAt` bzw. `lastTurnAt`). |
| 10 | Touch auf einem Button dreht nie die Kamera | statisch erfüllt | Ein GuiButton meldet den Beginn mit `gameProcessed = true`. TouchJoystick vergibt die Kamera-Rolle nur beim Beginn (TouchJoystick:152ff.). Das gilt auch für abgedunkelte Buttons. |
| 11 | Am PC und mit Controller nicht sichtbar | statisch erfüllt | `shouldShow` verlangt `TouchEnabled`. Ein Wechsel zu Gamepad oder Tastatur zerstört die GUI. |
| 12 | Keine Errors/Warnings | nicht prüfbar | Kein Playtest möglich. Die Asserts in InputConfig sind mit den aktuellen Werten nachgerechnet und bestehen (siehe unten). |

### Prüfung der Schwerpunkte
- **Sprung-Button:** Laufen, Doppeltipp und Einzeltipp-Ausklinken laufen nachweislich über `NotifyActionPressed`, `OnAscendPressed` und `toggleCallbacks`. Eine Doppelauslösung gibt es nicht. `SetTouchAction` ruft `NotifyActionPressed` genau einmal auf, mit Sperre über `touchHeld`. Das globale `InputBegan` liefert für einen Touch `pressedAction = nil`, weil `KeyCode` dann `Unknown` ist und keine Belegung `Unknown` nutzt. Das Maus-Echo (`MouseButton1`) wird in `onButtonBegan` verworfen. Die Reihenfolge von GuiButton-`InputBegan` und UIS-`InputBegan` ist egal: `setSource("Touch")` leert nur beim Verlassen von Touch.
- **Gehaltene Buttons:** Durchgegangen sind diese Fälle:
  - Finger gleitet vom Button: Loslassen über das globale `InputEnded`, gleiches InputObject.
  - Fokusverlust: `releaseAll`, zusätzlich in FlightInput.
  - Roblox-Menü: `MenuOpened`.
  - Tod: `Humanoid.Died`, dann FlightController-cleanup, dann Session-Ende mit `alive = false` und `releaseAll`.
  - Respawn: Die Buttons sind abgedunkelt, bis die neue Session beginnt.
  - Wechsel zu Tastatur/Gamepad: Die GUI wird zerstört.
  - Zustandswechsel: Bremse und „runter“ werden losgelassen.

  Kein Pfad lässt eine Wirkung hängen. Offen ist nur, wie es optisch aussieht, wenn die Quelle wechselt und die GUI dabei bleibt (M7).
- **Multitouch / gameProcessed:** Für einen GuiButton ist das zuverlässig gesetzt. `Active = true` schadet nicht. Joystick, Button und Kamera haben je einen eigenen Finger. Endgültig prüfbar ist das nur auf dem Gerät.
- **Selectable = false:** Die Begründung stimmt. Ein GuiButton ist standardmässig `Selectable`. Eine Gamepad- oder Tastatur-UI-Navigation könnte `GuiService.SelectedObject` setzen, und `isTextInputActive` sperrt dann die Flug-Eingabe. In der Praxis zerstört schon der Gamepad- oder Tastendruck die GUI. Die Einstellung bleibt als Absicherung richtig.
- **Wann die GUI erscheint:**
  - Reines Touch-Gerät: sofort, wegen `not MouseEnabled and not KeyboardEnabled`.
  - Touch-Laptop: erst nach dem ersten Touch. Ein Trackpad-Klick ausserhalb des Echo-Fensters blendet sie wieder aus.
  - Emulator: hängt davon ab, was er für Maus und Tastatur meldet (M4).
  - Hat das Gerät eine BT-Tastatur, oder meldet ein Android-Gerät `KeyboardEnabled = true`, erscheint die GUI erst nach dem ersten Touch. Dieser Touch dreht die Kamera. Das ist vertretbar.
- **Layout und Asserts:** Mit den aktuellen Werten gibt es keine Überlappung. Der kleinste Abstand ist 0,15 u, etwa 8 px. Die Prüfung über Bounding-Boxen ist konservativ, Kreise wären es weniger. Die Mindestgrösse und die reservierten Plätze sind in den Asserts enthalten. Die Asserts laufen beim `require` und blockieren nur bei einer Fehlkonfiguration. Das ist dasselbe Muster wie in FlightConfig und gewollt. Einen require-Zyklus gibt es nicht: InputConfig hat keine Requires, und TouchButtons wird nur von `init.client` geladen.
- **Fabians HUD:**
  - DisplayOrder 2 liegt unter dem HUD (3–6). Die HUD-Labels sind nicht `Active` und schlucken keine Touches.
  - Minimap, iPhone 14 quer: Die Kampf-Plätze enden bei etwa 142 px, die Minimap endet bei etwa 132 px. Das ist knapp, aber frei.
  - Teamscores oben mittig (U4) und Kill-Feed oben links: frei.
  - Lock-Button: siehe M3.
  - Ziel-Icons: Für sie bleibt nur der Randstreifen rechts und unten. Das ist vertretbar.
  - iPad quer: siehe M2. Hochformat: siehe M1.
- **Aufräumen:** `connections` und `guiConnections` werden getrennt, die GUI wird zerstört, die Listener werden entfernt. Die Heartbeat-Verbindung läuft nur, solange die GUI existiert. Kein Leak gefunden.
- **Unverändert:** Die Logik von A1, W2–W5, K1, T-103 und T-105 sowie die Regeln aus T-004/T-006/T-007/T-011 sind nicht berührt. Dash und BrakeAndTurn bekommen nur Getter. In FlightInput ändert sich nur `isActionHeld`, und das wirkt nur, wenn `touchHeld` gesetzt ist. Die Pfade aus T-008 und T-009 sind unverändert.
- **Konventionen und Scope:** `--!strict` ist gesetzt, keine veralteten APIs, Services stehen oben. `TouchButtons.Stop()` ist unbenutzt, folgt aber dem Muster der anderen Module, also kein Mangel. Eine Magic Number: siehe M5. Ownership ist eingehalten, die Änderung an InputConfig (shared) ist für den PR-Text vermerkt. Keine Remotes. IP: Platzhalter-Buchstaben, keine Inhalte des Originals.

### Mängel
1. **M1 – Wichtig:** Im Hochformat überlappt der Cluster Fabians HUD. Die Doku behauptet das Gegenteil.
   - Fundstellen: `src/client/Movement/TouchButtons.luau:200-202`, `src/shared/Data/InputConfig.luau:135`, Task-Datei Z. 87, Z. 102 und Z. 118.
   - Nachrechnung für iPhone 14 hochkant (390 × ~790): 1 u wird auf 44 px begrenzt, weil die Bedingung „rechte Hälfte“ 42 px ergäbe. Kehre hat ihre Mitte bei x ≈ 210 und reicht von unten 81–125 px. „runter“ liegt bei x ≈ 260. Die Schubleiste liegt bei x 118–272 und von unten 99–116 px. Beide Buttons überdecken die Schubleiste und verletzen damit Kriterium 1. Bremse und „hoch“ überdecken die Trage-Anzeige (x 117–273, von unten 18–67 px). Die Kampf-Plätze liegen auf der Lebensleiste. Bremse ragt etwa 7 px in die Joystick-Hälfte.
   - Z. 87 sagt „Leisten schmaler als der Cluster hoch“. Das trifft nicht zu. Der dort genannte „Pruefschritt 4“ ist in Wirklichkeit A2.
   - Lösung, eines von beiden:
     - (a) Querformat als Annahme dokumentieren. Das Projekt setzt `StarterGui.ScreenOrientation` nicht, der Roblox-Standard ist LandscapeSensor, auf dem Gerät gibt es also kein Hochformat. Dann Z. 87 korrigieren und die Hochformat-Schritte A (Z. 102) und B3 (Z. 118) streichen oder als „nicht unterstützt“ markieren.
     - (b) In `layout()` den Cluster im Hochformat über den HUD-Stapel heben. Der Versatz nach unten ergibt sich aus `CrystalHud.Layout` (BottomStackHeight + Gap + Schubleisten-Höhe + Lebensleiste) mal UIScale-Faktor. Er gehört als Wert nach InputConfig. Das bedeutet allerdings eine Abhängigkeit zu Fabians Modul.
   - Empfehlung: (a).
2. **M2 – Kosmetisch:** Auf dem iPad quer berührt der Bremse-Button den Rahmen des Einlager-Hinweises (HeavyHint).
   - Fundstellen: `src/shared/Data/InputConfig.luau:132` (`TouchButtonMaxSize = 80`), Task-Datei Z. 87 („kein Kontakt“ gilt nur fürs iPhone).
   - Nachrechnung für 1024 × ~710: 1 u = 80 px, Bremse von x 656. CrystalHud HeavyHint ist 2,4 × 140 × 0,99 ≈ 331 px breit und reicht bis x 678, von unten 63–85 px. Die Überschneidung beträgt etwa 20 px. Das Label ist reiner Text, zentriert und ohne Fläche, und nur zeitweise sichtbar. Sichtbar wird es deshalb kaum.
   - Lösung: Den Satz in Z. 87 auf das iPhone beschränken und in A2 „Tablet mit sichtbarem Einlager-Hinweis“ prüfen. Bei Kontakt `TouchButtonMaxSize` auf 72 setzen. Dann beginnt die Bremse bei x ≈ 693.
3. **M3 – Kosmetisch:** Für den Kampf sind zwei Plätze reserviert, die Notiz rechnet aber mit drei Buttons. Fundstelle: Task-Datei Z. 129. Die Notiz sagt „Lock-Button und die zwei Kampf-Buttons nutzen `TouchReservedSlots`“. Das sind drei Buttons auf zwei Plätzen. GDD U2 auf `origin/main` schlägt auf Touch zusätzlich einen Lock-Button vor, die Entscheidung liegt beim Kampf-Feature. Der Task verlangt nur zwei Plätze, das ist also kein Fehler der Umsetzung. Lösung: Die Notiz korrigieren, etwa so: „zwei Plätze reserviert; ein dritter für den Lock-Button (U2) ist offen, der Planner entscheidet, z. B. links neben Bremse/Kehre bei X 4,75 u im Querformat“.
4. **M4 – Kosmetisch:** Die Prüfanleitung ist an vier Stellen ungenau.
   - Z. 103: „Emulator (Maus vorhanden)“ ist nicht gesichert. Wenn der Emulator `MouseEnabled` und `KeyboardEnabled` als false meldet, erscheinen die Buttons sofort. Beide Ergebnisse als korrekt zulassen und die Werte notieren.
   - Z. 110: Der Studio-Emulator bietet keine echte Mehrfinger-Eingabe. Schritt 8 also nur auf dem Handy.
   - Z. 115: „Team Test/Studio-Mobil“ gibt es so nicht. Ein Mensch veröffentlicht einen privaten Testplace und tritt vom Handy bei.
   - Z. 118: Das Hochformat ist auf dem Gerät nicht erreichbar (siehe M1).
5. **M5 – Kosmetisch:** `src/client/Movement/TouchButtons.luau:209` enthält eine Magic Number: Der Faktor `0.4` für die Textgrösse steht als Literal da. Lösung: eine Konstante `TEXT_SIZE_FRACTION` neben den anderen Optik-Konstanten.
6. **M6 – Kosmetisch:** Der Kommentar in `src/client/Movement/FlightInput.luau:140` sagt „Aktion gehalten (Tastatur oder Gamepad)“. Inzwischen zählen auch Touch-Buttons. Lösung: „(Tastatur, Gamepad oder Touch-Button)“.
7. **M7 – Kosmetisch:** Wechselt die Quelle, ohne dass die GUI abgebaut wird, bleibt ein Button optisch gedrückt.
   - Fundstellen: `src/client/Movement/TouchButtons.luau:333-335`, dazu `FlightInput.luau:103`.
   - Ablauf: Auf einem reinen Touch-Gerät bleibt die GUI, wenn die Quelle auf Tastatur wechselt, etwa durch die Bildschirmtastatur im Chat. FlightInput leert dann `touchHeld`, aber `entry.touch` bleibt gesetzt. Der Button sieht gedrückt aus und nimmt keinen neuen Druck an, bis der Finger hochgeht. Eine Wirkung hängt nicht.
   - Lösung: Im `OnSourceChanged`-Rückruf bei `source ~= "Touch"` zuerst `releaseAll()` aufrufen, danach `refresh()`.
8. **M8 – Kosmetisch:** Die Annahme zur Safe-Area ist zu pessimistisch. Fundstellen: Task-Datei Z. 93 und Z. 130, `TouchButtons.luau:16`. Bei `IgnoreGuiInset = false` nutzt die ScreenGui `ScreenInsets = CoreUISafeInsets`. Damit sind die Topbar und voraussichtlich auch Notch und Home-Indikator schon ausgespart. Lösung: Im Gerätetest B1 bestätigen und die Annahme danach präzisieren. Am Code ist nichts nötig.

### Für Runde 2
M1 beheben, empfohlen Variante (a): Doku plus Prüfanleitung. M2–M8 sind optional, wenig Aufwand. Danach ist eine Freigabe mit der Auflage möglich, den Emulator- und Gerätetest nach der Prüfanleitung nachzuholen.

## Review Runde 2 (2026-12-16)
Urteil: **FREIGEGEBEN mit Auflagen**

Geprüft: `git diff 562bfd9 2393f99` (5 Dateien).
- `rojo build` läuft fehlerfrei. Im gebauten Place steht `StarterGui.ScreenOrientation` als Token 2, das ist `Enum.ScreenOrientation.LandscapeSensor`.
- `git merge-tree --write-tree origin/main HEAD` läuft ohne Konflikt (Tree `c39450e`). Im Merge-Ergebnis stehen der neue `StarterGui`-Block und Fabians `StarterCharacterScripts`-Eintrag von `origin/main` nebeneinander.

### Mängel aus Runde 1
| # | Ergebnis | Nachweis |
|---|---|---|
| M1 Hochformat | behoben | `default.project.json:18-22` setzt `StarterGui.ScreenOrientation = "LandscapeSensor"` mit gültigem Enum-Namen. Auch der Ort stimmt: `$properties` auf dem Service, und der Wert wird beim Beitritt in `PlayerGui` übernommen. Die Hochformat-Schritte A und B3 sind gestrichen oder ersetzt. Die falsche Aussage in Z. 87 ist korrigiert. Die Kommentare in `TouchButtons.luau` sind angepasst. Die Entscheidung steht im PR-Hinweis. |
| M2 iPad / Einlager-Hinweis | behoben | `TouchButtonMaxSize = 72`. Nachgerechnet für iPad quer: Die Bremse beginnt bei x ≈ 693, der Hinweis endet bei ≈ 678. Für iPad Pro quer (1366 × ~966, UIScale 1,25): Der Hinweis endet bei ≈ 893, der Cluster beginnt bei ≈ 1035. Beide frei. A2 prüft jetzt das Tablet mit sichtbarem Hinweis. |
| M3 Reserve-Plätze | behoben | Die Notiz für den Planner nennt jetzt zwei Plätze und einen offenen dritten für den Lock-Button (U2). |
| M4 Prüfanleitung | behoben | A1 lässt beide Ergebnisse zu und notiert dazu den `print`-Befehl. A8 verweist ohnehin aufs Handy. B nennt den privaten Testplace. B3 ist ersetzt. |
| M5 Magic Number | behoben | `InputConfig.TouchButtonTextFraction = 0.4` mit Assert (0, 1]. |
| M6 Kommentar | behoben | `FlightInput.luau:140`. |
| M7 optisch gedrückt | behoben | `TouchButtons.luau:335-338`: Bei `source ~= "Touch"` läuft `releaseAll()`, danach `refresh()`. Wird die GUI abgebaut, läuft `releaseAll` noch ein zweites Mal. Das ist idempotent und harmlos. |
| M8 Safe-Area | behoben | Die Annahme ist präzisiert und an B1 geknüpft (Kopf in TouchButtons und Annahmen). |

### Regressionen
Keine gefunden.
- In der Logik ändert sich nur der Quellen-Rückruf. `releaseAll` läuft innerhalb von `pcall` in `setSource`, ruft nur `ClearTouchActions` auf und gibt die Buttons optisch frei. Es entsteht keine Rekursion und kein neuer Quellenwechsel.
- Die Asserts in InputConfig bestehen weiterhin.
- Keine fremden Dateien geändert. Die Änderung an `default.project.json` (Projektwurzel, betrifft das ganze Spiel) ist im PR-Hinweis erwähnt.

### Mängel Runde 2
1. **R2-1, Kosmetisch:** Die Assert-Meldung in `src/shared/Data/InputConfig.luau:183` nennt die neue Bedingung `TouchButtonTextFraction in (0, 1]` nicht. Lösung: den Meldungstext ergänzen.
2. **R2-2, Kosmetisch:** Die Querformat-Entscheidung steht nur in Task-Datei und PR-Text, nicht im GDD (`docs/design/GDD.md`, Abschnitt „Steuerung pro Plattform“). Das GDD ist die Single Source of Truth fürs Design. Lösung: Beim Merge oder durch den Planner eine Zeile „Mobil nur Querformat (LandscapeSensor), Entscheidung Orchestrator 2026-12-16“ ergänzen. Fabian sollte im PR davon erfahren, weil es sein HUD betrifft.

### Auflagen für die Freigabe
- Den Emulator- und Gerätetest nach der Prüfanleitung (A1–A11, B1–B3) durch einen Menschen nachholen und die Ergebnisse pro Kriterium eintragen.
- Auf dem Gerät ist das Haupt-Risiko echtes Multitouch (A8). Ausserdem prüfen: Nach Menü, Tod und Hintergrund-App hängt kein Button (A9), und die Safe-Area ist korrekt (B1).
- Fabian im PR auf das Querformat und auf `default.project.json` hinweisen.
