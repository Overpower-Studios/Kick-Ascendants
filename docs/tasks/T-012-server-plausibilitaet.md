# T-012: Server-Plausibilitätsprüfung für den Flug

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-012-server-plausibilitaet
- **Abhängig von:** T-007 (Haken), T-011 (Arena-Grenzen), T-102/T-103 (Segelabstieg/Sturzflug), T-105 (Boden-Schwung), T-106 (absolute Klemme);
  Fabians T-015 (`Remotes.luau`), T-017 (`MatchService.moveToSpawn`, Phasen), T-018 (`RespawnService`) – alle gemerged
- **GDD-Abschnitt:** docs/design/GDD.md#grundprinzip

## Ziel
Der Server erkennt unplausible Bewegungen (zu schnell, Teleport, weit ausserhalb der Arena) und setzt den
Spieler zurück. Wer unter die Absturzgrenze fällt, wird auf einen Spawnpunkt gesetzt. Normale Spieler – auch mit
hohem Ping, auch beim Laufen, Springen, Fallen und im Segelabstieg – werden dabei nie korrigiert.

## Umfang
- Server-Modul `FlightValidator`: prüft alle `Validation.CheckInterval` Sekunden jeden Spieler-HumanoidRootPart.
- Der Server kennt den Bewegungszustand des Clients **nicht** (das Attribut `MovementState` ist nur lokal) und
  prüft deshalb zustandsunabhängig gegen das höchste in irgendeinem Zustand mögliche Tempo.
- Erlaubte Strecke pro Intervall = `MaxPlausibleSpeed × Intervall + Validation.ExtraDistancePerInterval`, wobei
  `MaxPlausibleSpeed = Momentum.AbsoluteMaxSpeed × Validation.SpeedToleranceFactor` = 150 × 1,25 = **187,5 Studs/s**.
  Begründung: Seit dem Schwung-Modell (T-106) klemmt der Client den **Gesamtvektor** immer auf
  `Momentum.AbsoluteMaxSpeed` (150) – inklusive Haken (140), Schub auf Schwung (max. 115), Sturz (max. 100), Flug
  schräg mit Sinken (bis 105) und aller Kombinationen aus Impuls + Restschwung (vorher gerechnet bis 175). Die
  frühere Liste einzelner Kombinationen entfällt; es gibt genau einen Wert. (Tempo-Multiplikator kommt in T-014.)
  - Alle Blends/Rampen interpolieren nur zwischen bestehenden Geschwindigkeiten; dass Schwung das Tempo **länger**
    hoch hält, ist für eine Tempo-Grenze unerheblich. Trotzdem im Playtest prüfen (siehe Kriterien).
- Fallen: Mit `States.AutoCatchFall = true` bleibt die Fallgeschwindigkeit klein (Auffangen ab 8 Studs Fallhöhe,
  T-102). Ist der Schalter `false`, muss die Prüfung zusätzlich eine Abwärtsbewegung bis zur Fallgeschwindigkeit
  aus `workspace.Gravity` und `ArenaConfig.MaxHeight` erlauben – beide Fälle unterstützen.
- Harte Arena-Grenze: Position weiter als `ArenaConfig.HardLimitMargin` seitlich oder oben ausserhalb der weichen Grenze = Verstoss.
- **Server-Teleport-Modul** `src/server/Movement/ServerTeleport.luau` (neu, ohne Abhängigkeit auf Match-Code, damit
  kein Require-Kreis entsteht): `ServerTeleport.teleport(player, cframe)` setzt die CFrame des Charakters, meldet dem
  `FlightValidator` „neue gültige Position“ (Signal im Modul) und schickt `MovementCorrection(cframe, "Teleport")` an
  den Client. Der Client setzt daraufhin Position, `currentVelocity = 0` (kein Schwung über den Teleport hinweg, als
  Impuls markiert) und den Zustand `Ground`. Einziger Weg, wie Server-Code Spieler versetzen soll.
  Öffentliches Server-Signal `ServerTeleport.Teleported(player, fromPosition, toPosition)` – u. a. für Fabians
  Kristall-Pickup (T-019, Segment-Abstandstest): Er muss nach einem Teleport den Segment-Start neu setzen, sonst
  sammelt die gedachte Linie vom Absturzort zum Spawn Kristalle ein. Ebenso feuert der Validator das Signal bei
  `MovementCorrection(…, "Correction")`.
- **Absturzgrenze** (entschieden GDD F17): Höhe < `ArenaConfig.MinHeight` → sofort (ohne Verstoss-Zählung) an den
  Team-Spawn zurücksetzen, ohne Tod, kein Warn-Log (normales Spielgeschehen). Weg: `MatchService.moveToSpawn(player,
  character)` aus Fabians T-017 (nur aufrufen, nicht ändern). Spieler ohne Team (Zuschauer) oder ohne gefundenen Spawn:
  `ServerTeleport.teleport` auf `ArenaConfig.FallbackSpawnPosition`.
  Zusätzlich feuert der Validator das Server-Signal `FlightValidator.FellOut(player, position)`, damit der
  Kristall-Modus darauf reagieren kann (GDD F32, entschieden 2026-12-15: getragene Kristalle fallen wie beim Tod;
  umgesetzt von Fabian in T-033). Dieser Task reagiert selbst nicht darauf. `position` = letzte Position des
  Spielers beim Erkennen des Absturzes (liegt unter `MinHeight`; T-033 klemmt sie selbst auf `TestArena.Bounds`).
- Erst nach `Validation.ViolationsBeforeCorrection` Verstössen in Folge: Korrektur auf die letzte gültige Position
  über `MovementCorrection(cframe, "Correction")`; Client setzt Position und Geschwindigkeit zurück, Zustand bleibt.
- **Remote `MovementCorrection`** im **bestehenden** `src/shared/Remotes.luau` (Fabians T-015) ergänzen, nach dem dort
  dokumentierten Muster: Feld in `RemotesMap` **und** Eintrag im Literal, Kommentarzeile im Kopf
  („Server -> Client: Ziel-CFrame + Grund `Correction`/`Teleport`“). Kein neues Remotes-Modul. Shared-Änderung → im PR erwähnen.
- **Respawn und Spawn-Versetzung durch Fabians Code sind kein Verstoss:**
  - Neuer Charakter (`CharacterAdded`, Respawn aus `RespawnService`): letzte gültige Position verwerfen und für
    `Validation.SpawnGraceTime` keine Prüfung (deckt das `PivotTo` an den Team-Spawn kurz nach dem Spawn ab).
  - Zyklusstart (`MatchService.PhaseChanged` → `Countdown`): `MatchService` versetzt **lebende** Spieler per `PivotTo`
    an den Spawn. Lösung: In `MatchService.moveToSpawn` wird die Zeile `character:PivotTo(CFrame.lookAt(position,
    center))` durch `ServerTeleport.teleport(player, CFrame.lookAt(position, center))` ersetzt.
    **Ausdrückliche Erlaubnis (Fabian, 2026-12-15):** Diese eine Zeile in `src/server/Match/MatchService.luau` darf in
    diesem PR geändert werden (plus der nötige `require` von `ServerTeleport`); sonst nichts in `src/server/Match/`.
    Server-Code versetzt Spieler künftig nur über `ServerTeleport`. (Der frühere Fallback ohne Zustimmung entfällt.)
- Verstösse werden mit Spielername und Messwert per `warn` geloggt (kein Kick, kein Bann).
- **Nicht** Teil dieses Tasks: Prüfung der Schubenergie (GDD F6), Kampf-Validierung, Tempo-Multiplikator (T-014).

## Betroffene Dateien (geplant)
- `src/server/Movement/FlightValidator.luau` (neu)
- `src/server/Movement/ServerTeleport.luau` (neu)
- `src/server/init.server.luau` (gemeinsam genutzt: nur eine Zeile `FlightValidator.start()` nach `RespawnService.start()`)
- `src/shared/Remotes.luau` (bestehend, `MovementCorrection` ergänzen – shared, im PR erwähnen)
- `src/shared/Data/FlightConfig.luau`, `src/shared/Data/ArenaConfig.luau` (neue Werte, shared)
- `src/client/Movement/FlightController.luau` (auf `MovementCorrection` reagieren)
- `src/server/Match/MatchService.luau` – eine Zeile in `moveToSpawn` + `require` (Fabians Erlaubnis vom 2026-12-15, siehe Umfang; im PR erwähnen)

## Abstimmung mit Fabian (geklärt 2026-12-15)
- `MatchService.moveToSpawn` → `ServerTeleport.teleport`: **ja**, in diesem PR (eine Zeile).
- Getragene Kristalle beim Absturz (GDD F32): fallen wie beim Tod; Fabian setzt das in T-033 über `FellOut` um.
  Ebenso den Segment-Reset des Kristall-Pickups bei `ServerTeleport.Teleported` (T-033). Dieser Task muss beide
  Signale nur bereitstellen.

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] 2 Minuten normales Fliegen mit allen Manövern (Schub-Ketten, Haken, Kehre, Randzone): kein einziges Warn-Log, keine Korrektur.
- [ ] 2 Minuten am Boden: Laufen, Springen, Schub und Haken am Boden, Abheben, Segelabstieg aus 250 Studs Höhe, von einem 60-Studs-Turm laufen: kein Warn-Log, keine Korrektur.
- [ ] Senkrecht nach unten schauen, W + Strg (Sturz im Flug bis 100), in 200 Studs Höhe Doppeltipp und sofort Haken (Q + D): Overlay nie > 150, keine Korrektur.
- [ ] Schwung-Kette: Sturzflug bis 100 → Ausklinken → Schub (115) → Haken → Schub: keine Korrektur, Overlay nie > 150.
- [ ] Schub am Boden, direkt danach Doppeltipp (Abheben mit Überschuss-Schwung) und Schub im Flug: keine Korrektur.
- [ ] Aus 280 Studs Höhe voller Sturzflug bis zum Boden, mehrmals mit Haken und Schub während des Sturzflugs, dann Ausklinken mit Schwung kurz über dem Boden und sofort Schub: keine Korrektur, kein Warn-Log.
- [ ] Mit `States.AutoCatchFall = false` (lokal, nicht committen) aus 250 Studs Höhe in den Bodengang wechseln und frei fallen: keine Korrektur.
- [ ] Auf der Baseplate (Y ≈ 0) laufen löst **keine** Rücksetzung aus.
- [ ] Testarena (Fabians T-016): ausserhalb der Baseplate (z. B. bei x = 300) absinken bis unter `MinHeight`: Spieler steht innerhalb von 1 s auf dem Spawn **seines Teams**, Zustand `Ground`, Tempo 0 (kein Weitergleiten), lebt, kein Warn-Log; `FlightValidator.FellOut` feuert genau einmal (temporäres Server-Script).
- [ ] Gleiches als Spieler ohne Team (per Command Bar `player.Team = nil`): Spieler steht auf `FallbackSpawnPosition`.
- [ ] Kristall-Pickup (Fabians T-019, gemerged): Absturz unter `MinHeight` an einer Stelle, deren gerade Linie zum eigenen Team-Spawn durch eine Kristall-Reihe führt: Danach ist `CarriedCrystals` unverändert (kein Einsammeln entlang der Teleport-Linie). Gleiches für eine Cheat-Korrektur.
- [ ] Respawn über Fabians `RespawnService` (Command Bar `Health = 0`), 5× hintereinander: kein Verstoss, kein Warn-Log.
- [ ] Zyklusstart: Mit Schwung (≥ 80 Studs/s) fliegen, während `Countdown` beginnt (`MinPlayersToStart = 1`, `MatchDuration` lokal auf 15): kein Verstoss, kein Warn-Log; Spieler steht danach mit Tempo 0 im Zustand `Ground` auf dem Spawn (über `ServerTeleport`).
- [ ] Gleiches mit Studio-Netzwerksimulation (Incoming Replication Lag 0,25 s): keine Korrektur.
- [ ] Cheat-Simulation Teleport: in der Client-Command-Bar den eigenen HumanoidRootPart um 300 Studs versetzen → Server loggt Verstoss; bei 3-maliger Wiederholung binnen 1 s wird der Spieler an die letzte gültige Position zurückgesetzt.
- [ ] Client setzt per Command Bar die `LinearVelocity` auf 400 Studs/s und hält sie: nach ≤ 1 s Korrektur (Spieler zurückgesetzt, Warn-Log mit Tempo).
- [ ] Spieler per Client-Command-Bar 200 Studs über `MaxHeight` teleportiert: Korrektur nach ≤ 1 s.
- [ ] Respawn löst keinen Verstoss aus.
- [ ] Ordner `ReplicatedStorage.Remotes` enthält `MovementCorrection` **und** weiterhin `MatchEnded`, `CrystalFeedback`, `VaultAlert`; Strict-Typecheck von `Remotes.luau` ohne Fehler.
- [ ] Keine Errors in der Console (Warnings nur die beabsichtigten Verstoss-Logs).

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` / `ArenaConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Validation.SpeedToleranceFactor | 1,25 | Planner (Tuning) |
| Validation.CheckInterval | 0,25 s | Planner (Tuning) |
| Validation.ExtraDistancePerInterval | 10 Studs | Planner (Tuning) |
| Validation.ViolationsBeforeCorrection | 3 | Planner (Tuning) |
| ArenaConfig.HardLimitMargin | 60 Studs | Planner (Tuning) |
| Validation.SpawnGraceTime | 1,0 s | Planner (Tuning; deckt `LoadCharacter` + `PivotTo` aus Fabians Respawn ab) |
| ArenaConfig.FallbackSpawnPosition | (0, 5, 0) – auf der Baseplate | Planner (Platzhalter) |
| ArenaConfig.MinHeight | **−50 Studs** (Absturzgrenze; in diesem Task von 10 auf −50 ändern, weil die Baseplate bei Y ≈ 0 liegt und Spieler sonst beim Laufen zurückgesetzt würden) | Planner (Tuning, Platzhalter) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
