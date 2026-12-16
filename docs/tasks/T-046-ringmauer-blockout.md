# T-046: Graybox-Blockout der Arena „Ringmauer“

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
