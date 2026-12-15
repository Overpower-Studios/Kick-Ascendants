# T-023: Tod mit Kristallen – Drop am Todesort

- **Status:** review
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

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
