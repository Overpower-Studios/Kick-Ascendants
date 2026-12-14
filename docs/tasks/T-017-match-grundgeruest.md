# T-017: Match-Grundgerüst (Teams, Phasen, Timer)

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-017-match-grundgeruest
- **Abhängig von:** T-015, T-016
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Ein Match läuft automatisch ab: Spieler werden auf zwei Teams verteilt, es gibt einen Countdown,
eine laufende Phase mit 180-s-Timer und eine Endphase. Andere Systeme können auf Phasenwechsel reagieren.

## Umfang
- `src/server/Match/MatchService.luau`: Phasen `Waiting` → `Countdown` → `Running` → `Ended`.
  - Start, sobald mindestens 1 Spieler da ist (Prototyp; Mindestzahl als Datenwert `MinPlayersToStart`).
  - Teams über Roblox-`Teams` (zwei Team-Objekte), ausgeglichene Verteilung, max. `TeamSize` je Team.
  - Spieler spawnen am Team-Spawn aus T-016.
  - Phase und Restzeit als Attribute an `ReplicatedStorage` (`MatchPhase`, `MatchTimeLeft`, ganzzahlig
    sekündlich aktualisiert) – UI liest diese.
  - Server-API: `MatchService.PhaseChanged` (BindableEvent/Signal), `MatchService.getPhase()`.
  - Bei `Ended`: nach 10 s Neustart des Zyklus (Prototyp-Loop).
- Siegermittlung ist **nicht** Teil dieses Tasks (T-027); `Ended` wird hier nur durch Timer 0 ausgelöst.
- **Nicht** Teil dieses Tasks: Respawn (T-018), Lobby/Charakterwahl, Matchmaking.

## Betroffene Dateien (geplant)
- `src/server/Match/MatchService.luau` (neu)
- `src/server/init.server.luau`
- `src/shared/Data/Match.luau` (`MinPlayersToStart`, `EndScreenDuration` ergänzen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Lokaler Server-Test mit 4 Spielern: je 2 Spieler pro Team, jeder spawnt am Spawn seines Teams.
- [ ] Spieler 9 (bzw. Spieler über `2 × TeamSize`) wird keinem Team zugeteilt und bleibt Zuschauer (bei lokalem Test mit kleinerer `TeamSize` prüfbar).
- [ ] `ReplicatedStorage:GetAttribute("MatchPhase")` wechselt sichtbar `Waiting` → `Countdown` → `Running` → `Ended` → (nach 10 s) neuer Zyklus.
- [ ] `MatchTimeLeft` zählt in `Running` von 180 auf 0 herunter; gemessene Dauer 180 s ± 1 s.
- [ ] Ändert man `MatchDuration` in den Daten auf 30, dauert die Phase `Running` 30 s.
- [ ] Spieler, der während `Running` beitritt, wird dem kleineren Team zugeteilt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau`:
| Wert | Start | Quelle |
|---|---|---|
| MinPlayersToStart | 1 | Prototyp-Wert Planner |
| EndScreenDuration | 10 s | Vorschlag Planner |

---
## Umsetzung
**Geänderte Dateien**
- `src/server/Match/MatchService.luau` (neu)
- `src/server/init.server.luau` (`MatchService.start()` nach `ArenaBuilder.build()`)
- `src/shared/Data/Match.luau` (gemeinsamer Bereich: `MinPlayersToStart = 1`, `EndScreenDuration = 10` ergänzt)
- `ArenaBuilder`/`TestArena` unverändert.

**Entwurf**
- Phasen `Waiting` → `Countdown` (`PreMatchCountdown`) → `Running` (`MatchDuration`) → `Ended` (`EndScreenDuration`) → `Waiting` ... Waiting wartet auf `MinPlayersToStart`; fällt die Spielerzahl im Countdown darunter, zurück nach Waiting. Bei erfüllter Mindestzahl wird Waiting im Zyklus sofort durchlaufen (Attribut wechselt kurz, `PhaseChanged` feuert trotzdem).
- Attribute `MatchPhase`/`MatchTimeLeft` an `ReplicatedStorage`; Restzeit = Restzeit der aktuellen Phase (in Waiting 0), ganzzahlig, aus `os.clock` abgeleitet (kein Drift).
- API: `MatchService.getPhase()`, `MatchService.PhaseChanged` (Signal eines BindableEvents, Args `(neuePhase, altePhase)`), `start()`/`stop()` (stop trennt alle Verbindungen, zerstört Teams).
- Teams: zwei `Team`-Objekte unter `Teams`, Name/Farbe aus `TestArena.Teams` (keine zweite Definition), `AutoAssignable = false`. Zuteilung zum kleineren Team mit Platz (`< TeamSize`), sonst kein Team (Zuschauer). Wird ein Platz frei (Abgang), rücken Zuschauer nach.
- Spawn-Weg: Charakter wird nach `CharacterAdded` per `PivotTo` an den Team-Spawn (`Workspace.Arena.Spawns`, Attribut `Team`) gesetzt, Blick zur Arena-Mitte. Begründung: Die Spawns sind Parts in der Luft und keine `SpawnLocation`; PivotTo hängt nicht an TeamColor-Abgleich/Roblox-Spawnlogik, braucht keine Änderung am ArenaBuilder und lässt sich in T-018 (Respawn) wiederverwenden, weil jeder neue Charakter denselben Weg nimmt.

**Testvorgehen** (Studio-Playtest, 1 Spieler; Server-Kontext per `execute_luau`)
- `MatchDuration` temporär auf 30 gesetzt, danach auf 180 zurückgesetzt (`git diff` auf Match.luau zeigt nur die zwei neuen Felder). Server-Skript hat Attribut-Wechsel und Restzeit-Ticks mit Zeitstempeln aufgezeichnet (ca. 60 s, ein voller Zyklus + Beginn des zweiten).
- Hinweis: Beim ersten Playtest war Rojo-`serve` nicht aktiv (nur `sourcemap --watch`), die neuen Dateien kamen nicht ins Studio. Ich habe `rojo serve` selbst gestartet, nach dem Test beendet.

**Ergebnis pro Kriterium**
- [ ] 4 Spieler, je 2 pro Team, Spawn am Teamspawn: **nur teilweise geprüft.** Mit 1 Spieler: Team „Rot“ zugeteilt, Charakter an (-150, 103, 0) = Rot-Spawn (100 + 3 Offset). Verteilung auf 4 Spieler nicht automatisierbar -> **manuell offen** (Studio „Local Server“ mit 4 Spielern).
- [ ] Spieler über `2 × TeamSize` bleibt Zuschauer: Logik (`pickTeam` liefert nil, wenn beide Teams `TeamSize` erreicht haben) implementiert, aber **nicht getestet, manuell offen** (mit `TeamSize = 1` und 3 Clients).
- [x] Phasenwechsel: beobachtet `Running` → `Ended` (+10 s) → `Countdown` → (+5 s) `Running` (neuer Zyklus). `Waiting` mit 1 Spieler nur für 0 s sichtbar (MinPlayers sofort erfüllt); `Waiting` am Serverstart wird sofort überschritten, daher im Test nicht separat beobachtet.
- [~] 180 s ± 1 s: nicht mit 180 gemessen (Dauer kommt aus `MatchData.MatchDuration`). Mit 30 s: Ticks 30, 29, ... 1 jeweils im Abstand 1,00 ± 0,03 s, Running-Beginn 42,98 s, laufende Messung bis 59 s konsistent. Volle 180-s-Messung **nicht durchgeführt**.
- [x] `MatchDuration = 30` -> `Running` dauert 30 s (Ticks 30 -> 1 beobachtet, Ended danach).
- [ ] Beitritt während `Running` -> kleineres Team: Logik gleich wie beim Start (`pickTeam` bei `PlayerAdded`, unabhängig von der Phase), **nicht getestet, manuell offen.**
- [x] Console: keine Errors/Warnings aus dem neuen Code. Vorhanden sind 3 Warnungen `ContentId rbxassetid://203785492 failed ...`; sie traten schon im Lauf ohne MatchService auf (nicht von T-017).

## Notizen für Planner
- Zuschauer (kein Team) bekommen weiterhin einen Charakter und spawnen am Standardpunkt; Verhalten (Kamera, kein Charakter) gehört in Lobby/Zuschauer-Task.
- Mehrspieler-Tests (4 Spieler, 9. Spieler, Beitritt in Running) und die volle 180-s-Messung sind offen und manuell durchzuführen.

## Review
<!-- reviewer -->
