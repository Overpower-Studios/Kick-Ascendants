# T-052: Orientierung im Labyrinth (Torzeichen, Ringtöne, Kernfeuer)

- **Status:** in-arbeit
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
- [x] Jedes der 18 Tore hat Torzeichen auf beiden Gangseiten; Farbe und Streifenzahl stimmen (Prüfskript zählt pro
      Tor Streifen und vergleicht Farbe mit der Hälfte; Mitteltore weiss).
- [ ] Sichtbarkeit: Von 6 festen Testpunkten (je Gang einer auf Bodenhöhe + 10, Blick entlang des Gangs) ist
      mindestens ein Torzeichen auf ≤ 150 Studs zu sehen und Farbe sowie Streifenzahl sind auf dem Screenshot
      erkennbar (1080p und Phone-Emulator).
- [ ] Das Kernfeuer ist sichtbar: durch das Kerntor aus der Hortkammer, vom Spawn-Balkon durch Heimtor und
      Fensterflucht, und von jedem Punkt im Kern (Screenshots).
- [x] Marker stören nichts: Kamera zieht an Torzeichen nicht heran (Spherecast ignoriert sie), Kristalle in der Nähe
      bleiben einsammelbar, `ArenaValidator` meldet nichts.
- [ ] Ringtöne: Die vier Ringe sind auf einem Screenshot aus dem Kern (Blick durch Kerntor/Kammertor) unterscheidbar
      hell.
- [x] Client-FPS ≥ 98 % des Werts ohne Marker (Schalter `Markers.Enabled`).
- [x] Keine Errors/Warnings in der Console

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
**Geänderte Dateien**
- `src/server/Match/ArenaMarkers.luau` (neu): baut Torzeichen, Fenster-/Riegelstreifen und Kernfeuer aus `Layout.Markers`.
- `src/server/Match/ArenaBuilder.luau`: ein `require` und ein Aufruf `ArenaMarkers.build(ActiveArena, arena)`.
- `src/shared/Data/Arenas/ArenaLayout.luau` (shared): neue Typen `Markers`, `CoreFire`, optionales Feld `Markers`.
- `src/shared/Data/Arenas/Ringwall.luau` (shared): Feld `Markers` (alle Masse); Ringtöne neu abgestuft (65 / 105 / 150 / 200).
- Kreuzwind und Testarena haben kein `Markers`: `ArenaMarkers.build` liefert dort `nil`, nichts ändert sich.

**Umsetzung**
- Streifen liegen parallel zu den echten Wandsegmenten (gleiche Segmentberechnung wie ArenaBuilder, `planRingArcs` und
  `arcSegments`), 0,5 Studs vor der Fläche. Erster Versuch mit Kreisradien schwebte bzw. steckte an Segmentenden
  (Wandsegmente sind flach); darum die Anbindung an die Segmente.
- Tore: pro Kante, pro Wandfläche (Innen/Aussen) 1/2/3 senkrechte Streifen (Innen-/Mittel-/Aussenring). Fenster: je ein
  waagrechter Streifen über und unter der Öffnung, beide Flächen. Riegel-Durchlässe: je ein Streifen über/unter, beide
  Seiten; der untere entfällt, wenn der Durchlass am Boden beginnt (Kammerriegel Tieftor).
- Farben: Team A / Team B aus `Teams.luau`, Mitteltore (Fronttore) und alle Teile auf der Mittelebene neutral weiss.
- Kernfeuer: Zylinder Ø 6, Y 234 bis 1000, Neon, Transparenz 0,3.
- Alle Teile: `CanCollide/CanQuery/CanTouch/CastShadow` false, kein Tag `ArenaSolid`, Ordner `Workspace.Arena.Markers`.

**Tore in den Daten:** 10 Tore in Hälfte A (8 gespiegelt = 16, 2 Mitteltore einmal) = 18 Tore, passt zum Task. Ausserdem
6 Fenster und 4 Riegel-Durchlässe (je gespiegelt).

**Getestet** (Playtest, Active lokal auf Ringwall, 1 Spieler, Studio-Viewport; Kamera per Scriptable-Camera auf Testpunkte
gesetzt, Active danach zurückgesetzt):
- Prüfskript (Server): pro Tor und Hälfte 4 Streifengruppen (2 Kanten x 2 Flächen) mit Soll-Anzahl und Soll-Farbe; 18/18
  Tore ohne Fehler; 216 Streifen + Kernfeuer; alle ohne Kollision/Query/Touch/Schatten/Tag.
- Geometrie: `GetPartsInPart` gegen alle festen Teile (Wände, Riegel, Heimbrücken, Frontkanzeln): 0 Überschneidungen;
  Raycast hinter jedem Streifen trifft Wand: 0 schwebende Streifen.
- Spherecast (wie Kamera, Exclude Charakter) durch 144 Streifen der Aussenring-Tore: 0 Treffer auf Marker.
- Kristall am Fenster (Fensterkristall, neben Fensterstreifen) eingesammelt (StatCollected 0 -> 1).
- FPS: Client auf 60 FPS gedeckelt (an und aus identisch 60,0, max Frame 19 ms). Zusätzlich Renderzeit, 3 Ansichten x 3
  Wiederholungen, Marker an/aus (Marker-Ordner clientseitig ab-/angehängt): GPU 1,91 ms (an) vs 1,82 ms (aus), Render-CPU
  4,21 vs 4,16 ms, Unterschied im Rauschen (bis 0,1 ms).
- Phone-Emulator iPhone 16 (Landscape), danach `StopSimulationAsync`, Gerät wieder `default`. Die Orientierung der Handys
  ist eine gemeinsame Einstellung und wurde vor dem Test nicht ausgelesen (kein Handy aktiv); Wert jetzt LandscapeLeft.
- `Markers.Enabled = false` und `Markers = nil`: `ArenaMarkers.build` baut nichts.

**Ergebnis pro Kriterium**
- Jedes der 18 Tore hat Zeichen auf beiden Gangseiten, Farbe/Anzahl stimmen: **bestanden** (Prüfskript, 18/18).
- Sichtbarkeit von 6 Testpunkten: **teilweise**. Per Skript (Sichtlinie, <= 150 Studs, im Bild) ist an allen 6 Punkten
  (Innen-, Mittel-, Aussengang je Hälfte A und B) mindestens ein Torzeichen sichtbar (nächstes 51 bis 125 Studs). Farbe auf
  Screenshots (1080p) erkennbar. Streifenzahl 1080p erkennbar im Innen- und Mittelgang nahe am Tor (2 bzw. 3 Streifen
  erkennbar); im Aussengang und bei 100+ Studs verschmelzen die Streifen beim flachen Blick entlang der Wand. Auf dem Phone
  (iPhone 16, 611x281 Capture) ist die Farbe erkennbar, die Streifenzahl nicht sicher. Siehe Notizen.
- Kernfeuer sichtbar: **bestanden mit Einschränkung**. Vom Spawn-Balkon durch Heimtor und Fensterflucht: Screenshot, Feuer
  als weisse Säule zu sehen. Aus der Hortkammer: vom Boden gibt es keine Sichtlinie (Mauern), im Flug auf Fensterhöhe
  (Y 215) schon (Sichtlinie per Raycast; der Task nennt das Kerntor, dort gibt es keine Sichtlinie auf Bodenhöhe). Aus dem
  Kern: von 1152 Punkten (r 26 bis 115, Y 105 bis 300) hat jeder Sicht auf die Säule; direkt unter der Kernplattform
  (r < ca. 24) nicht. Screenshot aus dem Kern: Feuer auf Bildern sichtbar.
- Marker stören nichts: **bestanden** (Spherecast 0 Treffer, Kristall einsammelbar, ArenaValidator ohne Meldung, 203
  feste Teile unverändert; Drops/Minimap nutzen Tags bzw. Layoutdaten und ignorieren Marker).
- Ringtöne unterscheidbar: **teilweise**. Im Screenshot aus dem Kern (durch Seitentor) sind Innenring (dunkel), Mittelring
  und Aussenring unterscheidbar, alle vier Töne waren nicht in einem Bild. Die erste Abstufung (85/105/130/155) war im
  Spiel kaum zu unterscheiden, darum 65/105/150/200.
- Client-FPS >= 98 %: **bestanden** (60/60 wegen Cap; Renderzeit mit Markern +0,05 ms CPU, +0,09 ms GPU).
- Keine Errors/Warnings: **bestanden** für diesen Task. Vorhanden und nicht von T-052: `ContentId ... failed` (3x) und
  `Infinite yield ... PlayerModule` (MovementState, Zeile 151); nicht gegen `main` verglichen.

**Nicht geprüft:** Spiel mit 2 Spielern (Farbe der Hälfte B nur über Skript und Screenshots des gespiegelten Punkts, keine
zweite Client-Sicht); alle 6 Testpunkte als einzelne 1080p-Screenshots (gesehen: P1, P5/P6 in Hälfte B und Nahansichten;
übrige per Skript); Phone-Emulator in Portrait.


## Notizen für Planner
- Streifenzahl ist beim Blick entlang des Gangs (flach auf die Wand) bei 100+ Studs und auf dem Phone schlecht lesbar.
  Mögliche Folge (Entscheidung Planner/M5): breitere Streifen oder Zeichen auf der Laibung (Stirnfläche des Tors) mit A-013.
- Die erste Hortkammer-Sicht auf das Kernfeuer geht nur im Flug auf Fensterhöhe; der Task-Text "durch das Kerntor aus der
  Hortkammer" passt nicht zur Geometrie (Mittelring-Mauer bis Y 200).
- Ringtöne sind bei der Spielbeleuchtung nur gering unterscheidbar; finale Werte hängen an M5/M19/M21.
- Direkt unter der Kernplattform (r < ca. 24, Y < 230) ist die Lichtsäule verdeckt.


## Review (2026-12-17)
Urteil: ÄNDERUNGEN NÖTIG

Nur ein Muss: zwei Zahlen in `Ringwall.luau`. Der Code selbst ist in Ordnung.

### Akzeptanzkriterien
- **18 Tore, Farbe und Anzahl:** erfüllt. Eigenes Prüfskript nach Lage statt nach Namen: 18/18 Tore, je 4 Gruppen, Y 105 bis 250,
  Farbe nach Hälfte, Mitteltore weiss.
- **Sichtbarkeit:** nicht erfüllt. Im Aussengang sehen die 3 Streifen bei rund 125 Studs wie **ein** Streifen aus (1080p, beide
  Hälften). Das ist nicht nur undeutlich, sondern falsch: 1 Streifen heisst Innenring. Innen- und Mittelgang sind lesbar.
  Kein Widerspruch im Task: Mit anderen Werten geht es, siehe Muss-Mangel.
- **Kernfeuer:** erfüllt. Vom Spawn-Balkon sichtbar. Aus der Hortkammer auch am Boden: Screenshot aus (−262, 110, 0), Blick durch
  Fensterflucht und Kerntor. Die gemeldete fehlende Sichtlinie ist ein Messfehler, denn der Raycast trifft den unsichtbaren
  Deckel. Näher am Mittelring (x −240) geht es erst weiter oben (bei Y 110 nicht, bei Y 150 ja). Im Kern überall, ausser direkt
  unter der Plattform (r ≤ 22, unter Y 230). Das ist Geometrie und in Ordnung.
- **Marker stören nichts:** erfüllt. Spherecast durch 144 Torstreifen ohne Treffer, Validator ohne Meldung. Kristall nicht selbst
  eingesammelt.
- **Ringtöne:** erfüllt. Alle vier auf einem Bild aus dem Kern: Kamera (−95, 220, 0), Blick nach −X durch Kerntor und
  Fensterflucht. Der Aussenring ist nur als schmaler Streifen zu sehen. Die Werte 65/105/150/200 passen.
- **FPS:** 60/60 mit und ohne Marker, aber durch den 60er-Deckel wenig aussagekräftig. Renderzeit nicht selbst messbar (Werte 0).
- **Console:** erfüllt. Nur die bekannten Meldungen (ContentId, PlayerModule).

### Versuch mit anderen Streifenwerten (nur im Playtest)
Anteil der Positionen im Gang, an denen ein Torzeichen lesbar bzw. sichtbar, aber nicht lesbar ist (berechnet für 1080p, Y 110,
beide Blickrichtungen; Rest: kein Zeichen im Blick):

| Breite / Abstand | Innengang | Mittelgang | Aussengang |
|---|---|---|---|
| 1 / 1,5 (jetzt) | 67 % / 1 % | 47 % / 37 % | 11 % / 31 % |
| 2 / 4 | 68 % / 1 % | 72 % / 13 % | 23 % / 22 % |
| 2 / 5 | 68 % / 2 % | 74 % / 12 % | 26 % / 19 % |
| 2 / 6 (Dicke 0,1) | 68 % / 2 % | 76 % / 10 % | 29 % / 17 % |

Screenshots: Mit 2 / 4 und 2 / 5 sind im Aussengang bei rund 125 Studs drei Streifen zu sehen (1080p). iPhone 16 mit 2 / 5: bei 87
Studs klar, bei 125 Studs nur knapp; mit 2 / 7 auch dort getrennt. Bei 2/5 bis 2/8 und 3/8 steckt kein Streifen in Wand, Riegel,
Kanzel oder Brücke, keiner ragt über die Wandkante, kein Segment ist zu kurz. Vorstand: nicht variiert. Er verschiebt die Streifen
nur von der Wand weg und trennt sie beim flachen Blick nicht.

### Zusätzlich geprüft
- Spiegelung, Fenster- und Durchlass-Streifen: keine Überschneidung, keiner schwebt, Abstand zur Wand 0,52 bis 0,60.
- Neubau der Arena: ein Ordner `Markers`, 217 Teile, keine doppelten Namen. Feste Teile unverändert.
- `Enabled = false`, kein `Markers`, Kreuzwind, Testarena: nichts gebaut, kein Fehler.
- Alle 217 Teile ohne Kollision, Query, Touch, Schatten und Tag.

### Mängel
**Muss (wichtig):**
- `src/shared/Data/Arenas/Ringwall.luau:252-253`: `StripeWidth = 2`, `StripeSpacing = 5` setzen (statt 1 / 1,5). Danach die 6
  Testpunkte auf 1080p und iPhone 16 zeigen, im Aussengang auf dem Handy höchstens etwa 90 Studs vom Tor. Startwerte-Tabelle und
  Umfang in dieser Task-Datei nachziehen.

**Kann:**
- `src/server/Match/ArenaBuilder.luau:283-294` (aus T-046, nicht dieser Task): Der Deckel gilt laut Kommentar als nicht abfragbar.
  Raycasts treffen ihn trotzdem, weil `CanQuery = false` nur bei `CanCollide = false` wirkt. Kommentar berichtigen. Wer Raycasts
  nutzt (Kamera, Haken, Lock-on), muss ihn selbst ausschliessen.
- Für den Planner: Im Aussengang bleibt rund ein Fünftel der Positionen unlesbar, weil man fast parallel zur Wand schaut. Zusätzliche
  Streifen auf der Stirnfläche der Öffnung (A-013) brächten laut Rechnung 35 % lesbar / 12 % unlesbar. Durch die Fensterflucht sieht
  man bei weiterem Abstand nicht immer alle 3 Streifen des Heimtors.

### Regeln
Keine Remotes oder Connections, `--!strict`, Werte in `Data/`, kein zusätzlicher Umfang, keine Original-Namen. `src/shared/`
(`ArenaLayout`, `Ringwall`) im PR erwähnen.

### Handtest vor dem Merge
- Auf einem echten Handy durch alle drei Gänge fliegen: Streifenzahl im Flug erkennbar?
- Zwei Spieler, je Team einer: stimmen die Farben aus beiden Sichten?
- Stört das Leuchten der breiteren Streifen beim Kämpfen oder Sammeln?
