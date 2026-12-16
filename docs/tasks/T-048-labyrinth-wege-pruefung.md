# T-048: Labyrinth-Prüfung: Erreichbarkeit, Fluchtwege, Weglängen

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-048-labyrinth-wege-pruefung
- **Abhängig von:** T-047 (nutzt dessen Tor-/Riegel-Daten und Geometrie-Helfer). Sinnvoll nach dem ersten Playtest.
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (Abschnitt „Spawn, Hort, Wege“, M15, M16)

## Ziel
Beim Serverstart wird aus den Daten geprüft, dass das Labyrinth fair spielbar ist: Jeder Bereich ist von beiden
Spawns erreichbar, kein Abschnitt hat nur einen Ausgang (ausser kurzen Ecknischen), und die wichtigsten Weglängen
werden als Tabelle ausgegeben. Wer später Tore oder Riegel verschiebt, sieht sofort, ob Wege kaputt oder viel länger
geworden sind.

## Umfang
Neues Modul `src/server/Match/MazeGraph.luau`, aufgerufen von `ArenaValidator` nur, wenn das Layout `RingWalls` hat.
- **Abschnitte:** Jeder Gang (Raum zwischen zwei Ringen) wird durch Riegel in Abschnitte geteilt, der Kern ist ein
  eigener Abschnitt. Ein Riegel mit einem Durchlass (`Openings`, ≥ `MinGateWidth`) trennt nicht, sondern ist eine
  Verbindung (mit Höhenband).
- **Verbindungen:** Tore (ganz hoch) und Fenster (Höhenband) verbinden die beiden Abschnitte links und rechts des
  Rings; Riegel-Durchlässe verbinden die Abschnitte beiderseits des Riegels.
- **Prüfungen (Fehler → `error` mit Abschnittsname und Messwert):**
  1. Jeder Abschnitt ist von beiden Team-Spawns erreichbar (Spawn liegt in einem Abschnitt, Hort ebenso).
  2. Sackgassen: Für jedes geschlossene Ende eines Abschnitts (Seitenfläche eines Riegels ohne Durchlass) beträgt die
     Strecke entlang der Gangmitte bis zur nächsten Öffnungskante ≤ `MaxDeadEndLength`.
  3. Jeder Abschnitt ausser dem Kern hat mindestens 2 Verbindungen (Tore, Fenster, Durchlässe zählen).
- **Weglängen (Ausgabe, keine Fehler):** kürzeste Wege im Graphen (Kanten: entlang der Gangmitte zwischen Öffnungen
  im selben Abschnitt als Bogenlänge, durch eine Öffnung radial = Mauerdicke + je halbe Gangbreite; Höhe wird für die
  Länge ignoriert, Höhenbänder nur für die Erreichbarkeit markiert). Ausgegeben werden: Spawn → Hort, Hort → Kernrand,
  Hort → Kernmitte, Hort A → Hort B (Boden, nur ganz hohe Öffnungen) und Hort A → Hort B (alle Öffnungen).
  Eine `print`-Tabelle, eine Zeile pro Weg, mit Länge und Zeit bei Grundtempo (`FlightConfig.Move.BaseSpeed`).
- `MaxDeadEndLength` als neues Feld im Layout-Typ (Rückfall 80) und in `Ringwall.luau`.
- **Nicht** Teil dieses Tasks: Navigations-Pfade für NPCs, Anzeige im Spiel, Änderungen am Layout (Abweichungen nur
  unter „Notizen für Planner“ melden).

## Betroffene Dateien (geplant)
- `src/server/Match/MazeGraph.luau` (neu)
- `src/server/Match/ArenaValidator.luau` (Aufruf)
- `src/shared/Data/Arenas/ArenaLayout.luau`, `src/shared/Data/Arenas/Ringwall.luau` (`MaxDeadEndLength`, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Ringmauer startet ohne Error. Die Console zeigt die Weglängen-Tabelle. Die Werte liegen innerhalb ± 10 % der
      GDD-Tabelle „Spawn, Hort, Wege“ (Hort → Kernrand ≈ 259, Hort → Kernmitte ≈ 383, Hort A ↔ Hort B am Boden ≈ 766).
      Abweichungen > 10 % unter „Notizen für Planner“ mit Begründung, welcher Wert stimmt.
- [ ] Kreuzwind und Testarena: kein Aufruf, kein Error, keine Ausgabe.
- [ ] Absichtliche Fehler in `Ringwall.luau` führen je zu genau einer Meldung mit Abschnittsname (danach zurücksetzen):
  - [ ] Kammerriegel Nord ohne Tieftor (`Openings` leer) und Kammertor Nord entfernt → Nordende der Hortkammer
        wird Sackgasse (≈ 162 > 80, Meldung mit Länge).
  - [ ] Heimtor und beide Flankentore entfernt → Heimgang mit Spawn hat keinen Ausgang (nicht erreichbar).
  - [ ] Fronttor Süd entfernt und Seitentor Süd entfernt (Hochtore bleiben) → Innengang-Front Süd hat nur noch die
        2 Hochtore: **kein** Fehler (Gegenprobe, Durchlässe zählen). Zusätzlich Innenriegel Süd ohne Hochtor →
        Abschnitt nicht erreichbar (Fehler).
- [ ] Die Prüfung samt T-047 dauert zusammen ≤ 300 ms (Ausgabezeile).
- [ ] Keine Errors/Warnings in der Console (ausser den absichtlich ausgelösten)

## Testanleitung
1. Playtest mit `Active = Ringwall`, Console lesen, Tabelle mit dem GDD vergleichen.
2. Fehlerfälle per veränderter Tabellenkopie am laufenden Server (wie im T-041-Review) oder einzeln in der Datei.
3. Gegenprobe `Active = Crosswind`.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Ringwall.luau`:
| Wert | Start | Quelle |
|---|---|---|
| `MaxDeadEndLength` | 80 Studs | P (M16) |
| Toleranz Weglängen gegen GDD (nur Kriterium) | ± 10 % | P |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
