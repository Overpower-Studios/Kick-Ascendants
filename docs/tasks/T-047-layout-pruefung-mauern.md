# T-047: Layout-Prüfung für Mauern, Tore und Decke

- **Status:** umgesetzt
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
- `src/shared/Data/Arenas/ArenaLayout.luau` (shared): `DefaultContactTolerance = 1`.
- `Active.luau` unverändert (Kreuzwind), Ringwall-Daten unverändert, nichts von Patrick berührt.

### Aus dem T-046-Review
1. Spiegelachse: `checkMirrorCenter` im Validator: gibt es Ringe/Riegel, muss `ArenaConfig.Center` auf der
   Spiegelachse liegen (X bei Ebene "X"), sonst Fehler. Der Builder ruft den Validator vor allem anderen auf.
2. Torregel misst die schmalste Stelle: Die Breite ist die Sehne an der Ring-Innenseite. Dafür ändert
   `RingGeometry.gateHalfAngle` die Berechnung von `deg(w/2/r)` (Bogenmass) auf `deg(asin(w/2/r))`. Die Sehne ist so
   genau 40 statt ca. 39,8-39,96. Folge: Tore und Fenster sind um ca. 0,1 Grad breiter, die Segmentzahl ändert sich
   leicht (Geometry 198 statt 194 Teile). Kein Layout-Wert geändert.

### Entscheidungen
- Windtor-Segmente (um waagrechte Achse gedreht) bleiben Hüllbox, wie seit T-041.
- Spalt-Regel ohne offene Spalte: Riegel zählen nicht als Spalt zu Teilen des Rings, an dem sie hängen
  (ein Riegel gegen Nachbarsegment des eigenen Rings gab sonst 23,4), und ein Zwischenraum, der von einem dritten
  festen Teil gefüllt ist (Kammer- und Innenriegel auf den Seiten desselben Rings, 14 Studs Abstand), gilt nicht als Spalt.
- Horte sind feste Teile, aber nicht Teil der Spalt-Regel (Hort-Mitte liegt 23 Studs von beiden Mauern, Planer-Wert 25
  gilt für Hindernisse); geprüft werden Eindringen > `ContactTolerance`, Bounds (Mitte), Mittelebene, Fundort-Abstand.
- Ringsegmente an der Mittelebene dürfen mit der Innenecke bis 2 Studs über die Ebene reichen (`PLANE_JOINT_TOLERANCE`,
  gemessen ca. 1,4).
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

## Notizen für Planner
- GDD „Tore, Fenster, Riegel“ nennt kleinsten Abstand Riegel zu Torkante 25,9. Gerechnet ergibt sich für die heutigen Werte deutlich mehr (kleinster Wert > 40); Zahl im GDD prüfen.
- Torbreite 40 ist jetzt exakt die Sehne innen (T-046-Review). Tore sind damit ca. 0,1 Grad breiter als im T-046-Stand; Planner-Notizen zu 40,2 bis 40,8 sind überholt.
- T-048/T-050 können `ArenaValidator`-Solids (Typ `Solid`, `separation`) nutzen; falls nötig exportieren.

## Review
<!-- reviewer -->
