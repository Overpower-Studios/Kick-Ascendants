# T-041: Layout-Prüfung im ArenaBuilder

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-041-arena-layout-pruefung
- **Abhängig von:** T-040
- **GDD-Abschnitt:** docs/design/GDD.md#arena-erster-wurf

## Ziel
Fehler im Karten-Layout fallen sofort beim Serverstart mit einer klaren Meldung auf: Hindernisse zu eng, Fundorte
in Geometrie, Objekte im Rückdruck-Bereich oder auf der Mittelebene. Spätere Änderungen an „Kreuzwind“ und neue
Karten können so nicht still kaputtgehen. Zusätzlich werden die kleinen Review-Punkte aus T-016 (K1–K4) erledigt.

## Umfang
Neue Prüfungen in `ArenaBuilder` (bzw. ausgelagert in `src/server/Match/ArenaValidator.luau`). Sie laufen vor dem
Bauen. Bei einem Fehler: `error` mit Objektname und Messwert, die Karte wird nicht gebaut.
1. **Flug-Zone (T-016 K1, angepasst an T-011):**
   - Horizontal: Jede Bounds-Ecke und jedes feste Objekt (äusserste Kante) liegt höchstens
     `ArenaConfig.Radius − ArenaConfig.SoftZoneWidth` von `ArenaConfig.Center` (nur X/Z) entfernt.
   - Oben: `Bounds.Max.Y` und die Oberkante jedes Objekts ≤ `ArenaConfig.MaxHeight − SoftZoneWidth`.
   - **Unten wird nicht gegen `MinHeight + SoftZone` geprüft** (seit T-011 gibt es unten keinen Rückdruck). Geprüft
     wird nur: jedes Objekt liegt über `ArenaConfig.MinHeight`.
   - `ArenaConfig` wird nur gelesen.
2. **Symmetrie der Bounds:** Bei `MirrorPlane = "X"` gilt `Bounds.Min.X == −Bounds.Max.X` (bei "Z" entsprechend).
3. **Mittelebene mit Toleranz (T-016 K2):** Fundorte haben Abstand zur Ebene > `CrystalMarkerSize.X`. Inseln,
   Pfeiler und Ringe der gespiegelten Hälfte dürfen die Ebene nicht schneiden (Kante ≥ 0). Mittelstücke müssen
   genau auf der Ebene stehen (Mittelpunkt auf der Ebene, Toleranz 0,01).
4. **Mindestabstand Hindernisse:** Zwischen zwei festen Objekten (über beide Hälften und Mittelstücke hinweg)
   beträgt der Quader-Abstand (Achsen-ausgerichtete Bounding Boxes) mindestens `MinObstacleGap`. Ausgenommen sind
   Teile derselben Gruppe (Pfeiler + seine Plattform) und der Sicherheitsboden.
5. **Fundort-Freiraum:** Jeder Fundort hat mindestens `MinCrystalClearance` Abstand zur Bounding Box jedes festen
   Objekts.
6. **Typ `MirrorPlane` (T-016 K4):** Literal-Union `"X" | "Z"` im Typ `ArenaLayout`.
7. **Fundort-Namen (T-016 K3):** `CrystalSpawn_A_Row<r>_<i>` bzw. `CrystalSpawn_A_Single_<i>`, zusätzlich Attribut
   `Row` (Nummer, 0 bei Einzelnen). Prüfen, ob `CrystalField` oder andere Module die alten Namen nutzen (Suche nach
   `CrystalSpawn_`), und diese ggf. mit anpassen.
- Neue Datenwerte `MinObstacleGap`, `MinCrystalClearance` im Layout (je Karte), mit Fallback-Werten im gemeinsamen
  Typ. Die `TestArena` muss alle Prüfungen bestehen. Falls nicht: Werte für die Testarena in ihrer Datei lockern
  (nicht die Prüfung abschalten) und in der Umsetzung dokumentieren.
- **Nicht** Teil dieses Tasks: neue Bausteine (T-043), Änderungen am Layout von „Kreuzwind“ (ausser eine Prüfung deckt
  einen echten Fehler auf; dann Wert korrigieren und dokumentieren).

## Betroffene Dateien (geplant)
- `src/server/Match/ArenaBuilder.luau`
- `src/server/Match/ArenaValidator.luau` (neu, optional)
- `src/shared/Data/Arenas/Active.luau` bzw. Typdatei (Typ, shared)
- `src/shared/Data/Arenas/Crosswind.luau`, `TestArena.luau` (neue Werte, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Mit unverändertem „Kreuzwind“ und mit der Testarena startet der Playtest ohne Fehler, und die Karte ist
      gebaut.
- [ ] Jeder der folgenden absichtlichen Fehler in `Crosswind.luau` führt beim Start zu genau einer `error`-Meldung
      mit Objektname und Messwert, und `Workspace.Arena` wird nicht erzeugt (danach zurücksetzen):
  - [ ] Pfeiler Mitte nach (−60, z −45) verschoben (zu nah an Deckungsinsel Süd).
  - [ ] Ein Fundort der Tiefbahn auf Y 90 gesetzt (in bzw. zu nah an der Tiefbahn-Insel).
  - [ ] `Bounds.Max.X` auf 330 (asymmetrisch).
  - [ ] Leuchtfeuer bzw. ein Pfeiler bei x = −370 (ausserhalb Radius − Randzone). Falls T-043 noch nicht gemerged
        ist, mit einem Pfeiler testen.
  - [ ] Fundort bei x = −0,5 (zu nah an der Mittelebene).
  - [ ] Insel bei x = −5 mit Breite 20 (schneidet die Mittelebene).
  - [ ] Achsturm bei x = 3 (Mittelstück nicht auf der Ebene).
  - [ ] Höhenkristall auf Y 265 (über `MaxHeight − SoftZoneWidth`).
- [ ] `MirrorPlane = "Y"` erzeugt eine Typwarnung im Luau-Analyzer (Script Analysis bzw. `luau-lsp`).
- [ ] Im Explorer sind die Reihen an den Namen erkennbar (`…_Row1_1` … `…_Row4_5`, `…_Single_1` … `_3`), und jeder
      Fundort hat das Attribut `Row`.
- [ ] Einsammeln, Drops und Rückkehr an Fundorte funktionieren unverändert (eine Runde mit 5 eingesammelten, einem
      Tod und abgelaufenen Drops).
- [ ] Keine Errors/Warnings in der Console (ausser den absichtlich ausgelösten Prüf-Fehlern)

## Testanleitung
1. Playtest mit `Active = Crosswind`, danach mit `Active = TestArena`: Beide starten fehlerfrei.
2. Jeden Fehlerfall einzeln in `Crosswind.luau` eintragen, Rojo-Sync, Playtest starten, Console lesen, Playtest
   stoppen, Änderung per `git checkout` zurücksetzen.
3. Explorer: `Workspace.Arena.CrystalSpawns` aufklappen, Namen und Attribut prüfen.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Crosswind.luau`:
| Wert | Start | Quelle |
|---|---|---|
| `MinObstacleGap` | 25 Studs | P (GDD „Arena (erster Wurf)“) |
| `MinCrystalClearance` | 6 Studs | P (Einsammel-Radius 4 + 2) |
| Toleranz Mittelstück auf Ebene | 0,01 Studs | P |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
