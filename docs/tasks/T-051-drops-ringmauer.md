# T-051: Kristall-Drops in der Ringmauer (Kreis-Bounds, nicht in Mauern)

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-051-drops-ringmauer
- **Abhängig von:** T-046 (`BoundsRadius`, Mauern mit Tag `ArenaSolid`)
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname, docs/design/GDD.md#startwerte-balancing (K-1)

## Ziel
Stirbt ein Träger dicht an einer Mauer oder wird ein Hort beschädigt, landen alle Drops dort, wo man sie auch
einsammeln kann: im Gang, nicht in einer Mauer, nicht im Boden und nicht hinter der Aussenmauer. Heute streut
`CrystalDrops` in einer Kugel (Radius 6) um den Todesort und klemmt nur auf die Bounds-Box.

## Umfang
- `src/server/Modes/CrystalMode/CrystalDrops.luau`:
  - **Klemmen:** zusätzlich zur Box auf `BoundsRadius` (horizontal, um die X/Z-Mitte von `ArenaConfig.Center`), wenn
    das Layout ihn hat. Ohne `BoundsRadius` bleibt alles wie bisher (Kreuzwind, Testarena).
  - **Frei von Geometrie:** Nach dem Streuen prüfen, ob der Drop-Punkt näher als `DropWallClearance` an einem Teil mit
    Tag `ArenaSolid` liegt (z. B. `Workspace:GetPartBoundsInRadius` mit `OverlapParams` nur auf `ArenaSolid`). Wenn
    ja: Punkt schrittweise Richtung Streu-Mitte zurückziehen; ist auch die Streu-Mitte nicht frei, die Mitte selbst
    in kleinen Schritten von der nächsten Fläche weg verschieben (höchstens `DropMaxPushDistance`), sonst den Drop an
    einen freien Fundort schicken (wie beim Abgrund).
  - Die **Streu-Mitte** selbst wird genauso geprüft (Todesort direkt an der Wand).
  - Gilt auch für Hort-Drops (`VaultService` ruft `spawnDrops` mit einem Punkt über dem Hort auf; dort keine Änderung
    nötig, nur mittesten).
- Werte in `src/shared/Data/CrystalMode.luau`.
- **Nicht** Teil dieses Tasks: Drops auf Plattformen ablegen (sie schweben wie bisher), andere Streuform, Änderungen
  an `VaultService` oder am Movement.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalDrops.luau`
- `src/shared/Data/CrystalMode.luau` (neue Werte, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Ringmauer: 10 Tode mit je 10 getragenen Kristallen (Debug-Befehle), jeweils mit dem Rücken direkt an einer
      Mauer, an einem Riegel, in einer Torlaibung, im Fenster und direkt über dem Boden. Für **jeden** Drop gilt
      (Command-Bar-Skript): Abstand zum nächsten `ArenaSolid`-Teil ≥ `DropWallClearance` − 0,1, horizontaler Abstand
      zur Mitte ≤ 334, Y ≥ 102.
- [ ] Jeder dieser Drops ist einsammelbar: Der Spieler sammelt nach jedem Tod (nach Respawn hinfliegen) alle 10 ein,
      der Zähler steigt um 10.
- [ ] Hort-Schaden über den Debug-Befehl lässt Kristalle neben dem Hort fallen; alle liegen im Mittelgang und sind
      einsammelbar.
- [ ] Erhaltung: Im Umlauf bleiben immer 50 Kristalle (Debug-Ausgabe nach jedem Test).
- [ ] Kreuzwind: Drops verhalten sich wie vorher (ein Tod mitten in der Luft: Streuung um den Todesort, Radius ≤ 6).
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. `Active` lokal auf `Ringwall`. Kristalle per `DebugCommands` geben, Tod per Debug-Schaden bzw. Health = 0.
2. Nach jedem Tod Skript in der Command Bar: alle Parts mit `IsDrop` → Abstand zu `ArenaSolid` (Overlap-Abfrage mit
   wachsendem Radius) und Radius/Höhe ausgeben.
3. Gegenprobe `Active = Crosswind`.

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau`:
| Wert | Start | Quelle |
|---|---|---|
| `DropWallClearance` | 3 Studs (Spieler erreicht den Drop: Einsammel-Radius 4 > 3, Charakter ≈ 1,5 von der Wand) | P |
| `DropMaxPushDistance` | 12 Studs | P |
| Schrittweite beim Zurückziehen | 1 Stud | P |

---
## Umsetzung
**Geänderte Dateien:** `src/server/Modes/CrystalMode/CrystalDrops.luau`, `src/shared/Data/CrystalMode.luau`
(neu: `DropWallClearance` 3, `DropMaxPushDistance` 12, `DropStepDistance` 1).

**Umsetzung:** `clampToBounds` klemmt zusätzlich auf den Kreis `BoundsRadius` um `ArenaConfig.Center` (X/Z). Nur bei
Karten mit `BoundsRadius` (Ringwall): Die Streu-Mitte wird mit `GetPartBoundsInRadius` (Filter Tag `ArenaSolid`) auf
`DropWallClearance` geprüft und sonst in 1-Stud-Schritten (26 Richtungen, bis 12 Studs) zum nächsten freien Punkt
geschoben; gibt es keinen, gehen die Kristalle an freie Fundorte. Jeder Drop läuft von der freien Mitte in 1-Stud-Schritten
zum Streupunkt und bleibt vor dem ersten zu nahen Punkt stehen (so landet er immer im selben Gang wie die Mitte, nicht
hinter einer dünnen Wand). Kreuzwind (ohne `BoundsRadius`) läuft unverändert.

**Test:** Active lokal auf Ringwall, frischer Play-Server, Server-Skript via execute_luau ruft `CrystalDrops.spawnDrops(pos, 10)`
direkt auf (kein Spieler-Flug/keine Debug-Kills). Abstand je Drop unabhängig per Punkt-zu-OBB-Abstand zu allen 195
`ArenaSolid`-Teilen berechnet. Active danach auf Crosswind zurückgesetzt (nicht im Commit).
- Kriterium 1 (Abstand/Radius/Y): 44 Tode je 10 Kristalle, je 1 Stud neben einer Fläche (Mauer, Riegel, Tore, Boden-nah Y=103,
  zufällige Höhe): 0 verletzende Drops (kleinster Abstand 3,0000, maxR ≤ 334, Y ≥ 102). In 2 der 44 Fälle keine freie Mitte
  innerhalb 12 Studs: Kristalle gingen an Fundorte (erlaubter Fallback). Zusatz 10 Extremfälle (Todesort mitten in der
  Mauer): 8 ok, 2 Fallback. Fenster/Torlaibung nicht gezielt, nur über die zufälligen Flächen abgedeckt.
- Kriterium 2 (einsammelbar): NICHT per Spieler geprüft. Nur indirekt: Abstand ≥ 3 < PickupRadius 4.
- Kriterium 3 (Hort): Hort-Drop-Punkt (wie VaultService ihn berechnet) direkt aufgerufen, beide Horte: 10 Drops, Abstand
  ≥ 8,2, im Mittelgang. `/vaultdmg` selbst nicht getestet (Match nicht in Kampfphase, `applyDamage` bricht dann ab).
- Kriterium 4 (Erhaltung): 10 getragen + 40 im Feld, Tod an der Wand: danach 50 im Feld. OK.
- Kriterium 5 (Kreuzwind): Drop bei (0,150,0): 10 Drops, max. Abstand 5,7 (≤ 6). OK.
- Kriterium 6 (Console): keine Errors/Warnings durch diese Änderung; nur bekannte "Infinite yield ... PlayerModule" (Movement).


### Runde 2 (Implementer)
Änderungen in `CrystalDrops.luau`: Hindernisse sind jetzt Teile mit Tag `ArenaSolid` **und** `Vault` (`OBSTACLE_TAGS`);
`GetPartBoundsInRadius` nutzt `OverlapParams` (Include, Liste einmal pro `spawnDrops` neu aufgebaut); Kopfkommentar
aktualisiert; doppelte Leerzeilen entfernt; Kommentar zu Zylindern (zählen als Box, konservativ). Die Abstandsprüfung
(Mitte verschieben, Drops zurückziehen) läuft jetzt auf **allen** Karten, damit der Hort auch auf Kreuzwind frei bleibt;
nur die Kreis-Klemmung hängt weiter an `BoundsRadius`. Ohne Hindernis in Reichweite (Luft-Tod) ändert sich nichts.
Test: frischer Play-Server, Kampfphase (Running), Hort-Bestand per Attribut gesetzt (Kristalle vorher real eingesammelt),
dann echter Chatbefehl `/vaultdmg 1000` über TextChatService vom Client; Abstand je Drop zu allen `ArenaSolid`- und
`Vault`-Teilen per Punkt-zu-OBB-Rechnung.
- Ringwall: Lauf 1: 13 Drops, kleinster Abstand 3,02; Lauf 2: 9 Drops, 3,07; Erhaltung 50 im Feld nach dem Schaden.
- Kreuzwind: 14 Drops, kleinster Abstand 3,01, Erhaltung 50.
- Einsammeln per Spieler: nicht belegt. Der Spieler wird bei Teleport an die Drops von der Hort-Verteidigung
  (VaultDefense, Reichweite 25) getötet, bevor er alle eingesammelt hat (carried blieb 0). Erreichbarkeit nur indirekt:
  Abstand ≥ 3 < Pickup-Radius 4, der Hort-Körper selbst ist jetzt Hindernis.
- Active nach den Tests zurück auf Crosswind (nicht im Commit).

## Notizen für Planner
- Die Geometrie-Prüfung ist an `BoundsRadius` gekoppelt (Ringwall). Soll sie auch auf Kreuzwind (Pfeiler)? Bisher bewusst nicht.
- Wer in einer Mauer stirbt (>12 Studs bis frei) löst den Fundort-Fallback aus; im echten Spiel wegen Kollision kaum möglich.
- Echter Einsammel-Test per Spieler und `/vaultdmg` in der Kampfphase stehen noch aus (Reviewer).

## Review
## Review (2026-12-16)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff feature/T-049-minimap-ringmauer...HEAD` (3 Dateien), Playtest auf frischem Play-Server mit
`Active` lokal = Ringwall (danach zurückgesetzt, Studio auf Crosswind neu gestartet). Echte Tode über
`Humanoid.Health = 0` mit vorher eingesammelten Kristallen (kein Direktaufruf von `spawnDrops`), Abstände per eigener
Punkt-zu-OBB/Zylinder-Rechnung gegen alle 195 `ArenaSolid`-Teile.

### Akzeptanzkriterien
- [x] **Abstand/Radius/Höhe – erfüllt.** 12 echte Tode mit 10–12 Kristallen: Aussenmauer, Innenring-Aussenfläche,
      Kammerriegel-Seite, Kerntor-Laibung + Boden, Fenster (Laibung + Bank, Y 201,5), freier Boden (Y 101,5), Tieftor
      unter dem Sturz, Dreifach-Ecke Innenriegel/Ring/Boden, Kernsäule, Spawnbalkon, Grenzriegel, Ecke
      Grenzriegel/Aussenmauer bei Y 250. Kleinster Abstand aller Drops 3,000, max. Radius 334,0, min. Y 103,0.
      Kein Fundort-Fallback in diesen Fällen.
- [~] **Einsammelbar (Tode) – erfüllt mit Einschränkung.** Nach jedem Respawn alle Drops eingesammelt (Zähler +10/+12),
      aber per Teleport, nicht per Flug. Da jeder Drop ≥ 3 von `ArenaSolid` liegt (Pickup-Radius 4, Wurzel kommt bis
      ≈ 1 an eine Wand), gilt das auch physisch als erreichbar. Beim Spawnbalkon sammelt der Respawn 8 von 10 Drops
      sofort automatisch ein (siehe Notiz unten, nicht Teil dieses Tasks).
- [ ] **Hort-Drops – nicht erfüllt.** `/vaultdmg 1000` in der Kampfphase, 2 Läufe (11 bzw. 12 Kristalle). Alle Drops
      liegen im Mittelgang neben dem Hort, **aber 3 von 11 bzw. 2 von 12 liegen im Hort-Körper selbst**
      (Hort = Box 10×8×10, Y 100–108, ist kein `ArenaSolid`). Ein Drop bei (-240,1 / 105,4 / -1,1) war physisch
      **nicht einsammelbar**: Der Charakter steht auf dem Hort mit der Wurzel bei Y 111 (gemessen), Abstand 5,6 > 4;
      von der Seite kommt die Wurzel bis 0,74 an die Hortfläche, Abstand 4,6 > 4. Der Kristall kehrt erst nach
      `DropLifetime` heim. Ursache: Streumitte liegt 3 über der Hort-Oberkante, Streuradius 6 → bis 3 Studs in den Hort.
- [x] **Erhaltung – erfüllt.** Nach jedem Test Feld + getragen + Hort = 50 (auch nach Hort-Schaden, Teamwechsel,
      Rundenwechsel).
- [x] **Kreuzwind – erfüllt.** Tod mitten in der Luft: 12 Drops, max. 5,96 vom Todesort. `isWallClear`/`findClearCenter`
      laufen ohne `BoundsRadius` nicht (Code geprüft).
- [x] **Console – erfüllt.** Keine Errors/Warnings aus `CrystalDrops`; nur das bekannte „Infinite yield …
      PlayerModule“ (Movement, Patrick).

### Bewertung der Fundort-Fallbacks (Frage des Implementers)
Die Fallbacks treten **nur auf, wenn der (geklemmte) Todesort in fester Geometrie liegt**, nicht neben einer Mauer:
- Zufallsstichprobe 1 804 Punkte, 0–1,5 Studs **ausserhalb** einer `ArenaSolid`-Fläche (alle Höhen 100–300, also
  auch geklemmte Höhen > 255): **0 Fallbacks**, alle Mitten innerhalb von 12 Studs frei.
- 6 184 Punkte **innerhalb** von Geometrie: 148 Fallbacks, vor allem an Stössen Riegel/Ring
  (z. B. Innenriegel-Ende bei r ≈ 140 = Ring-Aussenfläche), wo die Punkte für ein einzelnes Teil „flach“, im
  vereinigten Körper aber tief liegen. Die 2 Fälle aus dem Implementer-Test sind sehr wahrscheinlich solche Punkte
  („1 Stud neben“ einem Teil, aber im Nachbarteil).
- Ein Charakter kann wegen Kollision nicht in einer Mauer sterben; ein Träger „direkt an der Mauer“ (Wurzel ≈ 1–1,5
  von der Fläche) löst also keinen Fallback aus und lässt seine Kristalle an der letzten Position fallen. Der Fallback
  greift nur bei Clipping/Exploit oder `PlayerRemoving` in der Wand – dort ist „nach Hause“ besser als ein
  Kristall in der Mauer. **Spielerisch akzeptabel**, widerspricht K-1 im normalen Spiel nicht.

### Performance
`GetPartBoundsInRadius` (r = 3) gemessen: 0,0005 ms je Abfrage im freien Raum; der schlimmste Fall von
`findClearCenter` (312 Abfragen, Mitte in der Mauer) 0,16 ms. Je Drop höchstens ≈ 7 Abfragen. Unkritisch, auch bei
mehreren Toden im selben Frame. `GetPartBoundsInRadius` prüft gedrehte Blöcke exakt (getestet: Punkt in der AABB, aber
18 Studs von der OBB → kein Treffer).

### Mängel
**wichtig**
- `src/server/Modes/CrystalMode/CrystalDrops.luau:60-67` (`isWallClear`) – Hort-Drops können im Hort-Körper landen
  und sind dann teils nicht einsammelbar (Kriterium 3). Der Hort trägt nicht `ArenaSolid`. – Lösung ohne Änderung an
  `VaultService`: in `isWallClear` auch Teile mit Tag `Vault` als Hindernis zählen (oder eine Liste
  `DropObstacleTags = { "ArenaSolid", "Vault" }` in `CrystalMode.luau`). Die Streumitte liegt genau
  `DropWallClearance` (3) über der Hort-Oberkante, ist also frei; `pullBackToClear` hält dann alle Drops ≥ 3 vom Hort
  fern, und der Charakter auf dem Hort (Wurzel Y 111) erreicht sie. Danach Kriterium 3 per Spieler (nicht Teleport)
  erneut prüfen. Hinweis: Dasselbe Problem besteht auf Kreuzwind (dort keine Geometrie-Prüfung) – Planner-Notiz.

**klein**
- `CrystalDrops.luau:61` – `GetPartBoundsInRadius` ohne `OverlapParams`: liefert auch Charaktere, Kristalle usw.,
  gefiltert wird erst per `HasTag`. Die Task-Beschreibung nannte `OverlapParams`. Performance ist unkritisch (s. o.);
  optional `OverlapParams` mit `FilterType = Include` auf den Arena-Ordner.
- `CrystalDrops.luau:61` – Zylinder (Kernsäule, Kernplattform) werden von `GetPartBoundsInRadius` als Box behandelt;
  an der Säule halten Drops diagonal bis ≈ 3,6 Studs mehr Abstand als nötig. Unschädlich (nur konservativ), Kommentar
  wäre hilfreich.
- `CrystalDrops.luau:7-8` – Modul-Kopfkommentar beschreibt nur Bounds-Klemmung und Abgrund-Fallback; Kreis-Klemmung,
  Wandabstand und neuer Fundort-Fallback (Mitte in Geometrie) fehlen.
- `CrystalDrops.luau:38-39, 108-109` – doppelte Leerzeilen.

### Regeln / Sicherheit / Scope / IP
- Ownership: nur `src/server/Modes/` (Fabian) und `src/shared/Data/CrystalMode.luau` (shared → im PR-Text erwähnen).
  Keine Patrick-Dateien. `--!strict` vorhanden, Services oben, keine deprecated APIs, Werte in `CrystalMode.luau`,
  keine neuen Remotes, keine neuen Connections (keine Leaks). Todesort kommt vom Server (`RespawnService.Died`), nicht
  vom Client.
- Scope: eingehalten, keine Änderungen an `VaultService`/Movement.
- IP: keine Original-Namen oder -Inhalte.

### Notiz für Planner (nicht Teil dieses Tasks)
- Tod auf dem eigenen Spawnbalkon: Der Respawn sammelt die eigenen Drops sofort wieder ein (8 von 10 im Test).
  Gewollt?

## Review Runde 2 (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff 38e8f17..HEAD` (Commit 706a546, nur `CrystalDrops.luau` und die Task-Datei). Playtest auf frischen
Play-Servern, erst `Active` lokal = Ringwall, danach zurück auf Crosswind (Rojo-Sync geprüft, nicht committet).
Echte Tode über `Health = 0`, echter Chatbefehl `/vaultdmg 1000`, Abstände per eigener Punkt-zu-OBB-Rechnung gegen alle
`ArenaSolid`- **und** `Vault`-Teile.

### Akzeptanzkriterien
- [x] **Abstand/Radius/Höhe (Ringwall) – erfüllt.** Gegenprobe der schwierigsten Fälle aus Runde 1 nach dem
      Umbau auf `OverlapParams`: Kerntor-Laibung + Boden, Fenster (Laibung + Bank), Dreifach-Ecke Innenriegel/Ring/Boden,
      je 12 Kristalle: kleinster Abstand 3,000 / 3,007 / 3,000, Radius ≤ 205, Y ≥ 103,0.
- [x] **Einsammelbar (Tode) – erfüllt.** Nach jedem Respawn alle 12 eingesammelt (+12).
- [x] **Hort-Drops – erfüllt.** Einsammeln ohne Code-Änderung belegt: Kristalle real eingesammelt und eingelagert,
      Spieler auf Team Blau ausser Reichweite der Abwehr (≈ 83 Studs), `/vaultdmg 1000`, danach Spieler zurück auf
      Team Rot (eigener Hort → keine Abwehr), dann die Drops eingesammelt.
      - Ringwall: 12 Drops, kleinster Abstand zum Hort 3,12, alle bei Y ≥ 111,1 (= Standhöhe der Wurzel auf dem Hort,
        gemessen 111,0), alle im Mittelgang; **12 von 12 eingesammelt**, Wurzel endete auf dem Hort bei Y 111,0.
      - Kreuzwind: 13 Drops, kleinster Abstand 3,03, alle bei Y ≥ 83,0 (Hort-Oberkante 80 + 3); **13 von 13
        eingesammelt**.
- [x] **Erhaltung – erfüllt.** Nach jedem Test Feld + getragen + Hort = 50.
- [x] **Kreuzwind – erfüllt.** Tod in der Luft (40, 200, 60): 13 Drops, max. 5,74 vom Todesort.
- [x] **Console – erfüllt.** Keine Errors/Warnings aus `CrystalDrops` (Server-Log: nur Studio-Plugin- und
      Asset-Meldungen ohne Bezug zum Task).

### Bewertung: Abstandsprüfung jetzt auch auf Kreuzwind
Der Task sagte „ohne `BoundsRadius` bleibt alles wie bisher“; das ist eine bewusste Abweichung vom Umfang. Sie ist
**in Ordnung**, weil sie das in Runde 1 gemeldete Hort-Problem auch auf Kreuzwind behebt und das Kreuzwind-Kriterium
(Luft-Tod, Radius ≤ 6) weiter erfüllt ist. Zusätzlich gegengeprüft:
- Tod 1,5 über Insel A3: 13 Drops, kleinster Abstand 3,04 (vorher hätten Drops in der Insel landen können).
- Tod 1,5 neben Pfeiler A-Mitte: kleinster Abstand 3,06.
- Tod in der Mitte von Windtor A: kleinster Abstand 9,6, max. 5,88 vom Todesort (Windtor-Rahmen sind `ArenaSolid`,
  die Wind-Zone nicht – Drops bleiben im Tor).
- `SafetyFloor` (Y 20) ist `ArenaSolid`, liegt aber unter `Bounds.Min.Y` 40 minus 3 → keine Auswirkung.
Bedingung: Die Verhaltensänderung auf Kreuzwind im PR-Text nennen.

### Mängel
**klein**
- `docs/tasks/T-051-drops-ringmauer.md`, Abschnitt „Notizen für Planner“, erster Punkt – sagt noch, die Prüfung sei an
  `BoundsRadius` gekoppelt; ist seit Runde 2 überholt. Beim Merge oder im PR-Text richtigstellen.
- `CrystalDrops.luau` `refreshObstacles` – baut die Include-Liste bei jedem `spawnDrops` neu auf (≈ 200 Teile). Für
  die Ereignis-Rate (Tode, Hort-Schaden) unkritisch; ein Cache über `GetInstanceAdded/RemovedSignal` wäre möglich,
  ist aber nicht nötig.

Mängel aus Runde 1 (Hort, `OverlapParams`, Kopfkommentar, Leerzeilen, Zylinder-Kommentar): alle behoben.
Regeln: `--!strict`, keine Magic Numbers, keine neuen Remotes/Connections, nur Fabians Bereich. IP: unauffällig.
