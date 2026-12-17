# T-049: Minimap zeigt Ringe, Tore und Riegel

- **Status:** freigegeben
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

## Review (2026-12-16)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: Diff `feature/T-047-layout-pruefung-mauern...3219bda`, frischer Play-Server mit `Active` lokal auf Ringwall (danach
zurückgesetzt, nicht committet), anschliessend frischer Play-Server mit Crosswind.

**Builder-Umbau (gezielt geprüft):** gleiche Geometrie wie vorher. (1) Im Edit-Kontext den alten Bau-Loop aus T-047
(`planRingArcs` + `arcSegments`) gegen `ringWallPieces` laufen lassen: 88 Teile (Hälfte A), 0 Abweichungen in CFrame/Size/
Reihenfolge. (2) Im Play-Server jedes `Ring_*/Seg_A_%02d` gegen den alten Loop: 88 geprüft, 0 Abweichungen, je Modell genau
2 × Index Teile. `Geometry` = 194 Teile (176 `Seg_*`, 12 `Spoke_*`, 2 `CenterSpoke_*`, Rest Boden/Deckel/Kern), alle
`Seg_B_*` exakt gespiegelt (0 Fehler). Validator: 197 feste Teile, ok.

### Akzeptanzkriterien
- [x] **Frame-Zählung** – erfüllt. `ArenaShapes`: Wall 152 + WallWindow 24 + SpokeGate 12 + Spoke 2 = 190 = 176 + 12 + 2 Teile.
- [ ] **Screenshot 18 Tore / 6 Fenster / 10 Riegel / Spawn / Hort** – teilweise erfüllt. Per Abtastung der Frames im Kreis
      auf jedem Ringradius (1°-Schritte, Kartenpixel): Innenring 6 Lücken (θ 0/70/110/180/250/290), Mittelring 6 Lücken
      (20/90/160/200/270/340) + 6 hellere Fensterbereiche, Aussenring 6 Lücken = **18 Tore, 6 Fenster** korrekt. 10 Riegel als
      Striche sichtbar (Screenshot, Karte zum Test auf 600 px vergrössert), Hort im Mittelgang hinter dem Heimtor, Spawn am
      Aussenmauer-Gang. **Aber:** Die Aussenmauer hat zusätzlich 4 falsche Lücken bei θ ≈ 0° und 180° – die Mauerstücke
      dort sind nach innen versetzt (siehe Mangel 2). Genau dort liegen Spawn-Balkon und Heimgang.
- [x] **Lage-Plausibilität Kerntor** – erfüllt (Teleport statt Flug): Charakter bei (-132, 150, 0) → Self-Marker bei
      Bildschirmwinkel 180,0°, Abstand 45,3 px = Innenring-Radius 45,3 px, mitten in der Kerntor-Lücke (171°–189°).
- [x] **Team A/B** – erfüllt. Teamwechsel Rot → Blau zur Laufzeit: eigener (blauer) Hort links (u 0,167), Wand-Frames
      gespiegelt (v 0,683 → 0,317), Rotation ±180° = gleiche Linie. Screenshot plausibel.
- [ ] **Phone quer 130 px** – nicht prüfbar (kein Device-Emulator per MCP). Rechnerisch Dicke 3 px (`MinShapePx`). Der
      Randversatz aus Mangel 2 wird bei 130 px grösser (Stücklänge ≈ 11 px → Klemmrand ≈ 5,5 px statt ≈ 2 px).
- [ ] **FPS ±2 %** – nicht prüfbar per MCP; 190 statische Frames, nur bei Resize/Flip neu gesetzt – plausibel unkritisch.
- [ ] **Crosswind wie nach T-044 + Marker über Umrissen** – **nicht erfüllt.** Marker liegen zwar über den Umrissen, aber die
      Umrisse liegen jetzt auch **unter dem Hintergrund des Kartenpanels** und sind auf Kreuzwind kaum noch sichtbar
      (Screenshot-Vergleich: `SHAPE_ZINDEX` 0 vs. zur Laufzeit 1 – mit 0 fast unsichtbar, mit 1 wie T-044). Siehe Mangel 1.
- [x] **Console** – erfüllt: keine Errors/Warnings aus Minimap/Builder/Validator (nur bekannte Assistant-/ContentId-/
      PlayerModule-Meldungen).

### Mängel (nach Schwere: kritisch / wichtig / klein)
**Wichtig**
1. `src/client/UI/Minimap.luau:70` – `SHAPE_ZINDEX = 0` liegt bei `ZIndexBehavior.Global` unter dem Panel-Hintergrund von
   `Map` (ZIndex 1, `PANEL_TRANSPARENCY` 0,35 → 65 % deckend). Alle Umrisse (Kreuzwind und Ringmauer) werden stark
   abgedunkelt; Kreuzwind-Umrisse sind praktisch weg (Regression gegenüber T-044, Kriterium verfehlt). Auch die Ringmauer-
   Wände erscheinen deutlich dunkler als `WallTransparency` 0,2. – Lösung: Umrisse auf die Ebene des Panels legen und die
   Marker darüber heben: `SHAPE_ZINDEX = 1` (gleich `Map.ZIndex`; als Nachfahre wird er nach dem Panel gezeichnet), Container
   ebenso 1, und alle Marker/Divider strikt > 1 – heute haben Kristall-Marker (`makeFrame("Crystal", …)`) und der Divider
   noch ZIndex 1. Z. B. Konstante `MARKER_MIN_ZINDEX = 2` für Kristalle/Divider. Danach den T-044-Rot-Test wiederholen.
2. `src/client/UI/Minimap.luau:522` (`placeShapes` → `toScale(shape.center, w, h)`) – die Randklemmung nutzt die
   **ungedrehte** Frame-Grösse. Bei Mauerstücken mit Rotation ≈ ±90° ist `w` die Stücklänge und landet auf der falschen
   Achse: Die 6 Aussenmauer-Stücke je Seite bei θ ≈ 0°/180° werden um bis zu ≈ 8 Studs (bei 247 px) nach innen geschoben
   (gemessen: u 0,0283 statt 0,0174, Radius 340,2/344,6 statt 348). Sichtbar als eingeknickte, unterbrochene Aussenmauer
   am Spawn. – Lösung: für gedrehte Frames die achsenparallele Hülle klemmen:
   `bw = |w·cos r| + |h·sin r|`, `bh = |w·sin r| + |h·cos r|`, dann `toScale(center, bw, bh)`. (Alternativ Mauern gar
   nicht klemmen – `MAP_PADDING` hält sie ohnehin in der Karte.)

**Klein**
3. `src/server/Match/ArenaBuilder.luau:194` – Zeile mit ~140 Zeichen (`for _, piece in RingGeometry.ringWallPieces(...)`);
   wie in `Minimap.addRingWalls` umbrechen.
4. Task-Datei, Abschnitt Umsetzung: Die Prüfung „18 Tore einzeln“ und der ZIndex-Rot-Test hätten Mangel 1 und 2 gezeigt –
   bitte nach dem Fix beide mit Screenshot bei Originalgrösse (247 px) belegen, Phone-Emulator manuell durch einen Menschen.

Kein Sicherheitsthema (rein clientseitige Anzeige, keine Remotes). `--!strict` vorhanden, keine deprecated APIs, Werte in
`HudConfig`, keine Connections neu. Scope eingehalten (keine Vollbild-Karte/Zoom/Torzeichen). Ownership: nur Fabian-Bereich
und `src/shared/` (im PR erwähnen). IP: keine Original-Namen oder -Inhalte.

## Umsetzung Runde 2 (Review 75dbbac)
- Mangel 1: `SHAPE_ZINDEX` und Container auf 1 (Ebene des Panels), neue Konstante `MARKER_MIN_ZINDEX = 2` für Kristall-Marker (Default in `makeFrame`) und Divider.
- Mangel 2: `placeShapes` klemmt die achsenparallele Hülle des gedrehten Rechtecks (`bw = w·|cos r| + h·|sin r|`, `bh = w·|sin r| + h·|cos r|`).
- Mangel 3: Zeile in `ArenaBuilder.luau` umgebrochen (lokale Variable `pieces`).
- Test (frischer Play-Server, Active lokal, danach zurück auf Kreuzwind):
  - Ringwall, 247 px: alle 56 Aussenmauer-Frames bei Radius 348 +- 0,0001 Studs (vorher bis 8 Studs versetzt). Screenshot: Aussenmauer geschlossen, Mauern deutlich heller als vorher, Ringe/Tore/Riegel sichtbar. Die 18 Tore nicht erneut einzeln im Screenshot gezählt (Review hat sie per Abtastung bestätigt).
  - Kreuzwind, 247 px, `ZIndexBehavior.Global`: Umrisse sichtbar wie nach T-044 (Screenshot). Rot-Test (alle Umrisse deckend rot): Kristalle, Horte, Spawn-Marker und Divider liegen über dem Rot (Screenshot).
  - Console nicht erneut gelesen nach Runde 2; im Screenshot-Verlauf keine Auffälligkeit. Phone-Emulator/FPS weiter nicht per MCP prüfbar.

## Review Runde 2 (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff 75dbbac..099edbb`, jeweils frischer Play-Server: zuerst Crosswind (committeter Stand), dann `Active` lokal
auf Ringwall (danach zurückgesetzt, nicht committet).

### Akzeptanzkriterien (Nachprüfung)
- [x] **Crosswind wie nach T-044 + Rot-Test** – erfüllt. 25 Umrisse, Umrisse/Container ZIndex 1 (= `Map`), alle Marker und
      der Divider ≥ 2. Screenshot: Umrisse wieder so deutlich wie im ZIndex-1-Vergleich aus Runde 1. Rot-Test (Umrisse zur
      Laufzeit rot, deckend, 3× vergrössert): Kristalle, Horte, Self-Marker und Divider liegen sichtbar darüber.
- [x] **Aussenmauer geschlossen** – erfüllt. Alle Aussenmauer-Frames bei Radius 348,0 (vorher 340,2/344,6 am Rand);
      Abtastung auf dem Mauerradius: 0 Lücken.
- [x] **18 Tore / 6 Fenster** – erfüllt bei Originalgrösse 247 px: Innenring 6, Mittelring 6 (+ 6 Fensterbereiche),
      Aussenring 6 Lücken an den erwarteten Winkeln. Screenshot: Ringe, Tore, Riegel, Hort und Spawn klar erkennbar.
- [x] **Frame-Zählung** – weiterhin 190 Mauer-Frames = 190 Ring-/Riegelteile; `Geometry` 194 Teile, Validator 197, ok.
- [x] **Console** – sauber (nur bekannte Assistant-/ContentId-/PlayerModule-Meldungen, nicht aus diesem Task).
- Kerntor und Team A/B: in Runde 1 erfüllt; die Änderungen (ZIndex, Klemmung über `|cos|`/`|sin|`) sind drehrichtungs- und
  spiegelunabhängig, kein erneuter Bedarf.
- Phone-Emulator 130 px und FPS-Vergleich: per MCP weiterhin **nicht prüfbar** – vor dem Merge kurz durch einen Menschen
  im Device-Emulator anschauen (Mauerdicke ≥ 3 px rechnerisch gegeben).

### Mängel
Keine offenen Mängel aus Runde 1. Builder-Umbruch (`ArenaBuilder.luau:194`) erledigt, Verhalten unverändert (194 Teile).
