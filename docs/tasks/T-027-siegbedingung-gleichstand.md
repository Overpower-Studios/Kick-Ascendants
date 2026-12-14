# T-027: Siegbedingung, Gleichstand und Match-Ergebnis

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-027-siegbedingung-gleichstand
- **Abhängig von:** T-017, T-021, T-022
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-2, K-3)

## Ziel
Bei Zeitablauf wird der Sieger anhand der eingelagerten Kristalle bestimmt; bei Gleichstand gibt es
ein Sudden Death, danach notfalls ein Unentschieden. Alle Clients erhalten das Ergebnis.

**Achtung:** Setzt die *Vorschläge* zu GDD K-2 und K-3 um. Bei anderer Entscheidung Task vorher anpassen.

## Umfang
- In `src/server/Modes/CrystalMode/CrystalOutcome.luau`:
  - Bei Timer 0: Teamscore = `VaultService.getTeamScore` (wenn `CountsCarriedAtEnd = true`, zusätzlich die
    getragenen Kristalle der Teammitglieder – nur als Daten-Schalter, Standard `false`).
  - Ungleich → Sieger, MatchService auf `Ended`.
  - Gleich → Phase `SuddenDeath` (neue Phase in MatchService, `MatchTimeLeft` zählt `SuddenDeathMax` herunter):
    Die erste Score-Änderung (`ScoreChanged`) entscheidet sofort. Nach Ablauf ohne Änderung → Unentschieden.
  - `Remotes.MatchEnded:FireAllClients({ winner = TeamName | nil, scores = {...}, reason = "Time" | "SuddenDeath" | "Draw" })`.
- In der Phase `Ended` keine Einlagerungen, kein Aufsammeln, keine Hort-Abwehr mehr.
- **Nicht** Teil dieses Tasks: Ergebnis-Bildschirm-Optik (T-028 zeigt einfache Anzeige), Belohnungen.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalOutcome.luau` (neu)
- `src/server/Match/MatchService.luau` (Phase `SuddenDeath`, externes Beenden)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Mit `MatchDuration = 30`: Team A lagert 3, Team B 1 ein → nach 30 s `MatchEnded` mit Sieger Team A, Scores 3:1.
- [ ] Getragene Kristalle zählen beim Abpfiff nicht (Team B trägt 5, hat 0 eingelagert, Team A 1 eingelagert → Team A gewinnt).
- [ ] Gleichstand 2:2 → Phase `SuddenDeath`; Team B lagert innerhalb dieser Phase 1 ein → sofortiges Ende, Sieger Team B, `reason = "SuddenDeath"`.
- [ ] Gleichstand ohne Änderung → nach 60 s ± 1 s `MatchEnded` mit `winner = nil`, `reason = "Draw"`.
- [ ] Gleichstand 0:0 wird genauso behandelt (Sudden Death, dann Draw).
- [ ] Nach `Ended` kann niemand mehr einlagern oder einsammeln.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau` / `CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| SuddenDeathMax | 60 s | Vorschlag (GDD K-2) |
| CountsCarriedAtEnd | false | Vorschlag (GDD K-3) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
