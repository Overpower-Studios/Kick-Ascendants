# T-044: Minimap zeigt die Umrisse der Karte

- **Status:** umgesetzt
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
