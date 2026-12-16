# T-040: Graybox-Blockout der Arena „Kreuzwind“

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-040-arena-blockout-kreuzwind
- **Abhängig von:** – (baut auf T-016 ArenaBuilder und T-017 MatchService auf, beide gemerged)
- **GDD-Abschnitt:** docs/design/GDD.md#arena-erster-wurf

## Ziel
Ein Match der Kristallhatz läuft auf der ersten echten Karte „Kreuzwind“. Sie ist grösser als die Testarena, hat
drei Höhenschichten, Hindernisse, eine Hochwarte für den Sturz und einen Achsturm in der Mitte. Alles ist aus
Platzhalter-Parts gebaut und wird aus Daten erzeugt, finale Assets sind nicht nötig.

## Umfang
- **Teams auslagern:** `src/shared/Data/Teams.luau` (neu) mit `A`/`B` (Name, Color). Inhalt sind die bisherigen
  Platzhalter aus `TestArena.Teams` (Rot 200/60/60, Blau 60/100/210). `TestArena.Teams` verweist darauf
  (`Teams = require(...)`), damit die Testarena weiter funktioniert.
- **Aktive Karte:** `src/shared/Data/Arenas/Active.luau` (neu) gibt das aktive Layout zurück (Start: `Crosswind`).
  Ein gemeinsamer Typ `ArenaLayout` beschreibt alle Felder; `TestArena` und `Crosswind` erfüllen ihn. Neue Felder
  sind optional, damit `TestArena` unverändert bleibt.
- **Verbraucher umstellen** (nur die `require`-Zeile und der Name der lokalen Variable, sonst keine Logik):
  `src/server/Match/ArenaBuilder.luau`, `src/server/Match/MatchService.luau`,
  `src/server/Modes/CrystalMode/CrystalDrops.luau`, `src/client/UI/CrystalHud.luau`, `src/client/UI/Minimap.luau`.
- **Layout-Daten:** `src/shared/Data/Arenas/Crosswind.luau` (neu), nur Hälfte A. Alle Werte stehen im GDD,
  Abschnitt „Arena (erster Wurf)“ (Tabellen Lage, Fundorte, Hindernisse, Startwerte). Kurzfassung:
  - Bounds, Spawn (−300, 110, 0), `VaultOffset` (50, −34, 0), Hortinsel, Tiefbahn-Insel, 2 Deckungsinseln.
  - `Pillars`: Pfeiler Nord, Süd, Mitte, dazu der Hochwarte-Pfeiler mit `TopPlatformSize` 20 × 2 × 20.
  - `CenterPieces` (nicht gespiegelt): Achsturm Ø 20, Y 40–228, Plattform Ø 36 × 4.
  - Fundorte: Scheitelreihe 5, Hochbahn 6, Tiefbahn 6, Steilreihe 5 (Richtung (0,6; −0,8; 0)), Einzelne: Windtor-
    Kristall (−120, 190, 110), Deckungs-Kristall (−100, 148, −75), Höhenkristall (−60, 240, 0). Das Windtor selbst
    baut T-043, der Kristall liegt bis dahin frei in der Luft.
  - `SafetyFloor` { Enabled = true, Y = 20, Size = 820 × 2 × 820 }.
  - `Colors` { Geometry, Platform, SafetyFloor } (Blockout-Grautöne, Boden weiss). Ersetzt die Konstante
    `ISLAND_COLOR` im Builder (T-016 Review K5).
- **ArenaBuilder erweitern:**
  - Pfeiler als Zylinder-Part (`Shape = Cylinder`, senkrecht gedreht), Position = Fusspunkt-Mitte + Höhe aus Daten.
    Optional eine Plattform obenauf (Quader bzw. bei Mittelstücken eine flache Zylinderscheibe).
  - Mittelstücke einmal bauen, ohne Spiegelung.
  - Sicherheitsboden, wenn `SafetyFloor.Enabled`.
  - Alle festen Teile (Inseln, Pfeiler, Plattformen, Mittelstücke, Sicherheitsboden, Spawn-Plattformen) liegen in
    `Workspace.Arena.Geometry` und tragen den Tag `ArenaSolid`. Spawns bleiben **zusätzlich** in
    `Workspace.Arena.Spawns` mit Attribut `Team` auffindbar (MatchService sucht dort). Spawns also dort lassen und
    nur taggen, nicht verschieben.
  - Bestehende Prüfungen (25 Fundorte pro Hälfte, Hort-Abstand, Bounds, Mittelebene) gelten weiter. Neue
    Prüfungen kommen erst mit T-041.
- **Nicht** Teil dieses Tasks: Windtor und Leuchtfeuer (T-043), Randschleier (T-042), erweiterte Layout-Prüfung
  (T-041), Minimap-Umrisse (T-044), Abgrund ohne Sicherheitsboden (T-045), Licht/Himmel, finale Optik,
  Änderungen an `ArenaConfig` oder an Movement-Code.

## Betroffene Dateien (geplant)
- `src/shared/Data/Arenas/Crosswind.luau` (neu, shared)
- `src/shared/Data/Arenas/Active.luau` (neu, shared)
- `src/shared/Data/Teams.luau` (neu, shared)
- `src/shared/Data/Arenas/TestArena.luau` (Teams-Verweis, Typ, shared)
- `src/server/Match/ArenaBuilder.luau`
- `src/server/Match/MatchService.luau` (nur `require`)
- `src/server/Modes/CrystalMode/CrystalDrops.luau` (nur `require`)
- `src/client/UI/CrystalHud.luau`, `src/client/UI/Minimap.luau` (nur `require`)

Shared-Änderungen im PR-Text erwähnen (CLAUDE.md). `ArenaConfig.luau` wird nicht angefasst.

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Nach Playtest-Start existieren in `Workspace.Arena`: 2 Spawns (Attribut `Team`), 2 Horte (Tag `Vault`,
      Teamfarbe), 50 Parts mit Tag `CrystalSpawn` und der Ordner `Geometry`. In `Geometry` tragen den Tag
      `ArenaSolid` (Zählung per Command Bar): 8 Inseln (je Hälfte Hortinsel, Tiefbahn-Insel, 2 Deckungsinseln),
      8 Pfeiler (je Hälfte Nord, Süd, Mitte, Hochwarte) samt Hochwarte-Plattformen, der Achsturm mit Plattform,
      der Sicherheitsboden und die 2 Spawn-Plattformen.
- [ ] Spiegelung: Jedes Objekt der Hälfte A (Spawn, Hort, Fundort, Insel, Pfeiler) hat in Hälfte B ein Gegenstück
      bei (−x, y, z), Abweichung < 0,01 Studs (Prüfskript). Der Achsturm existiert genau einmal, bei x = 0.
- [ ] Spieler spawnen im Bodengang auf der Plattform ihres Teams (Y ≈ 110) und schauen zur Mitte. Hort zu Hort sind
      es 500 Studs (± 1), Spawn zu Spawn 600 Studs (± 1).
- [ ] Flugzeit: Von der eigenen Hortinsel geradeaus zur gegnerischen Hortinsel mit Grundtempo ohne Schub und ohne
      Sturz dauert der Flug 7–10 s (Stoppuhr oder Debug-Overlay). Den Achsturm umfliegt man dabei.
- [ ] Vom Spawn zum eigenen Hort ohne Flug: Von der Plattform laufen, aufgefangen werden, zum Hort segeln und auf
      der Hortinsel landen. Der Spieler steht nach unter 10 s in der Einlagerzone, und mit ≥ 1 getragenem Kristall
      erscheint der Einlager-Prompt.
- [ ] Hochwarte: Man kann auf der Plattform landen (Oberkante Y 226). Von dort erreicht man im Flug senkrecht nach
      unten (W, Kamera nach unten) vor Y 120 mindestens 95 Studs/s (Debug-Overlay).
- [ ] Alle 50 Kristalle sind einsammelbar. Je Hälfte werden alle 4 Reihen und 3 Einzelne einmal abgeflogen,
      der Zähler steigt dabei auf 25. Den Deckungs-Kristall kann man auch durch Landen auf der Insel einsammeln.
- [ ] Sicherheitsboden: Fällt man von einer Insel und hält S bis zum Boden, landet man auf Y ≈ 21 und kann
      laufen. Es gibt keinen Tod und keinen Endlosfall.
- [ ] Minimap zeigt bei Matchstart 50 Kristall-Marker und beide Horte innerhalb der neuen Bounds. Im
      Device-Emulator (Phone, quer) überdeckt sie kein HUD-Element.
- [ ] Kamera: Fliegt man eng (≈ 10 Studs) an einem Pfeiler vorbei, schaut die Kamera nie ins Innere eines Parts
      (Sichtprüfung). Falls doch: unter „Notizen für Planner“ als Hinweis für Patrick vermerken, nicht selbst ändern.
- [ ] Stellt man `Active.luau` auf `TestArena` um, startet das Match nach Neustart wieder auf der Testarena wie vor
      dem Task (gleiche Prüfwerte wie T-016).
- [ ] Ändert man eine Position in `Crosswind.luau`, ist sie nach Neustart übernommen. Der Builder enthält keine
      Positions- oder Farbwerte.
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. Rojo-Sync prüfen, Playtest „Play“ (1 Spieler) bzw. „Local Server“ mit 2 Spielern für Spawn, Team und Minimap.
2. Zählung und Spiegelung per Command Bar (Server): `CollectionService:GetTagged("CrystalSpawn")`,
   `GetTagged("ArenaSolid")`. Für jedes Teil mit Suffix `_A_` das `_B_`-Gegenstück vergleichen.
3. Flugzeit: `FlightConfig.Debug.ShowOverlay = true`, Tempo im Overlay ablesen. Zeit von „Hortinsel verlassen“ bis
   „über gegnerischer Hortinsel“ messen, dreimal, Mittelwert eintragen.
4. Sturz-Test von der Hochwarte, Höhe und Tempo im Overlay ablesen.
5. Kristall-Runde: `CarriedCrystals` am Spieler beobachten. Mit den Debug-Befehlen aus `DebugCommands` zurücksetzen.
6. Umschalten auf `TestArena`, Neustart, Kurzprüfung der Spawns, Horte und 50 Fundorte.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Crosswind.luau` (alle: Annahmen des Planners, P), vollständig im GDD-Abschnitt
„Balancing-Startwerte Arena“:
| Wert | Start | Quelle |
|---|---|---|
| `MirrorPlane` | "X" | K-11 |
| `Bounds` | Min (−320, 40, −150), Max (320, 250, 150) | P |
| `SpawnPosition` | (−300, 110, 0) | P |
| `SpawnMarkerSize` | 20 × 1 × 20 | F33 |
| `VaultOffset` | (50, −34, 0) | P |
| `VaultSize` | 10 × 8 × 10 (Platzhalter) | T-016 |
| `CrystalSpacing` | 6 | T-016 |
| Pfeiler-Durchmesser | 16 | P |
| Achsturm | Ø 20, Y 40–228, Plattform Ø 36 × 4 | P |
| Hochwarte | Pfeiler (−140, z 40) Y 50–224, Plattform 20 × 2 × 20 | P |
| `SafetyFloor` | Enabled true, Y 20, 820 × 2 × 820 | P |

---
## Umsetzung
**Geänderte Dateien**
- Neu (shared): `src/shared/Data/Teams.luau`, `src/shared/Data/Arenas/ArenaLayout.luau` (Typ `ArenaLayout`, `Pillar`,
  `Colors`, plus `DefaultColors` als Rückfall für Layouts ohne `Colors`, z. B. TestArena), `Arenas/Crosswind.luau`,
  `Arenas/Active.luau`.
- Geändert (shared): `Arenas/TestArena.luau` (Typen aus `ArenaLayout`, `Teams = Teams`).
- `src/server/Match/ArenaBuilder.luau` (Ordner `Geometry` statt `Islands`, Pfeiler, Mittelstücke, Sicherheitsboden,
  Tag `ArenaSolid`, Farben aus Daten). Nur `require`/Variablenname: `MatchService`, `CrystalDrops`, `CrystalHud`, `Minimap`
  (Variable heisst jetzt `ActiveArena`).
- Spawn-Plattformen bleiben in `Workspace.Arena.Spawns` (Attribut `Team`) und tragen zusätzlich `ArenaSolid`, wie im
  Umfang verlangt; sie liegen deshalb nicht in `Geometry`.

**Test** (Studio-Playtest, 1 Spieler, Server-Command per MCP):
- 2 Spawns, 2 Horte (Tag `Vault`), 50 `CrystalSpawn`, Ordner `Geometry`: erfüllt. `ArenaSolid` gesamt 23 = 8 Inseln,
  8 Pfeiler + 2 Hochwarte-Plattformen, Achsturm + Plattform, Sicherheitsboden, 2 Spawns: erfüllt.
- Spiegelung: alle `_A_`-Teile in Geometry und CrystalSpawns haben `_B_`-Gegenstück, max. Abweichung 0, nichts fehlt.
  Achsturm einmal, bei x = 0: erfüllt.
- Spawn: Spieler im Team Rot bei (−300, 113.5, 0), Blick +X (zur Mitte). Spawn zu Spawn 600, Hort zu Hort 500: erfüllt.
- Hochwarte-Plattform Oberkante 226, Achsturm-Plattform Oberkante 232, Sicherheitsboden Oberkante 21: per Masse geprüft.
- Umschalten `Active` auf TestArena: 50 Fundorte, 14 `ArenaSolid` (12 Inseln + 2 Spawns), Hort-Abstand 336 (wie T-016),
  Spawn (−150, 100, 0): erfüllt. Danach zurückgestellt auf Crosswind.
- Console: keine Errors durch diese Änderung. Vorhandene Meldungen: „Infinite yield … PlayerModule“ (MovementState) und
  „ContentId … Asset type does not match“, nicht aus T-040.
- **Nicht geprüft** (braucht manuelles Fliegen): Flugzeit 7–10 s, Weg Spawn → Hort ohne Flug, Sturz-Tempo von der
  Hochwarte (95 Studs/s), Einsammeln aller 50 Kristalle im Flug, Fall auf den Sicherheitsboden, Minimap (Marker/Bounds,
  Device-Emulator), Kamera am Pfeiler, Ändern einer Position in `Crosswind.luau` (nur indirekt über den Active-Wechsel
  gezeigt).

## Notizen für Planner
- Der Pfeiler-Fuss `Position` und `Height` sind in `Pillar` getrennt statt Y-Bereich von/bis; bei T-041 beachten.
- Die Spawn-Plattformen liegen in `Spawns`, nicht in `Geometry` (siehe oben). Raycasts gegen `ArenaSolid` per Tag
  funktionieren trotzdem, nur `Geometry:GetChildren()` enthält sie nicht.

## Review (2026-12-16)
<!-- reviewer -->
Urteil: FREIGEGEBEN

Geprüft: `git diff plan/arena...HEAD` (alle 11 Dateien), Playtest per Studio-MCP (1 Spieler, Server- und Client-Abfragen,
Teleport-Tests, Screenshot). Rojo-Stand in Studio = Branch (Active → Crosswind, ArenaLayout vorhanden).

### Akzeptanzkriterien
- Zählung: **erfüllt.** 2 Spawns (`Team` Rot/Blau), 2 `Vault` in Teamfarbe, 50 `CrystalSpawn`, Ordner `Geometry`.
  `ArenaSolid` = 23: in `Geometry` 21 (8 Inseln, 8 Pfeiler, 2 Hochwarte-Plattformen, Achsturm + Plattform,
  Sicherheitsboden), dazu 2 Spawn-Plattformen in `Spawns`. Das Kriterium nennt die Spawn-Plattformen „in Geometry“,
  der Umfang verlangt ausdrücklich, sie in `Spawns` zu lassen. Die Umsetzung folgt dem Umfang, das ist richtig (K5).
- Spiegelung: **erfüllt.** Alle `_A_`-Teile in Geometry und CrystalSpawns haben ein `_B_`-Gegenstück, max. Abweichung
  0 (Position und Grösse), nichts fehlt. Spawns ±300, Horte ±250. Achsturm genau einmal, bei x = 0.
- Spawn/Abstände: **erfüllt.** Spieler (Team Rot) bei (−300, 113,5, 0), Blick +X zur Mitte. Spawn–Spawn 600,
  Hort–Hort 500.
- Flugzeit 7–10 s: **nicht prüfbar** (manuelles Fliegen). Rechnerisch: Inselkante zu Inselkante 420 Studs bei
  BaseSpeed 60 → 7,0 s, Hortmitte zu Hortmitte 8,3 s. Liegt am unteren Rand, vor Merge einmal per Hand fliegen.
- Spawn → Hort ohne Flug: **nicht prüfbar** (manuell). Rechnerisch plausibel: Segeln 20/−12, von der Kante x = −290
  bis Oberkante 72 ca. 63 Studs waagrecht → Landung bei x ≈ −227 auf der Hortinsel (−290 … −210).
- Hochwarte: **teilweise erfüllt.** Landen auf der Plattform per Teleport geprüft (Stand HRP Y 229, Zustand Running,
  Oberkante 226). Sturz-Tempo ≥ 95 vor Y 120: nicht prüfbar (manuell; MaxDiveSpeed 100, Fallhöhe 106).
- Kristalle: **teilweise erfüllt.** Landen auf Deckungsinsel Süd sammelt den Deckungs-Kristall (0 → 1). Teleport an
  Höhenkristall, Steilreihe, Scheitelreihe: Zähler auf 6, 44 Kristalle übrig. Volle Runde (25 im Flug) nicht geprüft.
- Sicherheitsboden: **erfüllt.** Teleport unter die Inseln (−200, 45, 120): nach 2 s HRP auf Y 24 (Füsse ≈ 21),
  Zustand Running, Health 100, kein Endlosfall.
- Minimap: **erfüllt** (Desktop). Gezielt geprüft, weil der Implementer 0 Marker fand: `PlayerGui.Minimap.Map`
  254 × 127 px (Seitenverhältnis 680 : 340 = Bounds + Rand, korrekt), 50 Kristall-Marker sichtbar, beide Horte
  bei u = 0,132 / 0,868 (= (∓250 + 340) / 680), kein Marker ausserhalb 0..1. Screenshot: keine Überlappung mit
  Timer/Scores/Overlay/Leisten. Device-Emulator Phone quer: **nicht prüfbar** per MCP.
- Kamera am Pfeiler: **nicht prüfbar** (Sichtprüfung im Flug).
- Umschalten auf TestArena: **nicht selbst geprüft** (bräuchte Codeänderung; Reviewer ändert keinen Code).
  Implementer meldet 50 Fundorte, 14 Solids, Hort-Abstand 336, Spawn (−150, 100, 0). Code-Lesung bestätigt: alle
  neuen Felder optional, Farben fallen auf `DefaultColors` (= altes `ISLAND_COLOR`) zurück.
- Position in Crosswind ändern: **erfüllt per Code-Lesung.** Builder liest alle Positionen/Farben aus `ActiveArena`
  (Ausnahme K3).
- Console: **erfüllt.** Keine Errors/Warnings aus T-040. Vorhanden und älter: „Infinite yield … PlayerModule“
  (MovementState:151), „ContentId 203785492 … Asset type does not match“, Assistant-Plugin-Hinweis.

Regeln: `--!strict` in allen neuen Modulen, Services via `GetService`, keine deprecated APIs, kein `wait/spawn`,
keine Remotes betroffen, keine neuen Connections (keine Leaks). Ownership: nur Fabians Bereiche plus `src/shared/`
(im PR-Text erwähnen). Kein Movement-/Camera-Code, `ArenaConfig` unberührt. IP: nur eigene Namen (Kreuzwind,
Hochwarte, Achsturm …), keine Original-Inhalte.

### Mängel
**kritisch:** keine

**wichtig:** keine

**klein:**
- K1 `src/shared/Data/Arenas/ArenaLayout.luau` – nicht im Task geplant. Sinnvoll (gemeinsamer Typ ohne zirkuläres
  require zwischen TestArena/Crosswind), kein echter Scope-Zuwachs. – Im PR-Text als neue Shared-Datei nennen.
- K2 `src/shared/Data/Arenas/ArenaLayout.luau:62-66` und `Crosswind.luau:78-82` – identische Farbwerte an zwei Stellen.
  – Crosswind setzt `Colors = ArenaLayout.DefaultColors`, oder TestArena bekommt eigene `Colors` und der Rückfall entfällt.
- K3 `src/server/Match/ArenaBuilder.luau:241` – Sicherheitsboden-X/Z fest `0, …, 0` im Builder (Kriterium „Builder
  enthält keine Positionswerte“). Fachlich korrekt (Arena-Mitte), aber implizit. – `SafetyFloor.Position` in die Daten
  oder Mitte aus `Bounds` ableiten; spätestens mit T-041/T-045.
- K4 `src/server/Match/ArenaBuilder.luau:235` – Mittelstücke werden nicht auf Lage auf der Mittelebene geprüft
  (`mirror(p) == p`). – In T-041 als Prüfung aufnehmen.
- K5 Task-Text – Akzeptanzkriterium 1 und Umfang widersprechen sich bei den Spawn-Plattformen (Geometry vs. Spawns).
  – Planner: Kriterium auf „Tag `ArenaSolid`, Spawns bleiben in `Spawns`“ korrigieren.

### Vor Merge manuell prüfen (Mensch, ca. 5 min)
Flugzeit Hort → Hort (rechnerisch knapp 7 s), Sturz von der Hochwarte (≥ 95 Studs/s vor Y 120), Kamera eng am
Pfeiler, Minimap im Device-Emulator Phone quer.
