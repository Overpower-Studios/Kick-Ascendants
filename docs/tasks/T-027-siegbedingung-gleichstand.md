# T-027: Siegbedingung, Gleichstand und Match-Ergebnis

- **Status:** review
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
**Geänderte Dateien**
- `src/server/Modes/CrystalMode/CrystalOutcome.luau` (neu): Siegermittlung, Sudden Death, `MatchEnded`.
- `src/server/Match/MatchService.luau`: Phase `SuddenDeath`, `setTimeUpHandler`, `finish`, `isFightPhase`.
- `src/server/Modes/CrystalMode/init.luau`: CrystalOutcome starten; Feld/Aufsammeln bleiben in SuddenDeath aktiv.
- `src/server/Modes/CrystalMode/DepositService.luau`: Einlagern nur bei `isFightPhase()` (Running/SuddenDeath).
- Nach Merge von T-022 (mit T-023/T-024): `CrystalDrops.luau` und `VaultDefense.luau` auf `isFightPhase()` umgestellt.
- Keine Änderung an `Remotes.luau`/`Data` nötig (`MatchEnded`, `SuddenDeathMax`, `CountsCarriedAtEnd` existierten schon).
- `MatchEnded`-Payload: `{ winner = Teamname | nil, scores = { [Teamname] = Zahl }, reason = "Time" | "SuddenDeath" | "Draw" }`.

**Test:** Playtest mit `MatchDuration = 30` (nur lokal, nicht committet) und temporärem Test-Hook (Server-Script, nicht committet), der Kristalle über VaultService.addCrystals einlagert. Client-Listener auf MatchEnded.
- 30 s, Blau 3 / Rot 1 → `MatchEnded` Sieger Blau, 3:1, reason Time. OK
- Getragene zählen nicht (Spieler Rot trägt 5, Blau 1 eingelagert) → Sieger Blau 1:0. OK
- 2:2 → SuddenDeath (MatchTimeLeft startet bei 60), Rot +1 → sofort Ende, Sieger Rot, reason SuddenDeath. OK
- 0:0 → SuddenDeath, nach 59.96 s Ended, winner nil, reason Draw. OK (Gleichstand ≠ 0 nicht separat geprüft, identischer Codepfad)
- Nach Ended: Kristallfeld leer (0 Kristalle), Aufsammeln gestoppt. Einlagern ist per Code gesperrt (`isFightPhase`), aber **nicht** mit echtem Prompt-Halten getestet.
- Auf gemergtem Stand (T-023/T-024): Hort-Abwehr feuert (Beams) in Running (25) und SuddenDeath (29), keine in Countdown/Ended. Tod mit 1 getragenem Kristall in SuddenDeath: Kristall wird gedroppt (Feld 49 -> 50, carried 0). Zeit-Sieg erneut OK (Blau 2 : Rot 1, reason Time), Draw erneut OK.
- Console: keine Errors/Warnings aus dem Projekt (nur vorhandene ContentId-Meldung 203785492, nicht aus T-027).
- `CountsCarriedAtEnd = true` nicht getestet. Kein Analyzer verfügbar.

## Notizen für Planner
- **ERLEDIGT (VaultDefense, T-024):** Hort-Abwehr soll nur feuern, wenn `MatchService.isFightPhase()` true ist (Running/SuddenDeath), nicht in Waiting/Countdown/Ended. Alternativ `MatchService.getPhase()`/`PhaseChanged`. VaultDefense und CrystalDrops (Drop beim Tod) prüfen jetzt `isFightPhase()`.
- Neue Phase `SuddenDeath`: andere Systeme, die auf `== "Running"` prüfen (T-023 Drops, T-025 Schaden, T-028 Anzeige, Respawn), müssen `SuddenDeath` mitbehandeln (`isFightPhase()`); in der Codebasis erledigt für DepositService, CrystalDrops, VaultDefense (Respawn prüft `~= "Ended"`, passt). Offen: T-025, T-028; T-028 muss `MatchEnded` und `MatchPhase == "SuddenDeath"` anzeigen.
- `MatchService.finish()` ist ein generischer Haken zum vorzeitigen Beenden.

## Review
<!-- reviewer -->
