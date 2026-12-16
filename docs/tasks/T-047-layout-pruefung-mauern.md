# T-047: Layout-Prüfung für Mauern, Tore und Decke

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-047-layout-pruefung-mauern
- **Abhängig von:** T-046
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (Abschnitte „Was heute die Obergrenze
  durchsetzt“, „Tore, Fenster, Riegel“, „Kristall-Fundorte“)

## Ziel
Fehler im Labyrinth fallen beim Serverstart mit einer klaren Meldung auf: zu enge Tore, Spalte zwischen Mauern, in
denen man hängen bleibt, Riegel direkt neben Torkanten, Mauern, die nicht bis zur Decke reichen, Kristalle in
Mauern. Die bisherige Prüfung (T-041) behandelt gedrehte Teile als Achsen-Quader. Bei gebogenen Mauern würde sie
jeden Gang als zu eng melden. Diese Prüfung rechnet deshalb genau.

## Umfang
In `src/server/Match/ArenaValidator.luau`. Weiterhin: erster Fehler → `error` mit Objektname und Messwert, die Karte
wird nicht gebaut.
1. **Genaue Abstände:** Alle festen Teile sind Quader, die nur um die Hochachse gedreht sind (bzw. senkrechte
   Zylinder). Abstand = Kombination aus dem 2D-Abstand der Grundrisse (gedrehte Rechtecke bzw. Kreise in X/Z) und dem
   Abstand der Y-Intervalle: d = √(d_xz² + d_y²). Genauigkeit ≤ 0,1 Studs. Für alte Bauteile (Inseln, Pfeiler,
   Windtor, Leuchtfeuer) gilt dieselbe Rechnung; Kreuzwind muss weiterhin bestehen.
   Vorfilter über Hüllboxen, damit die Prüfung schnell bleibt.
2. **Spalt-Regel:** Ist mindestens eines der beiden Teile ein Mauer-Bauteil (Ringsegment, Riegel, Boden), muss der
   Abstand entweder ≤ `ContactTolerance` (verbunden) **oder** ≥ `MinObstacleGap` sein. Dazwischen ist es ein Spalt →
   Fehler. Teile desselben Rings bzw. desselben Riegels werden nicht gegeneinander geprüft. Für Paare alter Bauteile
   gilt die bisherige Regel (≥ `MinObstacleGap`).
3. **Torregeln (aus den Daten gerechnet, nicht aus Parts):**
   - Jedes Tor, Fenster und jeder Riegel-Durchlass ist ≥ `MinGateWidth` breit bzw. hoch.
   - Tore und Fenster desselben Rings überlappen nicht, dazwischen bleibt Mauer von ≥ `MinObstacleGap`.
   - Abstand von jeder Riegel-Seitenfläche (dort, wo der Riegel einen Ring berührt) zur nächsten Tor- oder
     Fensterkante dieses Rings ≥ `MinObstacleGap` (gemessen an der berührten Ringfläche).
   - Riegel berühren an beiden Enden einen Ring (Kontakt ≤ `ContactTolerance`), sonst Fehler.
4. **Decken-Regel:**
   - Ringe und Riegel ohne eigene `YMax` reichen bis `ArenaConfig.MaxHeight + CeilingClearance`. Gibt es solche
     Bauteile, muss `Lid.Enabled` true sein.
   - Alle anderen festen Teile und alle Fundorte bleiben ≤ `MaxHeight − SoftZoneWidth` (wie bisher).
5. **Flug-Zone horizontal:** Jede Ecke jedes Teils (gedreht gerechnet) ≤ `Radius − SoftZoneWidth` von der Mitte.
   Mit `BoundsRadius`: `BoundsRadius` ≤ Innenseite der äussersten geschlossenen Mauer − `MinCrystalClearance`.
6. **Mittelebene:** Winkel von Toren, Fenstern und Riegeln der Hälfte A liegen in [90, 270]. `CenterSpokes` und
   Mitteltore liegen auf 90 oder 270 (Toleranz 0,01°). Gespiegelte Riegel schneiden die Ebene nicht.
7. **Fundort-Freiraum** genau gerechnet gegen alle festen Teile, auch Ringsegmente und Riegel.
8. **Horte in der Prüfung** (T-041 Review K2): Der Hort-Quader zählt als festes Teil (darf den Boden berühren),
   liegt in den Bounds, und jeder Fundort hat ≥ `MinCrystalClearance` Abstand zu ihm.
9. Laufzeit der gesamten Prüfung wird einmal mit `os.clock` gemessen und ausgegeben (`print`, eine Zeile).
- **Nicht** Teil dieses Tasks: Erreichbarkeit und Sackgassen (T-048), Bogen-Plattformen (T-050 erweitert die
  Prüfung um `Ledges`), Änderungen am Layout (ausser die Prüfung deckt einen echten Fehler auf; dann Wert korrigieren,
  im GDD-Kontext begründen und dokumentieren).

## Betroffene Dateien (geplant)
- `src/server/Match/ArenaValidator.luau`
- `src/server/Match/RingGeometry.luau` (gemeinsame Geometrie-Helfer, falls nötig)
- ggf. `src/shared/Data/Arenas/Ringwall.luau` (nur bei echtem Fehler, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [x] Ringmauer, Kreuzwind und Testarena starten jeweils ohne Error, die Karte ist gebaut.
- [x] Die Prüfung dauert auf der Ringmauer ≤ 250 ms (Ausgabezeile in der Console).
- [x] Jeder der folgenden absichtlichen Fehler in `Ringwall.luau` führt zu genau einer `error`-Meldung mit
      Objektname und Messwert, `Workspace.Arena` wird nicht erzeugt (danach zurücksetzen):
  - [x] Kerntor `Width` 30 (zu schmal).
  - [x] Kammerriegel Süd auf θ 207 (zu nah am Kammertor Süd).
  - [x] Innenriegel Nord `RadiusTo` 185 (berührt den Mittelring nicht, 11-Studs-Spalt).
  - [x] Fenster Fensterflucht `YMin` 225 (nur 15 hoch).
  - [x] Zweites Tor im Aussenring bei θ 120 (überlappt bzw. zu nah am Flankentor Nord).
  - [x] `Lid.Enabled` = false.
  - [x] Fensterkristall auf (−196, 220, 18) (zu nah an der Fensterkante).
  - [x] Ein Kristall der Kernreihe auf (−30, 180, −9) mit Kernsäule Ø 60 (im Mittelstück).
  - [x] Grenzriegel Nord auf θ 92 (Mittelstück nicht auf der Ebene).
  - [x] Aussenmauer Mittellinie 356 (Aussenkante über 360).
  - [x] `VaultOffset` (90, −60, 0) (Hort ragt in den Boden; Kontakt erlaubt, Eindringen > `ContactTolerance` nicht)
        **oder** ein Fundort 3 Studs neben dem Hort.
- [x] Gegenprobe gegen falschen Alarm: Die unveränderte Ringmauer meldet **keinen** Spalt zwischen Riegeln und
      Ringen und keinen zu engen Gang (die alte Achsen-Quader-Rechnung hätte das getan).
- [x] Kreuzwind: Die 8 Fehlerfälle aus T-041 liefern weiterhin je eine Meldung (Stichprobe: 3 davon).
- [x] Keine Errors/Warnings in der Console (ausser den absichtlich ausgelösten Prüf-Fehlern)

## Testanleitung
1. Playtest mit `Active = Ringwall`, dann `Crosswind`, dann `TestArena`.
2. Fehlerfälle einzeln eintragen (oder wie im T-041-Review: am laufenden Server `ArenaValidator.validate` mit tief
   kopierten, veränderten Tabellen aufrufen), Console lesen, zurücksetzen.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Ringwall.luau` (aus T-046, hier nur genutzt):
| Wert | Start | Quelle |
|---|---|---|
| `ContactTolerance` | 1,0 Studs | P |
| `MinGateWidth` | 40 Studs | P |
| `MinObstacleGap` | 25 Studs | P |
| `CeilingClearance` | 20 Studs | P (M12) |
| Prüfdauer (nur Kriterium) | ≤ 250 ms | P |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
### Geänderte Dateien
- `src/server/Match/ArenaValidator.luau` (neu geschrieben): feste Teile als gedrehte Rechtecke bzw. Kreise im Grundriss
  plus Y-Intervall, d = √(d_xz² + d_y²) exakt (Trennachsen-Test, Eckenabstand, Kreis-Rechteck), Hüllbox-Vorfilter.
  Neue Prüfungen: Torregeln aus den Daten, Spalt-Regel, Decken-Regel, Riegel-Enden, Mittelebene, Horte, Zeitmessung.
- `src/server/Match/RingGeometry.luau`: `planRingArcs`, `spokeHeightPieces` aus dem Builder hierher verschoben
  (Builder und Validator nutzen dieselbe Zerlegung), neu `gateHalfAngle`, `SpokeRingOverlap`, `AngleTolerance`.
- `src/server/Match/ArenaBuilder.luau`: nutzt die verschobenen Helfer; Torbreiten-Asserts bleiben dort.
- `src/shared/Data/Arenas/ArenaLayout.luau` (shared): `DefaultContactTolerance = 1`; Runde 2: `HoardWallMinGap` (optional) und
  `DefaultHoardWallMinGap = 15`.
- `src/shared/Data/Arenas/Ringwall.luau` (shared, Runde 2): `HoardWallMinGap = 15`.
- `docs/design/GDD.md` (Runde 2): neue offene Entscheidung M22, Startwert in der Tabelle.
- `Active.luau` unverändert (Kreuzwind), Ringwall-Daten unverändert, nichts von Patrick berührt.

### Aus dem T-046-Review
1. Spiegelachse: `checkMirrorCenter` im Validator: gibt es Ringe/Riegel, muss `ArenaConfig.Center` auf der
   Spiegelachse liegen (X bei Ebene "X"), sonst Fehler. Der Builder ruft den Validator vor allem anderen auf.
2. Torregel misst die schmalste Stelle: Die Breite ist die Sehne an der Ring-Innenseite. Dafür ändert
   `RingGeometry.gateHalfAngle` die Berechnung von `deg(w/2/r)` (Bogenmass) auf `deg(asin(w/2/r))`. Die Sehne ist so
   genau 40 statt ca. 39,8-39,96. Folge: Tore und Fenster sind um ca. 0,1 Grad breiter, die Segmentzahl ändert sich
   leicht (Geometry 198 statt 194 Teile). Kein Layout-Wert geändert.

### Entscheidungen
- Ausnahme `isAttachedTo` (Runde 2): nur noch für Riegel (Gruppe `Spoke_`/`CenterSpoke_`, Kind Wall), und zwar wenn
  die Riegel-Gruppe (alle Höhenstücke) den Ring berührt. Pfeiler und Inseln, die einen Ring berühren, sind nicht mehr
  befreit.
- Windtor-Segmente (um waagrechte Achse gedreht) bleiben Hüllbox, wie seit T-041.
- Spalt-Regel ohne offene Spalte: Riegel zählen nicht als Spalt zu Teilen des Rings, an dem sie hängen
  (ein Riegel gegen Nachbarsegment des eigenen Rings gab sonst 23,4), und ein Zwischenraum, der von einem dritten
  festen Teil gefüllt ist (Kammer- und Innenriegel auf den Seiten desselben Rings, 14 Studs Abstand), gilt nicht als Spalt.
- Horte (Runde 2, ersetzt die Ausnahme aus Runde 1): Hort-gegen-Mauer-Paare gehen in die Spalt-Regel, aber mit eigenem
  Wert `HoardWallMinGap` (15, GDD M22): erlaubt Kontakt (≤ `ContactTolerance`) oder Abstand ≥ 15. Der heutige Abstand
  Hort↔Mauer ist ca. 23 (Hort 10 breit in 56-Studs-Gang). Hort gegen alte Bauteile bleibt wie bisher ungeprüft in der
  Spalt-Regel. Dazu Eindringen > `ContactTolerance`, Bounds (alle Ecken), Mittelebene, Fundort-Abstand.
- Ringsegmente an der Mittelebene dürfen mit der Innenecke bis 2 Studs über die Ebene reichen (`PLANE_JOINT_TOLERANCE`,
  Runde 2: 1,5; gemessen ca. 1,4).
- Torkante für Riegel-Abstand ist die nominale radiale Kante; an der Aussenfläche ist die reale Öffnung bis ca. 1,4
  breiter (Segmentende). Bei den heutigen Werten (kleinster Abstand > 40) ohne Folge.

### Test
Testharness im Studio (Edit, `execute_luau` mit frisch geklontem Validator und tief kopierten, veränderten Tabellen,
gleiche Fundort-Sammlung wie der Builder) plus echte Playtests (Ringmauer, Kerntor-Fehler, Kreuzwind).
- Ringmauer, Kreuzwind, Testarena: Validator ohne Fehler. Playtest Ringmauer: `Workspace.Arena` gebaut (198 Teile in
  Geometry), Playtest Kreuzwind: Arena gebaut (45). Testarena nur über das Harness (kein eigener Playtest).
- Prüfdauer Ringmauer: 6,2 ms (197 Teile), Console-Zeile `ArenaValidator: Layout geprüft in 6.2 ms (197 feste Teile)`.
  Kreuzwind 0,7 ms.
- Absichtliche Fehler, je genau eine Meldung mit Objektname und Messwert (Harness; Kerntor zusätzlich per Datei im
  Playtest: Fehler in der Console, `Workspace.Arena` = nil; danach zurückgesetzt):
  - Kerntor 30: `Tor Innenring/Kerntor: Breite 30.0 unter MinGateWidth 40.0`
  - Kammerriegel Süd θ 207: `Riegel KammerriegelSued: Seite an Ring Mittelring liegt in Tor Mittelring/KammertorSued (überlappt um 1.02 Grad)`
  - Innenriegel Nord RadiusTo 185: `... Ende RadiusTo bei Radius 185.0 berührt keinen Ring (nächste Ringfläche 11.0 entfernt, erlaubt 1.0)`
  - Fensterflucht YMin 225: `Fenster Mittelring/Fensterflucht: Höhe 15.0 ... unter MinGateWidth 40.0`
  - Zweites Tor Aussenring θ 120: `Tor Aussenring/FlankentorNord und Tor Aussenring/Extra: Mauer dazwischen 6.7 breit, nötig 25.0`
  - Lid.Enabled false: `Lid.Enabled muss true sein: Ring Innenring reicht bis zur Decke 320.0`
  - Fensterkristall (−196,220,18): `CrystalSpawn_A_Single_3 und Ring_Mittelring/Seg_A_10: Abstand 2.1, nötig 6.0`
  - Kernreihe-Kristall bei Kernsäule Ø 60: `CrystalSpawn_A_Row1_1 und CenterPiece_Kernsaeule: Abstand 1.3, nötig 6.0`
  - Grenzriegel Nord θ 92: `Mittelriegel GrenzriegelNord: Winkel 92.00 liegt nicht auf der Mittelebene (90 oder 270)`
  - Aussenmauer 356: `Ring_Aussenmauer/Seg_A_01 liegt 364.6 von der Mitte, erlaubt 360.0`
  - VaultOffset (90, −60, 0): `Vault_Rot dringt 4.0 in Floor ein, erlaubt 1.0`; Fundort 3 neben dem Hort:
    `CrystalSpawn_A_Single_3 und Vault_Rot: Abstand 3.0, nötig 6.0`
- Gegenprobe: unveränderte Ringmauer meldet keinen Spalt und keinen zu engen Gang.
- Kreuzwind, 8 Fehlerfälle aus T-041 (alle 8 im Harness geprüft, je eine Meldung): Pfeiler Mitte (Abstand 21,2),
  Tiefbahn Y 90 (5,4), Bounds.Max.X 330, Leuchtfeuer x −370 (373,0), Fundort x −0,5, Insel x −5, Achsturm x 3, Kristall Y 265.
- Console: keine Errors/Warnings ausser den absichtlichen Prüf-Fehlern und den bekannten Meldungen (PlayerModule,
  ContentId 203785492, Assistant-Plugin).
- Nicht geprüft: Torbreite am gebauten Teil per Raycast (nur rechnerisch: Sehne = Breite); Testarena im echten Playtest.

### Runde 2 (Review-Mängel W1, W2, K1, K2, K4, K5)
- **W1:** Hort-gegen-Mauer-Paare wieder in der Spalt-Regel, Datenwert `HoardWallMinGap` (Typ optional, Rückfall
  `DefaultHoardWallMinGap` 15, Ringwall setzt 15), GDD M22. Neue Meldung: `... Spalt 4.7, nötig ≤ 1.0 (verbunden) oder ≥ 15.0 (HoardWallMinGap)`.
- **W2:** `isAttachedTo` nur für Riegel-Gruppen, Kommentar mit den Messwerten (Innenecke 90°, 1,8 bis 23,4). Wichtig: die
  Prüfung gilt für die ganze Riegel-Gruppe, nicht nur das einzelne Höhenstück (sonst fiel der Innenriegel Nord mit 23,4
  durch, weil das Teil unter dem Fenster den Ring nicht selbst berührt).
- **K1:** Zahlen korrigiert (oben). **K2:** Hort-Ecken horizontal gegen die Bounds, Oberkante ≤ `Bounds.Max.Y`; die
  Unterkante liegt auf dem Boden (Y 100 < Bounds.Min.Y 102), deshalb gilt in Y die Mitte des Horts.
- **K4:** `PLANE_JOINT_TOLERANCE` 2 auf 1,5 (Ringmauer besteht). **K5:** beide `:: any`-Casts in `planeExtent` ersetzt.
- **K3** (Windtor-Hüllbox) bleibt dokumentiert.
- Test (Harness im Play-Server, frisch, da Edit-Modus require-Cache hat; Ringmauer, Kreuzwind, Testarena OK):
  - Hort 5 Studs neben Mauer (VaultOffset (108, −56, 0)): `Vault_Rot und Ring_Mittelring/Seg_A_11: Spalt 4.7, nötig ≤ 1.0 (verbunden) oder ≥ 15.0 (HoardWallMinGap)`.
  - `HoardWallMinGap` 19 und fehlender Wert (Rückfall 15): Ringmauer besteht (Abstand ca. 23).
  - Hort im Boden (90, −60, 0): `dringt 4.0 in Floor ein, erlaubt 1.0`.
  - K2: BoundsRadius 236: `Vault_Rot: Ecke bei (-245.0, -5.0) liegt ausserhalb der Bounds` (früher nicht erkannt, Mitte war innen).
  - W2: Insel (−191, 212.5, 0), Grösse 10×25×30 berührt den Mittelring im Fenster, 15 unter dem Sturz:
    `Island_A_1 und Ring_Mittelring/Seg_A_10: Spalt 5.1, nötig ≤ 1.0 (verbunden) oder ≥ 25.0` (vorher befreit).
  - Wiederholt, je genau eine Meldung wie in Runde 1: Kerntor 30, Kammerriegel Süd θ 207, Innenriegel RadiusTo 185,
    Fensterflucht YMin 225, Lid aus, Fensterkristall, Kernsäule Ø 60, Grenzriegel θ 92, Aussenmauer 356.
  - Echter Playtest mit `Active = Ringwall` (lokal, danach auf Kreuzwind zurück): Arena gebaut, 194 Teile in Geometry,
    `ArenaValidator: Layout geprüft in 6.8 ms (197 feste Teile)`, keine Errors/Warnings ausser den bekannten.
  - Nicht erneut geprüft: die übrigen Kreuzwind-Fehlerfälle (Alt-Pfade unverändert), Kreuzwind und Testarena laufen im Harness ohne Fehler.

## Notizen für Planner
- Neu (Runde 2): GDD M22 (Hort↔Mauer) mit `HoardWallMinGap` 15 als Vorschlag eingetragen; heutiger Abstand ca. 23 (nicht 18 wie in der Vorgabe geschätzt). Bitte bestätigen oder Wert ändern.
- Korrektur: Segmentzahl bleibt (194 BaseParts), die Notiz "198 statt 194" aus Runde 1 war falsch.
- GDD „Tore, Fenster, Riegel“ nennt kleinsten Abstand Riegel zu Torkante 25,9. Gerechnet ergibt sich für die heutigen Werte deutlich mehr (kleinster Wert > 40); Zahl im GDD prüfen.
- Torbreite 40 ist jetzt exakt die Sehne innen (T-046-Review). Tore sind damit ca. 0,1 Grad breiter als im T-046-Stand; Planner-Notizen zu 40,2 bis 40,8 sind überholt.
- T-048/T-050 können `ArenaValidator`-Solids (Typ `Solid`, `separation`) nutzen; falls nötig exportieren.

## Review
<!-- reviewer -->
## Review (2026-12-16)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff feature/T-046-ringmauer-blockout...HEAD` (5 Dateien), echte Playtests mit Crosswind, TestArena und
Ringwall (Active nur lokal umgestellt, danach per `git checkout` zurück, nichts committet), dazu ein Harness am laufenden
Server (`ArenaValidator.validate` mit tief kopierten, veränderten Tabellen) und eine Messung der Ausnahme-Pfade.
Für die Messung lief eine instrumentierte Kopie des Validators nur im Play-DataModel; sie wurde danach gelöscht.

### Akzeptanzkriterien
- Ringmauer, Kreuzwind, Testarena starten ohne Error, Karte gebaut: **erfüllt.** Playtest Crosswind: 44 feste Teile,
  `Workspace.Arena` gebaut. TestArena: 16 feste Teile, gebaut (12 Kinder in Geometry). Ringwall: 197 feste Teile,
  gebaut (194 BaseParts in Geometry).
- Prüfdauer Ringmauer ≤ 250 ms: **erfüllt.** Console: `Layout geprüft in 6.2 ms (197 feste Teile)`, bei weiteren
  Läufen 5,7 bis 8,2 ms.
- 11 absichtliche Fehler, je genau eine Meldung mit Objektname und Messwert: **erfüllt** (alle 11 selbst im Harness, beim
  Hort beide Varianten). Die Meldungen stimmen wörtlich mit der Umsetzung überein (Kerntor 30.0, Riegel überlappt um
  1.02 Grad, Ringfläche 11.0 entfernt, Fensterhöhe 15.0, Mauer 6.7, Lid, Kristall 2.1, Kernsäule 1.3, Winkel 92.00,
  364.6, dringt 4.0 ein / Abstand 3.0). Dass `Workspace.Arena` nicht entsteht, folgt aus `ArenaBuilder.build`:
  `validate` läuft vor allem anderen. Im Playtest habe ich das nicht noch einmal per Datei nachgestellt; der
  Implementer hat es für den Kerntor-Fall gemacht.
- Gegenprobe ohne falschen Alarm: **erfüllt.** Die unveränderte Ringmauer läuft durch. Die Messung zeigt 48 Paare im
  Spalt-Band (1 < d < 25). Alle werden nur durch die beiden Ausnahmen freigestellt, siehe unten.
- Kreuzwind, 3 Stichproben aus T-041: **erfüllt.** Pfeiler Mitte z −45 → `Island_A_4 und Pillar_A_Mitte: Abstand 21.2`
  (jetzt genau gerechnet, früher mit der Hüllbox 18.4). Tiefbahn Y 90 → `Row3_1 … 5.4`. Achsturm x 3 → `Mittelpunkt 3.00`.
  Zusätzlich Bounds 330 und Insel x −5: je eine Meldung.
- Keine Errors/Warnings ausser den absichtlichen: **erfüllt.** Nur die bekannten Meldungen (PlayerModule Infinite Yield
  aus MovementState, ContentId 203785492, Assistant-Plugin).

### Bewertung der Ausnahmen der Spalt-Regel (Frage der Hauptsession)
Gemessen an der unveränderten Ringmauer:
- **`isAttachedTo`** stellt 40 Paare frei. Gemeint sind ein Riegel und ein Segment desselben Rings, an dem er hängt,
  bei d = 1,81 / 9,22 / 16,03 / 16,06 / 23,41. Das sind keine Schlitze. Der Riegel trifft unter 90° auf die Ringwand,
  und die paarweise Abstandsrechnung misst die offene Innenecke zwischen Riegelseite und einem weiter entfernten
  Segment. Die Ringwand selbst ist zusammenhängend. Die Ausnahme ist also **berechtigt**. Gefährliche Fälle direkt
  neben einer Torkante deckt `checkSpokes` getrennt über die Daten ab (Fehlerfall θ 207 schlägt an).
  Die Umsetzung ist aber breiter als die Begründung, siehe W2.
- **`isBridged`** stellt 8 Paare allein frei: Kammerriegel gegen Innenriegel, d = 14,00. Die Mitte zwischen beiden liegt
  im Mittelring, ein offener Spalt existiert nicht. Diese Ausnahme ist **sauber**: Die Paare A–C und C–B werden weiter
  einzeln geprüft, ein echter Spalt neben dem Füllteil würde dort auffallen. Kontrolle im Harness: Eine Insel 10 über
  dem Boden und eine Insel 13,4 vor dem Aussenring melden beide einen Spalt.
- **Horte ganz aus der Spalt-Regel genommen**: Das **versteckt ein echtes Problem**, siehe W1.

### Hat das Verschieben der Helfer die Geometrie verändert?
Ich habe die Funktionstexte normalisiert und verglichen (alt `ArenaBuilder.planRingArcs`/`spokeHeightPieces` gegen neu
`RingGeometry.*`). Sie sind gleich bis auf drei Punkte: (a) die Formel für den halben Winkel, `asin` statt Bogenmass,
(b) `MirrorPlane` kommt jetzt als Parameter, (c) die Prüfung der Torbreite wurde in `buildRingWall` vorgezogen.
`SpokeRingOverlap = 1` und `AngleTolerance = 1e-6` sind unverändert. **Ausser den Torkanten (um ca. 0,1° nach aussen)
ändert sich nichts.** Die Segmentzahl ist **gleich geblieben**: 32/48/40/56 Ringsegmente und 194 BaseParts in
Geometry, genau wie im T-046-Review. Die Angabe „198 statt 194 Teile“ in der Umsetzung stimmt nicht. 198 sind alle
Nachfahren von Geometry inklusive der 4 Ring-Models (siehe K1).
Torbreite am **gebauten** Teil nachgemessen (kleinster Eckabstand der beiden Kantensegmente im Grundriss): Innenring
Kerntor 40,11, Seitentore 40,08, Mittelring θ 180 40,11, Aussenring Heimtor 40,09 und Flanke 40,09. Alle ≥ 40.

### Mängel
**kritisch**
- keine

**wichtig**
- W1 `src/server/Match/ArenaValidator.luau:842` (`a.Kind ~= "Vault" and b.Kind ~= "Vault"`). Horte sind komplett aus
  der Spalt-Regel genommen. Umfang 2 verlangt die Regel aber für jedes Paar, in dem eines der Teile ein Mauer-Bauteil
  ist. Hort gegen Ringsegment ist so ein Paar. Der Hort ist ein kollidierender Quader (`newPart`, CanCollide true).
  **Gegenprobe:** Mit `VaultOffset = (108, −56, 0)` steht der Hort 5 Studs neben dem Mittelring, ein klassischer
  Klemm-Spalt auf Bodenhöhe (Tieftore Y 100–140 sind Fluglinie). Ergebnis: **kein Fehler.**
  Im heutigen Layout liegen 18 Studs Luft zwischen Hort und beiden Mauern (Hort 10 breit, Gang 56). Das ist ein
  Konflikt, den die Prüfung aufdecken sollte. Laut Task heisst das: Wert korrigieren, begründen und dokumentieren,
  oder an den Planner geben. Die Regel stillschweigend aufzuweichen ist keine Lösung. Die Entscheidung steht nur unter
  „Entscheidungen“, nicht in den Planner-Notizen.
  **Vorschlag:** Hort-gegen-Mauer-Paare (Kind "Wall") wieder in die Spalt-Regel nehmen. Hort gegen den Boden bleibt
  über `ContactTolerance` erlaubt, Hort gegen alte Bauteile ≥ `MinObstacleGap`. Den 18-Studs-Fall entscheidet der
  Planner im GDD, z. B. Hort-Masse oder Lage ändern oder einen eigenen Datenwert festlegen (etwa einen Mindestabstand
  Hort↔Mauer in `Ringwall.luau`). Die Prüfung nutzt dann diesen Wert, statt den Hort auszunehmen. Danach einen
  Fehlerfall „Hort 5 neben Mauer“ in die Testanleitung aufnehmen.
- W2 `src/server/Match/ArenaValidator.luau:504-513, 848-849` (`isAttachedTo`). Die Begründung lautet „Riegel gegen den
  Ring, an dem er hängt“. Die Umsetzung gilt aber für **jedes** feste Teil: Ein alter Pfeiler oder eine Insel, die
  einen Ring an einer Stelle berührt, ist damit gegen alle Segmente dieses Rings von der Spalt-Regel befreit.
  Ein Beispiel ist ein Teil, das die Wand neben einem Fenster berührt und 10 Studs unter dem Fenstersturz endet.
  **Vorschlag:** Die Ausnahme auf Teile mit `Kind == "Wall"` aus Riegel-Gruppen (`Spoke_`/`CenterSpoke_`) beschränken.
  Ausserdem die gemessenen Zahlen (Innenecke 90°, 1,8 bis 23,4) im Kommentar festhalten.

**klein**
- K1 Umsetzung/Planner-Notizen: „Geometry 198 statt 194 Teile“ und „Segmentzahl ändert sich leicht“ sind falsch
  (siehe oben). Die Zahlen korrigieren: 194 BaseParts wie in T-046, 198 nur mit den Models gezählt.
- K2 `src/server/Match/ArenaValidator.luau:888-893`: „Hort liegt in den Bounds“ prüft nur die Hort-Mitte. Besser alle
  Ecken des Hort-Quaders gegen `BoundsRadius` bzw. die Box prüfen, oder die Abweichung im Task festhalten.
- K3 `src/server/Match/ArenaValidator.luau:334-341`: Windtor-Segmente laufen weiter als Hüllbox. Umfang 1 verlangt
  „dieselbe Rechnung“ auch fürs Windtor. Das ist konservativ, also eher ein falscher Alarm als ein übersehener Fehler,
  und dokumentiert. Für T-048/T-050 im Blick behalten.
- K4 `src/server/Match/ArenaValidator.luau:20` `PLANE_JOINT_TOLERANCE = 2`: Gemessen sind ca. 1,4. Der Wert ist besser
  aus Dicke und Segmentwinkel herzuleiten oder enger zu setzen (z. B. 1,5), damit echte Überstände nicht durchrutschen.
- K5 `src/server/Match/ArenaValidator.luau:531, 534` `(… :: any)[axisIndex]`: Das umgeht `--!strict`. Besser
  `if layout.MirrorPlane == "X" then v.X else v.Y` ohne `any`.

### Regeln, Sicherheit, Robustheit, Scope, IP
- `--!strict` ist gesetzt, keine deprecated APIs, Konstanten benannt, Services oben. Ownership eingehalten: nur
  `src/server/Match/` und eine Zeile in `src/shared/Data/Arenas/ArenaLayout.luau`. Die Shared-Änderung
  (`DefaultContactTolerance`) muss im PR-Text stehen. Patricks Bereiche sind unberührt.
- Keine Remotes, keine Client-Eingaben: Für die Sicherheit nicht relevant. Die Prüfung läuft einmal beim Bauen, ohne
  Connections und ohne Schleifen ohne Ende. Robustheit gegen Spieler-Ereignisse spielt hier keine Rolle.
- Scope: nichts über den Task hinaus. Die Torbreite als Sehne und die Spiegelachsen-Prüfung kommen aus dem
  T-046-Review und sind begründet.
- IP: keine Original-Namen oder -Inhalte.

## Review Runde 2 (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff 98c53a0..HEAD` (Commit 6eb4e50: ArenaValidator, ArenaLayout, Ringwall, GDD M22, Task-Datei).
Harness am laufenden Play-Server mit dem neuen Stand (Quelltext enthält `HoardWallMinGap`). Danach ein echter Playtest
mit `Active = Ringwall` (lokal, danach per `git checkout` zurück, nichts committet).

### Akzeptanzkriterien und Fehlerfälle
- Ringwall, Kreuzwind, Testarena bestehen: **erfüllt.** Im Harness laufen alle drei ohne Fehler (6,3 / 0,6 / 0,2 ms).
  Im Playtest ist Kreuzwind gebaut. Ringwall gebaut, 194 BaseParts in Geometry,
  `Layout geprüft in 6.6 ms (197 feste Teile)`, Console nur mit den bekannten Meldungen.
- **Hort 5 neben Mauer** (`VaultOffset (108, −56, 0)`):
  `Vault_Rot und Ring_Mittelring/Seg_A_11: Spalt 4.7, nötig ≤ 1.0 (verbunden) oder ≥ 15.0 (HoardWallMinGap)`. **Erfüllt.**
  Grenzwerte dazu:
  - Hort 14 neben der Mauer meldet Spalt 13.7.
  - Hort 15,5 daneben besteht.
  - Hort berührt die Mauer (0,5) und besteht (Kontakt).
  - Hort 3 in der Mauer meldet `dringt 2.3 … ein, erlaubt 1.0`.
- **Insel berührt Ring:** Insel (−137, 152, 0), Grösse 4×4×110, vor dem Kerntor. Sie überlappt die Aussenfläche des
  Innenrings bei z ≈ ±30 und läuft an den Enden als Keil von ihm weg. Ergebnis:
  `Island_A_1 und Ring_Innenring/Seg_A_06: Spalt 11.9, nötig ≤ 1.0 (verbunden) oder ≥ 25.0`. **Erfüllt.** In Runde 1
  hätte `isAttachedTo` diese Insel befreit. Eine Insel, die den Ring ganz durchstösst und keinen Zwischenraum lässt,
  besteht weiterhin, das ist richtig.
- Stichproben aus Runde 1 liefern unverändert je eine Meldung: Kerntor 30, Grenzriegel θ 92, Kammerriegel Süd θ 207,
  Kreuzwind Pfeiler Mitte z −45 (21.2) und Achsturm x 3.

### Bewertung der Änderungen
- W1 behoben. Hort-gegen-Mauer-Paare werden geprüft, mit eigenem Datenwert und GDD-Eintrag M22. Kein Magic Number:
  `DefaultHoardWallMinGap` steht in ArenaLayout, Ringwall setzt den Wert ausdrücklich.
  **Korrektur meiner Runde 1:** Der heutige Abstand Hort↔Mauer ist **23** Studs (Fläche zu Fläche), nicht 18. Hort
  x −245 bis −235, Mauerflächen bei 212 und 268. Die Notiz des Implementers stimmt.
- W2 behoben. Die Ausnahme gilt nur noch für Riegel-Gruppen. Dass dabei die ganze Riegel-Gruppe zählt (alle
  Höhenstücke), ist begründet: Das Stück unter dem Fenster berührt den Ring sonst nicht selbst.
- K2, K4, K5 behoben. K3 bleibt dokumentiert.

### Mängel (alle klein, kein Grund zur Zurückweisung)
- `docs/tasks/T-047-layout-pruefung-mauern.md`, Abschnitte „Aus dem T-046-Review“ Punkt 2 und „Test“: Dort steht noch
  „Segmentzahl ändert sich leicht (Geometry 198 statt 194 Teile)“ bzw. „198 Teile in Geometry“. K1 ist nur in den
  Planner-Notizen korrigiert. Beim nächsten Anfassen auf 194 BaseParts ändern.
- `docs/design/GDD.md` M22: „Hortmitte liegt 23 Studs von beiden Mauern“. Richtig ist: Die Hort-Flächen liegen 23 von
  den Mauern, die Hortmitte 28. Formulierung korrigieren.
- `src/server/Match/ArenaValidator.luau` `checkObstacleGap`: Hort gegen alte Bauteile (Inseln, Pfeiler) wird in der
  Spalt-Regel nicht geprüft, nur auf Eindringen. Das ist dokumentiert. Auf Kreuzwind steht der Hort auf der Hortinsel;
  eine Regel „Kontakt oder ≥ MinObstacleGap“ wäre dort erfüllt. Für spätere Karten als Planner-Punkt merken.

### Regeln
`--!strict` ohne `any`-Casts im geänderten Teil, keine deprecated APIs, Werte als Daten. Ownership: Match plus Shared
(`ArenaLayout.luau`, `Ringwall.luau`). Die Shared-Änderungen (`DefaultContactTolerance`, `HoardWallMinGap`) müssen im
PR-Text stehen. Keine Remotes, keine IP-Funde, Scope eingehalten.
