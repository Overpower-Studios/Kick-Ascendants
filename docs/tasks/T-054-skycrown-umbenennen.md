# T-054: Karte „Ringmauer“ im Code in „Himmelskrone“ (SkyCrown) umbenennen

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-054-skycrown-umbenennen
- **Abhängig von:** T-048, T-050, T-052 (PRs #71–#73 erst mergen, sie ändern dieselben Dateien)
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname, M19

## Ziel
Die zweite Karte heisst im Code so wie im Design (`SkyCrown`, „Himmelskrone“). Das Verhalten ändert sich nicht.

## Umfang
- `src/shared/Data/Arenas/Ringwall.luau` → `SkyCrown.luau` (gemeinsam, im PR erwähnen), Kopfkommentar und Verweise in
  `Active.luau`.
- Kommentare und Fehlermeldungen mit „Ringmauer“ in `src/server/Match/` (u. a. `ArenaBuilder`, `ArenaMarkers`,
  `MazeGraph`), `src/shared/Arena/RingGeometry.luau`, `src/shared/Data/Arenas/ArenaLayout.luau`,
  `src/shared/Data/HudConfig.luau`, `src/client/UI/Minimap.luau`. Die Wörter „Ring“ und „Ringmauern“ für die
  einzelnen Mauerringe bleiben.
- `src/shared/Data/ArenaConfig.luau` gehört inhaltlich Patrick: dort nur den Kommentar anpassen und im PR erwähnen.
- **Nicht** Teil dieses Tasks: Optik, Farben (T-053), Assets.

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] `grep -rn "Ringwall" src` findet nichts mehr.
- [ ] `Active.luau` auf `SkyCrown` gestellt: Karte baut wie vorher (gleiche Teilezahl wie vor der Umbenennung, Layout-
      und Labyrinth-Prüfung ohne Fehler), danach wieder auf Kreuzwind zurück.
- [ ] Rojo-Sync nach dem Umbenennen geprüft (Datei weg/neu kann Rojo abstürzen lassen, Studio neu verbinden).
- [ ] Keine Errors/Warnings in der Console

---
## Umsetzung
<!-- implementer -->

## Notizen für Planner
<!-- implementer -->

## Review
<!-- reviewer -->
