# T-050: Höhenschichten in der Ringmauer (Heimbrücken, Frontkanzeln)

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-050-ringmauer-hoehenschichten
- **Abhängig von:** T-046, T-047 (die neuen Teile müssen durch die genaue Prüfung)
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (Abschnitt „Höhenschichten“)

## Ziel
Die Gänge bekommen Zwischenebenen: Brücken quer durch den Heimgang und Kanzeln an der Mauer vor den Fronttoren. Man
kann dort landen, darunter durchfliegen, sich vor Stürzen von oben decken und hat Aussichtspunkte an der Front.

## Umfang
- **Heimbrücken:** reine Daten. Zwei `Spokes` der Hälfte A im Aussengang (θ 145 und 215, `RadiusFrom` 284,
  `RadiusTo` 340, `Thickness` 20, `YMin` 150, `YMax` 154). Der Builder aus T-046 baut sie schon.
- **Bogen-Plattformen (neu):** Typ `Ledge` in `ArenaLayout` (`Name`, `Angle`, `ArcLength`, `RadiusFrom`, `RadiusTo`,
  `YMin`, `YMax`), Listen `Ledges` (gespiegelt) und `CenterLedges` (auf der Mittelebene, einmal gebaut, müssen
  symmetrisch zur Ebene liegen). Gebaut mit `RingGeometry.arcSegments`, Tag `ArenaSolid`, Farbe `Colors.Platform`.
- **Frontkanzeln:** zwei `CenterLedges` bei θ 90 und 270 an der Innenseite des Aussenrings (`RadiusFrom` 256,
  `RadiusTo` 268, `ArcLength` 40, `YMin` 166, `YMax` 170).
- **Prüfung erweitern** (`ArenaValidator`): `Ledges` zählen als Mauer-Bauteile für die Spalt-Regel aus T-047 und für
  Fundort-Freiraum, Flug-Zone und Mittelebene (`CenterLedges` auf 90/270, Toleranz 0,01°).
- Falls T-048 schon gemerged ist: Plattformen ändern die Abschnitte nicht (sie trennen nichts).
- **Nicht** Teil dieses Tasks: neue Kristall-Fundorte (Anzahl bleibt 25 pro Hälfte), finale Optik der Plattformen,
  Geländer.

## Betroffene Dateien (geplant)
- `src/shared/Data/Arenas/ArenaLayout.luau` (Typ `Ledge`, shared)
- `src/shared/Data/Arenas/Ringwall.luau` (Daten, shared)
- `src/server/Match/ArenaBuilder.luau`
- `src/server/Match/ArenaValidator.luau`
- ggf. `src/client/UI/Minimap.luau` (Plattformen als Bögen mit Höhenstufung, falls T-049 gemerged ist)

## Akzeptanzkriterien (im Playtest prüfbar)
- [x] `Workspace.Arena.Geometry` enthält 4 Heimbrücken und 2 Frontkanzeln mit Tag `ArenaSolid`. Die Kanzeln
      existieren je einmal und sind symmetrisch zu x = 0 (Prüfskript, Abweichung < 0,01).
- [x] Auf jeder Brücke und jeder Kanzel kann man im Segelabstieg landen und im Bodengang stehen (Oberkante 154 bzw.
      170 laut Debug-Overlay ± 3 für die Fusshöhe).
- [x] Unter einer Heimbrücke im Flug mit Schub (110) hindurch und darüber hinweg: kein Kontakt.
- [ ] (teilweise, siehe Umsetzung: Durchflug mit Schub nicht geprüft) Von einer Frontkanzel bis zum gegenüberliegenden Mittelring bleibt ≥ 44 Studs frei (Raycast), die Kanzel
      blockiert das Fronttor nicht (Durchflug mit Schub ohne Kontakt).
- [x] Absichtlicher Fehler: Frontkanzel `RadiusFrom` 240 (Spalt zum Mittelring 28 → zulässig) und 225 (Spalt 13 →
      genau eine Meldung). Danach zurücksetzen.
- [ ] (teilweise, Einsammeln nicht einzeln geprüft) Alle 50 Kristalle sind weiter einsammelbar; Validator ohne Error; Teile in `Geometry` ≤ 300.
- [ ] (nur vorbestehende Meldungen, siehe Umsetzung) Keine Errors/Warnings in der Console (ausser dem absichtlich ausgelösten)

## Testanleitung
1. `Active` lokal auf `Ringwall`, Playtest 1 Spieler, Landen und Durchfliegen mit Debug-Overlay.
2. Prüfskript für Symmetrie und Anzahl in der Command Bar.
3. Fehlerfall per Tabellenkopie oder in der Datei, danach zurücksetzen.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Ringwall.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Heimbrücken | θ 145 / 215, r 284–340, Breite 20, Y 150–154 | P |
| Frontkanzeln | θ 90 / 270 (Mitte), r 256–268, Bogen 40, Y 166–170 | P |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Geänderte Dateien:** `src/shared/Data/Arenas/ArenaLayout.luau` (Typ `Ledge`, `Ledges`, `CenterLedges`; shared), `src/shared/Data/Arenas/Ringwall.luau` (Heimbrücken als Spokes, 2 Frontkanzeln; shared), `src/shared/Arena/RingGeometry.luau` (`ledgeSegments`, `ledgeHalfSpan`, `spokeClosure`; shared), `src/server/Match/ArenaBuilder.luau`, `src/server/Match/ArenaValidator.luau`, `src/server/Match/MazeGraph.luau`, `src/client/UI/Minimap.luau`.

**Regel für Riegel mit eigener Höhe (`RingGeometry.spokeClosure`, gilt für MazeGraph, Validator, Minimap):** Gemessen wird der freie Raum zwischen Riegel und Boden bzw. Decke.
- Beide Seiten ≤ `ContactTolerance` frei: "Closes", teilt den Gang (wie bisher alle Riegel ohne YMin/YMax).
- Mindestens eine Seite ≥ `MinGateWidth` frei und keine dazwischen: "Platform", trennt nichts (Heimbrücke: 50 frei unter, 166 über).
- Eine Seite zwischen `ContactTolerance` und `MinGateWidth` frei: Fehler "weder geschlossen noch passierbar" (Validator und MazeGraph). Ein knapp zu kurzer Riegel geht also nie still durch.
- Ohne `MinGateWidth` im Layout gilt `ContactTolerance` als Schwelle (Zwischenbereich leer). Keine neuen Magic Numbers.

**Weitere Änderungen:** Validator: `Ledges`/`CenterLedges` als Mauer-Bauteile (Spalt-Regel, Fundort-Freiraum, Flug-Zone, Mittelebene; Mittelplattformen müssen auf 90/270 ± 0,01 liegen), Prüfung gültiger Masse. `isAttachedTo` gilt nun auch für Plattformen (sonst meldete die an der Ringwand anliegende Kanzel 15,2 Studs Spalt zu Segment Seg_A_02 des Aussenrings). Minimap: Riegel-Plattformen und Ledges als Rechtecke in Umrissfarbe mit Höhenstufung (Name `Platform`, nicht als `Wall` gezählt, T-049-Zählung unverändert). Drops (T-051): keine Änderung nötig, der Hindernistest arbeitet über den Tag `ArenaSolid`.

**Test:** Rojo-Sync je Datei per Source-Länge geprüft (Studio LF = Dateibytes minus CR). `Active` lokal auf `Ringwall`, Playtest 1 Spieler (Client + Server über Command-Bar-Skripte, Eingaben per Tastatur), Fehlerfälle per Dateiänderung `LEDGE_RADIUS_FROM` im Edit-Modus gegen den Validator. Danach `Active` per `git checkout` zurück auf Crosswind, `LEDGE_RADIUS_FROM` zurück auf 256, Rücksync geprüft, Playtest gestoppt.

**MazeGraph mit Brücken:** 11 Abschnitte, 32 Verbindungen; Spawn->Hort 90,0; Hort->Kernrand 258,4; Hort->Kernmitte 382,4; Hort A->B Boden 764,8; alle Öffnungen 480,0. Identisch zu T-048.

**Kriterien:**
- [x] Bestanden: `Geometry` hat 4 Heimbrücken (`Spoke_A/B_Heimbruecke{Nord,Sued}_1`, Y 150-154, Grösse 20 x 4 x 58) und 2 Kanzeln (`CenterLedge_Frontkanzel{Nord,Sued}_1`, je einmal, 41,0 x 4 x 12, Mitte Y 168), alle Tag `ArenaSolid`. Symmetrie: Mitte x = 1,6e-14 bzw. -4,8e-14; Hüllbox xmin -20,4978 / xmax 20,4978, Summe 0,00000.
- [x] Bestanden: Landung Heimbrücke Nord A und Frontkanzel Nord im echten Segelabstieg (Zustand Descent -> Ground, Fusshöhe 154,00 bzw. 170,00, Raycast: Oberkante 154 / 170). Die anderen drei Brücken und die Südkanzel: Landung per Teleport darüber und Fall im Bodengang/Segel, Fusshöhe 154,00 bzw. 170,00 (jeweils auf dem richtigen Teil). Nicht über das Debug-Overlay gelesen, sondern aus Root-Position und Raycast.
- [x] Bestanden: Flug mit Schub (110, Tempo gemessen) bei Y 125 unter und Y 160 über Heimbrücke Nord A, kein Tempoverlust im Brückenbereich (erst an der Aussenring-Wand bei x ≈ -224 stoppt es).
- [~] Teilweise: Freiraum Kanzel -> Mittelring per Raycast-Fächer minimal 44,8 Studs (≥ 44). Durchflug des Fronttors von der Kanzel her ohne Kontakt gemessen, aber nur mit Grundtempo 60 (Seitwärtsflug mit A), weil ich die Kamera nicht Richtung -Z drehen konnte und Schub nur nach vorn wirkt. Durchflug "mit Schub" durch das Tor: nicht geprüft.
- [x] Bestanden: `RadiusFrom` 240: Validator ohne Fehler. `RadiusFrom` 225: genau eine Meldung `Ring_Mittelring/Seg_A_01 und CenterLedge_FrontkanzelNord_1: Spalt 13.8, nötig ≤ 1.0 (verbunden) oder ≥ 25.0` (gemessen 13,8 statt 13, da Ringsegmente flache Quader sind). Danach auf 256 zurückgesetzt.
- [x] Bestanden: Zusatzprobe Riegel-Regel (Brücke Nord geändert, nur Validator): YMin 130 -> Fehler (30,0 frei, weder geschlossen noch passierbar); YMin 140 (40 frei) -> ok; YMax 290 mit YMin 100 (30 frei oben) -> Fehler.
- [x] Bestanden: 50 Fundorte, 50 Kristalle im Spiel, Validator ohne Error (203 feste Teile), 200 Teile in `Geometry` (≤ 300). "Alle 50 einsammelbar" im Sinne des Freiraums vom Validator geprüft (Fundort-Freiraum zu Brücken und Kanzeln), nicht einzeln eingesammelt.
- [x] Bestanden mit Anmerkung: Console ohne Fehler aus dem Code. Es erscheinen `ContentId rbxassetid://203785492 ... Asset type does not match` und `Infinite yield ... PlayerModule` (MovementState), beides auch mit `Crosswind` (Gegenprobe) und nicht von diesem Task.
- Gegenprobe Crosswind: 41 Teile, Validator 44 Teile, keine Plattformen/Ledges, unverändert.
- Minimap (Ringwall): 6 `Platform`-Frames (4 Brücken, 2 Kanzeln) mit Höhenstufung (Transparenz 0,61 bzw. 0,57), Mauer-Frames unverändert (Wall 152, WallWindow 24, SpokeGate 12, Spoke 2, Zählung der Grenzriegel wie T-049). Screenshot bei Spielstart: nur Gesamtbild geprüft, kleine Plattformen mit blossem Auge nicht einzeln beurteilt. Team-B-Drehung der Platform-Frames nicht geprüft.
- Drops (T-051): Hindernistest nachgebildet (`GetPartBoundsInRadius` 3 Studs, Tags `ArenaSolid`/`Vault`): 2 Studs über Brücke/Kanzel und in/unter ihr blockiert, 5 Studs darüber/darunter frei. `CrystalDrops.spawnDrops` selbst nicht aufgerufen.

## Notizen für Planner
- Landung per Debug-Overlay und Schub-Durchflug des Fronttors konnte ich nicht vollständig automatisch prüfen (Kamera nicht per Skript drehbar). Handtest durch Mensch empfohlen.
- Minimap: Plattformen sind klein (Kanzel 14 x 4 px bei 227 px); T-052/finale Optik könnte sie betonen.
- Neuer gemeinsamer Code in `src/shared/Arena/RingGeometry.luau` und `ArenaLayout.luau` (im PR erwähnen).

## Review (2026-12-17)
Urteil: FREIGEGEBEN

Keine Muss-Mängel. Die gebaute Karte ist in Ordnung. Die Spalt-Prüfung hat aber eine Lücke, die vor der nächsten
Bogen-Plattform geschlossen werden sollte (erster Punkt unter "Wichtig").

### Akzeptanzkriterien
- **4 Brücken, 2 Kanzeln, Tag, Symmetrie:** erfüllt. Kanzeln je einmal, bei x = 0,000.
- **Landen und Stehen:** erfüllt, auf allen 6 Teilen. Fusshöhe 154,01 bzw. 170,01, Zustand Ground. Geprüft per Teleport darüber
  und Fall, nicht im selbst geflogenen Segelabstieg.
- **Unter und über der Heimbrücke mit Schub:** erfüllt an Nord A (Y 124 und Y 166, Tempo 110, kein Tempoverlust).
- **Freiraum und Fronttor:** erfüllt. Freiraum 45,0 (nötig 44). Fronttor echt mit Schub 110 durchflogen, per Tastatur:
  Nord aus dem Mittelgang nach innen (Y 149), Nord schräg nach aussen und auf Kanzelhöhe an ihr vorbei (Y 172), Süd gerade
  nach aussen und unter der Kanzel durch (Y 152). Kein Kontakt mit Tor oder Kanzel. An der Kanzel selbst war der Schub schon
  ausgelaufen (Tempo 60). Wer auf Kanzelhöhe geradeaus weiterfliegt, trifft sie 44 Studs hinter dem Tor.
- **Fehlerfall 240 / 225:** erfüllt. 240 ohne Fehler, 225 eine Meldung (Spalt 13,8).
- **50 Kristalle, Validator, ≤ 300 Teile:** erfüllt. Alle 50 im laufenden Match eingesammelt (Teleport an jeden Fundort, der Server
  hat gezählt, kein Fundort steckt in einer Mauer). Nicht einzeln angeflogen. 200 Teile.
- **Console:** erfüllt. Nur die bekannten Meldungen (ContentId, PlayerModule).

### Zusätzlich geprüft
- **`spokeClosure`:** Grenzwerte stimmen (1,0 geschlossen, 1,01 bis 39,9 Fehler, 40 Plattform, oben wie unten; eine Seite frei und
  die andere zu eng = Fehler). Wege, 11 Abschnitte und 32 Verbindungen wie in T-048. Kreuzwind und Testarena ohne Fehler.
- **Drops:** Tod auf der Brücke im laufenden Match mit 50 Kristallen, dazu `spawnDrops` auf, in, unter und am Rand von Kanzel bzw.
  Brücke (je 40). Kein Drop in der Geometrie oder näher als 3 Studs. Von oben bleiben alle oben, von unten alle unten.
- **Minimap:** Lage und Drehung stimmen für Team A und Team B (für B vergrössert angesehen).

### Mängel
**Kritisch:** keine.

**Wichtig (kann, aber vor der nächsten Plattform beheben):**
- `src/server/Match/ArenaValidator.luau:536` (`isAttachedTo`): Die Befreiung verschluckt echte Spalte. Berührt eine Plattform einen Ring
  an einer Stelle, gilt sie gegenüber dem **ganzen** Ring als verbunden. Ohne Meldung blieben im Versuch: 7,6 Studs Spalt zur
  Torwange, eine Plattform mitten im Fenster (je 18 frei), ein ganz verstopftes Flankentor. Ohne die Befreiung kommt jeweils
  eine Meldung. Riegel haben dieselbe Befreiung, aber dort prüft `checkSpokes` Tore und Fenster; für Plattformen fehlt das.
  Spalte zu einem anderen, nicht berührten Ring, zu Riegeln, Boden, Kernsäule und anderen Plattformen werden weiter gemeldet
  (geprüft). Die zwei heutigen Kanzeln sind nicht betroffen.
  Vorschlag: in `checkHeightLayers` Plattformen gegen Tore und Fenster der berührten Ringe prüfen (Winkel und Höhe,
  Abstand ≥ `MinObstacleGap`).
- `src/server/Match/MazeGraph.luau:122`, `src/server/Match/ArenaValidator.luau:728`, `src/client/UI/Minimap.luau:517`: Ohne `MinGateWidth`
  gilt jeder Spalt über 1 Stud als passierbar. Versuch: Kammerriegel Nord ohne Durchlass, 5 Studs Luft zum Boden. Kein
  Fehler, und er trennt den Gang nicht mehr (9 statt 11 Abschnitte). Die Spalt-Regel fängt das nur in manchen Fällen.
  Betrifft keine heutige Karte (Ringmauer setzt 40).
  Vorschlag: auf `MinObstacleGap` statt `ContactTolerance` zurückfallen, an einer Stelle für alle drei.

**Klein (kann):**
- `src/client/UI/Minimap.luau:521`: Heimbrücken sehen fast aus wie Riegel mit Durchlass. Für T-052 vormerken.
- `src/shared/Arena/RingGeometry.luau:340`: `ledgeSegments` rechnet den halben Winkel selbst, obwohl `ledgeHalfSpan` das schon tut.

### Regeln
Keine neuen Remotes oder Connections, `--!strict` überall, Werte in `Data/`, kein zusätzlicher Umfang, keine Original-Namen.
`src/shared/` (`RingGeometry`, `ArenaLayout`, `Ringwall`) im PR erwähnen.

### Handtest vor dem Merge
- Kanzel und Brücke im Segelabstieg anfliegen, landen, wieder abheben.
- Mit Schub durch das Fronttor und vor der Kanzel abdrehen: reichen die 44 Studs?
- Zwei Spieler: einer steht auf der Kanzel, der andere fliegt darunter durch. Ebenso Touch und Controller (beides nicht geprüft).
