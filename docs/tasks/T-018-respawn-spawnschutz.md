# T-018: Respawn mit Wartezeit und Spawnschutz

- **Status:** freigegeben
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
- Hinweis an Patrick (kein Mangel von T-018): `FlightController.luau:143-144` und `FlightCamera.luau:176-177` nutzen `WaitForChild("HumanoidRootPart")` ohne Timeout; bei schnell ersetzten Charakteren entsteht eine Infinite-yield-Warnung. Ein Timeout + Abbruch waere robuster (eigener Task, Patricks Bereich, hier nicht geaendert).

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

## Umsetzung Runde 2
Geaenderte Dateien: nur `src/server/Match/RespawnService.luau` (`MatchService.moveToSpawn` bleibt oeffentlich, weil jetzt genutzt).

Aenderungen:
1. **Doppeltes Laden behoben.** `loading[player]`-Merker: `loadCharacter` startet nichts, solange ein Ladevorgang laeuft; `respawnAll` ueberspringt ladende Spieler.
   Zyklusstart (`Countdown`): lebende Spieler mit Team werden NICHT neu geladen, sondern per `MatchService.moveToSpawn` versetzt, Health = MaxHealth, `SpawnProtection` neu (altes ForceField wird ersetzt).
   Nur tote Spieler / Spieler ohne Charakter werden geladen.
2. **Respawn-Dauer.** `get_best_practices` (Studio-MCP) kennt keine empfohlene Alternative zu `LoadCharacter` fuer Spawning. Versuch mit `GetHumanoidDescriptionFromUserId` + `LoadCharacterWithHumanoidDescription`:
   Ladezeit blieb ~0,30 s (Server-Messung, 3 Respawns: 0,312 / 0,294 / 0,304 s; bei plain `LoadCharacter` 0,29-0,31 s), also kein Gewinn -> Cache wieder entfernt (weniger Code, kein verzoegerter erster Spawn).
   Stattdessen Fallback: Ladevorgang startet um die gemessene Ladedauer frueher (`delay = RespawnDelay - loadDurations[player]`, Annahme 0,3 s bis zur ersten Messung, max. 1 s Vorlauf; die erste, kalte Ladung (~1,15 s) zaehlt nicht).
   `RespawnAt` bleibt `Tod + RespawnDelay` (Server-Zeit). Messung: Server-Script setzt `Humanoid.Health = 0`, `os.clock()` bis `CharacterAdded` + `HumanoidRootPart` vorhanden.
3. **Zuschauer** ohne Team, tot oder ohne Charakter, werden beim Zyklusstart geladen (lebende Zuschauer bleiben unberuehrt).
4. `moveToSpawn` oeffentlich -> wird jetzt von `respawnAll` genutzt.
5. Patrick-Hinweis unter „Notizen fuer Planner“.

Tests (Studio-MCP, Server-Skripte; Rojo-Stand geprueft: Skriptlaenge in Studio = Dateigroesse):
- [x] **Respawn 5 s +/- 0,2 s:** Tod -> Charakter mit HRP: 5,047 / 5,014 / 5,148 / 4,931 s (zuvor 5,33-5,35). Position (-150, 103, 0) = Spawn Rot + 3, Team Rot.
  Hinweis: ohne Messwert (erster Respawn nach Start) greift die Annahme 0,3 s; ohne diese Annahme war der erste Respawn 5,33 s.
- [x] **Spawnschutz:** `TakeDamage(50)` direkt nach Respawn: HP 100 (4 von 4); ForceField verschwindet nach ~2,02-2,03 s, danach `TakeDamage(10)` -> HP 90.
- [x] **`RespawnAt`:** 1 s nach Tod Restzeit 4,02 s, nach Respawn nil.
- [x] **`RespawnDelay = 1`** (temporaer in `src/shared/Data/Match.luau`, zusammen mit `MatchDuration = 15`): 1,005 s. Datei danach per `git checkout --` zurueckgesetzt (MD5 identisch zu HEAD, `git status` ohne Match.luau).
- [x] **`Ended` ohne Respawn:** Tod in `Ended`, nach 3 s derselbe tote Charakter, `RespawnAt` nil.
- [x] **Naechster Zyklus:** (a) lebender Spieler (HP auf 50 gesetzt, nach (0,200,0) versetzt) bleibt derselbe Charakter, `CharacterAdded` x0, HP 100, ForceField vorhanden, Position (-150, 103, 0);
  (b) toter Spieler ohne Team (Zuschauer-Simulation) wird in `Countdown` genau einmal neu geladen und hat HRP.
- [x] **Console:** 6 Playtest-Starts (Start/Stop wiederholt, teils mit sofortigem `Countdown` durch `MinPlayersToStart = 1`): keine Infinite-yield-Warnungen, keine Errors. Nur die 3 bekannten `ContentId rbxassetid://203785492`-Warnungen (nicht von T-018, siehe T-015 bis T-017).
- Nicht geprueft: mehr als ein Spieler (Studio-Playtest mit 1 Spieler), echter Zuschauer mit Team-Voll-Situation.

## Review Runde 2 (2026-12-14)
Urteil: FREIGEGEBEN

Geprüft: `git diff a142b55..81678a6` (nur `src/server/Match/RespawnService.luau` + Task-Datei), vollständiger Stand von RespawnService und
`MatchService.moveToSpawn`. Studio-Quelltext = Dateistand (RespawnService 7736, MatchService 7250, Server-Init 485, Match-Daten 434 Zeichen, LF).
Vier Playtest-Starts über das Studio-MCP. Für `RespawnDelay = 1` / `MatchDuration = 15` wurde `src/shared/Data/Match.luau` temporär geändert,
danach `git checkout --` (git status ohne Match.luau, Studio-Source wieder 434 Zeichen, `RespawnDelay = 5`, `MatchDuration = 180`).

### Mängel aus Runde 1
1. Doppeltes `LoadCharacter` beim Start – **behoben.** `loading[player]`-Merker plus: lebende Spieler werden beim Zyklusstart nicht neu geladen.
   3 Playtest-Starts ohne Aktion: keine Infinite-yield-Warnung, 0 zusätzliche `CharacterAdded` in den ersten 10 s.
2. Respawn-Dauer – **behoben** (siehe Messungen). Bewertung der Lösung unten.
3. Zuschauer stirbt in `Ended` – **behoben** (`respawnAll` lädt jeden toten/charakterlosen Spieler, unabhängig vom Team; per Code geprüft,
   Zuschauer im 1-Spieler-Playtest nicht nachstellbar).
4. `moveToSpawn` öffentlich – **erledigt**, wird jetzt in `respawnAll` genutzt.

### Akzeptanzkriterien
- [x] **Respawn nach 5 s ± 0,2 s am Team-Spawn – erfüllt.** Tod → neuer Charakter mit HRP: 5,047 / 5,030 / 5,015 / 5,046 s
  (erste Messung mit Annahmewert 0,3 s, danach gemessener Vorlauf). Position (-150, 103, 0) = Spawn Rot + 3, Team Rot.
- [x] **Spawnschutz – erfüllt.** `TakeDamage(50)` direkt nach Respawn: HP 100, ForceField `SpawnProtection` vorhanden.
  `TakeDamage(1)` alle 0,05 s: erster wirksamer Treffer nach 2,02 s.
- [x] **`RespawnAt` – erfüllt.** 1 s nach Tod Restzeit 4,00 / 4,02 / 4,00 / 4,02 s, nach Respawn nil.
- [x] **`RespawnDelay = 1` – erfüllt.** 1,028 / 1,031 / 1,032 s.
- [x] **`Ended` kein Respawn, nächster Zyklus spawnt alle neu – erfüllt.** Tod 0,5 s nach `Ended`: nach 3 s gleicher toter Charakter, `RespawnAt` nil,
  0 `CharacterAdded`. Bei `Countdown` genau 1 neuer Charakter, HP 100, am Team-Spawn, ForceField aktiv.
  Lebender Spieler (HP 50, nach (0, 200, 0) versetzt) bei `Countdown`: gleicher Charakter, 0 `CharacterAdded`, HP 100, Position (-150, 103, 0),
  ForceField nach 2,5 s wieder weg.
- [x] **Console – erfüllt.** 4 Starts: nur die 3 bekannten `ContentId rbxassetid://203785492`-Warnungen (nicht von T-018), keine Errors,
  keine Infinite-yield-Warnungen.

### Bewertung der Respawn-Dauer-Lösung
- Korrekt: `RespawnAt` bleibt `Tod + RespawnDelay`; Ladestart = `RespawnDelay - lead`, `lead` auf [0, `MAX_LOAD_LEAD`] begrenzt,
  `math.max(0, …)` schützt bei `RespawnDelay < lead`. Erste (kalte) Ladung zählt nicht. Token-Prüfung bleibt intakt.
- Konstanten: `ASSUMED_LOAD_TIME = 0.3` und `MAX_LOAD_LEAD = 1` sind benannte, kommentierte Modulkonstanten. Sie sind technische
  Kompensation, kein Balancing → Modul statt `Data` ist vertretbar.
- Datenänderung: `RespawnDelay` wird bei jedem Tod frisch gelesen, 1 s funktioniert (gemessen).
- Schwäche: nur der letzte Messwert wird verwendet (siehe Mangel unten).

### Mängel
**kritisch:** keine. **wichtig:** keine.

**klein**
- `src/server/Match/RespawnService.luau:72-77` – Verlässt der Spieler während `LoadCharacter` (~0,3 s), räumt `onPlayerRemoving` die Tabellen auf,
  danach schreibt der zurückkehrende Thread aber `hasLoaded[player] = true` (und ggf. `loadDurations[player]`) → der Player bleibt als Schlüssel
  dauerhaft in der Tabelle (kleines Leak pro solchem Leave). Lösung: direkt nach dem `pcall` `if player.Parent ~= Players then return end`
  (oder `loading[player] == nil`-Prüfung als Abbruch nutzen).
- `src/server/Match/RespawnService.luau:75` + `:101` – Ein einzelner Ausreißer (z. B. 1 s Avatar-Laden bei Netzproblem) setzt den Vorlauf für den
  nächsten Respawn auf bis zu 1 s → dieser erscheint ~0,7 s zu früh (4,3 s). Lösung: geglätteten Wert verwenden, z. B.
  `loadDurations[player] = old * 0.7 + neu * 0.3` (Faktor als benannte Konstante), oder `MAX_LOAD_LEAD` auf ~0,5 s senken.
- `src/server/Match/RespawnService.luau:66` – `RespawnAt` wird beim (vorgezogenen) Ladestart gelöscht, also ~0,3 s vor dem angezeigten Zeitpunkt.
  Für die spätere Countdown-UI kosmetisch (Sprung von 0,3 auf weg); erst beim Respawn-UI-Task relevant, dort ggf. erst nach `LoadCharacter` löschen.
- Nicht geprüft (1-Spieler-Studio): zwei Spieler gleichzeitig, echter Zuschauer bei vollen Teams.
