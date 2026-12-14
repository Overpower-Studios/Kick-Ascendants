# T-004: Respawn mit Wartezeit und Spawnschutz

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-004-respawn-spawnschutz
- **Abhängig von:** T-003
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-8)

## Ziel
Gestorbene Spieler kehren nach einer festen Wartezeit am eigenen Team-Spawn zurück und sind kurz
vor Schaden geschützt.

## Umfang
- `src/server/Match/RespawnService.luau`: `Players.CharacterAutoLoads = false`, eigener Respawn nach
  `RespawnDelay` am Team-Spawn (nur in Phase `Running`/`Countdown`).
- Spawnschutz über ein `ForceField` am Charakter für `SpawnProtection` Sekunden
  (`Humanoid:TakeDamage` respektiert ForceField automatisch – spätere Schadensquellen müssen
  `TakeDamage` nutzen; im PR-Text für Patrick erwähnen).
- Attribut `RespawnAt` (Server-Zeit) am Player, damit die UI später einen Countdown zeigen kann.
- Server-Signal `RespawnService.Died(player, deathPosition)` für T-009.
- **Nicht** Teil dieses Tasks: Respawn-UI, vorzeitiges Ende des Schutzes beim Angreifen (kommt mit Kick-Kampf).

## Betroffene Dateien (geplant)
- `src/server/Match/RespawnService.luau` (neu)
- `src/server/Match/MatchService.luau` (Spawn-Logik auslagern/anbinden)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Spieler setzt Health per Command Bar auf 0 → erscheint nach 5 s ± 0,2 s am Spawn seines Teams.
- [ ] Direkt nach dem Respawn bewirkt `Humanoid:TakeDamage(50)` (Command Bar) 2 s lang keinen HP-Verlust; nach 2 s ± 0,2 s schon.
- [ ] Am Player ist während der Wartezeit das Attribut `RespawnAt` gesetzt.
- [ ] Ändert man `RespawnDelay` in den Daten auf 1, beträgt die Wartezeit 1 s.
- [ ] In Phase `Ended` findet kein Respawn statt; der nächste Zyklus spawnt alle Spieler neu.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| RespawnDelay | 5 s | Vorschlag (GDD K-8) |
| SpawnProtection | 2 s | Vorschlag (GDD K-8) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
