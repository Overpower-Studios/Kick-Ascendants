# T-017: Match-Grundgerüst (Teams, Phasen, Timer)

- **Status:** freigegeben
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

## Review (2026-12-14)
Urteil: FREIGEGEBEN

Geprüft: Commit f5a766f (MatchService.luau neu, init.server.luau, Data/Match.luau). Studio hatte den
Dateistand bereits (MatchService-Quelle byte-gleich mit der Datei, 7217 Bytes), daher kein `rojo serve` nötig.
Eigener Playtest mit 1 Spieler, Server-Kontext per `execute_luau`; keine Datendateien geändert.

### Akzeptanzkriterien
- **4 Spieler, je 2 pro Team, Spawn am Team-Spawn – erfüllt (Logik), Mehrspieler manuell offen.**
  Real: 1 Spieler -> Team „Rot“, Charakter bei (-150, 103, 0) = Rot-Spawn. Teams „Rot“ (Tr. Red) / „Blau“
  (Royal blue), `AutoAssignable = false`. Zuteilungslogik (`pickTeam`/`assignTeam`/`fillFreeSlots`)
  wortgleich isoliert mit Fake-Teams nachgestellt: 4 Spieler -> Rot 2 / Blau 2 (abwechselnd).
  Spawn erfolgt pro Spieler über denselben `CharacterAdded`-Pfad, daher für Spieler 2–4 gleich.
  Offen für menschliche Abnahme: Studio „Local Server“ mit 4 Clients.
- **Spieler über 2 × TeamSize bleibt Zuschauer – erfüllt (Logik), manuell offen.** Simulation: 9 Spieler bei
  TeamSize 4 -> Spieler 9 ohne Team; 3 Spieler bei TeamSize 1 -> Spieler 3 ohne Team. Geht ein Teamspieler,
  rückt der Zuschauer nach (simuliert: Spieler 9 -> Rot).
- **MatchPhase-Wechsel – erfüllt.** Gemessen: Countdown -> Running (3,41 s) -> Ended (183,42 s) -> nach 10,02 s
  neuer Zyklus (Countdown 193,44 s) -> Running (198,45 s). `Waiting` wird im Zyklus nur für 0 Frames gesetzt
  und ist für Attribut-Beobachter nicht sichtbar (Signal liest bereits `Countdown`); sichtbar ist es nur, solange
  `MinPlayersToStart` nicht erreicht ist. Im Task so dokumentiert, `PhaseChanged` feuert korrekt mit Argumenten.
- **MatchTimeLeft 180 -> 0, Dauer 180 s ± 1 s – erfüllt.** Volle Messung: 180 bei 3,41 s, 1 bei 182,42 s,
  Ended bei 183,42 s = 180,01 s. Ticks exakt im 1-s-Raster (Zwischenstände 150/120/90/60/30 bei 33,43 / 63,43 /
  93,43 / 123,42 / 153,42 s), kein Drift. Siehe kleiner Mangel zum Wert 0.
- **MatchDuration = 30 -> Running 30 s – erfüllt (Code + Messung).** Nicht selbst mit 30 nachgemessen; die Dauer
  wird pro Zyklus direkt aus `MatchData.MatchDuration` gelesen (Z. 197), und die 180-s-Messung belegt, dass der
  Datenwert verwendet wird. Implementer-Messung mit 30 s liegt vor.
- **Beitritt während Running -> kleineres Team – erfüllt (Logik), manuell offen.** `PlayerAdded` -> `assignTeam`
  ist phasenunabhängig; Simulation Rot 2 / Blau 1 -> nächster Spieler Blau.
- **Keine Errors/Warnings – erfüllt.** Console: nur 3× `ContentId rbxassetid://203785492 failed`, ID kommt in
  `src/` nicht vor (Studio-/Avatar-Altlast, nicht T-017).

Zusätzlich geprüft:
- Charakter-Tod während Running: Respawn landet über `CharacterAdded` wieder am Rot-Spawn (getestet, Charakter
  vorher nach (50, 150, 50) versetzt). Kein Error.
- Spieler verlässt: `characterConnections` wird getrennt, Platzvergabe per `task.defer` nach dem Abgang (Team
  zählt den Gehenden dann nicht mehr). Countdown bricht bei Unterschreitung von `MinPlayersToStart` nach
  Waiting ab; Running läuft auch ohne Spieler zu Ende (für Prototyp ok).
- `--!strict`, Services oben, nur `task.*`, Schleifen alle an `runId` gebunden, `stop()` trennt alle
  Verbindungen und zerstört Teams. Keine Remotes, kein Client-Input -> keine Exploit-Fläche.
- Ownership: nur `src/server/Match/` (Fabian) und `src/shared/Data/Match.luau` (gemeinsam, im Task vermerkt;
  im PR-Text erwähnen). Scope eingehalten. IP: keine Original-Namen/-Inhalte.

### Mängel (nach Schwere: kritisch / wichtig / klein)
Kritisch: keine. Wichtig: keine.
- klein – `src/server/Match/MatchService.luau:99` – Arena-Mitte als `Vector3.new(0, position.Y, 0)` hart codiert,
  obwohl `ArenaConfig.Center` existiert (Magic Number). Vorschlag: `Vector3.new(ArenaConfig.Center.X, position.Y,
  ArenaConfig.Center.Z)`.
- klein – `src/server/Match/MatchService.luau:165` – `MatchTimeLeft = 0` wird im selben Frame von
  `setPhase("Ended", EndScreenDuration)` überschrieben; Clients/Listener sehen nie 0, sondern 1 -> Phase Ended.
  Für UI unkritisch (Phasenwechsel ist das Signal). Falls 0 sichtbar sein soll: Wert 0 bis zum Phasenwechsel
  stehen lassen ist nicht möglich ohne Verzögerung; besser im UI-Task festhalten, dass Ende = Phasenwechsel.
- klein – `src/server/Match/MatchService.luau:192` – `Waiting` ist im Zyklus nicht beobachtbar (siehe oben).
  Akzeptiert, da dokumentiert; Hinweis für UI-Tasks, nicht auf `Waiting` zwischen Zyklen zu warten.
- Hinweis Planner (kein Mangel dieses Tasks): Beim neuen Zyklus werden Spieler weder zurück an den Team-Spawn
  gesetzt noch Teams neu ausgeglichen (z. B. nach Abgängen 4v2). Gehört zu T-018/T-027 oder einem Rundenstart-Task.
