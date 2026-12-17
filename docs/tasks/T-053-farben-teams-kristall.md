# T-053: Teamfarben und Kristallfarbe aus der Palette übernehmen

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-053-farben-teams-kristall
- **Abhängig von:** – (Palette entschieden 2026-12-17)
- **GDD-Abschnitt:** docs/design/GDD.md F8, M5, AV-9; docs/design/STYLE.md „Teamfarben und Effekt-Palette“, „UI-Palette“

## Ziel
Team A erscheint überall in Blau, Team B in Orange, Kristalle in hellem Violett. Bisher sind es Platzhalter (Rot/Blau,
Kristall Cyan), und die Teamfarbe wird über `BrickColor` gerundet.

## Umfang
- `src/shared/Data/Teams.luau` (gemeinsam, im PR erwähnen): Team A Name „Blau“, `Color` `#2F80FF`, dazu `Light`
  `#9CC4FF` und `Dark` `#1B4699`; Team B Name „Orange“, `#FF8A1E` / `#FFC48A` / `#A34E00`. Die neuen Felder sind die
  gemeinsame Farbtabelle aus GDD AV-9 (Effekte von Patrick lesen sie später).
- Neue Datentabelle für die Kristallfarbe (z. B. `src/shared/Data/Palette.luau`, gemeinsam): `CrystalLight` `#B48CFF`,
  `CrystalShadow` `#7A55D6`, `Ink` `#1E1F24`.
- Kristallfarbe statt fester Konstanten aus den Daten lesen: `src/server/Modes/CrystalMode/CrystalField.luau:28`,
  `src/client/UI/CrystalHud.luau:116`, `src/client/UI/Minimap.luau:43`, `src/client/UI/CarryOverhead.luau:22`.
- Teamfarbe ohne Rundung: Verbraucher, die noch `TeamColor` lesen, nehmen die Farbe aus `Teams.luau` (Rückfall auf
  `TeamColor` bleibt). `MatchService.luau:90` setzt `TeamColor` weiter, nur für die Roblox-Spielerliste.
- **Nicht** Teil dieses Tasks: Neon/Material von Kristall, Leuchtfeuer und Hort-Abwehr (offen, STYLE.md S6), Warn- und
  Statusfarben der UI (Signal-Magenta offen, S3), UI-Umbau auf Parallelogramme und neue Schriften (S4), Farben der
  Movement-UI (Patrick).

## Betroffene Dateien (geplant)
- `src/shared/Data/Teams.luau`, `src/shared/Data/Palette.luau` (neu)
- `src/server/Modes/CrystalMode/CrystalField.luau`
- `src/client/UI/CrystalHud.luau`, `Minimap.luau`, `CarryOverhead.luau`, ggf. `PlayerStatsTable.luau`, `Scoreboard.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Im Match haben Spawn-Plattform, Leuchtfeuer, Hort-Akzent, HUD-Teamscore und Minimap-Hort von Team A genau
      `#2F80FF`, von Team B genau `#FF8A1E` (per `execute_luau` die `Color` der Teile bzw. Frames auslesen).
- [ ] Kristalle im Feld, Kristall-Symbol im HUD, auf der Minimap und über Spielern sind `#B48CFF`.
- [ ] `grep` findet in `src/` keine festen Kristall- oder Teamfarben mehr ausserhalb von `src/shared/Data/`.
- [ ] Testarena, Kreuzwind und Himmelskrone (`Ringwall`) starten ohne Fehler.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
Keine; Farbwerte stammen aus STYLE.md (entschieden).

---
## Umsetzung
<!-- implementer -->

## Notizen für Planner
<!-- implementer -->

## Review
<!-- reviewer -->
