# T-049: Minimap zeigt Ringe, Tore und Riegel

- **Status:** umgesetzt
- **Owner:** Fabian
- **Branch:** feature/T-049-minimap-ringmauer
- **Abhängig von:** T-046 (Datentypen, `RingGeometry.arcSegments`). Kann parallel zu T-047 laufen.
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (Abschnitt „Orientierung“), M10

## Ziel
Im Labyrinth ist die Minimap die wichtigste Orientierung. Auf der Ringmauer zeigt sie die Mauerringe mit ihren Toren
als Lücken, die Fenster und Riegel-Durchlässe abgesetzt und die Riegel als Striche. Der Spieler sieht, in welchem Gang
er ist und welches Tor als Nächstes kommt.

## Umfang
- `src/client/UI/Minimap.luau`, Erweiterung der statischen Umriss-Ebene aus T-044 (einmal beim Start gebaut):
  - Ringsegmente: je Segment ein schmales, gedrehtes Rechteck (`Frame.Rotation`) in Länge × Dicke des Segments.
    Dieselben Segmente wie der Builder (`RingGeometry.arcSegments` aus Daten, keine Suche in `Workspace`).
    Hinweis: `RingGeometry` liegt heute in `src/server/Match/`. Die reine Rechenfunktion dafür nach
    `src/shared/` verschieben (z. B. `src/shared/Arena/RingGeometry.luau`), Builder und Validator passen nur ihr
    `require` an. Im PR erwähnen (shared).
  - Fensterstücke (nur oberhalb bzw. unterhalb des Fensters gebaute Teile): mit `WindowTransparency` heller, damit
    man die Fenster als „oben offen“ erkennt.
  - Riegel: gedrehte Rechtecke. Riegel mit Durchlass mit `OpeningTransparency`.
  - Mauerfarbe und Transparenz aus `HudConfig.Minimap` (`WallColor`, `WallTransparency`), **nicht** nach Höhe
    abgestuft (Mauern reichen bis zur Decke). Boden wird nicht gezeichnet.
  - Mittelstück, Spawns und spätere Plattformen (T-050) wie bisher (Höhenstufung aus T-044).
  - Drehung für Team B (eigener Hort links): Rechtecke bekommen dieselbe Umrechnung über `toScale`; die Drehung um
    180° ändert die Ausrichtung eines Strichs nicht.
- Kartenausschnitt: Bounds-Box ± 340 plus `MAP_PADDING` 20 ergibt ein Quadrat mit der Aussenmauer am Rand.
- **Mitnehmen aus dem Review von T-044** (gleiche Datei): Umriss-ZIndex unter den Markern auch bei
  `ZIndexBehavior.Global` (z. B. `SHAPE_ZINDEX = 0` oder `Sibling` explizit), Randklemmung pro Achse getrennt,
  `addPillar` mit Typ `ArenaLayout.Pillar` statt `any`.
- **Nicht** Teil dieses Tasks: Vollbild-Karte, Zoom, Höhenpfeile an Markern (M10 Alternative), finale Optik (A-005),
  Torzeichen (T-052).

## Betroffene Dateien (geplant)
- `src/client/UI/Minimap.luau`
- `src/shared/Data/HudConfig.luau` (Abschnitt `Minimap`, shared)
- `src/shared/Arena/RingGeometry.luau` (verschoben aus `src/server/Match/`, shared) und die `require`-Zeilen in
  `ArenaBuilder` / `ArenaValidator`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Mit `Active = Ringwall`: Die Anzahl der Mauer-Frames in `ArenaShapes` entspricht genau der Anzahl der Ring- und
      Riegel-Teile in `Workspace.Arena.Geometry` (Command Bar, beide gezählt).
- [ ] Screenshot: Alle 18 Tore sind als Lücken erkennbar, die 6 Fenster heller, alle 10 Riegel (2 Grenz-, 4 Kammer-,
      4 Innenriegel) als Striche. Spawn-Balkon und Hort-Marker liegen im richtigen Gang (Hort im Mittelgang hinter dem Heimtor).
- [ ] Lage-Plausibilität: Fliegt der Spieler durch das Kerntor, überquert sein Marker die Lücke des Innenrings bei
      θ 180 (bzw. für Team B gedreht). Abweichung ≤ 1 Markergrösse.
- [ ] Team A und Team B (2 Clients oder Teamwechsel zur Laufzeit wie im T-044-Review) sehen den eigenen Hort links,
      Ringe und Tore sind mitgedreht.
- [ ] Device-Emulator Phone quer (kleinste Minimap, 130 px): Mauern sind ≥ 3 px dick (`MinShapePx` greift),
      Gänge bleiben als helle Streifen dazwischen sichtbar.
- [ ] Client-FPS sinken durch die Umrisse um höchstens 2 % (Schalter `ShowArenaShapes` an/aus, gleiche Position).
- [ ] Mit `Active = Crosswind` sieht die Minimap aus wie nach T-044, und die Marker liegen auch bei
      `ZIndexBehavior.Global` über allen Umrissen (Test aus dem T-044-Review: Umrisse deckend rot).
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. `Active.luau` lokal auf `Ringwall`, Local Server mit 2 Spielern (je ein Team).
2. Explorer: `PlayerGui` → `Minimap` → `Map` → `ArenaShapes`, Frames zählen; Command Bar: Teile in `Geometry` zählen.
3. Durchflug Kerntor mit Blick auf die Minimap (Screenshot).
4. Device-Emulator iPhone quer; FPS mit Schalter an/aus.

## Balancing-/Layout-Startwerte
In `src/shared/Data/HudConfig.luau`, Abschnitt `Minimap`:
| Wert | Start | Quelle |
|---|---|---|
| `WallColor` | helles Grau (Platzhalter) | P (finale Farbe nach M5) |
| `WallTransparency` | 0,2 | P |
| `WindowTransparency` | 0,6 | P |
| `OpeningTransparency` | 0,6 | P |
| `MinShapePx` | 3 px (unverändert, gilt auch für die Mauerdicke) | T-044 |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Geänderte Dateien**
- `src/shared/Arena/RingGeometry.luau` (verschoben aus `src/server/Match/`, **shared**): neu `Arc.IsWindowPiece`, `ringWallPieces` (Wandteile eines Rings der Hälfte A inkl. `Stack` = Teile über derselben Stelle).
- `src/server/Match/ArenaBuilder.luau`: `require` angepasst; Ring-Bau nutzt `ringWallPieces` (gleiche Teile/Namen wie vorher). `ArenaValidator.luau`: nur `require`.
- `src/shared/Data/HudConfig.luau` (shared): `WallColor`, `WallTransparency` 0,2, `WindowTransparency` 0,6, `OpeningTransparency` 0,6.
- `src/client/UI/Minimap.luau`: Mauer-Frames (`Wall`, `WallWindow`, `Spoke`, `SpokeGate`) als gedrehte Rechtecke, Hälfte B per Spiegelung (Position und Richtung), Center-Riegel einmal. Gestapelte Teile (Fenster unten+oben, Riegel mit Durchlass) bekommen `t^(1/n)`, damit die Gesamtdeckkraft der Config entspricht. T-044-Punkte: `SHAPE_ZINDEX = 0`, Randklemmung je Achse (`toScale(pos, sizeX, sizeY)`), `addPillar` mit `ArenaLayout.Pillar`.

**Test** (Play-Server, Active lokal auf Ringwall, danach zurückgesetzt; Screenshots im Play):
- Frame-Zählung: 190 Mauer-Frames = 190 Teile (`Seg_*`, `Spoke_*`, `CenterSpoke_*`) in `Geometry`. (24 Fensterstücke, 12 Riegel-Durchlassstücke.) Erfüllt.
- Screenshot: Ringe, Tore als Lücken, Riegel als Striche, Kernsäule, Hort/Spawn-Marker sichtbar. Fenster/Durchlässe nur im Screenshot bei 247 px grob beurteilt, die 18 Lücken nicht einzeln abgezählt. Teilweise geprüft.
- Team-Wechsel zur Laufzeit (Rot -> Blau): Wandposition spiegelt (v 0,683 -> 0,317), Rotation bleibt, eigener Hort liegt links. Erfüllt.
- Lage-Plausibilität Kerntor-Durchflug: **nicht geprüft** (kein Flug per MCP).
- Device-Emulator 130 px: **nicht geprüft**. Rechnerisch: 16 Studs * 130/720 = 2,9 px -> `MinShapePx` 3 greift, Gang 56 Studs ≈ 10 px.
- FPS an/aus: **nicht gemessen**. Umrisse sind statisch (einmal gebaut/platziert, nur bei Resize/Flip neu gesetzt).
- Crosswind: 25 Umrisse wie vorher, alle ZIndex 0 (Marker/Divider >= 1). Test mit `ZIndexBehavior.Global` und rotem Umriss nicht separat durchgeführt.
- Console: keine neuen Errors/Warnings (nur bekannte Assistant-/ContentId-/PlayerModule-Meldungen, nicht von diesem Task). Validator: 197 Teile, ok.

## Notizen für Planner
Ungeprüft für Review: Phone-Emulator, FPS-Vergleich, Kerntor-Durchflug, Global-ZIndex-Test.

## Review
<!-- reviewer -->
