# T-046: Graybox-Blockout der Arena „Ringmauer“

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-046-ringmauer-blockout
- **Abhängig von:** T-040 bis T-044 (auf dem Branch vorhanden: `ArenaLayout`, `Active`, `ArenaBuilder`,
  `ArenaValidator`, `RingGeometry`, `BoundaryVisual`). Kein offener Task von Patrick nötig.
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (M12–M14, M18, M20)

## Ziel
Ein Match der Kristallhatz läuft auf der zweiten Karte „Ringmauer“: ein rundes Labyrinth aus drei Mauerringen und
einer Aussenmauer um einen offenen Kern, mit Toren, Fenstern und Riegeln. Die Mauern reichen bis zur Decke, man kann
nicht darüber fliegen. Alles ist aus Platzhalter-Parts gebaut und wird aus Daten erzeugt. „Kreuzwind“ bleibt
unverändert und wird per Zeile in `Active.luau` gewählt.

## Umfang
- **Datentypen** in `src/shared/Data/Arenas/ArenaLayout.luau` (alle neuen Felder optional, Kreuzwind und Testarena
  bleiben unverändert gültig). Felder und Bedeutung: GDD, „Daten und Code (Schnittstelle)“:
  `RingWalls` (mit `Gaps`, `Windows`), `Spokes`, `CenterSpokes` (mit `Openings`), `Floor`, `Lid`,
  `CeilingClearance`, `BoundsRadius`, `SegmentMaxLength`, `SegmentMaxAngle`, `MinGateWidth`, `ContactTolerance`.
  `Ledges`/`CenterLedges` und `MaxDeadEndLength` kommen erst mit T-050/T-048.
- **Winkel-Konvention** (als Kommentar in den Typ): Grad, X/Z-Ebene, 0° = +X, 90° = +Z, Position =
  `Center + (r·cos θ, y, r·sin θ)` mit `Center` = X/Z von `ArenaConfig.Center`. Hälfte A: θ 90–270. Spiegelung bei
  `MirrorPlane = "X"`: θ → 180 − θ, bei `"Z"`: θ → −θ.
- **`RingGeometry.arcSegments`** (neu, Windtor-Funktion bleibt unverändert): Segmente eines waagrechten Bogens
  (Radius-Mittellinie, Dicke, Winkel von/bis, Y von/bis). Anzahl n = max(⌈Bogenlänge / `SegmentMaxLength`⌉,
  ⌈Bogenwinkel / `SegmentMaxAngle`⌉). Aussenkanten stossen ohne Lücke aneinander (Prinzip wie beim Windtor).
  Builder und (später) Validator nutzen dieselbe Funktion.
- **ArenaBuilder:**
  - Ringe: Für jeden Ring die Bögen der Hälfte A (θ 90–270 ohne Tore) bauen, Bögen an Toren **und** an der
    Mittelebene teilen, dann spiegeln. So sind beide Hälften exakt gespiegelt. Torkanten: θ ± (Width / 2) / r_innen
    (Bogenmass). Fenster: im Fensterbereich nur die Stücke unter `YMin` und über `YMax` bauen.
  - Höhe aller Ringe und Riegel ohne eigene Y-Werte: `Floor.TopY` bis Decke = `ArenaConfig.MaxHeight +
    CeilingClearance` (aus `ArenaConfig` gerechnet, nur lesen).
  - Riegel (`Spokes` gespiegelt, `CenterSpokes` einmal): gedrehter Quader, radial von `RadiusFrom − 1` bis
    `RadiusTo + 1` (1 Stud in die Ringe, keine Lichtspalte). `Openings` teilen den Riegel in Stücke.
  - Boden: flache Zylinderscheibe (Radius, Oberkante `TopY`). Deckel: Scheibe auf Deckenhöhe, `CanCollide` true,
    `Transparency` 1, `CanQuery` false, `CanTouch` false, `CastShadow` false, **kein** Tag `ArenaSolid`.
  - Ringe, Riegel, Boden tragen den Tag `ArenaSolid` und liegen in `Workspace.Arena.Geometry`; je Ring ein Model
    `Ring_<Name>` mit Teilen `Seg_<A|B>_<nn>`, Riegel `Spoke_<A|B>_<Name>_<k>` bzw. `CenterSpoke_<Name>_<k>`.
  - Farben: ein Grauton pro Ring (Feld `Color` am Ring, optional, Rückfall `Colors.Geometry`), Boden mittelgrau.
- **Bounds als Kreis:** Ist `BoundsRadius` gesetzt, prüfen `ArenaBuilder.inBounds` und `ArenaValidator.checkFlightZone`
  den Kreis (horizontal ≤ `BoundsRadius` bzw. die Bounds-Box ist nur das umschliessende Quadrat) statt der
  Bounds-Ecken. Sonst bleibt alles wie bisher.
- **Validator (nur Übergang):** Neue Bauteile werden in diesem Task noch **nicht** geprüft (kommt in T-047). Der
  Validator darf an ihnen nicht scheitern.
- **`BoundaryVisual`:** neues Feld `ShowWalls` (Rückfall true, Kreuzwind unverändert). Ringmauer: Wände aus, Decke an.
- **Daten** `src/shared/Data/Arenas/Ringwall.luau` (neu, Hälfte A): alle Werte aus dem GDD (Tabellen „Grundform“,
  „Tore, Fenster, Riegel“, „Spawn, Hort, Wege“, „Kristall-Fundorte“, Kernsäule als `CenterPieces`,
  „Balancing-Startwerte Ringmauer“). Keine `Islands`, keine `Pillars`, kein `SafetyFloor`.
- **`Active.luau`:** Kommentar, wie man auf `Ringwall` umstellt. Committet wird **Crosswind** (M18).
- **Nicht** Teil dieses Tasks: genaue Prüfung der Mauern (T-047), Wege-Prüfung (T-048), Minimap (T-049),
  Brücken/Kanzeln (T-050), Drops an Mauern (T-051), Torzeichen/Kernfeuer (T-052), finale Optik, Licht,
  Änderungen an `ArenaConfig`, Movement oder Kamera.

## Betroffene Dateien (geplant)
- `src/shared/Data/Arenas/ArenaLayout.luau` (Typen, shared)
- `src/shared/Data/Arenas/Ringwall.luau` (neu, shared)
- `src/shared/Data/Arenas/Active.luau` (nur Kommentar, shared)
- `src/server/Match/RingGeometry.luau`
- `src/server/Match/ArenaBuilder.luau`
- `src/server/Match/ArenaValidator.luau` (nur `BoundsRadius`)
- `src/server/Match/BoundaryVisual.luau` (`ShowWalls`)

Shared-Änderungen im PR-Text erwähnen. `ArenaConfig.luau` wird nur gelesen.

## Akzeptanzkriterien (im Playtest prüfbar)
Alle Tests mit `Active = Ringwall` (lokal umgestellt), wenn nicht anders angegeben.
- [ ] Playtest startet ohne Error. `Workspace.Arena.Geometry` enthält die Models `Ring_Innenring`,
      `Ring_Mittelring`, `Ring_Aussenring`, `Ring_Aussenmauer`, 14 Riegel-Teile, `Floor`, `Lid`, die Kernsäule mit
      Plattform und die 2 Spawn-Plattformen. Anzahl Teile in `Geometry` ≤ 300 (Command Bar).
- [ ] Tore: Innenring 6, Mittelring 6, Aussenring 6 Durchgänge, Aussenmauer keiner. Jeder Durchgang ist an der
      schmalsten Stelle ≥ 39 Studs breit (Messung per Raycast-Skript quer durch das Tor auf halber Gangbodenhöhe
      + 10).
- [ ] Fenster und Durchlässe: Mittelring hat bei θ 180/110/250 (und gespiegelt) eine Öffnung nur zwischen Y 200 und
      240. Unter den Kammerriegeln ist Y 100–140 offen, in den Innenriegeln Y 200–240 (Raycast oder Hindurchfliegen).
- [ ] Spiegelung: Prüfskript findet zu jedem Teil der Hälfte A in `Geometry` ein Gegenstück bei (−x, y, z) mit
      gleicher Grösse und gespiegelter Drehung, Abweichung < 0,01. Grenzriegel und Kernsäule existieren je einmal
      und stehen auf x = 0.
- [ ] Nicht überfliegbar: An 5 Stellen (je ein Gang, Kern, an der Aussenmauer) senkrecht mit Leertaste und mit Schub
      nach oben fliegen. Der Spieler kommt nie über Y 320 und nie in einen anderen Gang oder ausserhalb Radius 356
      (Position im Debug-Overlay bzw. Command Bar).
- [ ] Deckel unsichtbar: Blick nach oben zeigt den Himmel (und den blassen Schleier bei 260), kein grauer Deckel,
      kein Schatten des Deckels auf dem Boden.
- [ ] Spawn: Spieler spawnen im Bodengang auf dem Balkon (Y ≈ 160). Vom Balkon durchs Heimtor zum Hort fliegen und
      landen: in der Einlagerzone nach ≤ 3 s, Einlager-Prompt erscheint mit ≥ 1 Kristall.
- [ ] Wege (Stoppuhr, Grundtempo, ohne Schub/Sturz): Hort → Kammertor → Innengang → Kerntor → Kernsäule in ≤ 9 s.
      Hort → durch die Fensterflucht in den Kern in ≤ 5 s.
- [ ] Mit Schub (110) mittig durch Heimtor, ein Kammertor, das Kerntor und ein Fenster fliegen: kein Wandkontakt.
- [ ] Im Innengang mit Schub 90° der Krümmung folgen (Eingabe W + leichte Kamera-Drehung): kein Wandkontakt.
- [ ] Alle 50 Kristalle sind einsammelbar (je Hälfte alle 5 Reihen und 3 Einzelne abfliegen, Zähler 25). Kein
      Kristall steckt sichtbar in einer Mauer.
- [ ] Kamera-Beobachtung (M20): Mittiger Durchflug eines Tors mit Schub und Flug mit dem Rücken 5 Studs vor einer
      Mauer. Die Kamera zeigt nie das Innere einer Mauer. Ruckt sie sichtbar heran, unter „Notizen für Planner“
      beschreiben (kein Fehler dieses Tasks, sondern Eingabe für Patrick).
- [ ] Client-FPS im Kern ≥ 95 % des Werts auf Kreuzwind am Achsturm (gleiches Gerät, Stats-Overlay).
- [ ] Mit `Active = Crosswind`: Start ohne Error, Karte wie vorher (inkl. Randschleier-Wände), Validator unverändert.
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. `Active.luau` lokal auf `Ringwall` stellen, Rojo-Sync, Local Server mit 1 Spieler (für Spiegelung/Teams: 2).
2. Command Bar: Teile in `Workspace.Arena.Geometry` zählen; Spiegel-Prüfskript (Hälfte A über Name `_A_`, Gegenstück
   `_B_`); Raycast-Skript für Torbreiten (zwei Strahlen von der Tormitte nach links/rechts tangential).
3. Flugtests mit Stoppuhr und Debug-Overlay (Position, Tempo).
4. Danach `Active.luau` zurück auf Crosswind (Diff darf nur den Kommentar enthalten) und Kreuzwind kurz starten.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Ringwall.luau` (vollständige Liste im GDD, „Balancing-Startwerte Ringmauer“):
| Wert | Start | Quelle |
|---|---|---|
| Ringe (Mittellinie / Dicke) | 132, 204, 276, 348 / 16 | P (M13) |
| Tore / Fenster / Riegel | siehe GDD-Tabelle „Tore, Fenster, Riegel“ | P |
| `Floor` | Radius 356, TopY 100, Thickness 4 | P |
| `Lid` / `CeilingClearance` | Enabled, Thickness 2 / 20 | P (M12) |
| `BoundsRadius` / `Bounds` | 334 / (−340, 102, −340) … (340, 255, 340) | P |
| `SpawnPosition` / `VaultOffset` | (−330, 160, 0) / (90, −56, 0) | P (M14) |
| Kernsäule | Ø 24, Höhe 130 ab Y 100, Plattform Ø 40 × 4 (Zylinder) | P |
| `SegmentMaxLength` / `SegmentMaxAngle` | 40 / 10° | P |
| `MinGateWidth` / `ContactTolerance` | 40 / 1,0 | P |
| `MinObstacleGap` / `MinCrystalClearance` | 25 / 6 | wie Kreuzwind |
| `BoundaryVisual` | Enabled, `ShowWalls` false, `ShowCeiling` true, Transparenz 0,85 | P |

---
## Umsetzung
**Geänderte Dateien** (shared: `ArenaLayout.luau`, `Ringwall.luau` neu, `Active.luau` nur Kommentar; ArenaConfig/Movement/Camera/Combat nur gelesen):
- `src/shared/Data/Arenas/ArenaLayout.luau`: Typen `RingGap`, `RingWindow`, `RingWall`, `SpokeOpening`, `Spoke`, `FloorDisc`, `Lid`; neue optionale Layout-Felder (`RingWalls`, `Spokes`, `CenterSpokes`, `Floor`, `Lid`, `CeilingClearance`, `BoundsRadius`, `SegmentMaxLength`, `SegmentMaxAngle`, `MinGateWidth`, `ContactTolerance`), `BoundaryVisual.ShowWalls`, Defaults für Segmentgrenzen; Winkel-Konvention als Kommentar.
- `src/shared/Data/Arenas/Ringwall.luau` (neu): alle GDD-Werte, Hälfte A.
- `src/shared/Data/Arenas/Active.luau`: nur Kommentar (committet: Crosswind).
- `src/server/Match/RingGeometry.luau`: `arcSegments`, `arcSegmentCount`, `spokeBox`, `halfRange`, `mirrorAngle` (Windtor-Funktion unverändert).
- `src/server/Match/ArenaBuilder.luau`: Ringe (Bögen an Toren/Fenstern/Mittelebene geteilt, Hälfte B als Spiegelung der Teile von A), Riegel mit Openings, Boden, Deckel, `ArenaBuilder.inBounds` mit `BoundsRadius`.
- `src/server/Match/ArenaValidator.luau`: bei `BoundsRadius` Kreis statt Bounds-Ecken; neue Bauteile werden nicht geprüft (T-047).
- `src/server/Match/BoundaryVisual.luau`: `ShowWalls` (Rückfall true).

**Geometrie-Entscheidung:** Zwischen Bogensegmenten und an der Mittelebene schliessen die Aussenkanten ohne Lücke (Windtor-Prinzip). An Torkanten endet das Segment mit der Innenecke auf der radialen Kante, damit die Öffnung innen genau die Sollbreite hat und nach aussen nur breiter wird. Fensterstücke (unter/über dem Fenster) stossen mit Aussenkanten-Regel an die Wand, so entsteht kein Lichtspalt.

**Test** (Local Playtest, `Active` lokal auf Ringwall, vor dem Commit zurückgesetzt; Messung per Command-Bar-Skript auf dem Server, kein Spieler-Flug):
- [x] Playtest startet ohne Error; Geometry: `Ring_Innenring` (32), `Ring_Mittelring` (48), `Ring_Aussenring` (40), `Ring_Aussenmauer` (56), 14 Riegel-Teile, `Floor`, `Lid`, Kernsäule + Plattform; 194 Teile in `Geometry` (≤ 300), plus 2 Spawn-Plattformen in `Spawns`. Console: keine Errors/Warnings aus diesem Task.
- [x] Tore: Radial-Sweep auf Y 110/150/310 in jedem Ring: Innenring 6, Mittelring 6, Aussenring 6 Öffnungen, Aussenmauer 0. Schmalste Torbreite (Raycast tangential, über die Ringdicke, Y 150): Innen 40,66, Mittel 40,31, Aussen 40,18 (alle ≥ 39).
- [x] Fenster/Durchlässe: Mittelring bei θ 180/110/250 und gespiegelt (70/290) nur zwischen Y 200 und 240 offen (Y 195 und 245 blockiert, 205 bis 235 frei). Kammerriegel (135): Y 139 frei, Y 141 blockiert. Innenriegel (135): Y 199 blockiert, 201 bis 239 frei, 241 blockiert.
- [x] Spiegelung: 94 Paare `_A_`/`_B_`, keine fehlenden, max. Abweichung (Position, Grösse, Drehung) 0,00000. Grenzriegel x ≈ 1e-14, Kernsäule x = 0, je einmal vorhanden.
- [ ] Nicht überfliegbar: nur statisch geprüft (alle Mauern bis Y 320, Deckel Y 320–322 `CanCollide` true). Flugtest mit Leertaste/Schub nicht durchgeführt (Flugsteuerung per MCP nicht bedienbar; der Versuch, den Charakter per Skript hochzuschiessen, ist wegen des Client-Movements nicht aussagekräftig).
- [x] Deckel: Transparency 1, CanQuery/CanTouch/CastShadow false, kein Tag. Blick nach oben und Schattenfreiheit **nicht** visuell geprüft.
- [ ] Spawn/Einlagern, [ ] Wege-Stoppuhr, [ ] Durchflug mit Schub, [ ] Krümmung folgen, [ ] Kamera (M20), [ ] FPS: nicht geprüft (brauchen manuellen Flug am Gerät). Hort (-240,104,0) und Spawns (±330,160,0) stehen laut Skript an den GDD-Positionen; der Test-Spieler stand beim Messen nicht auf dem Spawn (Match nicht gestartet).
- [x] Kristalle: 50 Fundorte, keiner innerhalb 6 Studs von Geometrie (`GetPartBoundsInRadius`). Abfliegen/Zähler 25 nicht geprüft.
- [x] Mit `Active = Crosswind`: Start ohne Error, 41 Teile, Randschleier-Wände (Wall_01 ...) und SafetyFloor vorhanden, kein Ring. Validator unverändert. Die Console zeigt nur bekannte Infinite-Yield-Meldungen aus `MovementState` (nicht dieser Task).
- [x] `Active.luau` zurückgesetzt: Diff nur Kommentar.

## Notizen für Planner
- Flug- und Gefühls-Kriterien (Wege-Zeiten, Schub durch Tore, Kamera M20, FPS, Überfliegen) brauchen einen Menschen mit Gerät; Reviewer/Fabian bitte per Hand testen.
- Torbreite ist an der Ring-Innenseite 40, nach aussen wächst sie bis ca. 42 (Segmentende endet an der Innenecke). Für T-047: Torkante ist also nicht exakt radial.
- Verbraucher von `Bounds`, die den Kreis (`BoundsRadius`) noch nicht kennen: `client/UI/Minimap.luau` (T-049), `server/Modes/CrystalMode/CrystalDrops.luau` `clampToBounds` (T-051). Auf der Ringmauer klemmt Letzteres bis dahin auf das Quadrat.
- Der Validator kennt Ringe, Riegel, Boden, Deckel nicht (T-047); Spawn-Plattform und Kernsäule werden weiter geprüft und bestehen.

## Review
<!-- reviewer -->

## Review (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff plan/arena-ringmauer...HEAD` (Commit eec983d), alle 7 Quelldateien. Playtest per Studio-MCP mit
`Active` lokal auf Ringwall (danach zurückgesetzt, `git status` sauber), dann mit Crosswind. Eigene Prüfskripte, nicht
die Zahlen des Implementers übernommen. `Active.luau`: im Diff nur der Kommentar, committet ist Crosswind (bestätigt).

### Akzeptanzkriterien
- Start ohne Error, Inhalt `Geometry`: **erfüllt.** 194 Teile in `Geometry` (≤ 300), 4 Ring-Models, 14 Riegel-Teile
  (Kammerriegel je 1, Innenriegel je 2 Stücke, Grenzriegel 2), `Floor`, `Lid`, Kernsäule + Plattform. Die 2
  Spawn-Plattformen liegen wie bei Kreuzwind in `Arena.Spawns`, nicht in `Geometry` (siehe klein, Punkt 3).
- Tore: **erfüllt.** Radialer Sweep 0–360° in 0,25°-Schritten auf Y 120/170/220: Innenring 6, Mittelring 6,
  Aussenring 6 Durchgänge (Tor bei 0° wird vom Sweep-Start mitgezählt), Aussenmauer 0. Schmalste Breite per
  tangentialem Raycast (Innen-/Mitte/Aussenkante, Y 110/150/250/310): Innen 40,75, Mittel 40,39, Aussen 40,24.
- Fenster und Durchlässe: **erfüllt.** Mittelring bei 180/110/250 und 0/70/290: Y 195, 199 zu, 201–239 offen, 241,
  245 zu. Kammerriegel (4×): Y 101–139 offen, ab 141 zu. Innenriegel (4×): bis 199 zu, 201–239 offen, ab 241 zu.
  Grenzriegel ganz geschlossen. Zusätzlich: alle Riegel ragen 0,3–0,7 Studs in die Ringe (keine Lichtspalte).
- Spiegelung: **erfüllt.** Eigenes Skript: 94 Paare (−x ↔ +x), Abweichung Position/Grösse/Achsen 0,000000, Namen
  `_A_`↔`_B_` passen. Auf x = 0 genau einmal: Kernsäule, Plattform, beide Grenzriegel (x ≈ 1e-14), Boden, Deckel.
- Nicht überfliegbar: **teilweise erfüllt (Physik), Flug mit Leertaste/Schub nicht prüfbar.** Server-Probe-Teile an 5
  Stellen (Aussengang, Mittelgang, Innengang, Kern, an der Aussenmauer) mit 250 Studs/s nach oben: max. Y 316,2
  (Oberkante 318,2), Deckel hält. Spielerfigur clientseitig bei Y 305 mit 200 Studs/s je Frame nach oben gedrückt:
  HRP max. Y 319,1, max. Radius 171,6, bleibt im Gang. Echter Flug mit Schub braucht einen Menschen.
- Deckel unsichtbar: **Eigenschaften erfüllt, Optik nicht prüfbar.** Transparency 1, CanCollide true, CanQuery /
  CanTouch / CastShadow false, keine Tags, Y 320–322, Ø 712. Schleier: nur `Ceiling` bei Y 260, keine Wände.
- Spawn + Einlagern: **erfüllt (per Skript).** Spieler spawnt bei (−330, 163,5, 0) auf dem Balkon, Match läuft.
  Kristall (Fensterkristall) eingesammelt, am Hort gelandet, Prompt erscheint (PromptShown), G gehalten → Carried 0,
  `StatDeposited` 1, Hort `Stored` 1. Beim ersten Versuch erschien der Prompt **nicht**: nach dem Teleport stand die
  Kamera bei Y 100,5 dicht am Boden/Hort und blickte steil nach oben, der Hort war nicht im Bild. Gegenprobe auf
  Kreuzwind: dort funktionierte es auf Anhieb. Kein Fehler dieses Tasks (Kamera), siehe Notiz für Patrick (M20).
  Die ≤ 3 s vom Balkon sind nicht gemessen (Teleport statt Flug).
- Wege-Stoppuhr, Schub-Durchflug ohne Wandkontakt, Krümmung folgen: **nicht prüfbar** (manueller Flug nötig).
- Kristalle: **teilweise erfüllt.** 50 Fundorte, keiner innerhalb 6 Studs eines Geometrie-Teils
  (`GetPartBoundsInRadius`), max. Radius 312 (< 334). 1 Kristall tatsächlich eingesammelt. Alle 50 abfliegen /
  Zähler 25: nicht prüfbar.
- Kamera (M20): **nicht prüfbar** als Flugtest; Beobachtung oben (Kamera klebt nach Landung am Hort am Boden).
- FPS: **nicht prüfbar** (Gerät/Stats-Overlay).
- Crosswind: **erfüllt.** Start ohne Error, 41 Teile, 32 Schleier-Wände + Decke, SafetyFloor, kein Ring/Deckel;
  Validator läuft ohne Fehler; Einlagern dort ebenfalls geprüft.
- Console: **erfüllt.** Keine Errors/Warnings aus diesem Task. Vorhanden und bekannt (nicht dieser Task):
  Infinite yield `PlayerModule` in `MovementState`, ContentId 203785492, Assistant-Plugin-Hinweis.

### Regeln (CLAUDE.md)
- Ownership: nur Fabians Bereich + `src/shared` (Daten/Typen, im PR zu erwähnen). `ArenaConfig` nur gelesen. OK.
- `--!strict` in allen berührten Modulen, keine deprecated APIs, Services oben. OK.
- Magic Numbers: Werte in `Ringwall.luau` bzw. benannte Konstanten (`SPOKE_RING_OVERLAP`, `LID_TRANSPARENCY` …). OK.
- Remotes/Sicherheit: keine neuen Remotes, kein Client-Vertrauen berührt. Deckel serverseitig, kollidiert für alle.
- Robustheit: keine neuen Connections/Loops; reiner Aufbau beim Start. OK.
- Scope: `arcSegmentCount`, `halfRange`, `mirrorAngle` sind kleine Helfer, die der Builder braucht; kein Mehrumfang.
- IP: nur eigene deutsche Arbeitsnamen, keine Original-Inhalte.

### Mängel
**kritisch:** keine
**wichtig:** keine
**klein:**
- `src/server/Match/ArenaBuilder.luau:36` (`mirror`) und `mirrorCFrame` spiegeln an x = 0, die Ringe werden aber um
  `ArenaConfig.Center` gebaut. Stimmt nur, solange `Center.X/Z` = 0 (heute so; bestehendes Muster). Vorschlag (T-047
  oder später): im Builder `assert(ArenaConfig.Center.X == 0 and ArenaConfig.Center.Z == 0)` bei `RingWalls`, oder
  relativ zu `Center` spiegeln.
- `src/server/Match/RingGeometry.luau` `arcSegments`: Torbreite ist an der Ring-Innenkante ~40,2–40,8 (Sehne), nach
  aussen bis ~42; dokumentiert in den Planner-Notizen. Für T-047 die Torregel auf „schmalste Stelle“ messen, nicht auf
  radiale Kanten annehmen.
- Kriterium 1 nennt die Spawn-Plattformen in `Geometry`; sie liegen (wie bei Kreuzwind) in `Arena.Spawns`. Kein
  Code-Fehler, nur Kriteriumstext; Planner bitte anpassen.

### Vor dem Merge von Hand testen (Fabian, Gerät)
Flug mit Leertaste/Schub gegen den Deckel an 5 Stellen, Blick nach oben (kein grauer Deckel/Schatten), Stoppuhr-Wege,
Schub-Durchflug Tore/Fenster, Krümmung im Innengang, alle 50 Kristalle, FPS im Kern vs. Achsturm.

### Notiz für Patrick (M20, Eingabe, kein Fehler dieses Tasks)
Nach Landung westlich direkt am Hort (−248, 103, 0) stand die Kamera bei Y 100,5 am Boden mit Neigung ~72° nach oben
und zeigte die Figur von unten; der Hort war nicht im Bild, deshalb erschien der Einlager-Prompt nicht. Im engen
Gang (56 breit, Mauern 220 hoch) bitte die Kamera-Kollision mit Boden/Mauern beobachten.
