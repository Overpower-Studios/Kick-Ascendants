# T-051: Kristall-Drops in der Ringmauer (Kreis-Bounds, nicht in Mauern)

- **Status:** umgesetzt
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

## Notizen für Planner
- Die Geometrie-Prüfung ist an `BoundsRadius` gekoppelt (Ringwall). Soll sie auch auf Kreuzwind (Pfeiler)? Bisher bewusst nicht.
- Wer in einer Mauer stirbt (>12 Studs bis frei) löst den Fundort-Fallback aus; im echten Spiel wegen Kollision kaum möglich.
- Echter Einsammel-Test per Spieler und `/vaultdmg` in der Kampfphase stehen noch aus (Reviewer).

## Review
<!-- reviewer -->
