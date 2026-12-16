# T-042: Sichtbarer Randschleier (Platzhalter)

- **Status:** freigegeben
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
**Geänderte Dateien**
- `src/server/Match/BoundaryVisual.luau` (neu): baut Wand (32 Segmente, Vieleck) und Decke unter `Arena.Boundary`
- `src/server/Match/ArenaBuilder.luau`: ruft `BoundaryVisual.build` vor `arena.Parent = Workspace` auf
- `src/shared/Data/Arenas/ArenaLayout.luau` (shared): Typ `BoundaryVisual`, optionales Feld im Layout
- `src/shared/Data/Arenas/Crosswind.luau` (shared): Abschnitt `BoundaryVisual` (zusätzlich Thickness = 1,
  SegmentOverlap = 1 als Daten). TestArena setzt das Feld nicht, dort wird nichts gebaut.

**Entscheidung Material:** `SmoothPlastic` (kein ForceField): Transparenz und Farbe exakt steuerbar, keine animierte
Textur. Kein Screenshot erstellt (siehe unten).

**Test** (Playtest per Studio-MCP, Server-Skript):
- [x] 32 Wandsegmente + 1 Decke unter `Workspace.Arena.Boundary`.
- [x] Innenfläche aller Segmente bei horizontal 359,99 bis 360,00 Studs von (0, z 0); Decke bei Y 260, Durchmesser 720.
- [ ] Sichtprüfung der Fugen aus 20 Studs: nicht geprüft (kein Kamerazugriff). Rechnerisch geschlossen: Segmentbreite
      71,9 = 2·360·tan(π/32) + 1.
- [ ] `ArenaConfig.Radius` auf 380: nicht geprüft. Die Änderung an Patricks Datei hat der Auto-Mode-Check
      blockiert, ich habe sie nicht anders umgangen. Der Builder liest nur `ArenaConfig.Radius − SoftZoneWidth`.
- [ ] Durchfliegen/Kamera: nicht im Flug geprüft. Alle Teile haben `CanCollide/CanQuery/CanTouch = false`, es gibt
      keinen Code, der den Schleier liest.
- [x] Raycast von (0,150,0) nach +X (500 Studs): `nil`. Alle Teile `CanQuery = false`, kein Tag (0 getaggt).
- [ ] Sichtbarkeit hinter dem Spawn / Screenshot: nicht geprüft.
- [ ] FPS-Vergleich: nicht gemessen.
- [x] `Enabled = false` (testweise, danach zurückgesetzt): `Arena` vorhanden, kein `Boundary`.
- [x] Console: keine neuen Errors/Warnings (nur bekannte: Assistant-Plugin, ContentId 203785492, PlayerModule-Yield).

## Notizen für Planner
- Nicht geprüfte Kriterien (Radius 380, Fugen/Screenshot, Flug/Kamera, FPS) brauchen einen Menschen oder den Reviewer
  mit Spielersteuerung.

## Review (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff feature/T-041-arena-layout-pruefung...HEAD` (4 Code-Dateien), Playtest im Studio per MCP
(Server- und Client-Skripte, Screenshots über eine temporäre Kamera-Bindung im Client, danach entfernt).
Kein Code und keine Daten geändert, auch nicht `ArenaConfig`.

### Akzeptanzkriterien
- [x] **32 Segmente + 1 Decke:** erfüllt. Im Playtest liegen unter `Workspace.Arena.Boundary` `Wall_01` bis `Wall_32` und `Ceiling`.
- [x] **Innenfläche 360 ± 1, Decke Y 260 ± 1:** erfüllt. Ich habe die Innenfläche aller 32 Segmente mit
  Position + LookVector · Dicke/2 berechnet: 360,000 bis 360,000. Die Decke liegt bei Y 260,00 und hat 720 Durchmesser.
  Die Wand reicht von Y 20 (SafetyFloor) bis 260.
- [x] **Keine Lücke aus 20 Studs:** erfüllt. Ein Skript prüft alle 32 Fugen: Die inneren Kanten liegen jeweils im
  Nachbarsegment (Überlappung 0,5 je Seite). Ich habe die Fuge `Wall_16`/`Wall_17` aus 20 Studs angesehen: keine
  durchsichtige Lücke. Wo zwei Segmente überlappen, sieht man einen schmalen, etwas dichteren Streifen (siehe Mängel,
  klein). Alle Fugen sind baugleich, deshalb gilt die Prüfung für alle Stellen.
- [x] **Radius 380 → 340 ohne Builder-Änderung:** erfüllt, nur zur Laufzeit geprüft. Im Play-Modus habe ich temporäre
  Kopien von `ArenaConfig` (Radius 380) und `BoundaryVisual` angelegt, die die Kopie lesen. Das Ergebnis: 32 Segmente,
  Innenfläche 340,000, Decke Y 260 mit 680 Durchmesser. Danach habe ich die Kopien gelöscht und den Playtest beendet.
  Die Datei `ArenaConfig.luau` blieb unverändert. Im Code steht keine Position, er liest nur `Radius − SoftZoneWidth`
  und `MaxHeight − SoftZoneWidth`.
- [x] **Durchfliegen / Kamera:** erfüllt, mit Einschränkung. Ich habe die Figur im Client in 0,5-Stud-Schritten mit
  15 Studs/s von x −345 bis −374 durch die Wand bewegt und dabei jeden Frame den Abstand Kamera–HRP gemessen: 14,51 bis
  14,74, die Kamera springt also nicht vor. Kollision ist ausgeschlossen, weil `CanCollide`, `CanQuery` und `CanTouch`
  false sind. Echter Schubflug mit Eingabe war per MCP nicht möglich.
- [x] **Raycast trifft den Schleier nicht:** erfüllt. Der Strahl von (0,150,0) nach +X (500) ergibt `nil`. 16 Strahlen
  ringsum von r 200 nach aussen und 16 Strahlen nach oben durch die Decke treffen kein Teil unter `Boundary`.
- [x] **Sichtbar hinter dem Spawn, verdeckt nichts:** erfüllt. Auf dem Screenshot von der Hortinsel nach −X sieht man
  den Schleier als blassen Dunst mit Segmentkanten, und der rote Spawn davor bleibt voll sichtbar. Die Teile sind
  transparent (0,85) und werfen keinen Schatten. Den Screenshot muss der Implementer noch in den PR legen.
- [~] **FPS höchstens −5 %:** nur teilweise prüfbar. Bei gleicher Kamera habe ich die RenderStepped-Rate gemessen:
  an 60,0, aus 60,0, wieder an 60,0. Studio begrenzt auf 60 FPS, ein Abfall unterhalb der Grenze wäre so nicht
  sichtbar. Bei 33 einfachen Teilen ist kein Problem zu erwarten.
- [x] **`Enabled = false` → kein `Boundary`:** erfüllt laut Code und Implementer-Test. Bei
  `not visual or not visual.Enabled` gibt `build` zurück, bevor ein Ordner entsteht. TestArena setzt das Feld nicht.
- [x] **Keine Errors/Warnings:** erfüllt. Es gibt nur die bekannten Meldungen (Assistant-Plugin, ContentId 203785492,
  PlayerModule-Yield in Movement).

### Regeln (CLAUDE.md)
- Ownership: Der Task ändert nur `src/server/Match/` (Fabian) und `src/shared/Data/Arenas/` (gemeinsam). Das muss im
  PR-Text stehen. `ArenaConfig` wird nur gelesen. In Ordnung.
- `--!strict` ist gesetzt, Services kommen über `GetService`, es gibt keine deprecated APIs, keine Connections und
  keine Remotes. Damit gibt es keine Angriffsfläche und keine Leaks.
- Magic Numbers: `MIN_SEGMENTS = 3` und `CYLINDER_UPRIGHT` sind benannte technische Konstanten. Lage und Optik kommen
  aus Daten. In Ordnung.
- Scope: `Thickness` und `SegmentOverlap` sind als Daten neu hinzugekommen. Das ist sinnvoll, weil es keine Magic
  Numbers gibt, und der Task verlangt Dicke 1. Darüber hinaus wurde nichts gebaut.
- IP: keine Namen oder Inhalte des Originals.

### Mängel (nach Schwere: kritisch / wichtig / klein)
- **Kritisch:** keine.
- **Wichtig:** keine.
- **Klein:** `src/server/Match/BoundaryVisual.luau:69-72`: Die Deckenscheibe hat den Durchmesser 2 · Innenradius.
  Damit berührt sie die Wand nur in der Mitte jedes Segments. An den 32 Ecken des Vielecks (Radius 360 / cos(π/32)
  ≈ 361,8) bleibt oben eine Lücke von bis zu ca. 1,8 Studs. Der Task gibt diesen Durchmesser so vor, für den
  Platzhalter ist das unkritisch. Für A-010 sollte man den Durchmesser über die Ecken rechnen (2 · r / cos(π/n)) oder
  die Decke als Vieleck bauen.
- **Klein:** `src/server/Match/BoundaryVisual.luau:47`: Wo zwei Segmente sich überlappen, liegen zwei Schichten mit
  0,85 Transparenz übereinander. Dadurch sieht man an jeder Fuge einen etwas dichteren senkrechten Streifen. Das ist
  keine Lücke und für den Platzhalter in Ordnung. Für die finale Optik (A-010) wären Überlappung 0 plus geringe Dicke
  denkbar oder ein einzelnes Mesh bzw. ein Zylinder-Union.
- **Klein:** In den PR gehören noch der Screenshot und die Begründung für das Material. Die Begründung
  (`SmoothPlastic`) steht bisher nur in der Task-Datei.
