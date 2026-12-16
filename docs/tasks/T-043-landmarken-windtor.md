# T-043: Landmarken und Windtor (Platzhalter)

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-043-landmarken-windtor
- **Abhängig von:** T-041 (Layout-Prüfung muss die neuen Bausteine mit prüfen)
- **GDD-Abschnitt:** docs/design/GDD.md#lage-von-spawn-hort-und-landmarken-hälfte-a-hälfte-b-gespiegelt

## Ziel
Der Spieler weiss aus jeder Position, wo die eigene und wo die gegnerische Seite ist: Hinter jedem Spawn steht ein
hohes Leuchtfeuer in Teamfarbe. Auf der Hochbahn gibt es ein Windtor (Durchflugring) mit einem Kristall in der Mitte.
Zusammen mit dem Achsturm (T-040) hat die Karte damit 3 Landmarken.

## Umfang
- **Leuchtfeuer** (`Beacons`, gespiegelt, Teamfarbe der jeweiligen Hälfte):
  - Schaft als Zylinder (Ø und Höhe aus Daten), Kopf als Quader in Teamfarbe (`Teams.luau`). Material des Kopfs
    `Neon`, damit er auf Distanz leuchtet.
  - Attribut `Team` am Modell. Tag `ArenaSolid` (Schaft und Kopf).
- **Windtor** (`Rings`, gespiegelt, neutral):
  - Ring aus `Segments` Quader-Segmenten auf einem Kreis (Innendurchmesser, Dicke aus Daten), Ringebene senkrecht zur
    Durchflugachse (`Axis = "X"` oder `"Z"`).
  - Alle Segmente in einem Modell `WindGate_<A|B>_<n>`, Tag `ArenaSolid`.
- **Layout-Prüfung (T-041) erweitern:** Leuchtfeuer und Windtor zählen als feste Objekte (Mindestabstand,
  Flug-Zone, Mittelebene). Das Windtor zählt als eine Gruppe; seine Segmente werden nicht untereinander geprüft.
  Der Windtor-Kristall in der Mitte muss `MinCrystalClearance` zu jedem Segment einhalten (Abstand zum Segment,
  nicht zur Bounding Box des ganzen Rings, sonst schlägt die Prüfung immer an).
- **Nicht** Teil dieses Tasks: finale Optik (A-007, A-009), Effekte beim Durchflug, Bonus für den Durchflug
  (nur der Kristall belohnt), Minimap-Darstellung (T-044).

## Betroffene Dateien (geplant)
- `src/server/Match/ArenaBuilder.luau` (bzw. `ArenaValidator.luau`)
- `src/shared/Data/Arenas/Crosswind.luau` (`Beacons`, `Rings`, shared)
- Typ `ArenaLayout` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Es gibt 2 Leuchtfeuer bei (−345, *, 0) und (345, *, 0) mit Kopf-Oberkante Y 250 (± 0,5), Kopf in der Farbe
      des jeweiligen Teams, Attribut `Team` korrekt.
- [ ] Von der eigenen Hortinsel aus ist das gegnerische Leuchtfeuer (Abstand ≈ 595 Studs) sichtbar, und der Kopf
      ist farblich erkennbar (Screenshot in den PR, Grafikqualität Automatisch bzw. Stufe 5). Standpunkt: Rand der
      Hortinsel bei z = 30. Genau auf der Mittellinie verdeckt der Achsturm das Leuchtfeuer, das ist gewollt.
- [ ] Es gibt 2 Windtore (je Hälfte eins) mit Mitte (∓120, 190, 110). Man kann mit Schub (110 Studs/s) mittig
      hindurchfliegen, ohne ein Segment zu berühren, und sammelt dabei den Windtor-Kristall ein.
- [ ] Freier Innendurchmesser des Windtors: Ein Raycast quer durch die Mitte in Durchflugrichtung trifft nichts,
      und ein Raycast 14 Studs neben der Mitte auch nicht (Innenradius 15).
- [ ] Prallt man seitlich gegen ein Windtor-Segment, bleibt man nicht hängen (Kollision mit Schub: man gleitet ab
      oder stoppt, es gibt kein Zittern länger als 0,5 s).
- [ ] Die Layout-Prüfung meldet einen Fehler, wenn das Windtor testweise nach (−120, 190, 80) verschoben wird
      (zu nah an der Hochwarte, freier Abstand ≈ 16 Studs), danach zurücksetzen.
- [ ] Alle Prüfungen aus T-041 laufen mit den neuen Bausteinen weiter fehlerfrei.
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. Playtest, zur gegnerischen Hortinsel fliegen, Kamera zum gegnerischen Leuchtfeuer drehen, Screenshot.
2. Zum eigenen Windtor fliegen (Hochbahn entlang +X, dann steigen), mit Schub durch die Mitte.
3. Raycasts per Command Bar (Server) durch die Ring-Mitte.
4. Fehlerfall in `Crosswind.luau` eintragen, Neustart, Console lesen, zurücksetzen.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Crosswind.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Leuchtfeuer Position (Hälfte A) | (−345, Fuss Y 40, 0) | P |
| Leuchtfeuer Schaft Ø / Höhe | 6 / 200 (Y 40–240) | P |
| Leuchtfeuer Kopf | 10 × 10 × 10, Oberkante Y 250 | P |
| Windtor Mitte (Hälfte A) | (−120, 190, 110) | P |
| Windtor `Axis` | "X" | P |
| Windtor Innendurchmesser / Dicke / Segmente | 30 / 4 / 8 | P (Recherche: Durchgänge ≥ 25–30) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
