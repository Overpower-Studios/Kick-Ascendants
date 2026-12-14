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

## Review (2026-12-14)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff main...HEAD` (f664b71), Studio-Quelltext = Dateistand (Längen von RespawnService/MatchService/init/Match-Daten identisch),
drei Playtests über das Studio-MCP. Für `RespawnDelay = 1` / `MatchDuration = 15` wurde `src/shared/Data/Match.luau` temporär geändert
und danach byte-identisch zurückgesetzt (MD5 = HEAD, `git diff` leer, Studio-Source wieder 5/180).

### Akzeptanzkriterien
- [ ] **Respawn nach 5 s ± 0,2 s am Team-Spawn – nicht erfüllt (knapp).** Drei Messungen Health=0 → neuer Charakter: 5,345 / 5,346 / 5,331 s.
  `LoadCharacter` wird pünktlich nach 5,04 s aufgerufen, yieldet dann aber ~0,3 s (Avatar-Laden), bevor der Charakter erscheint.
  Position korrekt: (-150, 103, 0) = Spawn_Rot + 3 Studs, Team Rot.
- [x] **Spawnschutz – erfüllt.** `TakeDamage(50)` direkt nach Respawn: HP 100 → 100. Stichproben mit `TakeDamage(1)` alle 0,1 s:
  wirkungslos bis 1,83 s, wirksam ab 1,93 s nach Messbeginn (Messbeginn ~0,1 s nach Spawn → ~2,0–2,1 s). ForceField heisst `SpawnProtection`.
- [x] **`RespawnAt` – erfüllt.** Während der Wartezeit gesetzt (`GetServerTimeNow() + 5`, 1 s nach Tod Restzeit 4,0 s), beim Respawn wieder nil.
- [x] **`RespawnDelay = 1` – erfüllt (mit derselben ~0,3-s-Ladeverzögerung).** `LoadCharacter` nach 1,005 s, Charakter sichtbar nach 1,33 s.
- [x] **`Ended` ohne Respawn, nächster Zyklus spawnt alle neu – erfüllt.** Tod 0,5 s nach `Ended`: 3 s später gleicher (toter) Charakter,
  `RespawnAt` nil. Beim nächsten `Countdown` neuer Charakter am Team-Spawn. Lebender Spieler wird bei `Countdown` genau einmal neu
  geladen, kein falscher `RespawnAt`/Doppel-Respawn.
- [ ] **Console ohne Errors/Warnings – nicht erfüllt.** In 2 von 3 Playtest-Starts (ohne jede Aktion von mir reproduziert):
  `Infinite yield possible on 'Fantasie_mond:WaitForChild("HumanoidRootPart")'` aus `FlightController` Zeile 144 und `FlightCamera` Zeile 177.
  Die 3× `ContentId rbxassetid://203785492`-Warnungen sind bekannt und nicht von diesem Task (siehe T-015 bis T-017).

Zusätzlich geprüft:
- `RespawnService.Died(player, deathPosition)` feuert mit korrekter Position (über ein temporäres Server-Script im Playtest geprüft).
- Flug nach Respawn aktiv: Client hat nach jedem Respawn `FlightLinearVelocity` + `FlightAlignOrientation` am HumanoidRootPart, Höhe hält 2 s konstant (103,00).
- Spieler verlässt während der Wartezeit (Kick bei gesetztem `RespawnAt`): keine Errors, Token-Prüfung greift.
- Ownership (nur `src/server/Match/` + `init.server.luau`), `--!strict`, `task.*`, Services oben, keine Magic Numbers, Connections werden bei Tod/Leave/`stop()` getrennt – ok.
- Keine Remotes betroffen. IP: keine Original-Namen/-Inhalte.

### Mängel
**wichtig**
- `src/server/Match/RespawnService.luau:106` + `:131-137` – Doppeltes `LoadCharacter` beim Spielstart: `onPlayerAdded` lädt den ersten
  Charakter, und da mit `MinPlayersToStart = 1` sofort `Countdown` beginnt, lädt `respawnAll` ihn ~gleichzeitig noch einmal. Der erste Charakter
  wird ersetzt, bevor sein HumanoidRootPart beim Client ankommt → die Client-`setup`-Funktionen hängen in `WaitForChild` und erzeugen die
  Infinite-yield-Warnungen (Kriterium „Console“ verletzt; gleiches passiert bei Beitritt kurz vor `Countdown` in echten Servern).
  Lösung: In `respawnAll` Spieler überspringen, deren `LoadCharacter` gerade läuft (Set `loading[player]` in `loadCharacter` vor/nach dem Aufruf)
  oder deren Charakter in dieser Phase bereits gespawnt wurde; besser noch lebende Spieler beim Zyklusstart nicht neu laden, sondern per
  `MatchService.moveToSpawn` + Health auf MaxHealth + `applyProtection` zurücksetzen und nur tote/charakterlose Spieler laden.
  Danach Console mehrfach über Neustarts prüfen.
- `src/server/Match/RespawnService.luau:69-79` / `:53` – Respawn-Zeit 5,33–5,35 s statt 5 s ± 0,2: `LoadCharacter` yieldet ~0,3 s für das
  Avatar-Laden. Lösung: HumanoidDescription beim Beitritt einmal laden (`Players:GetHumanoidDescriptionFromUserId`, gecacht pro Spieler) und mit
  `player:LoadCharacterWithHumanoidDescription` spawnen, oder den Ladevorgang um die gemessene Dauer früher starten bzw. den Charakter bis
  `RespawnAt` vorbereiten. Alternativ (Planner/Mensch) die Toleranz des Kriteriums ausdrücklich auf „Aufruf von LoadCharacter“ umdefinieren –
  dann aber in der Task-Datei festhalten. Neu messen.

**klein**
- `src/server/Match/RespawnService.luau:66-68` + `:131-136` – Zuschauer ohne Team, der in `Ended` stirbt, wird nie wieder gespawnt
  (`onDied` plant nichts, `respawnAll` überspringt `Team == nil`). Lösung: in `respawnAll` auch Spieler ohne Team laden, wenn ihr Charakter fehlt
  oder tot ist.
- `src/server/Match/MatchService.luau:83` – `moveToSpawn` wurde öffentlich gemacht, wird aber von RespawnService nirgends genutzt (Platzierung
  läuft über MatchServices eigenes `CharacterAdded`). Unnötige API-Änderung – wieder lokal machen oder (siehe oben) tatsächlich nutzen.
- Hinweis an Patrick (kein Mangel dieses Tasks): `FlightController.luau:143-144` und `FlightCamera.luau:176-177` nutzen `WaitForChild` ohne
  Timeout; bei schnell ersetzten Charakteren entsteht die Warnung. Ein Timeout + Abbruch würde das robuster machen (Patricks Bereich, eigener Task).
