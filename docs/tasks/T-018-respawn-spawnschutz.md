# T-018: Respawn mit Wartezeit und Spawnschutz

- **Status:** in-arbeit
- **Owner:** Fabian
- **Branch:** feature/T-018-respawn-spawnschutz
- **Abhängig von:** T-017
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
- Server-Signal `RespawnService.Died(player, deathPosition)` für T-023.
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
In `src/shared/Data/Match.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| RespawnDelay | 5 s | Vorschlag (GDD K-8) |
| SpawnProtection | 2 s | Vorschlag (GDD K-8) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Stand: Code fertig, Playtest NICHT durchgefuehrt (Status bleibt `in-arbeit`).**
Der Studio-Dev-Place hatte den Dateistand nicht (kein RespawnService unter ServerScriptService.Server.Match). `rojo serve` lief nicht;
ich habe es gestartet (Port 34872), das Rojo-Studio-Plugin hat sich aber nicht verbunden (Plugin-GUI nicht per MCP bedienbar). Den von mir gestarteten
`rojo serve` habe ich wieder beendet. Kein Kriterium ist geprueft. Naechster Schritt: Mensch verbindet Rojo mit dem Dev-Place, dann Playtest der Kriterien.

Geaenderte Dateien:
- `src/server/Match/RespawnService.luau` (neu): `CharacterAutoLoads = false`; laedt fuer jeden Spieler den ersten Charakter (auch Waiting, Beitritt mitten im Match, Zuschauer ohne Team);
  `Humanoid.Died` -> Signal `RespawnService.Died(player, deathPosition)`, Attribut `RespawnAt` (`workspace:GetServerTimeNow() + RespawnDelay`), Respawn per `LoadCharacter` nach `RespawnDelay`
  (nicht in Phase `Ended`; ausstehende Respawns verfallen beim Wechsel nach `Ended`, Token pro Spieler). Beim Wechsel in `Countdown` werden alle Spieler mit Team neu gespawnt.
  Spawnschutz: `ForceField` (Name `SpawnProtection`) fuer `MatchData.SpawnProtection` s bei jedem Spawn. Verbindungen pro Spieler werden bei Tod/PlayerRemoving/`stop()` aufgeraeumt.
- `src/server/Match/MatchService.luau`: `moveToSpawn` ist jetzt oeffentlich (`MatchService.moveToSpawn`), Logik unveraendert; Platzierung am Team-Spawn laeuft weiter ueber dessen CharacterAdded.
- `src/server/init.server.luau`: `RespawnService.start()` nach `MatchService.start()`.

Entscheidungen: In `Waiting` wird ebenfalls respawnt (nur `Ended` ist gesperrt), damit niemand ohne Charakter haengt. Zuschauer ohne Team werden beim Zyklusstart nicht neu gespawnt.
Fluggeraet: FlightController/FlightCamera haengen sich per Code-Lesung an `CharacterAdded` (+ bestehender Character) -> Neuspawn sollte wieder fliegen; im Playtest NICHT geprueft.

Kriterien (alle ungeprueft):
- [ ] Respawn nach 5 s ± 0,2 s – ungeprueft
- [ ] Spawnschutz 2 s – ungeprueft
- [ ] `RespawnAt` waehrend Wartezeit – ungeprueft
- [ ] `RespawnDelay` = 1 – ungeprueft
- [ ] `Ended` kein Respawn / neuer Zyklus spawnt alle neu – ungeprueft
- [ ] Console ohne Errors/Warnings – ungeprueft

PR-Hinweis fuer Patrick: Spaetere Schadensquellen muessen `Humanoid:TakeDamage` nutzen (ForceField wirkt nur dann).


## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
