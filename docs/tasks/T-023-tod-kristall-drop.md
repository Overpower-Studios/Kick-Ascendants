# T-023: Tod mit Kristallen – Drop am Todesort

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-023-tod-kristall-drop
- **Abhängig von:** T-018, T-019
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-1)

## Ziel
Stirbt ein Träger, fallen seine Kristalle verstreut am Todesort und können von allen eingesammelt
werden; liegen sie zu lange, kehren sie an ihren Fundort zurück.

**Achtung:** Setzt den *Vorschlag* zu GDD K-1 um. Falls die Menschen anders entscheiden, vor
Umsetzung diesen Task anpassen lassen.

## Umfang
- Auf `RespawnService.Died(player, deathPosition)` (T-018): `CarriedCrystals` Kristalle als Drops über
  `CrystalField.spawnAt` in einem Kreis/Kugel mit `DropScatterRadius` um den Todesort erzeugen
  (Attribut `IsDrop = true`, `HomeSpawn` = ein freier Fundort, damit die 50er-Erhaltung stimmt).
- `CarriedCrystals` des Toten = 0.
- Drops laufen nach `DropLifetime` ab → `CrystalField.returnHome` (erscheint wieder am Fundort).
- Drops sind wie normale Kristalle einsammelbar (auch für das Team des Toten).
- `CrystalFeedback` (Dropped) an alle Clients in der Nähe (oder alle – Prototyp).
- Zuordnung des Fundorts: Kristalle merken sich beim Aufsammeln ihren `HomeSpawn` nicht einzeln
  (Spieler trägt nur eine Zahl); Drops wählen beim Ablaufen einen aktuell leeren Fundort. Im PR beschreiben.
- **Nicht** Teil dieses Tasks: Kill-Belohnung für den Besieger, Effekte.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalDrops.luau` (neu)
- `src/server/Modes/CrystalMode/CrystalField.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [x] Spieler mit 6 Kristallen stirbt (Health = 0) → 6 Kristalle erscheinen innerhalb von 6 Studs um den Todesort, `CarriedCrystals` = 0.
- [x] Ein anderer Spieler (beliebiges Team) kann diese Kristalle einsammeln.
- [x] Unberührte Drops verschwinden nach 15 s ± 0,5 s und erscheinen an leeren Fundorten wieder.
- [x] Gesamtzahl aus Feld + getragen + eingelagert + Drops ist zu jedem Zeitpunkt 50 (Debug-Ausgabe oder Command-Bar-Zählung vor und nach 3 Toden).
- [x] Spieler ohne Kristalle stirbt → keine Drops.
- [x] Bei Tod über dem Abgrund/ausserhalb der Arena erscheinen Drops nicht ausserhalb der Arena-Grenzen (geklemmt auf Arena-Bounds aus T-016, sonst direkt `returnHome`).
- [x] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| DropScatterRadius | 6 Studs | Vorschlag (GDD K-1) |
| DropLifetime | 15 s | Vorschlag (GDD K-1) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Geänderte Dateien:** `src/server/Modes/CrystalMode/CrystalDrops.luau` (neu), `CrystalField.luau` (neu: `contains`, `pickFreeSpawn`; `returnHome` entfernt `IsDrop`), `init.luau` (startet CrystalDrops). `src/shared` unverändert (Werte `DropScatterRadius`/`DropLifetime` und `FeedbackKind.Dropped` existierten).

**Umsetzung:** `RespawnService.Died` -> `CarriedCrystals` auf 0, dann N x `spawnAt` im Kugelradius 6 (Attribute `IsDrop`, `DropId`, `HomeSpawn` = freier Fundort), `CrystalFeedback` (Dropped) an alle Clients. Ablauf per `task.delay(DropLifetime)`: wenn der Kristall noch im Feld liegt und dieselbe DropId trägt, bekommt er einen aktuell freien Fundort (nicht von einem Kristall im Feld als Heimat beansprucht) und `returnHome`. Liegt der Todesort ausserhalb von `TestArena.Bounds`, werden die Kristalle direkt an freien Fundorten erzeugt; Drop-Punkte innerhalb der Bounds werden zusätzlich geklemmt. Nur in Phase Running. **PlayerRemoving:** getragene Kristalle werden an der Position des Charakters gedroppt (ohne Charakter direkt an Fundorten) – löst den offenen Punkt aus T-019.

**Test (Playtest, Studio-MCP, Server-Skripte; Kristalle durch Teleport zum Kristall eingesammelt):**
- 6 Kristalle, Health = 0: 6 Drops, max. Abstand 5,88 Studs, CarriedCrystals = 0 – ok.
- Einsammeln durch anderen Spieler: nur ein Spieler im Studio; Test mit dem Spieler nach Teamwechsel Rot->Blau: alle Drops eingesammelt (Carried 0 -> 7), Gesamt 50 – ok (echter Zweitspieler nicht getestet).
- Ablauf: 4 Drops verschwanden nach 15,03 s ab Tod, alle 50 Kristalle danach auf Fundort-Markern – ok.
- Erhaltung: Feld + getragen = 50 vor/nach Tod, nach Ablauf, nach Abgrund-Tod und nach Einsammeln (4 Tode insgesamt) – ok. Eingelagerte Kristalle gibt es auf diesem Branch noch nicht (T-021), also nicht geprüft.
- Tod ohne Kristalle: 0 Drops – ok.
- Tod bei Y = -500 (ausserhalb Bounds): 0 Drops im Feld ausserhalb, nichts unter Y = 0, Gesamt 50 – ok.
- Console: keine Errors/Warnings aus dem Code (nur Asset-Meldung 203785492 und ein Fehler meines Testskripts).
- **Nicht getestet:** PlayerRemoving-Drop (nur ein Spieler im Studio, kein Zweitclient); Dropped-Feedback am Client (Client-Auswertung existiert noch nicht, Effekte nicht Teil des Tasks).

### Nacharbeit Review Runde 1
- Mangel 1: `checkPickups` nutzt jetzt einen Segmenttest (Kristall zur Strecke letzte -> aktuelle HRP-Position). Plausible Länge = `Dash.Speed * Validation.SpeedToleranceFactor * dt + Validation.ExtraDistancePerInterval` (FlightConfig); längere Strecken zählen als Teleport (nur aktueller Punkt). Track wird bei Tod, neuem Charakter, Teamwechsel, Phasenende und `PlayerRemoving` gelöscht.
- Mangel 2: Feedback-Arten als gefrorene Tabelle `CrystalMode.FeedbackKind` in `src/shared/Data/CrystalMode.luau`; Server nutzt `FeedbackKind.Pickup`.
- Playtest Durchflug (Server-Skript bewegt das HRP pro Heartbeat geradlinig mittig durch je einen Kristall, frischer Zyklus mit 50 Kristallen, 60 Studs Strecke): 110 Studs/s: 8/8, 140 Studs/s: 8/8. Seitlicher Versatz und Client-Besitz des HRP (echte Replikation) nicht erneut getestet. Console ohne neue Errors/Warnings.
- Mangel 4 (Abgang mit Kristallen) gehört zu T-023: Kristalle des Spielers sind bis dahin aus dem Umlauf. Im PR erwähnen: `src/server/init.server.luau`, `src/shared/Data/CrystalMode.luau`.

**Nachbesserung nach Review Runde 1:** Todesort ausserhalb der Bounds, aber im Flugraum (Y >= `ArenaConfig.MinHeight`) wird auf die Bounds geklemmt; Drops streuen um den geklemmten Punkt. Direkt heim nur bei Abgrund (Y < MinHeight), nicht-endlicher Position oder fehlendem Charakter (Position jetzt `Vector3?`, kein `math.huge` mehr). Dropped-Feedback sendet die tatsächlich gedroppte Anzahl und den geklemmten Punkt. `HomeSpawn`-Attributname als `CrystalField.ATTR_HOME_SPAWN` geteilt. Beim Ablauf bleibt der reservierte Fundort, falls frei (`pickFreeSpawn(prefer, ignore)`). `stop()` entfernt. Nachtest: Tod bei (-150,100,200) mit 5 Kristallen: 5 Drops, max. Z = 160,00, max. Abstand zum geklemmten Punkt 4,97, Gesamt 50; nach 17 s 0 Drops, 50 im Feld; Abgrund-Tod bei Y = -500 mit 4 Kristallen: 0 Drops, Feld 50. Console ohne Errors/Warnings.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git show 3d033bc` (T-023-Anteil; T-019 ist bereits freigegeben), Playtest per Studio-MCP (Server-Datamodel,
Rojo-Stand vorab per Quelltextvergleich bestätigt). Hinweis: Code aus `execute_luau` hat einen eigenen `require`-Cache,
deshalb wurde nur über Tags/Attribute beobachtet und über echte Spielereignisse ausgelöst (Health = 0, Fallen-Parts-Höhe,
Kick), nicht über Modulfunktionen.

### Akzeptanzkriterien
- **6 Kristalle, Tod → 6 Drops innerhalb 6 Studs, Carried = 0:** erfüllt. 6 Drops, max. Abstand 5,95 Studs, Carried 6 → 0, Feld 44 → 50.
- **Anderer Spieler (beliebiges Team) sammelt ein:** erfüllt (eingeschränkt). Kein echter Zweitspieler möglich; Teamwechsel Rot → Blau, 5/5 Drops eingesammelt, Summe 50. Im Code hängt das Einsammeln weder von Team noch von `IsDrop` ab.
- **Ablauf nach 15 s ± 0,5 s, Wiedererscheinen an leeren Fundorten:** erfüllt. Letzte Drops waren nach 15,04 s weg. Danach lagen alle Kristalle auf ihrem Marker, kein Fundort war doppelt belegt.
- **Erhaltung 50:** erfüllt. Die Summe aus Feld und Getragenen war nach jedem Tod, jedem Ablauf, beim Abgang, beim Rundenende und in der Folgerunde 50 (insgesamt 6 Tode/Abgänge). Eingelagerte Kristalle gibt es auf diesem Branch noch nicht (T-021).
- **Tod ohne Kristalle → keine Drops:** erfüllt (`dropCarried` bricht bei carried <= 0 ab; beim Fall-Tod nach Respawn bestätigt).
- **Tod ausserhalb der Arena: keine Drops ausserhalb:** formal erfüllt, inhaltlich mangelhaft (siehe wichtiger Mangel 1). Bei einem echten Tod unter der Fallen-Parts-Höhe (Y = -520, HRP zerstört) kamen 0 Drops, alles lag am Fundort, Summe 50. Bei Z = 200 (normaler Flugraum) kamen aber ebenfalls 0 Drops: 7 Kristalle wurden direkt heimgeschickt, nicht geklemmt.
- **Keine Errors/Warnings:** erfüllt. In der Console nur die bekannte Asset-Meldung 203785492.

Zusätzlich geprüft:
- **Abgang ohne Charakter (Kick):** 5 getragene Kristalle gingen an freie Fundorte. Summe 50, keine nicht-endlichen Positionen, keine Warnung.
- **Abgang mit Charakter:** nicht prüfbar. Studio beendet die Solo-Sitzung beim Kick des letzten Spielers, bevor ausgewertet werden kann (zweimal versucht). Der Code-Pfad ist derselbe wie beim Tod und nur gelesen.
- **Rundenende mit offenen Drops:** 9 Drops bei Zeit <= 8 s, in Ended waren 0 Kristalle da und Carried = 0. Die alten `task.delay`-Abläufe trafen in die neue Runde. Sie liefen dank der `contains`/`DropId`-Prüfung ohne Wirkung ab. Neue Runde: 50 Kristalle, alle auf dem Marker, keine Drops, keine Errors.
- **Race Ablauf gegen Einsammeln:** per Code geprüft. Luau läuft single-threaded. Das Einsammeln entfernt den Kristall aus `crystals`, also gibt `contains` false zurück. `clearAll` leert die Tabelle. `DropId` ist pro Drop eindeutig. Ein veralteter Timer kann keinen fremden oder neuen Kristall bewegen. Korrekt.
- **Sicherheit:** kein neues Remote. Es geht nur Server → Client (`CrystalFeedback`), es gibt keine Client-Eingabe. Unkritisch.
- **Scope:** Der `PlayerRemoving`-Drop war im T-019-Review ausdrücklich an T-023 verwiesen, also kein Scope-Überschuss. Ownership ist ok (Modes = Fabian). `src/shared` ist unverändert.
- **IP:** keine Original-Namen oder -Inhalte.
- **Konventionen:** `--!strict`, `task.*`, Services oben, Connections gesammelt. Nichts Deprecated.

### Mängel
**wichtig**
- `src/server/Modes/CrystalMode/CrystalDrops.luau:75`: `direct = not inBounds(position)`. Jeder Tod ausserhalb von `TestArena.Bounds` (X ±260, Y 50–250, Z ±160) schickt alle Kristalle sofort heim. Der erlaubte Flugraum (`ArenaConfig`: Zylinder R400, Y 10–300) ist aber deutlich grösser: Z 160–360, unter Y 50 (unter den Inseln) und über Y 250. Im Playtest bei (-150, 100, 200) gingen 7 Kristalle ohne Drop heim. Damit fehlt in einem grossen, normal erreichbaren Teil der Arena die K-1-Mechanik, und Träger können ihre Kristalle durch einen Tod am Rand „retten“, statt sie dem Gegner zu überlassen. Das Kriterium nennt als Mittel zuerst „geklemmt auf Arena-Bounds“.
  **Lösung:** Den Todesort selbst klemmen (`clampToBounds(position)` als Streumittelpunkt), wenn er endlich ist und im Flugraum liegt (z. B. horizontal innerhalb `ArenaConfig.Radius + HardLimitMargin`, Y zwischen `MinHeight - HardLimitMargin` und `MaxHeight + HardLimitMargin`). Nur bei nicht-endlicher Position oder weit ausserhalb (Fallen-Parts-Tod, Abgrund) direkt `returnHome`. Nachtest: Tod bei Z = 200 → Drops innerhalb von 6 Studs um den geklemmten Punkt (Z <= 160).

**klein**
- `CrystalDrops.luau:121`: Für den Abgang ohne Charakter wird `Vector3.new(math.huge, ...)` als Signal genutzt, und `spawnAt` setzt `Part.Position` kurz auf inf (Zeile 82), bevor `returnHome` den Kristall versetzt. Im Test ohne Warnung, aber fragil. Besser `position: Vector3?` übergeben und bei nil direkt am Fundort-Marker erzeugen.
- `CrystalDrops.luau:97`: `Dropped`-Feedback meldet `amount`, auch wenn die Schleife vorher abbricht (Zeile 80/85). Die tatsächlich erzeugte Anzahl zählen und melden.
- `CrystalDrops.luau:67`: String-Literal `"HomeSpawn"` statt einer Konstante wie `ATTR_HOME_SPAWN` (Konsistenz mit den übrigen Attributnamen).
- `CrystalDrops.luau:65`: `pickFreeSpawn` beim Ablauf zählt die eigene `HomeSpawn` des Drops als belegt. Der Drop wechselt dadurch unnötig den Fundort, wenn sein reservierter frei wäre. Er könnte einfach seinen beim Erzeugen reservierten `HomeSpawn` behalten (der ist bereits exklusiv). Funktional harmlos.
- `CrystalDrops.luau:139`: `CrystalDrops.stop()` wird nirgends aufgerufen. Entweder aus `CrystalMode` nutzen oder entfernen.
- Hinweis ausserhalb des Tasks (kein Mangel von T-023): Ein per Server auf Y = -470 versetzter Charakter blieb dort ohne Rückdruck schweben. Die Arena-Grenzen aus `ArenaConfig` scheinen serverseitig nicht durchgesetzt zu werden. An Patrick (Movement) bzw. T-012 weitergeben.

## Review Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git show 94a069a`, Rojo-Stand in Studio per Quelltextvergleich bestätigt, Playtest per Studio-MCP (Server).

### Nachtest der Mängel aus Runde 1
- **Klemmen am Rand (wichtig):** behoben. Tode mit je 5 Kristallen:

  | Todesort | Drops | max. Abstand zum geklemmten Punkt | ausserhalb Bounds | Summe |
  |---|---|---|---|---|
  | (-150, 100, 200), seitlich ausserhalb | 5 | 5,04 | 0 | 50 |
  | (-150, 30, 0), im Flugraum unter Bounds-Y 50 | 5 | 5,86 | 0 | 50 |
  | (-100, 20, 90), unter einer Insel | 5 | 5,45 | 0 | 50 |
  | (-240, 290, -150), über Bounds-Y | 5 | 4,52 | 0 | 50 |

  CarriedCrystals war jeweils 0.
- **Kristalle in Geometrie:** Kein Drop lag innerhalb eines der 16 Arena-Parts (Box-Test gegen `Workspace.Arena`). Der geklemmte Mittelpunkt liegt immer auf einer Bounds-Fläche. Kein Arena-Objekt berührt diese Flächen (Inseln Y 58–112, Z innerhalb ±110), also bleiben Rand-Drops frei erreichbar. Drops können auch innerhalb der Bounds in eine Insel streuen, wie schon in Runde 1. Inseln sind 4 Studs dick, `PickupRadius` ist 4, deshalb bleiben sie einsammelbar.
- **Abgrund-Tod (echt, HRP unter der Fallen-Parts-Höhe zerstört):** 4 Kristalle → 0 Drops, keine Kristalle unter Y 50, Summe 50.
- **Ablauf behält den reservierten Fundort:** 5/5 Drops kehrten nach 16 s an ihren beim Erzeugen reservierten `HomeSpawn` zurück. Kein Fundort doppelt belegt, alle Kristalle auf ihrem Marker, Summe 50.
- **`Vector3?` statt `math.huge`, Feedback-Anzahl, Konstante, `stop()`:** per Code geprüft, in Ordnung.
- **Erhaltung 50:** Über 9 weitere Tode war die Summe aus Feld und Getragenen stets 50.
- **Console:** keine Errors/Warnings (nur die bekannte Asset-Meldung 203785492).
- **Nicht erneut getestet (unverändert seit Runde 1):** Abgang mit Charakter. Studio beendet die Solo-Sitzung beim Kick. Der Pfad nutzt jetzt `root.Position` bzw. nil, die Logik ist identisch zum Tod.

### Mängel (klein, nicht blockierend)
- `src/server/Modes/CrystalMode/CrystalDrops.luau:32`: `local limit = 1e6` ist eine lokale Magic Number. Als benannte Modulkonstante oben führen (z. B. `MAX_FINITE_COORD`).
- `CrystalDrops.luau:35-36`: doppelte Leerzeile nach `isFinite`.
- `src/server/Modes/CrystalMode/CrystalField.luau:120`: `local free` wird vor dem frühen `return prefer` angelegt. Kosmetik, unter die Prüfung verschieben.
- `CrystalDrops.luau` `start()`: Die Connections werden nach dem Entfernen von `stop()` nicht mehr gehalten. Das ist unkritisch, weil sie modullebenslang laufen und ein Guard davor sitzt. Es entspricht dem Muster in `CrystalField.init`.
- Beobachtung ohne Reproduktion: In einem Testlauf fehlten 2 von 5 vorgemerkten Drops vor ihrem Ablauf (vermutlich eingesammelt). Die Summe blieb 50. Ein gezielter Wiederholungslauf zeigte 5/5 korrekt abgelaufen. Kein Fehlerbild erkennbar, nur zur Kenntnis.
- Hinweis aus Runde 1 bleibt bestehen (nicht T-023): Die Arena-Grenzen aus `ArenaConfig` scheinen serverseitig nicht durchgesetzt zu werden. Ein Charakter schwebte bei Y = -470.
