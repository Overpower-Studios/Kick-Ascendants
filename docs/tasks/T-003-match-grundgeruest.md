# T-003: Match-Grundgerüst (Teams, Phasen, Timer)

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-003-match-grundgeruest
- **Abhängig von:** T-001, T-002
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Ein Match läuft automatisch ab: Spieler werden auf zwei Teams verteilt, es gibt einen Countdown,
eine laufende Phase mit 180-s-Timer und eine Endphase. Andere Systeme können auf Phasenwechsel reagieren.

## Umfang
- `src/server/Match/MatchService.luau`: Phasen `Waiting` → `Countdown` → `Running` → `Ended`.
  - Start, sobald mindestens 1 Spieler da ist (Prototyp; Mindestzahl als Datenwert `MinPlayersToStart`).
  - Teams über Roblox-`Teams` (zwei Team-Objekte), ausgeglichene Verteilung, max. `TeamSize` je Team.
  - Spieler spawnen am Team-Spawn aus T-002.
  - Phase und Restzeit als Attribute an `ReplicatedStorage` (`MatchPhase`, `MatchTimeLeft`, ganzzahlig
    sekündlich aktualisiert) – UI liest diese.
  - Server-API: `MatchService.PhaseChanged` (BindableEvent/Signal), `MatchService.getPhase()`.
  - Bei `Ended`: nach 10 s Neustart des Zyklus (Prototyp-Loop).
- Siegermittlung ist **nicht** Teil dieses Tasks (T-013); `Ended` wird hier nur durch Timer 0 ausgelöst.
- **Nicht** Teil dieses Tasks: Respawn (T-004), Lobby/Charakterwahl, Matchmaking.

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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
