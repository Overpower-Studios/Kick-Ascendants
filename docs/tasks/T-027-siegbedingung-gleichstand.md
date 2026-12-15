# T-027: Siegbedingung, Gleichstand und Match-Ergebnis

- **Status:** freigegeben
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
- Review-Runde 1: `finish()` setzt jetzt synchron `Ended` (ein PhaseChanged, Ended-Dauer 10,0 s ab Sieg); CrystalOutcome ruft erst `finish()`, dann `MatchEnded` (Client sieht MatchPhase = Ended bereits beim Event). SD-Sieg, nächster Zyklus (Countdown/Running) sauber getestet. `CountsCarriedAtEnd = true` getestet (Rot trägt 5, Blau 1 eingelagert → Rot gewinnt 5:1, reason Time; Wert wieder auf false). Einlagern nach dem Sieg ist per Phase Ended (`isFightPhase` false) gesperrt, nicht mit echtem Prompt geprüft.
- Console: keine Errors/Warnings aus dem Projekt (nur vorhandene ContentId-Meldung 203785492, nicht aus T-027).
- `CountsCarriedAtEnd = true` nicht getestet. Kein Analyzer verfügbar.

## Notizen für Planner
- **ERLEDIGT (VaultDefense, T-024):** Hort-Abwehr soll nur feuern, wenn `MatchService.isFightPhase()` true ist (Running/SuddenDeath), nicht in Waiting/Countdown/Ended. Alternativ `MatchService.getPhase()`/`PhaseChanged`. VaultDefense und CrystalDrops (Drop beim Tod) prüfen jetzt `isFightPhase()`.
- Neue Phase `SuddenDeath`: andere Systeme, die auf `== "Running"` prüfen (T-023 Drops, T-025 Schaden, T-028 Anzeige, Respawn), müssen `SuddenDeath` mitbehandeln (`isFightPhase()`); in der Codebasis erledigt für DepositService, CrystalDrops, VaultDefense (Respawn prüft `~= "Ended"`, passt). Offen: T-025, T-028; T-028 muss `MatchEnded` und `MatchPhase == "SuddenDeath"` anzeigen.
- `MatchService.finish()` ist ein generischer Haken zum vorzeitigen Beenden.
- Gleichzeitige Einlagerungen beider Teams im selben Frame, die den Gleichstand erhalten: Sudden Death läuft weiter, `ScoreChanged` wird erneut bewertet (bewusst so).
- `MatchService.finish()` wirkt nur in SuddenDeath (setzt die Phase synchron auf Ended). In Running erzeugt es kein Ende/`MatchEnded`; das kommt dort aus dem TimeUpHandler.

## Review
## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: Commits 7a2813c, ed133c7 (Diff gegen origin/main), Playtest im Studio mit `MatchDuration = 30`
(nur lokal, danach zurückgesetzt), Test-Hook als Laufzeit-Script (nicht im Repo) für `VaultService.addCrystals`,
Client-Listener auf `MatchEnded`. Vier Match-Zyklen hintereinander gespielt.

### Akzeptanzkriterien
- [x] 30 s, Blau 3 / Rot 1 → `MatchEnded` winner=Blau, scores Blau=3/Rot=1, reason=Time, Phase Ended. **Erfüllt.**
- [x] Getragene zählen nicht: im selben Lauf trug der (Rot-)Spieler 5 Kristalle (Rot wäre mit 1+5 vorn gewesen) → Sieger Blau 3:1. **Erfüllt.**
- [~] 2:2 → Phase SuddenDeath (MatchTimeLeft 60) **erfüllt**; Blau +1 → `MatchEnded` winner=Blau, reason=SuddenDeath, Scores 4:3 kommt sofort. **Aber:** die Phase bleibt danach noch bis zu ~1 s `SuddenDeath` (gemessen 0,2–0,3 s, im schlechtesten Fall bis TICK = 1 s). In diesem Fenster wurde ein weiteres Einlagern für Rot (+5) angenommen: gemeldet 4:3 Sieger Blau, tatsächliche Endscores danach Blau 4 / Rot 8 (auch so am Client als `CrystalScore` sichtbar). Der Client bekommt `MatchEnded`, während `MatchPhase` noch `SuddenDeath` ist. **Teilweise erfüllt** (siehe Mangel 1).
- [x] 0:0 ohne Änderung → SuddenDeath ab 12258.12, Ended 12318.13 (60,01 s), `MatchEnded` winner=nil, reason=Draw, Scores 0:0. **Erfüllt.** (Draw bei 2:2 nicht separat gespielt, gleicher Codepfad.)
- [x] 0:0 wie Gleichstand behandelt (SuddenDeath → Draw). **Erfüllt.**
- [x] Nach Ended: echtes Prompt-Halten (E 2,2 s per user_keyboard_input, 7 Studs vor eigenem Hort, 3 getragen) → Stored unverändert 3, Carried bleibt 3. Positivkontrolle in Running mit identischem Ablauf: Stored 0 → 3. Kristallordner in Ended leer. **Erfüllt** – mit Ausnahme des Fensters aus Mangel 1.
- [x] Console: keine Errors/Warnings aus T-027-Code. Vorhanden, aber nicht aus diesem Task: ContentId 203785492 und „Infinite yield … PlayerModule“ aus `Client/Movement/MovementState.luau:149` (liegt so auf origin/main).

Zusätzlich geprüft:
- `MatchEnded` genau einmal pro Match: 4 Zyklen → genau 4 Events (Time, SuddenDeath, Time, Draw). OK.
- Restart: bei Countdown werden Scores/Horte auf 0 gesetzt (ScoreChanged Blau=0/Rot=0 in Countdown), `reported`/`suddenDeathArmed` zurückgesetzt; nächstes Match startet sauber. OK.
- Einlagern genau beim Zeitablauf: Siegermittlung und `setPhase` laufen synchron im selben Thread, kein Doppel-Ende möglich. OK.
- Remotes: `MatchEnded` nur in `src/shared/Remotes.luau`, Server→Client, kein Client-Input → keine neue Angriffsfläche.
- `--!strict` vorhanden; verwendete Typen (`MatchService.Phase`, `MatchService.TimeUpResult`, `Team`, `RBXScriptConnection`) existieren. Keine deprecated APIs, `task.*` verwendet. Ownership: nur Match/ und Modes/ (Fabian). Kein IP-Problem, kein Scope-Überschuss.
- `CountsCarriedAtEnd = true`: nicht im Playtest geprüft, nur Code-Review (`CrystalOutcome.luau` `scoreOf`: Attribut-Typ- und NaN-Prüfung, floor, max 0) – plausibel.
- Phase `Waiting` für VaultDefense: per Code (`isFightPhase`) gesperrt, nicht separat im Playtest geprüft.

### Mängel
**wichtig**
- `src/server/Match/MatchService.luau:72-76` (`finish`) + `:220-234` – `finish()` setzt nur `finishRequested`; die Phase wechselt erst, wenn `runTimedPhase` beim nächsten Sekunden-Tick aufwacht (bis zu `TICK` = 1 s). Bis dahin ist `isFightPhase()` true: Einlagern, Aufsammeln, Drops und Hort-Abwehr laufen nach bereits gesendetem `MatchEnded` weiter. Im Playtest reproduziert: Ergebnis 4:3 Blau gemeldet, danach Rot +5 angenommen → Endstand 4:8, widerspricht dem gemeldeten Sieger; Client sieht `MatchEnded` bei `MatchPhase = SuddenDeath`. Lösung: Phase in `finish()` synchron auf `Ended` setzen (z. B. `setPhase("Ended", MatchData.EndScreenDuration)` direkt in `finish()`; der anschliessende `runTimedPhase("Ended", …)` der Schleife feuert dann kein zweites PhaseChanged, weil alt == neu), oder die Warteschleife über ein Signal sofort aufwecken. Danach `MatchEnded` erst nach dem Phasenwechsel senden (Reihenfolge in `CrystalOutcome.luau:105-106` tauschen), damit der Client beim Event bereits `Ended` sieht.

**klein**
- `src/server/Modes/CrystalMode/CrystalOutcome.luau:99-108` – Mit Deferred Signals wird `onScoreChanged` erst nach allen Änderungen desselben Frames ausgewertet; zwei gleichzeitige Einlagerungen (z. B. beide +1) ergeben wieder Gleichstand und SuddenDeath läuft weiter. Vertretbar („erste Änderung, die einen Sieger ergibt“ steht so im Modul-Kommentar), aber im Task-Text („die erste Score-Änderung entscheidet sofort“) nicht so formuliert – kurz in den Notizen/GDD festhalten.
- `src/server/Match/MatchService.luau:72` – `finish()` ist als generischer Haken dokumentiert; wird es in `Running` von anderer Stelle aufgerufen, endet das Match ohne `MatchEnded`. Entweder Kommentar ergänzen („Aufrufer meldet das Ergebnis selbst“) oder auf SuddenDeath beschränken.
- Task-Datei „Umsetzung“: Phase `Waiting` für VaultDefense und `CountsCarriedAtEnd = true` weiterhin ungetestet; nach dem Fix mit prüfen.

## Review Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: Commit aaedda3 (`MatchService.luau`, `CrystalOutcome.luau`). Playtest mit `MatchDuration = 30` (nur lokal,
danach zurückgesetzt), Test-Script zur Laufzeit (nicht im Repo), Client-Listener auf `MatchEnded`, Server-Log über
PhaseChanged/ScoreChanged/MatchTimeLeft.

### Akzeptanzkriterien / Nachprüfung
- [x] 2:2 → SuddenDeath; Einlagern für Rot mit **echtem E-Halten** (1 getragen, 7 Studs vor Hort) → im selben Moment
  (12617.74) Phase `Ended`, `isFightPhase() = false`; `MatchEnded` winner=Rot, reason=SuddenDeath, Scores 2:3, Client sieht
  dabei `MatchPhase = Ended`. Mangel 1 aus Runde 1 behoben.
- [x] Direkt danach erneutes E-Halten mit 3 getragenen Kristallen → abgelehnt (Stored bleibt 3, Carried bleibt 3).
- [x] Ended nach SD-Sieg: genau ein PhaseChanged(`Ended`), MatchTimeLeft 10 → 1 im Sekundentakt, Wechsel zu Waiting/
  Countdown nach 10,00 s.
- [x] Kein falsches Draw nach SD-Sieg (genau ein `MatchEnded` für dieses Match).
- [x] Draw-Pfad: Folgezyklus 0:0 → SuddenDeath 12662.77, Ended 12722.78 (60,01 s), `MatchEnded` winner=nil, reason=Draw.
- [x] Folgezyklus sauber: Countdown setzt Scores Blau/Rot auf 0, nächstes Running startet normal.
- [x] Kriterien 1, 2 und „nach Ended kein Einlagern/Aufsammeln“ bereits in Runde 1 erfüllt; Code dafür unverändert.
- [x] Console: keine Errors/Warnings aus T-027 (nur bekannte ContentId 203785492 und PlayerModule-Infinite-yield aus
  `Client/Movement/MovementState.luau`, liegen auf origin/main).
- `--!strict` von Hand: neue Parameter `enteredAt: number?`, `endedAt: number?` korrekt typisiert; `setPhase` und
  `MatchData` sind vor `finish()` definiert; keine unbekannten Typen. `suddenDeathArmed = false` vor `finish()` verhindert
  das Draw in `onPhase(Ended)` (das wegen Deferred Signals ohnehin erst danach läuft).
- `CountsCarriedAtEnd = true`: von mir nicht im Playtest geprüft (laut implementer lokal getestet), Code plausibel.

### Mängel
**klein**
- `src/server/Match/MatchService.luau` `runTimedPhase` – Läuft die SuddenDeath-Zeit genau im selben Tick ab, in dem
  `finish()` gegriffen hat, schreibt die SD-Schleife kurz `MatchTimeLeft = 0`, bevor die Ended-Schleife wieder 10 setzt
  (beim Draw-Pfad im Log als doppeltes „left=10“ sichtbar, harmlos). Optional: in `runTimedPhase` vor dem Schreiben von
  `MatchTimeLeft` prüfen, ob `phase == newPhase`.
- `docs/tasks/T-027-siegbedingung-gleichstand.md` Notizen für Planner – Punkt „`finish()` ist ein generischer Haken zum
  vorzeitigen Beenden“ widerspricht dem neuen Punkt („wirkt nur in SuddenDeath“); alten Punkt streichen.
