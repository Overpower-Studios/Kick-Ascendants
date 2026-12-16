# T-044: Minimap zeigt die Umrisse der Karte

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-044-minimap-arena-umrisse
- **Abhängig von:** T-040 (Layout-Daten, `Active.luau`). Windtor und Leuchtfeuer erscheinen, sobald T-043 gemerged
  ist (datengetrieben, kein Zusatzaufwand). Kann vor oder nach T-043 umgesetzt werden.
- **GDD-Abschnitt:** docs/design/GDD.md#arena-erster-wurf (M10), docs/design/GDD.md#ui--feedback

## Ziel
Auf der Minimap sieht der Spieler nicht nur Marker, sondern auch die Karte selbst: Inseln, Pfeiler, Achsturm,
Windtor und Leuchtfeuer als blasse Umrisse. Höher gelegene Teile sind heller. Damit kann man Routen planen
(„Kristalle auf der Tiefbahn“, „Gegner beim Windtor“) und sich nach dem Respawn orientieren.

## Umfang
- `src/client/UI/Minimap.luau`: eine **statische Ebene** unter allen Markern, einmal beim Start aus den Layout-Daten
  erzeugt (beide Hälften gespiegelt plus Mittelstücke). Sie wird nicht pro Tick neu gebaut.
  - Inseln und Plattformen: Rechtecke in X/Z-Grösse.
  - Pfeiler, Achsturm, Leuchtfeuer: Kreise (`UICorner` 0,5) mit Durchmesser aus Daten, mindestens
    `MinShapePx` gross.
  - Windtor: schmales Rechteck quer zur Durchflugachse (Aussendurchmesser × Dicke).
  - Helligkeit bzw. Transparenz nach Höhe der Oberkante: linear zwischen `Bounds.Min.Y` (dunkel) und
    `Bounds.Max.Y` (hell). Werte aus `HudConfig`.
  - Leuchtfeuer bekommen einen dünnen Rand in Teamfarbe.
  - Der Sicherheitsboden und der Randschleier werden **nicht** gezeichnet.
  - Teile ausserhalb des Kartenausschnitts (Bounds + `MAP_PADDING`) werden wie Marker an den Rand geklemmt. Das
    betrifft die Leuchtfeuer bei x = ±345 (Ausschnitt ±340). Sie erscheinen am linken bzw. rechten Rand.
- Die Drehung um 180° für Team B (T-030, eigener Hort links) gilt auch für die Umrisse, über dieselbe
  Umrechnung `toScale`.
- Marker (Kristalle, Teamkameraden, Horte, Top-Träger) liegen immer über den Umrissen (`ZIndex`).
- Schalter `HudConfig.Minimap.ShowArenaShapes` (Start true).
- **Nicht** Teil dieses Tasks: Höhenanzeige an Spieler- oder Kristall-Markern (M10 Alternative), Vollbild-Karte,
  Zoom, finale Optik (A-005).

## Betroffene Dateien (geplant)
- `src/client/UI/Minimap.luau`
- `src/shared/Data/HudConfig.luau` (Abschnitt `Minimap`, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Bei Matchstart zeigt die Minimap 8 Insel-Rechtecke, 8 Pfeiler-Kreise, 2 Hochwarte-Plattformen, 2
      Spawn-Plattformen und 1 Achsturm. Nach T-043 kommen 2 Windtore und 2 Leuchtfeuer dazu. Gezählt werden die
      Frames im Explorer (PlayerGui) bzw. per Screenshot.
- [ ] Lage-Plausibilität: Der Hort-Marker liegt auf dem Rechteck der Hortinsel. Die Tiefbahn-Kristalle liegen
      über dem Rechteck der Tiefbahn-Insel. Der Achsturm liegt in der Kartenmitte.
- [ ] Die Hochwarte-Plattform (Y 226) ist sichtbar heller als die Hortinsel (Y 72) (Screenshot).
- [ ] Team A und Team B (2 Clients) sehen den eigenen Hort jeweils links. Die Umrisse sind korrekt mitgedreht
      (Hort-Marker liegt bei beiden auf der Hortinsel).
- [ ] Alle Marker aus T-030 sind über den Umrissen sichtbar, auch ein Kristall-Marker direkt über einem Pfeiler.
- [ ] Mit `ShowArenaShapes = false` sieht die Minimap aus wie vor dem Task.
- [ ] Client-FPS sinken durch die Umrisse um höchstens 2 % (Stats-Overlay vorher/nachher, Schalter an/aus).
- [ ] Device-Emulator (Phone, quer): Die Umrisse bleiben innerhalb des Minimap-Rahmens, nichts ragt heraus.
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. Local Server mit 2 Spielern (je ein Team), Minimap beider Clients vergleichen (Screenshot).
2. Explorer: `PlayerGui` → Minimap-ScreenGui → Umriss-Ordner, Anzahl der Frames zählen.
3. FPS mit `ShowArenaShapes` true/false aus derselben Position ablesen.
4. Device-Emulator: iPhone-Profil quer.

## Balancing-/Layout-Startwerte
In `src/shared/Data/HudConfig.luau`, Abschnitt `Minimap`:
| Wert | Start | Quelle |
|---|---|---|
| `ShowArenaShapes` | true | P |
| `ShapeColor` | neutrales Grau (Platzhalter) | P (finale Farbe nach M5) |
| `ShapeTransparencyLow` / `ShapeTransparencyHigh` | 0,75 (unten) / 0,35 (oben) | P (M10) |
| `MinShapePx` | 3 px | P |
| `BeaconStrokePx` | 1 px | P |

---
## Umsetzung
### Geänderte Dateien
- `src/client/UI/Minimap.luau`: Container `ArenaShapes` (ZIndex 0, unter allen Markern) mit statischen Umriss-Frames, einmal in `buildGui` erzeugt (`buildShapes`); Position/Grösse in `placeShapes` (nur bei Resize und wenn `flipped` wechselt, über `toScale`, also mit Randklemmung und 180°-Drehung). Insel/Spawn/Plattform = Rechteck, Pfeiler/Achsturm/Leuchtfeuer = Kreis, Windtor = schmales Rechteck. Achsturm: ein Kreis in Plattformgrösse (Zylinder-Plattform). Transparenz linear nach Oberkante zwischen Bounds.Min.Y und Max.Y. Leuchtfeuer mit `UIStroke` in Teamfarbe.
- `src/shared/Data/HudConfig.luau` (shared): neuer Abschnitt `Minimap` (ShowArenaShapes, ShapeColor, ShapeTransparencyLow/High, MinShapePx, BeaconStrokePx).

### Test (Studio-Playtest, 1 Client, Rojo-Sync bestätigt)
- Zählung im PlayerGui (Minimap > Map > ArenaShapes): Island=8, Pillar=8, PillarPlatform(Hochwarte)=2, Spawn=2, CenterPiece(Achsturm)=1, Ring=2, Beacon=2. **erfüllt**
- Lage: Hortinsel u=0,13 / Achsturm u=0,50 v=0,50 (Kartenmitte); Beacons am linken/rechten Rand (u 0,01/0,99, geklemmt). Hort-Marker und Tiefbahn-Kristalle nutzen dieselbe `toScale`-Umrechnung. Nur numerisch geprüft, kein Screenshot. **teilweise erfüllt**
- Helligkeit: Hochwarte-Plattform Transparenz 0,40 gegen Hortinsel 0,69 (also heller). **erfüllt (Werte)**
- Marker über Umrissen: Container ZIndex 0, Marker ZIndex >= 1. Nicht visuell geprüft. **nicht visuell geprüft**
- Console: keine neuen Errors/Warnings (nur bestehende Hinweise: PlayerModule-Infinite-Yield, ContentId, Assistant-Plugin).
- **Nicht geprüft:** 2 Clients/Team B (Drehung nur per Code über `toScale`/`flipped`), `ShowArenaShapes=false` (Code überspringt den Container), FPS-Vergleich, Device-Emulator quer/hochkant (Umrisse liegen im `ClipsDescendants`-Kartenrahmen, Grössen mind. MinShapePx).

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->

## Review (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff feature/T-043-landmarken-windtor...HEAD` (Minimap.luau, HudConfig.luau, Task-Datei), Playtest in Studio
(1 Client, Rojo-Sync per Source-Vergleich bestätigt), Teamwechsel zur Laufzeit (Rot -> Blau) für die Drehung.

### Akzeptanzkriterien
- Anzahl Umrisse: **erfüllt.** PlayerGui > Minimap > Map > ArenaShapes: Island 8, Pillar 8, PillarPlatform 2, Spawn 2,
  CenterPiece 1, Ring 2, Beacon 2.
- Lage: **erfüllt.** Hort-Marker u=0,132/v=0,5 liegt genau auf der Hortinsel (u=0,132), Achsturm u=v=0,5. Tiefbahn-Kristalle
  liegen über der Tiefbahn-Insel; der erste Kristall der Reihe (x -170) liegt laut Daten 5 Studs neben der Inselkante
  (x -165), das ist eine Eigenschaft des Layouts, nicht des Codes.
- Helligkeit: **erfüllt.** Hochwarte-Plattform Transparenz 0,40, Hortinsel 0,69. Im Screenshot sichtbar.
- Team A/B: **erfüllt** (Laufzeit-Teamwechsel statt 2 Clients). Nach Wechsel auf Blau liegt der blaue Hort-Marker
  (u=0,132) auf der gespiegelten Hortinsel, blaues Leuchtfeuer links, Windtor v 0,824 -> 0,176. Screenshot bestätigt.
- Marker über Umrissen: **erfüllt (mit Vorbehalt, siehe Mangel 1).** Test mit allen Umrissen deckend rot: Kristall-,
  Hort- und Spieler-Marker bleiben sichtbar darüber.
- `ShowArenaShapes = false`: **erfüllt per Code-Lesung**, nicht im Playtest umgeschaltet (Container wird nicht gebaut,
  `shapes` bleibt leer, `placeShapes` ist dann ein No-op).
- FPS: **erfüllt.** RenderStepped-Messung je 2 x 3 s mit Container sichtbar/unsichtbar: 60,0 / 60,0 FPS (am Cap, kein Unterschied).
- Device-Emulator Phone quer: **nicht prüfbar** über MCP. Indizien: alle 27 Frames liegen bei 254x127 px vollständig im
  Rahmen, Karte hat `ClipsDescendants`, `toScale` klemmt mit Rand. Bitte vor Merge einmal manuell im Emulator ansehen.
- Console: **erfüllt.** Nur bekannte Altmeldungen (PlayerModule-Infinite-Yield, ContentId, Assistant-Plugin).

### Regeln (CLAUDE.md)
Ownership ok (UI = Fabian, HudConfig shared, im Task genannt). `--!strict`, keine deprecated APIs, keine neuen Remotes,
keine neuen Connections (kein Leak; Stop zerstört die GUI, Neustart baut `shapes` neu). Werte in HudConfig. Scope eingehalten.
Keine IP-Probleme (Platzhalter-Formen, eigene Namen).

### Mängel
**kritisch:** keine
**wichtig:** keine
**klein:**
- src/client/UI/Minimap.luau:67-68 – Die ScreenGui läuft mit `ZIndexBehavior.Global` (im Playtest gelesen). Dort zählt
  der ZIndex des Containers (0) nicht, die Umrisse (ZIndex 1) haben denselben ZIndex wie Kristall-Marker (Default 1) und
  der Divider. Dass Kristalle oben liegen, hängt nur an der Baum-Reihenfolge; der Kommentar „Container liegt unter allen
  Markern und dem Divider“ stimmt nicht (der Achsturm-Kreis überdeckt den Divider). – `SHAPE_ZINDEX = 0` setzen (oder
  `screen.ZIndexBehavior = Sibling` explizit) und Kommentar anpassen.
- src/client/UI/Minimap.luau:409 (`placeShapes`) – Randklemmung nutzt `math.max(w, h)` für beide Achsen. Bei aktuellen
  Daten folgenlos; ein langes Teil nahe dem Rand würde aber auch auf der kurzen Achse nach innen verschoben. – Marge pro
  Achse getrennt (w für u, h für v) rechnen.
- src/client/UI/Minimap.luau:422 (`addPillar`) – Parameter `pillar: any` umgeht `--!strict`. – `ArenaLayout.Pillar` verwenden.
- Farbe der Leuchtfeuer-Ränder kommt aus `ActiveArena.Teams.X.Color` (200,60,60), Hort-Marker aus `TeamColor` (205,84,75):
  leicht unterschiedliche Rottöne. Optisch unkritisch, bei finaler Optik (A-005) vereinheitlichen.
