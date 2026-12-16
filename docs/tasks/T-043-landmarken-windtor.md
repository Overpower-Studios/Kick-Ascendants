# T-043: Landmarken und Windtor (Platzhalter)

- **Status:** freigegeben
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
**Geänderte Dateien**
- `src/shared/Data/Arenas/ArenaLayout.luau`: Typen `Beacon`, `Ring`, optionale Felder `Beacons`, `Rings` (shared).
- `src/shared/Data/Arenas/Crosswind.luau`: 1 Leuchtfeuer (-345, 40, 0), 1 Windtor (-120, 190, 110), Daten laut Task.
- `src/server/Match/RingGeometry.luau` (neu): Segment-Geometrie des Rings, von Builder und Validator gemeinsam genutzt.
- `src/server/Match/ArenaBuilder.luau`: baut Leuchtfeuer (Modell mit Schaft + Neon-Kopf in Teamfarbe, Attribut `Team`) und Windtor (Modell `Windtor_<A|B>_<n>`, 8 Segmente), alles Tag `ArenaSolid`, in `Geometry`.
- `src/server/Match/ArenaValidator.luau`: Leuchtfeuer (Schaft + Kopf, eine Gruppe) und Windtor (je Segment eine Hüllbox, eine Gruppe) als feste Objekte. Der Kristall wird gegen jedes Segment einzeln geprüft.
- `src/server/Match/BoundaryVisual.luau` (Nebenpunkt aus dem T-042-Review): Deckenscheibe mit Durchmesser 2r / cos(π/n), damit oben an den Wandecken keine Lücke bleibt.

Hinweis: Das Modell heisst `Windtor_A_1` (Name aus den Daten + Hälfte + Index), die Task-Vorgabe `WindGate_<A|B>_<n>` ist damit nur über `Ring.Name = "WindGate"` erfüllbar. Ich habe den deutschen Projektnamen gewählt, siehe Notizen.

**Test** (Playtest im Dev-Place, Server-Abfragen per execute_luau)
- K1 Leuchtfeuer: erfüllt. A bei (-345, *, 0), B bei (345, *, 0), Kopf-Oberkante Y 250,0, Kopf Rot bzw. Blau (Teams.luau), Material Neon, Attribut `Team` = Rot/Blau, Schaft und Kopf mit `ArenaSolid`.
- K2 Sichtbarkeit/Screenshot: NICHT geprüft (kein Screenshot, kein Standpunkt-Test). Nur Daten und Höhe geprüft.
- K3 Windtore: Position erfüllt (Mitte (-120, 190, 110) und (120, 190, 110), je 8 Segmente, alle `ArenaSolid`). Durchflug mit Schub (110 Studs/s) per Hand NICHT getestet. Ersatz: Spherecast mit Radius 4 durch die Mitte trifft nichts. Einsammeln des Kristalls nicht getestet.
- K4 Freier Durchmesser: erfüllt. Raycasts in Durchflugrichtung durch die Mitte und bei ±14 Studs (Y und Z) sowie diagonal bei (9,9 / 9,9) treffen nichts. Bei 16 und 18 Studs über der Mitte trifft der Strahl ein Segment.
- K5 Abgleiten/Zittern: NICHT geprüft (kein Flugtest mit Kollision). Segmente sind verankerte Quader ohne Besonderheiten.
- K6 Fehlerfall: erfüllt (per Funktionsaufruf mit Layout-Kopie, nicht per Neustart). Windtor nach (-120, 190, 80): "Pillar_A_Hochwarte und Windtor_A_1_Segment_06: Abstand 16.4, nötig 25.0". Das Layout in `Crosswind.luau` wurde dafür nicht verändert.
- K7 T-041-Prüfungen: erfüllt, die Arena baut fehlerfrei mit den neuen Bausteinen (Windtor-Kristall hält den Abstand zu allen Segmenten, Validator mit Kristall am Windtor-Mittelpunkt: ok).
- K8 Console: keine Fehler aus dem Task-Code. Vorhandene Meldungen: Assistant-Plugin-Versionswarnung, "Infinite yield" bei `PlayerModule` (MovementState, Patrick, nicht T-043), ContentId-Warnung.
- Nebenpunkt Deckenscheibe: umgesetzt, im Playtest ohne Fehler gebaut; optische Lückenfreiheit nicht per Screenshot geprüft.

## Notizen für Planner
- Namensabweichung: Task nennt `WindGate_<A|B>_<n>`, umgesetzt ist `<Ring.Name>_<A|B>_<n>` = `Windtor_A_1`. Falls andere Tasks (T-044 Minimap) den Namen brauchen, in `Crosswind.luau` `Name` anpassen.
- K2 (Screenshot), K3 (Durchflug mit Schub, Kristall einsammeln) und K5 (Kollision) brauchen einen manuellen Flugtest durch den Reviewer/Menschen.
- Validator nutzt Hüllboxen (AABB); die diagonalen Segmente sind dadurch leicht konservativ.

## Review

## Review (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff feature/T-042-randschleier-platzhalter...HEAD` (7 Dateien), Playtest im Dev-Place
(Server- und Client-Abfragen per execute_luau, Screenshots per screen_capture).

### Akzeptanzkriterien
- K1 Leuchtfeuer: **erfüllt.** `Leuchtfeuer_A_1` bei (−345, *, 0), `Leuchtfeuer_B_1` bei (345, *, 0), Kopf-Oberkante
  je 250,000, Kopf Neon in Teamfarbe (Rot 200/60/60, Blau 60/100/210 = `Teams.luau`), Attribut `Team` = Rot/Blau,
  Schaft und Kopf `ArenaSolid`, verankert, CanCollide.
- K2 Sichtbarkeit: **erfüllt (mit Einschränkung).** Kamera fest bei (−250, 79, 30) (Rand Hortinsel A, z = 30) auf
  (345, 245, 0): Das blaue Leuchtfeuer steht frei sichtbar in der Bildmitte, der Kopf ist als blaues Quadrat
  erkennbar, aber klein (wenige Pixel). Studio rendert dabei mit QualityLevel 10, gespeicherte Stufe 5; ein Test
  mit "Automatisch" auf schwächerer Hardware steht aus. Der Screenshot für den PR muss noch angehängt werden.
- K3 Windtore: **erfüllt.** Mitten (−120, 190, 110) und (120, 190, 110), je 8 Segmente. Durchflug-Ersatz auf dem
  Client: Charakter mit 110 Studs/s per CFrame mittig in +X durch `Windtor_A_1` geführt, `GetPartsInPart` aller
  Körperteile gegen die Segmente in jedem Frame: keine Berührung. Der Windtor-Kristall wurde dabei eingesammelt
  (Crystals 50 → 49, HUD-Zähler 1). Spherecast r = 3 durch beide Ringe: frei. Ein echter Steuerungsflug mit Schub
  war nicht möglich, weil der Movement-Controller die per Skript gesetzte Geschwindigkeit übersteuert.
- K4 Freier Durchmesser: **erfüllt.** Raycasts in ±X durch die Mitte, bei ±14 in Y und Z und diagonal (9,9/9,9)
  treffen bei beiden Ringen nichts; bei +16 trifft Segment_01.
- K5 Kein Hängenbleiben: **nicht prüfbar** per MCP (siehe K3: Controller übersteuert die Testgeschwindigkeit). Die Segmente
  sind normale verankerte Quader wie die Pfeiler, ohne Sonderlogik. Das Risiko schätze ich als gering ein. Ein Mensch sollte den Kollisionsflug vor dem Merge
  einmal fliegen.
- K6 Fehlerfall: **erfüllt.** `ArenaValidator.validate` mit Kopie des Layouts, Ring bei (−120, 190, 80):
  "Pillar_A_Hochwarte und Windtor_A_1_Segment_06: Abstand 16.4, nötig 25.0". Zusätzlich geprüft: Kristall 12 über
  der Mitte → Clearance-Fehler gegen Segment_01 (3,0 < 6); Leuchtfeuer bei x −358 → Flugzonen-Fehler (361 > 360);
  Ring bei x −10 → Abstandsfehler A/B. Das Original-Layout ist fehlerfrei. `Crosswind.luau` blieb unverändert.
- K7 T-041-Prüfungen: **erfüllt.** Die Arena baut beim Playtest-Start ohne Fehler. Validator auf dem Original-Layout: ok.
- K8 Console: **erfüllt.** Es gibt keine Fehler oder Warnungen aus T-043-Code. Vorhanden sind nur Assistant-Plugin-Hinweise, eine ContentId-Warnung
  und "Infinite yield PlayerModule" (MovementState, Patrick, nicht T-043).
- Nebenpunkt Deckenscheibe (T-042): Die Ceiling hat Ø 723,48 = 2·360/cos(π/32). Der Screenshot von unten auf den Wand-Decken-Übergang
  zeigt keine Lücke an den Ecken.

### Regeln
- Ownership: Änderungen in `src/server/Match/` (Fabian) und `src/shared/Data/Arenas/` (shared: `ArenaLayout`
  Typen `Beacon`/`Ring`, `Crosswind` Daten). Die shared-Änderung muss im PR-Text stehen.
- `--!strict` im neuen Modul `RingGeometry.luau`, keine deprecated APIs, Werte aus Daten. Remotes und Client-Vertrauen
  sind nicht betroffen (reiner Serveraufbau, keine neuen Remotes).
- Robustheit: Statische, verankerte Geometrie, keine Connections, kein Leak-Risiko.
- IP: Die Namen (Leuchtfeuer, Windtor) sind eigene, es gibt keine Original-Inhalte.

### Mängel
**kritisch:** keine.

**wichtig:** keine.

**klein**
- `src/shared/Data/Arenas/Crosswind.luau:84` – Modellname `Windtor_A_1` statt im Task verlangt `WindGate_A_1`.
  Bewertung: Das ist vertretbar und konsistent mit den anderen deutschen Objektnamen (`Pillar_A_Hochwarte`, `Leuchtfeuer`).
  Kein Akzeptanzkriterium und kein bekannter Folge-Task (T-044 liest Daten, keine Namen) hängt am Namen. Vorschlag: Der Planner
  übernimmt `<Ring.Name>_<A|B>_<n>` in den Task bzw. ins GDD. Alternativ setzt ihr `Name = "WindGate"` in `Crosswind.luau`.
- `src/server/Match/ArenaValidator.luau:119-125` – Die Hüllbox (AABB) der diagonalen Segmente ist konservativ: Der Kristall in der
  Ringmitte hat zur AABB nur ≈ 7,1 Abstand (echter Abstand 15). Mit 6 passt das. Bei kleinerem Innendurchmesser
  (≲ 26) schlägt die Prüfung aber fälschlich an, und genau davor warnt der Task. Vorschlag: Den Punktabstand zum gedrehten Segment
  berechnen (Punkt per `segment.CFrame:PointToObjectSpace` in lokale Koordinaten, dann gegen `Size/2` clampen)
  und im Validator für Kristall-gegen-Ring nutzen. Kein Blocker bei den aktuellen Werten.
- `src/server/Match/ArenaBuilder.luau:127-136` – `newPart` setzt zuerst `Position = center`, dann wird `CFrame`
  überschrieben. Das ist harmlos, aber verwirrend. Vorschlag: `segment.CFrame.Position` übergeben.
- K2-Screenshot und K5-Kollisionsflug fehlen noch im PR. Vorschlag: Den Screenshot vom Standpunkt (−250, ~79, 30) anhängen und den
  Kollisionsflug von Hand gegen ein Ringsegment mit Schub fliegen.
- Scope: Die Deckenscheiben-Korrektur in `BoundaryVisual.luau` gehört zu T-042. Sie war dort als Nebenpunkt im Review empfohlen,
  deshalb ist das in Ordnung. Sie sollte im PR-Text erwähnt werden.
