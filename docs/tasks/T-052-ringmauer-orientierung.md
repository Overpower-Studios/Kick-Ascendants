# T-052: Orientierung im Labyrinth (Torzeichen, Ringtöne, Kernfeuer)

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-052-ringmauer-orientierung
- **Abhängig von:** T-046
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (Abschnitt „Orientierung“)

## Ziel
Wer in einem 160 Studs tiefen Gang fliegt, weiss auf einen Blick, in welchem Ring und auf welcher Seite er ist und
wohin ein Tor führt. Die Kernsäule ist durch Tore und von oben als Lichtsäule sichtbar.

## Umfang
- **Torzeichen:** An beiden Seiten jedes Tors (Laibung links und rechts, jeweils auf beiden Gangseiten) senkrechte
  Leuchtstreifen als nicht kollidierende Teile:
  - Farbe: Teamfarbe der Hälfte, in der das Tor liegt (aus `Teams.luau`); Mitteltore (Fronttore) neutral weiss.
  - Anzahl Streifen = Ring: Innenring 1, Mittelring 2, Aussenring 3. Keine Schrift, keine Symbole.
  - Streifen von Gangboden + 5 bis Y 250, Breite 1, Abstand zwischen Streifen 1,5, 0,5 vor der Mauerfläche.
  - Fenster und Riegel-Durchlässe bekommen einen waagrechten Streifen an Ober- und Unterkante (gleiche Farbregel).
- **Ringtöne:** Graustufe pro Ring aus den Daten (Feld `Color` aus T-046 belegen: Innenring dunkler → Aussenmauer
  heller), damit man den Ring auch ohne Tor erkennt.
- **Kernfeuer:** Leuchtsäule auf der Kernsäulen-Plattform (Neon, neutral, Ø 6) von Y 234 bis Y 1000. Der nächste
  Fundort (Kernsturz, x −40) liegt 37 Studs daneben und bleibt frei sichtbar.
- Alle neuen Teile: `CanCollide`, `CanQuery`, `CanTouch` false, `CastShadow` false, **kein** Tag `ArenaSolid`, Ordner
  `Workspace.Arena.Markers`. Sie werden aus Daten erzeugt (neues optionales Feld `Markers` im Layout mit
  Streifenmassen und Säulenwerten); der Validator ignoriert sie.
- **Nicht** Teil dieses Tasks: finale Optik (A-013 Torlaibungen mit Akzent-Slot), Teamfarben-Entscheidung (M5),
  Minimap (T-049), Licht (M21).

## Betroffene Dateien (geplant)
- `src/shared/Data/Arenas/ArenaLayout.luau`, `src/shared/Data/Arenas/Ringwall.luau` (shared)
- `src/server/Match/ArenaBuilder.luau` (oder neues Modul `src/server/Match/ArenaMarkers.luau`)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Jedes der 18 Tore hat Torzeichen auf beiden Gangseiten; Farbe und Streifenzahl stimmen (Prüfskript zählt pro
      Tor Streifen und vergleicht Farbe mit der Hälfte; Mitteltore weiss).
- [ ] Sichtbarkeit: Von 6 festen Testpunkten (je Gang einer auf Bodenhöhe + 10, Blick entlang des Gangs) ist
      mindestens ein Torzeichen auf ≤ 150 Studs zu sehen und Farbe sowie Streifenzahl sind auf dem Screenshot
      erkennbar (1080p und Phone-Emulator).
- [ ] Das Kernfeuer ist sichtbar: durch das Kerntor aus der Hortkammer, vom Spawn-Balkon durch Heimtor und
      Fensterflucht, und von jedem Punkt im Kern (Screenshots).
- [ ] Marker stören nichts: Kamera zieht an Torzeichen nicht heran (Spherecast ignoriert sie), Kristalle in der Nähe
      bleiben einsammelbar, `ArenaValidator` meldet nichts.
- [ ] Ringtöne: Die vier Ringe sind auf einem Screenshot aus dem Kern (Blick durch Kerntor/Kammertor) unterscheidbar
      hell.
- [ ] Client-FPS ≥ 98 % des Werts ohne Marker (Schalter `Markers.Enabled`).
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. `Active` lokal auf `Ringwall`, 2 Spieler (je Team) für die Farbprüfung.
2. Prüfskript in der Command Bar für Anzahl und Farbe; Screenshots an den Testpunkten.
3. FPS mit `Markers.Enabled` an/aus.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Ringwall.luau`, Feld `Markers`:
| Wert | Start | Quelle |
|---|---|---|
| `Enabled` | true | P |
| Streifen Breite / Abstand / Vorstand | 1 / 1,5 / 0,5 Studs | P |
| Streifen Höhe | Gangboden + 5 bis Y 250 | P |
| Streifen je Ring | Innen 1, Mittel 2, Aussen 3 | P |
| Kernfeuer | Ø 6, Y 234–1000, Neon, Transparenz 0,3 | P |
| Ringtöne Blockout | Innenring dunkelgrau … Aussenmauer hellgrau (4 Stufen) | P (bis M5/M19) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
