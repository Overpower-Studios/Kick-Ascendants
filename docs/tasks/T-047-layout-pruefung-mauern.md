# T-047: Layout-Prüfung für Mauern, Tore und Decke

- **Status:** geplant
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
- [ ] Ringmauer, Kreuzwind und Testarena starten jeweils ohne Error, die Karte ist gebaut.
- [ ] Die Prüfung dauert auf der Ringmauer ≤ 250 ms (Ausgabezeile in der Console).
- [ ] Jeder der folgenden absichtlichen Fehler in `Ringwall.luau` führt zu genau einer `error`-Meldung mit
      Objektname und Messwert, `Workspace.Arena` wird nicht erzeugt (danach zurücksetzen):
  - [ ] Kerntor `Width` 30 (zu schmal).
  - [ ] Kammerriegel Süd auf θ 207 (zu nah am Kammertor Süd).
  - [ ] Innenriegel Nord `RadiusTo` 185 (berührt den Mittelring nicht, 11-Studs-Spalt).
  - [ ] Fenster Fensterflucht `YMin` 225 (nur 15 hoch).
  - [ ] Zweites Tor im Aussenring bei θ 120 (überlappt bzw. zu nah am Flankentor Nord).
  - [ ] `Lid.Enabled` = false.
  - [ ] Fensterkristall auf (−196, 220, 18) (zu nah an der Fensterkante).
  - [ ] Ein Kristall der Kernreihe auf (−30, 180, −9) mit Kernsäule Ø 60 (im Mittelstück).
  - [ ] Grenzriegel Nord auf θ 92 (Mittelstück nicht auf der Ebene).
  - [ ] Aussenmauer Mittellinie 356 (Aussenkante über 360).
  - [ ] `VaultOffset` (90, −60, 0) (Hort ragt in den Boden; Kontakt erlaubt, Eindringen > `ContactTolerance` nicht)
        **oder** ein Fundort 3 Studs neben dem Hort.
- [ ] Gegenprobe gegen falschen Alarm: Die unveränderte Ringmauer meldet **keinen** Spalt zwischen Riegeln und
      Ringen und keinen zu engen Gang (die alte Achsen-Quader-Rechnung hätte das getan).
- [ ] Kreuzwind: Die 8 Fehlerfälle aus T-041 liefern weiterhin je eine Meldung (Stichprobe: 3 davon).
- [ ] Keine Errors/Warnings in der Console (ausser den absichtlich ausgelösten Prüf-Fehlern)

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

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
