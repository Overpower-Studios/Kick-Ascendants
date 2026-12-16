# T-042: Sichtbarer Randschleier (Platzhalter)

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-042-randschleier-platzhalter
- **Abhängig von:** T-040 (Ordnerstruktur `Workspace.Arena`, Layout-Daten). Unabhängig von T-011. Der Schleier
  zeigt die Werte aus `ArenaConfig`, egal ob der Rückdruck schon umgesetzt ist.
- **GDD-Abschnitt:** docs/design/GDD.md#sichtbare-randzone-randschleier

## Ziel
Der Spieler sieht, wo die Randzone beginnt: Ein blasser Schleier markiert seitlich und oben den Bereich, in dem der
sanfte Rückdruck einsetzt. Der Rückdruck kommt dadurch nicht mehr überraschend. Der Schleier hat keinen Einfluss
auf Flug, Kamera, Kampf oder Einsammeln.

## Umfang
- Neuer Builder-Teil (in `ArenaBuilder` oder `src/server/Match/BoundaryVisual.luau`), aufgerufen beim Bauen der Karte:
  - **Wand:** `BoundaryVisual.Segments` senkrechte, dünne Parts (Dicke 1) auf einem regelmässigen Vieleck mit dem
    Innenradius `ArenaConfig.Radius − ArenaConfig.SoftZoneWidth` um `ArenaConfig.Center` (X/Z). Die Segmentbreite
    wird so berechnet, dass die Fugen geschlossen sind (2 · r · tan(π / n), leicht überlappend). Höhe: von
    `SafetyFloor.Y` (bzw. `Bounds.Min.Y`, wenn kein Sicherheitsboden aktiv ist) bis
    `ArenaConfig.MaxHeight − SoftZoneWidth`.
  - **Decke:** eine flache Zylinderscheibe (Durchmesser 2 · (Radius − SoftZoneWidth)) bei
    `MaxHeight − SoftZoneWidth`, wenn `BoundaryVisual.ShowCeiling`.
  - Eigenschaften aller Teile: `Anchored`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`,
    `CastShadow = false`, Material `ForceField` oder `SmoothPlastic` (Entscheidung des Implementers, im PR mit
    Screenshot begründen), Farbe und Transparenz aus Daten.
  - Ordner `Workspace.Arena.Boundary`, **kein** Tag `ArenaSolid`.
- Alle Zahlen kommen aus `ArenaConfig` (nur lesen) und `Crosswind.BoundaryVisual`. Im Code stehen keine Positionen.
- Mit `BoundaryVisual.Enabled = false` wird nichts gebaut (für die Testarena: Standard aus, falls sie ihn nicht
  setzt).
- **Nicht** Teil dieses Tasks: Einblenden je nach Abstand (M11, später clientseitig), finale Optik (A-010),
  Rückdruck selbst (T-011, Patrick), Änderungen an `ArenaConfig`.

## Betroffene Dateien (geplant)
- `src/server/Match/ArenaBuilder.luau` bzw. `src/server/Match/BoundaryVisual.luau` (neu)
- `src/shared/Data/Arenas/Crosswind.luau` (Abschnitt `BoundaryVisual`, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Nach Playtest-Start enthält `Workspace.Arena.Boundary` 32 Wandsegmente und 1 Deckenscheibe.
- [ ] Die Innenfläche jedes Segments liegt horizontal 360 Studs (± 1) von (0, z 0) entfernt (Prüfskript über alle
      Segmente). Die Decke liegt bei Y 260 (± 1).
- [ ] Zwischen benachbarten Segmenten ist aus 20 Studs Entfernung keine Lücke zu sehen (Sichtprüfung an 3 Stellen).
- [ ] Ändert man testweise `ArenaConfig.Radius` auf 380, liegt der Schleier nach Neustart bei 340, ohne Änderung im
      Builder (danach zurücksetzen).
- [ ] Man fliegt ungehindert durch den Schleier, auch mit Schub. Die Kamera springt beim Durchqueren nicht nach vorn
      (sie weicht nicht aus).
- [ ] Ein Raycast von innen nach aussen durch den Schleier trifft ihn nicht
      (`workspace:Raycast(...)` in der Command Bar liefert `nil` oder ein Teil ausserhalb von `Boundary`).
- [ ] Von der eigenen Hortinsel aus ist der Schleier hinter dem eigenen Spawn sichtbar, verdeckt aber weder
      Spieler noch Kristalle davor (Screenshot in den PR).
- [ ] Client-FPS sinken durch den Schleier um höchstens 5 % (Stats-Overlay vorher/nachher, gleiche Kameraposition).
- [ ] Mit `BoundaryVisual.Enabled = false` gibt es keinen Ordner `Boundary`.
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. Playtest starten und zum Rand fliegen (z. B. vom Spawn weiter nach −X), dabei Overlay und Kamera beobachten.
2. Prüfskript (Command Bar, Server): für jedes Segment `Vector2.new(p.X, p.Z).Magnitude − p.Size.Z / 2` (bzw. je
   nach Ausrichtung) ausgeben.
3. Raycast-Test aus der Mitte nach aussen.
4. FPS: `Shift+F5` vorher (Schleier aus) und nachher (an) aus gleicher Position ablesen.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Crosswind.luau`, Abschnitt `BoundaryVisual`:
| Wert | Start | Quelle |
|---|---|---|
| `Enabled` | true | P |
| `Segments` | 32 | P |
| `Transparency` | 0,85 | P (M11) |
| `Color` | helles, leicht bläuliches Weiss (Platzhalter) | P (finale Farbe nach M5) |
| `ShowCeiling` | true | P |
| Lage | aus `ArenaConfig`: Radius − SoftZoneWidth = 360, MaxHeight − SoftZoneWidth = 260 | T-011 |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
