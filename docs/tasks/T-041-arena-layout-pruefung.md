# T-041: Layout-Prüfung im ArenaBuilder

- **Status:** freigegeben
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
**Geänderte Dateien**
- `src/server/Match/ArenaValidator.luau` (neu): Prüfungen 1-5 (Flug-Zone, Bounds-Symmetrie, Mittelebene inkl.
  Mittelstück-Toleranz 0,01 = T-040 K4, Mindestabstand Hindernisse, Fundort-Freiraum). Erster Fehler wirft `error`
  mit Objektname und Messwert. Pfeiler und Plattform sind getrennte Quader derselben Gruppe (nicht gegeneinander
  geprüft); Spawn-Plattformen zählen als feste Objekte, der Sicherheitsboden nur für die Untergrenze.
- `src/server/Match/ArenaBuilder.luau`: ruft den Validator vor allem anderen auf (vor dem Zerstören einer alten
  Arena); Fundort-Namen `CrystalSpawn_<A|B>_Row<r>_<i>` / `_Single_<i>` plus Attribut `Row` (0 bei Einzelnen);
  Sicherheitsboden-X/Z aus der Mitte der Bounds (T-040 K3); `mirror` ohne `error`-Zweig (Typ ist jetzt `"X" | "Z"`).
- `src/shared/Data/Arenas/ArenaLayout.luau` (shared): `MirrorPlane: "X" | "Z"`, optionale Felder `MinObstacleGap`,
  `MinCrystalClearance`, Rückfallwerte `DefaultMinObstacleGap` (25) / `DefaultMinCrystalClearance` (6).
- `src/shared/Data/Arenas/Crosswind.luau` (shared): `Colors = ArenaLayout.DefaultColors` (T-040 K2), beide neuen Werte.
- `src/shared/Data/Arenas/TestArena.luau` (shared): `MinObstacleGap = 10`, `MinCrystalClearance = 2` (gelockert,
  weil die Testarena dicht ist: Island_A_1/Island_A_2 haben nur 16,2 Abstand; bei 25 bricht die Prüfung ab).
- Suche nach `CrystalSpawn_`: ausser dem Builder nutzt nur `CrystalField` den Tag `CrystalSpawn` und reicht den
  Markernamen unverändert als Heimat-Name weiter; keine Anpassung nötig.
- Layout von „Kreuzwind“ unverändert; die Prüfungen decken keinen echten Fehler auf.

**Testvorgehen** (Rojo-Sync, Playtest über Studio-MCP, Console gelesen; Fehlerfälle einzeln in `Crosswind.luau`
eingetragen und danach auf den Ausgangsstand zurückgesetzt)
- Kreuzwind unverändert: kein Error, `Workspace.Arena` vorhanden, 50 Fundorte mit Tag, Namen `CrystalSpawn_A_Row1_1:1`
  bis `..._B_Single_3:0`, Sicherheitsboden bei (0, 20, 0). **erfüllt**
- TestArena (Active temporär umgestellt, danach zurück): erst Fehler `Island_A_1 und Island_A_2: Abstand 16.2`,
  nach Lockerung der Werte in `TestArena.luau` kein Error in der Console. Dass `Workspace.Arena` existiert, habe ich
  bei der TestArena nicht eigens geprüft (nur Console fehlerfrei). 
- Fehlerfälle, je genau eine Meldung, danach `Workspace.Arena` nicht vorhanden (beim letzten Fall geprüft):
  - Pfeiler Mitte z -45: `Island_A_4 und Pillar_A_Mitte: Abstand 18.4, nötig 25.0` **erfüllt**
  - Tiefbahn-Reihe Y 90: `CrystalSpawn_A_Row3_1 und Island_A_2: Abstand 5.4, nötig 6.0` **erfüllt**
  - Bounds.Max.X 330: `Bounds sind nicht symmetrisch zur Ebene X: Min -320.00, Max 330.00` **erfüllt**
  - Pfeiler Nord bei x -370 (T-043 noch nicht gemerged, daher Pfeiler): `Pillar_A_Nord liegt 385.0 von der Mitte,
    erlaubt 360.0` **erfüllt**
  - Fundort bei x -0,5: `CrystalSpawn_A_Row1_1 Abstand zur Mittelebene 0.50, nötig > 1.00` **erfüllt**
  - Insel bei x -5, Breite 20: `Island_A_3 schneidet die Mittelebene (Kanten -15.00 bis 5.00)` **erfüllt**
  - Achsturm x 3: `CenterPiece_Achsturm Mittelpunkt 3.00 liegt nicht auf der Mittelebene (Toleranz 0.01)` **erfüllt**
  - Höhenkristall Y 265: `CrystalSpawn_A_Single_3 Y 265.0 über Obergrenze 260.0` **erfüllt**
- Explorer-Namen/Attribut `Row`: per Skript am laufenden Server gelesen (Namen wie oben, Attribut 1 bzw. 0). Explorer
  selbst nicht angesehen. **erfüllt (per Skript)**
- Console: ausser den absichtlichen Prüf-Fehlern nur die bekannten älteren Meldungen (Infinite yield PlayerModule,
  ContentId 203785492, Assistant-Plugin). **erfüllt**
- **Nicht geprüft:** (a) `MirrorPlane = "Y"` im Luau-Analyzer (kein Analyzer/luau-lsp über das MCP verfügbar; der Typ
  ist als Literal-Union deklariert, die Warnung ist ungetestet); (b) die Spielrunde (5 eingesammelte Kristalle,
  Tod, abgelaufene Drops): nicht gespielt; Code-Lesung: `CrystalField`/`CrystalDrops` nutzen Markernamen und -Tag
  unverändert, nur die Namensform ist neu.

**Mitgenommene Review-Punkte aus T-040:** K4 (Mittelstück-Lage, im Validator), K2 (Farben), K3 (Sicherheitsboden-Mitte)
erledigt.

## Notizen für Planner
- Die Hochwarte-Säule hat nur 25,6 Studs Abstand zum Pfeiler Nord (Mindestwert 25); bei jeder Layout-Änderung dort zuerst nachmessen.
- Prüfung nutzt Achsen-Quader auch für Zylinder (leicht konservativ); T-043-Bausteine mit schrägen Teilen brauchen ggf. genauere Prüfung.

## Review
<!-- reviewer -->
## Review (2026-12-16)
Urteil: FREIGEGEBEN

Geprüft: `git diff feature/T-040-arena-blockout-kreuzwind...HEAD` (6 Dateien, jede gelesen), Playtest per Studio-MCP
(Rojo-Stand in Studio = Branch: `ArenaValidator` vorhanden, `Active` → Crosswind). Die Fehlerfälle habe ich ohne
Codeänderung geprüft: Am laufenden Server `ArenaValidator.validate` mit tief kopierten, gezielt veränderten
Crosswind-/TestArena-Tabellen aufgerufen (gleiche Fundort-Sammlung wie der Builder).

### Akzeptanzkriterien
- Kreuzwind und TestArena starten fehlerfrei: **Kreuzwind erfüllt** (Playtest: `Workspace.Arena` gebaut, 50 Fundorte,
  Sicherheitsboden bei (0, 20, 0), keine neuen Errors). **TestArena teilweise erfüllt:** Der Validator lässt die
  TestArena durch (mit den gelockerten Werten 10/2; mit den Standardwerten 25/6 bricht er korrekt ab:
  `Island_A_1 und Island_A_2: Abstand 16.2, nötig 25.0`). Einen echten Playtest mit `Active = TestArena` habe ich nicht
  gemacht (bräuchte Codeänderung). Restrisiko gering: der Rest des Builders ist gegenüber T-040 unverändert, und dort
  wurde die TestArena gebaut.
- Absichtliche Fehler (je genau eine Meldung mit Objektname und Messwert): **erfüllt** für alle 8 Fälle:
  - Pfeiler Mitte (−60, z −45): `Island_A_4 und Pillar_A_Mitte: Abstand 18.4, nötig 25.0`
  - Tiefbahn Y 90: `CrystalSpawn_A_Row3_1 und Island_A_2: Abstand 5.4, nötig 6.0`
  - `Bounds.Max.X` 330: `Bounds sind nicht symmetrisch zur Ebene X: Min -320.00, Max 330.00`
  - Pfeiler x −370: `Pillar_A_Nord liegt 385.0 von der Mitte, erlaubt 360.0` (auch Pfeiler Mitte bei (−370, z 0): 378.1)
  - Fundort x −0,5: `CrystalSpawn_A_Single_3 Abstand zur Mittelebene 0.50, nötig > 1.00`
  - Insel x −5, Breite 20: `Island_A_3 schneidet die Mittelebene (Kanten -15.00 bis 5.00)`
  - Achsturm x 3: `CenterPiece_Achsturm Mittelpunkt 3.00 liegt nicht auf der Mittelebene (Toleranz 0.01)`
  - Höhenkristall Y 265: `CrystalSpawn_A_Single_3 Y 265.0 über Obergrenze 260.0`
  - Zusätzlich: Insel unter `MinHeight` → `Island_A_1 Unterkante 3.0 nicht über Untergrenze 10.0`; `MirrorPlane = "Z"`
    mit Kreuzwind → sofortiger Abbruch (Fundort auf der Ebene).
  - „`Workspace.Arena` wird nicht erzeugt“: **erfüllt per Code-Lesung.** `ArenaValidator.validate` läuft in
    `ArenaBuilder.build` als Erstes, vor dem Zerstören einer alten Arena und vor jedem `Instance.new`. Der `error`
    bricht `init.server.luau` ab. Den Start mit fehlerhafter Datei habe ich nicht selbst laufen lassen, der Implementer
    meldet je genau eine Meldung.
- `MirrorPlane = "Y"` → Typwarnung: **nicht prüfbar** (kein luau-lsp/Analyzer im Repo-Toolchain, nicht über das MCP).
  Per Code-Lesung plausibel: Literal-Union `"X" | "Z"`, Crosswind und TestArena sind als `ArenaLayout` annotiert und
  `--!strict`. Vor dem Merge einmal in Script Analysis prüfen (Mensch, 1 min).
- Reihen an den Namen und Attribut `Row`: **erfüllt.** Am laufenden Server gelesen: `CrystalSpawn_A_Row1_1` …
  `_Row1_5`, `_Row2_1` … `_Row2_6`, `_Row3_1` … `_Row3_6`, `_Row4_1` … `_Row4_5`, `_Single_1` … `_3`, gleich für B.
  Alle 50 haben `Row` (1–4, Einzelne 0). Das Beispiel im Kriterium (`…_Row4_5` als letzte Reihe) stimmt mit Kreuzwind
  überein. Explorer-Ansicht selbst nicht angesehen, Daten identisch.
- Einsammeln, Drops, Rückkehr: **erfüllt** (Playtest). 5 Kristalle per Teleport eingesammelt (Heimaten u. a.
  `CrystalSpawn_A_Row1_2`, `_A_Single_2`, `_B_Row4_4`), `CarriedCrystals` = 5, Feld 45. Tod (Health 0) → Feld wieder 50,
  getragen 0. Nach `DropLifetime` (15 s) + 2 s: alle 50 Kristalle exakt auf ihrem Fundort (Abstand < 0,5), keine
  Warnung `CrystalField: Fundort nicht gefunden`. Gezielte Suche nach alten Namen: Nur `CrystalField` nutzt
  Fundort-Namen (als Schlüssel `HomeSpawn`, Lookup per `marker.Name == name`), nirgends wird die alte Namensform
  `CrystalSpawn_<A|B>_<n>` geparst. `CrystalDrops`, `CrystalHud`, Minimap, `DebugCommands` und `VaultService` hängen
  nicht an den Namen.
- Console: **erfüllt.** Keine neuen Errors/Warnings. Vorhanden und älter: „Infinite yield … PlayerModule“
  (MovementState:151), „ContentId 203785492“, Assistant-Plugin-Hinweis, Movement-Debug-Zeitreihen (Patricks Bereich).

Regeln: `--!strict` im neuen Modul, Services via `GetService`, keine deprecated APIs, kein `wait/spawn`, keine Magic
Numbers (Toleranzen als benannte Konstanten, Prüfwerte in den Daten mit Rückfall im gemeinsamen Typ). Keine Remotes,
keine Connections (keine Leaks, keine Sicherheitsfläche). Ownership: `src/server/Match/` (Fabian) plus `src/shared/`
(`ArenaLayout`, `Crosswind`, `TestArena` → im PR-Text nennen). `ArenaConfig` wird nur gelesen. Kreuzwind-Layout
unverändert. Scope: T-040 K2/K3/K4 hatte das T-040-Review ausdrücklich für T-041 empfohlen, kein Scope-Zuwachs.
Farben in `DefaultColors` sind identisch mit den alten Crosswind-Farben. IP: keine Original-Namen oder -Inhalte.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**kritisch:** keine

**wichtig:** keine

**klein:**
- K1 `src/server/Match/ArenaValidator.luau:194` – Der Mindestabstand zur Mittelebene nimmt immer
  `CrystalMarkerSize.X`, auch bei `MirrorPlane = "Z"`. Bei würfelförmigen Markern egal. – Die Achse über
  `planeCoordinate(layout, layout.CrystalMarkerSize)` wählen.
- K2 `src/server/Match/ArenaValidator.luau:79-104` – Horte (`VaultSize` bei `SpawnPosition + VaultOffset`) sind
  kollidierende Teile, zählen aber nicht als feste Objekte (weder Abstand noch Fundort-Freiraum noch Flug-Zone).
  Der Task nennt sie nicht ausdrücklich, deshalb kein Mangel am Umfang. – Planner: entscheiden, ob Horte in die Prüfung
  gehören (z. B. mit T-043/T-045).
- K3 `src/shared/Data/Arenas/Crosswind.luau:81-82` – `MinObstacleGap`/`MinCrystalClearance` sind gleich wie die
  Rückfallwerte in `ArenaLayout`, die Werte stehen also doppelt. Vom Task so verlangt („je Karte“), nur beim Tunen
  beide Stellen beachten.
- K4 Task-Text – Kriterium „`MirrorPlane = "Y"` erzeugt Typwarnung“ ist ohne Analyzer im Toolchain nicht
  automatisiert prüfbar. – Planner: `luau-lsp` bzw. `selene` in `rokit.toml` aufnehmen oder das Kriterium als
  manuelle Prüfung kennzeichnen.

### Vor Merge manuell prüfen (Mensch, ca. 3 min)
Script Analysis: `MirrorPlane = "Y"` in Crosswind eintragen → Typwarnung sichtbar, danach zurücksetzen. Optional einmal
`Active = TestArena` starten und Arena sichtbar prüfen.
