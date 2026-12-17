# T-012: Server-Plausibilitätsprüfung für den Flug

- **Status:** freigegeben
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
- [ ] Baseplate (Y ≈ 0): **abhängig von Entscheidung M3** (offene Frage unten). Mit aktiver Arena Crosswind/Ringwall ist die Baseplate unerreichbar (Sicherheitsboden Y 20 bzw. Ringwall-Boden Y 100 liegen darüber), Kriterium dort gegenstandslos. Nur für TestArena (nicht aktiv) relevant: mit `MinHeight = 10` löst jede Landung auf der Baseplate eine Absturz-Rücksetzung aus.
- [ ] Testarena (Fabians T-016): ausserhalb der Baseplate (z. B. bei x = 300) absinken bis unter `MinHeight`: Spieler steht innerhalb von 1 s auf dem Spawn **seines Teams**, Zustand `Ground`, Tempo 0 (kein Weitergleiten), lebt, kein Warn-Log; `FlightValidator.FellOut` feuert genau einmal (temporäres Server-Script).
- [ ] Gleiches als Spieler ohne Team (per Command Bar `player.Team = nil`): Spieler steht auf `FallbackSpawnPosition` (Runde 2: (0, 250, 0), über der Mittelsäule).
- [ ] Schonfrist-Missbrauch (Review K1): Client setzt sich auf Y < 10 (Absturz) und danach sofort weit weg (z. B. gegnerischer Hort): Korrektur auf den Spawn bzw. Verstoss-Logs, kein freier Teleport.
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
| ArenaConfig.FallbackSpawnPosition | ~~(0, 5, 0)~~ → Runde 2: **(0, 250, 0)** (siehe Umsetzung K2) | Planner (Platzhalter) |
| Validation.ReplicationSlack | 0,4 s (Runde 2, neu) | Implementer (Tuning) |
| Validation.CoordinateLimit | 1e6 (Runde 2, neu, ersetzt die Magic Number) | fest |
| ArenaConfig.MinHeight | **−50 Studs** (Absturzgrenze; in diesem Task von 10 auf −50 ändern, weil die Baseplate bei Y ≈ 0 liegt und Spieler sonst beim Laufen zurückgesetzt würden) | Planner (Tuning, Platzhalter) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Stand:** umgesetzt und statisch geprüft (Rojo-Build fehlerfrei, Rechnungen unten). **Kein Playtest** – es gab im Lauf kein
Studio-MCP. Kein Akzeptanzkriterium ist als im Spiel geprüft markiert; Patrick prüft sie mit der Anleitung unten (Kästchen oben bleiben leer).

### Geänderte Dateien
- neu `src/server/Movement/ServerTeleport.luau` – `teleport(player, cframe, reason?)` (PivotTo, Geschwindigkeit 0, `MovementCorrection` an den Client, Signal `Teleported(player, from, to)`); Gründe `"Teleport"` (Standard) / `"Correction"`.
- neu `src/server/Movement/FlightValidator.luau` – Prüfung per Heartbeat alle `Validation.CheckInterval`, Signal `FellOut(player, position)`, `start()/stop()`.
- `src/server/init.server.luau` – eine Zeile `require(script.Movement.FlightValidator).start()` nach `RespawnService.start()`.
- `src/server/Match/MatchService.luau` (**Fabians Erlaubnis, nur das**): `require` von `ServerTeleport` + die eine Zeile in `moveToSpawn` (`character:PivotTo(...)` -> `ServerTeleport.teleport(player, ...)`).
- **Shared:** `src/shared/Remotes.luau` (`MovementCorrection` in Kommentar, `RemotesMap`, Literal), `src/shared/Data/FlightConfig.luau` (`Validation.SpawnGraceTime = 1.0` + Typ), `src/shared/Data/ArenaConfig.luau` (`FallbackSpawnPosition` + Typ).
- `src/client/Movement/FlightController.luau` – neu `ApplyCorrection(cframe)` (Position, Ist-/Soll-Tempo 0, Rampe/Override/Auslauf/Blend/Bremse verworfen, Blick aus dem CFrame).
- `src/client/Movement/MovementState.luau` – Handler für `MovementCorrection`: `"Teleport"` -> Zustand Ground (Segelabstieg zurückgesetzt, Tempo 0); `"Correction"` -> Zustand bleibt, Tempo 0. (Der Task nannte nur den FlightController; der Zustandswechsel gehört aber MovementState.)

### Abweichungen / Anpassungen an main
- **`MinHeight` unverändert (10)**, wie angewiesen (Entscheidung M3 offen). Der Validator liest den Wert nur aus `ArenaConfig`. Folge: Alles unter Y 10 gilt als Absturz – auch die Baseplate (Oberkante Y 0). Das Kriterium „Baseplate laufen löst keine Rücksetzung aus“ ist damit mit dem jetzigen Wert **nicht erfüllbar**; Spieler dort werden zurückgesetzt (siehe Notizen).
- **Arena:** Der Task spricht von `TestArena`; verwendet wird die aktive Arena indirekt: Team-Spawn über `MatchService.moveToSpawn` (liest `Active`), Rückfall ohne Team: erster Part in `Workspace.Arena.Spawns`, erst dann `ArenaConfig.FallbackSpawnPosition`. Der Task-Startwert (0, 5, 0) hätte mit `MinHeight = 10` sofort wieder einen Absturz ausgelöst, und (0, 150, 0) liegt in Kreuzwind im Achsturm – deshalb dieser Weg; der Config-Wert (0, 150, 0) ist nur der letzte Rückfall (Platzhalter).
- Kein Spawn gefunden: `moveToSpawn` meldet das nicht zurück (nicht ändern). Der Validator erkennt es daran, dass die Position nach dem Aufruf noch unter `MinHeight` liegt, und nutzt dann den Rückfall.
- **Schonfrist** (`SpawnGraceTime`) gilt zusätzlich nach **jeder** `ServerTeleport`-Versetzung und Korrektur (nicht nur nach `CharacterAdded`): verhindert, dass ein noch nicht angekommener Client-Stand (alte Position) einen zweiten Absturz/Verstoss auslöst und `FellOut` doppelt feuert.
- **Streckenbasis** ist die letzte *gültige* Position mit der Zeit seit dieser (nicht Probe zu Probe): ein dauerhafter Verstoss bleibt einer, und ein einzelner Jitter-Ausreisser heilt sich selbst (erlaubte Strecke wächst mit der Zeit).
- `FellOut`: Es lauscht heute **niemand** darauf (T-033 ist nicht auf main; `CrystalDrops.spawnDrops` behandelt Y < `MinHeight` als Abgrund und verteilt die Kristalle an Fundorte, hört aber nicht auf `FellOut`). Keine Änderung an Fabians Code; die Signale `FellOut` und `ServerTeleport.Teleported` stehen bereit. Kein Warn-Log beim Absturz.

### Tempo-Limit gegen die echten Werte (Rechnung)
- `MaxPlausibleSpeed = Momentum.AbsoluteMaxSpeed (150) x SpeedToleranceFactor (1,25) = 187,5 Studs/s`; erlaubt pro Prüfung `187,5 x Zeit + 10`. Bei 0,25 s: 56,9 Studs (Soll-Maximum 150 x 0,25 = 37,5).
- Einzelwerte alle <= 150: Haken `Dash.Speed/GroundSpeed` 140, Schub `max(Boost.Speed 110, MaxDiveSpeed 100 + MomentumBonus 15) = 115`, Boden-Schub 110, Sturz 100; `FlightConfig` prüft das per Assert. Die Klemme `Momentum.ClampAbsolute` läuft in `step()` **nach** `ArenaBounds.Apply`.
- Arena-Rückdruck (T-011): `ArenaBounds.Apply` hebt das Tempo nie über `max(Tempo davor, BaseSpeed)` (Schwung-Deckel), `ReturnSpeed 8` begrenzt nur die Rückdrift; `PushbackAcceleration 360` x Frame = ca. 6 Studs/s pro Frame. Der Rückdruck kann also die 150 nicht überschreiten und zählt nie als Verstoss. Harte Grenze: horizontal `Radius + HardLimitMargin` = 460 Studs vom Mittelpunkt, Höhe `MaxHeight + 60` = 360; die weiche Randzone endet bei 400 / 300, Rückdruck hält Spieler davor.
- Fallen mit `AutoCatchFall = true`: Auffangen ab 8 Studs Fallhöhe, Fallgeschwindigkeit dabei höchstens sqrt(2 x 196,2 x 8) = 56 Studs/s, weit unter dem Limit. Mit `AutoCatchFall = false` kommt für Abwärtsbewegung `sqrt(2 x Gravity x (MaxHeight - MinHeight))` = sqrt(2 x 196,2 x 290) = 337 Studs/s dazu (Gravity wird zur Laufzeit gelesen).
- Kehre/Bremse/Gleiten senken nur Tempo. Respawn und Versetzungen: Schonfrist.

### Runde 2 (Review 2026-12-17, Runde 1) – Änderungen
Stand: statisch geprüft (Rojo-Build fehlerfrei, kein Studio-MCP, kein Playtest, Strict-Typecheck nicht ausführbar). Die Abschnitte oben beschreiben Runde 1; wo sie abweichen, gilt dieser Abschnitt (insbesondere: Schonfrist, Streckenbasis, Fallback-Spawn).

Geänderte Dateien: `src/server/Movement/FlightValidator.luau` (neu geschrieben), `src/server/Movement/ServerTeleport.luau`, `src/shared/Data/FlightConfig.luau` (`ReplicationSlack`, `CoordinateLimit`; shared), `src/shared/Data/ArenaConfig.luau` (`FallbackSpawnPosition`; shared), `src/client/Movement/MovementState.luau` (`OnCorrection`-Rückrufe), `src/client/Movement/Boost.luau`, `src/client/Movement/Dash.luau`.

- **K1 (Schonfrist):** `lastValid` wird nie mehr verworfen. `onTeleported` setzt Basis = Ziel, Ueberschuss 0, Zeit = Teleportzeit, merkt den alten Standort (`graceFrom`). In der Schonfrist wird nur eine Probe ignoriert, die **näher am alten Standort als am Ziel** liegt (Client hat die Versetzung noch nicht übernommen); jede andere Probe läuft normal gegen das Ziel (Tempo, harte Grenze, Absturz). Neuer Charakter (`CharacterAdded`, jetzt per Verbindung statt Polling): keine Basis, während der Schonfrist keine Prüfung, bis `moveToSpawn` → `Teleported` die Basis setzt; ohne Versetzung wird die erste Position nach der Schonfrist Basis – **mit Grenzprüfung** (ausserhalb der harten Grenze: Rücksetzung an den Spawn mit Warn-Log). Absturz (Y < MinHeight) führt immer zum Spawn (Team-Spawn bzw. Fallback), nie an einen frei wählbaren Ort: kein Teleport-Vorteil. Die Cheat-Korrektur setzt auf `lastValid` zurück; dauert der Cheat an, wird er nach der Schonfrist wieder gegen das Ziel gemessen.
- **W1 (Stockungen), neues Budget-Modell:** Pro Probe zählt die Strecke zur **vorigen Probe**; Budget `maxPlausibleSpeed × tatsächlich vergangene Zeit`, Mehrstrecke wird als `excess` aufsummiert (nie < 0). Verstoss, wenn `excess > MaxPlausibleSpeed × ReplicationSlack + ExtraDistancePerInterval` = 187,5 × 0,4 + 10 = **85 Studs**. Fall-Zuschlag nur auf die Abwärtskomponente (K3), die Horizontale wird nie erhöht.
  - Rechnung Stockung 0,5 s bei 150 Studs/s (Probe alle 0,25 s): 2 Proben ohne Bewegung (excess bleibt 0), dritte Probe 150 × 0,75 = 112,5 Studs, Budget 187,5 × 0,25 = 46,9 → excess **65,6 ≤ 85 → keine Korrektur, kein Warn-Log**. Längste tolerierte Stockung bei 150 Studs/s: 150·S + 37,5 − 46,9 ≤ 85 → S ≤ 0,63 s. Danach baut sich der excess ab (normale Probe: 37,5 < 46,9).
  - Rechnung Speedhack 300 Studs/s dauerhaft: pro Probe +75 − 46,9 = +28,1: excess 28 / 56 / 84 / **112 (Verstoss 1, 1,0 s)** / 141 (2) / 169 (3) → Korrektur nach ≈ 1,5 s (Warn-Logs ab 1,0 s). Bei 400 Studs/s: +53/Probe → 53 / **106 (V1, 0,5 s)** / 159 (V2) / 212 (V3) → Korrektur nach **1,0 s** (Task-Kriterium ≤ 1 s erfüllt). Dauertempo ≥ 187,5 Studs/s wächst ohne Grenze (kein Dauer-Vorteil durch den Puffer, anders als der Ansatz „Strecke + Slack pro Probe“, der 600 Studs/s durchgelassen hätte).
  - Einmalsprung 300 Studs: excess 253 → Verstösse bei 3 Proben in Folge (0,75 s), Korrektur ≤ 1 s. Sprünge bis ~85 + 47 = 132 Studs gehen als einmalige Stockung durch (K4, siehe Notizen).
- **W2 (harte Grenze):** (Runde 3: ersetzt, siehe dort - Rechteck ±470 bzw. Kreis 460) horizontaler Radius = `max(ArenaConfig.Radius, Floor.Radius, BoundsRadius, Bounds-Ecken, Halbdiagonale SafetyFloor) + HardLimitMargin`, beim Start aus `Arenas/Active` berechnet (Mitte = `ArenaConfig.Center`). Crosswind: Halbdiagonale 820/2·√2 = 580,0 → Grenze **640** (vorher 460; die Sicherheitsboden-Ecken liegen bei r ≈ 580). Ringwall: max(400, 356, 334) = 400 → 460. Höhengrenze unverändert 360. Movement-Rückdruck (T-011) unverändert.
- **W3:** `MinHeight` bleibt 10 (M3 offen). Akzeptanzkriterium zur Baseplate umformuliert (oben), offene Frage unten.
- **K2:** Zuschauer ohne Team (und Team ohne Spawn) gehen nach Task auf `ArenaConfig.FallbackSpawnPosition`; die Spawn-Part-Suche entfällt (auch `SPAWN_HEIGHT_OFFSET` im Validator, K5). Wert **(0, 250, 0)**: Crosswind Achsturm-Plattform Oberkante ≈ Y 232 (Position Y 40 + Höhe 188 + Platte 4), Ringwall Kernsäule Oberkante 234 → 250 liegt frei in der Luft ca. 15 Studs darüber (Y 250 < `MaxHeight` 300, > `MinHeight`), der Zuschauer landet auf der Mittelplattform, nicht im Turm und nicht im Spawn eines Teams. Bei neuen Arenen prüfen (Kommentar in `ArenaConfig`).
- **K3:** siehe W1 (Fall-Zuschlag nur vertikal).
- **K5:** `Validation.CoordinateLimit` (FlightConfig) für Validator und `ServerTeleport`; `SPAWN_HEIGHT_OFFSET` im Validator entfernt (Fallback-Spawn-Suche entfällt); der Wert in `MatchService` bleibt unberührt.
- **K6:** `MovementState.OnCorrection(callback)`; `onCorrection` ruft die Rückrufe vor dem Setzen der Position auf. `Boost` verwirft `carry`, Tail-Timer, Schwung-Merker und beendet den Schub (`Boost.Cancel(0)`, Energie bleibt verbraucht); `Dash` beendet `IsDashing` (Abklingzeit bleibt). Der Controller löscht Override/Auslauf wie bisher.
- **K4:** nur dokumentiert, siehe Notizen.

### Runde 3 (Review 2026-12-17, Runde 2) – Änderungen
Stand: statisch geprüft (Rojo-Build fehlerfrei, kein Studio-MCP, kein Playtest, Strict-Typecheck nicht ausführbar). Wo frühere Abschnitte abweichen, gilt dieser (Schonfrist, Absturzwertung, harte Grenze).

Geänderte Dateien: `src/server/Movement/FlightValidator.luau`, `src/server/Movement/ServerTeleport.luau` (Signal `Teleported` bekommt als 4. Argument den Grund `"Teleport"|"Correction"`; bestehende Listener mit 3 Argumenten bleiben unberührt), `src/client/Movement/MovementState.luau` (nur Kommentar-Reihenfolge).

- **R2-K1 (Absturz erst nach Messung):** `checkPlayer` misst jetzt zuerst (Budget, harte Grenze, Tempo) und wertet danach den Absturz. Eine Probe unter `MinHeight` führt nur zum Spawn, wenn sie sauber gemessen ist (kein Verstoss) **und** die Probe davor ebenfalls sauber war (`wasClean = violations == 0`). Ist sie unplausibel weit weg (über Budget), zählt sie als normaler Verstoss (Warn-Log, nach 3 Verstössen Korrektur auf `lastValid`), kein Spawn-Teleport, kein `FellOut`. Folgt nach einem Verstoss eine saubere Probe unter `MinHeight` (Überschuss inzwischen abgebaut), wird sie als Verstoss „Absturz nach unplausibler Bewegung“ gezählt statt als Absturz.
  - **Schonfrist:** ignoriert wird nur eine Probe mit `|pos − graceFrom| ≤ MaxPlausibleSpeed × (now − Versetzungszeit) + excessLimit` (187,5 × t + 85 Studs; bei t = 1 s: 272,5). `graceFrom` ist die Position vor der Versetzung. Alles andere wird normal gegen das Ziel gemessen (Tempo, Grenze, Absturz). Nach einer **Korrektur** gibt es kein `graceFrom` (die Position, von der korrigiert wird, ist nicht als gültig bekannt): sofort gegen das Ziel messen, keine Dauerschleife „1 s ignoriert“. Ehrlicher Spieler mit Verzögerung: der Client fliegt bis zur Ankunft der Versetzung ≤ 150·t vom alten Standort weg, das liegt immer unter 187,5·t + 85, wird also ignoriert.
  - **Exploit aus dem Review nachgerechnet** (Basis `lastValid` = eigener Spawn S, gegnerischer Hort P unter `MinHeight`, D = |P − S| = 600 Studs als Beispiel; jede Distanz D > 226 verhält sich gleich): Probe 1: Strecke 600, Budget 187,5 × 0,25 = 46,9 → Überschuss 553 > 85 → Verstoss 1 (Warn-Log). Probe 2 (steht bei P): Überschuss 553 − 46,9 = 506 → Verstoss 2. Probe 3: 459 → Verstoss 3 → Korrektur auf S (Warn-Logs, kein `FellOut`, kein Spawn-Teleport, nicht ungemessen). Kehrt der Client vor Probe 3 nach S zurück: Probe von P nach S wieder 600 Studs → Überschuss ≥ 506 → Verstoss. Mindest-Abstand für 3 Verstösse in Folge: D − 46,9 − 2 × 46,9 > 85 → D > 225,7. Ein einzelner Sprung ≤ 132 Studs (46,9 + 85) bleibt wie bisher als Stockung tolerierbar (K4, dokumentiert).
  - **Ehrlicher Absturz** (Y 15 → Y 8 beim Sinken mit 100 Studs/s, Probe 25 Studs weiter; kein `AutoCatchFall`-Zuschlag nötig): Überschuss 0, kein Verstoss, `wasClean` → `FellOut` einmal, Spawn über `MatchService.moveToSpawn`, kein Warn-Log. Bleibt der Client nach dem Spawn-Teleport bei der alten Position (ignoriert die Versetzung): ≤ 187,5 × t + 85 vom alten Standort → ignoriert, nach 1 s wird gegen den Spawn gemessen (Strecke ≥ 226 → Verstoss/Korrektur), also kein Dauer-Vorteil.
  - Zusatz (Loch des Review-Exploits „Absturz als Heimteleport“): nicht mehr möglich, weil ein unplausibler Absturz kein Spawn ist; plausibel erreichbar ist nur, was man ohnehin fliegen kann.
- **R2-W1 (neuer Charakter):** `CharacterAdded` verwirft nichts, wenn `state.character == character` bereits gilt (Teleport war schneller). Sonst setzt `resetForCharacter` die Basis = `HumanoidRootPart`-Position beim Spawn (nur mit bestandener Grenzprüfung; sonst setzt `checkPlayer` sie bei der ersten Probe, ebenfalls mit Grenzprüfung und Warn-Log + Spawn). Keine ungemessene erste Probe, keine Wartezeit mehr nach dem Spawn.
- **R2-K2 + K6 (harte Grenze nach Kartenform):** Aus `Arenas/Active` und `ArenaConfig`, nichts hart kodiert, beim Start berechnet.
  - Mit `BoundsRadius` (Ringwall): Kreis um `ArenaConfig.Center`, Radius = max(`ArenaConfig.Radius` 400, `BoundsRadius` 334, `Floor.Radius` 356) + `HardLimitMargin` 60 = **460** (Bounds-Ecken zählen nicht). Ohne Sicherheitsboden.
  - Ohne `BoundsRadius` (Crosswind): Rechteck, X/Z getrennt: Bounds ±320 × ±150, Sicherheitsboden 820 × 820 zentriert auf die Bounds-Mitte (0, 0) → ±410, Quadrat der Zylinder-Arena ±400 → Vereinigung X/Z ∈ [−410, 410] + 60 = **±470**. Sicherheitsboden-Ecke (410, 410) liegt innen (Reserve 60 je Achse); Spieler zu Fuss liegen nie ausserhalb. Der Flug zwischen Randzone (r 400) und früher 640 (Kreis) wird jetzt ab ±470 statt ab r 640 erfasst. Höhe unverändert `MaxHeight + 60` = 360.
- **R2-K3 (Zeitbasis):** Ignorierte Schonfrist-Proben setzen `lastTime = now` (Basis `lastPos` = Ziel bleibt). Erste gemessene Probe danach: Budget 187,5 × ≈0,25 s = 46,9 statt der ganzen Schonfrist (vorher bis 272). Ohne ignorierte Proben (Korrektur, neuer Charakter) startet die Zeit bei der Versetzung.
- **R2-K4 (Takt):** `accumulator -= CheckInterval`; nach einer Lag-Spitze (Rest > CheckInterval) wird auf 0 gesetzt (kein Aufstauen). Proben-Abstand im Mittel genau 0,25 s. 400 Studs/s: +53,1/Probe → 53 / 106 (V1) / 159 (V2) / 212 (V3) → 4. Probe bei ≈ 1,00 s nach dem ersten Schritt (Kriterium ≤ 1 s bis auf ein Frame, 1/60 s, erfüllt).
- **R2-K5:** Kommentarblöcke in `MovementState` getauscht (`RegisterStateProvider` und `OnCorrection` haben je den richtigen Kommentar).

### Prüfanleitung für Patrick (manueller Playtest)
Vorbereitung: Rojo verbunden, Studio-Output offen (Filter „FlightValidator“). Debug-Overlay ist in Studio an.
1. **Grundprobe (1 Spieler):** Play. Output darf nur das gewohnte „Hello world…“ und keine `FlightValidator:`-Zeilen zeigen. 2 Minuten Flug mit allem: Schub-Ketten, Haken, Kehre, Bremse, Randzone (Rückdruck bis an die Wand, auch Ecke Seite/oben). Erwartung: kein Warn-Log, kein Zurückspringen.
2. **Boden/Segeln:** Laufen, Springen, Schub und Haken am Boden, Abheben, Segelabstieg aus ca. 250 Studs, Kante ablaufen (Auffangen). Erwartung: kein Warn-Log.
3. **Schwung-Ketten:** Sturzflug (Strg/Neigung) bis 100, Ausklinken, Schub, Haken, Schub; Overlay nie > 150. Aus 280 Studs Sturzflug mit Haken/Schub, kurz über dem Boden ausklinken, sofort Schub. Erwartung: keine Korrektur.
4. **Ohne Auffangen:** lokal `FlightConfig.States.AutoCatchFall = false` (nicht committen), aus 250 Studs im Bodengang frei fallen (nicht unter `MinHeight`, also in der Arena auf eine Insel/den Sicherheitsboden fallen). Erwartung: keine Korrektur.
5. **Absturz (Team):** Aus der Arena seitlich hinaus, unter Y 10 absinken (oder per Command Bar `game.Players.LocalPlayer.Character:PivotTo(CFrame.new(0, 0, 0))` auf dem Client). Erwartung: Spieler steht innerhalb 1 s auf dem Spawn seines Teams, Zustand Ground, Tempo 0, lebt, kein Warn-Log. Für `FellOut`: Server-Command-Bar `require(game.ServerScriptService.Server.Movement.FlightValidator).FellOut:Connect(function(p,pos) print("FellOut", p, pos) end)` vorher, dann genau eine Ausgabe pro Absturz.
6. **Absturz ohne Team:** Server-Command-Bar `game.Players:GetPlayers()[1].Team = nil`, dann Schritt 5. Erwartung: Spieler steht bei `FallbackSpawnPosition` (0, 250, 0) über der Mittelplattform (Runde 2), landet darauf, nicht im Abgrund, kein Dauer-Absturz. In Crosswind und (Active umgestellt) Ringwall prüfen.
7. **Kristall-Pickup:** Mit Kristallen tragend (T-019) von einer Stelle abstürzen, deren gerade Linie zum eigenen Spawn durch eine Kristall-Reihe läuft. Erwartung: `CarriedCrystals` ändert sich nicht durch die Teleport-Linie (sofern T-019 auf `Teleported` lauscht; sonst als Notiz an Fabian, siehe unten).
8. **Respawn:** 5x Command Bar `Humanoid.Health = 0` (Respawn über RespawnService). Erwartung: keine Verstoss-Zeile, nach Respawn Tempo 0 / Zustand Ground am Spawn.
9. **Zyklusstart:** `MinPlayersToStart = 1`, `MatchDuration` lokal 15 s. Mit Schwung (>= 80 Studs/s) fliegen, bis `Countdown` beginnt. Erwartung: kein Verstoss, Spieler danach am Spawn mit Tempo 0, Zustand Ground.
10. **Cheat Teleport:** Client-Command-Bar (Client-Ansicht in Studio): `game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame += Vector3.new(300, 0, 0)`. Erwartung: Server-Output `FlightValidator: <Name> - zu schnell ...`; bei 3 Wiederholungen binnen ca. 1 s (z. B. in einer Schleife) Rücksetzung an die letzte gültige Position, Tempo 0.
11. **Cheat Tempo:** Client-Command-Bar: `local r = game.Players.LocalPlayer.Character.HumanoidRootPart; local lv = r:FindFirstChild("FlightLinearVelocity"); task.spawn(function() for i=1,300 do lv.VectorVelocity = Vector3.new(400,0,0); task.wait() end end)` (vorher in den Flug wechseln, Doppeltipp). Erwartung: Warn-Log mit Tempo, Rücksetzung nach ca. 1,5 s (300 Studs/s: Verstoss-Logs ab 1,0 s) bzw. 1,0 s bei 400 Studs/s (Werte `ReplicationSlack` 0,4 s). Danach hält die Schonfrist den Cheat nicht mehr ungeprüft: läuft er weiter, folgt die nächste Korrektur. Während eines Schubs/Haken wiederholen: nach der Korrektur kein Weiterwirken (K6).
12. **Cheat Höhe:** Client: `...HumanoidRootPart.CFrame = CFrame.new(0, 560, 0)` (200 über `MaxHeight`). Erwartung: Verstoss-Log „ausserhalb der harten Arena-Grenze“ bzw. „zu schnell“, Korrektur nach <= 1 s.
13. **Netzwerk-Simulation, 2 Clients:** Studio „Test“ -> Clients and Servers, 2 Spieler, im Studio-Einstellungsfenster (File > Studio Settings > Network) bzw. Testfenster „Incoming Replication Lag“ auf 0,25 s (alternativ in der Command Bar `settings().Network.IncomingReplicationLag = 0.25`). Dann Schritte 1, 3, 8 und 9 wiederholen, beide Spieler fliegen nebeneinander. Erwartung: keine Korrektur, kein Warn-Log auf dem Server; falls doch Verstoss-Zeilen auftauchen, Zeile (Strecke/Zeit) notieren – dann `ExtraDistancePerInterval` bzw. `SpeedToleranceFactor` prüfen. **Runde 2, Jitter:** zusätzlich Paketverlust/Stockung simulieren (z. B. `IncomingReplicationLag` zwischen 0 und 0,5 s hin- und herschalten, im Flug mit 150 Studs/s): Erwartung weiterhin keine Korrektur (Stockung bis ca. 0,6 s tolerierbar).
14. **Remotes:** Explorer: `ReplicatedStorage.Remotes` enthält `MovementCorrection`, `MatchEnded`, `CrystalFeedback`, `VaultAlert`, `MovementFxState`.
15. **Console:** Während der Läufe keine roten Errors; Warnings nur beabsichtigte `FlightValidator:`-Zeilen (Schritte 10-12) und ggf. `MatchService: kein Spawn...`.
16. **Schonfrist-Missbrauch (Runde 3):** Client-Command-Bar: `local r = game.Players.LocalPlayer.Character.HumanoidRootPart; r.CFrame = CFrame.new(0, 0, 0); task.wait(0.5); r.CFrame = CFrame.new(300, 150, 0)` (Absturz direkt aus dem Stand, danach Sprung). Erwartung: Der erste Sprung (weit weg von der Basis, unter `MinHeight`) ist **kein** Absturz: Warn-Logs „zu schnell“, nach 3 Verstössen (ca. 0,75 s) Korrektur auf die letzte gültige Position, kein Spawn-Teleport, kein `FellOut`. Der zweite Sprung ist ebenfalls ein Verstoss.
17. **Crosswind-Ecke zu Fuss:** Auf dem Sicherheitsboden (Y 20 Oberkante; aus der Arena fallen) bis in eine Ecke (ca. x/z = ±400) laufen. Erwartung: kein Verstoss, keine Korrektur (harte Grenze ±470). Ringwall (Active umgestellt): Kreis 460.
18. **Exploit „Absturz unter gegnerischem Hort“ (Runde 3, R2-K1):** Client-Command-Bar, Hort-Position des Gegners einsetzen (X/Z aus `Workspace.Arena`, Y 0): `local r = game.Players.LocalPlayer.Character.HumanoidRootPart; local P = CFrame.new(<hortX>, 0, <hortZ>); for i = 1, 40 do r.CFrame = P; task.wait(0.1) end` (ignoriert damit auch die Korrektur-Versetzung). Erwartung: Server-Output „zu schnell …“ Verstoss 1/3 bis 3/3 innerhalb ca. 0,75 s, Korrektur auf die vorherige Position, **kein** stilles Landen am Spawn, kein `FellOut`. Danach der ehrliche Gegentest: in der Arena (Crosswind) bis unter Y 10 fallen lassen (Sicherheitsboden Y 20 vorher entfernen oder `ArenaConfig.MinHeight` lokal auf 25 setzen): Erwartung Spawn innerhalb 1 s, **kein** Warn-Log, `FellOut` einmal.

### Ergebnis pro Kriterium (nur statisch)
Alle Playtest-Kriterien: **nicht im Spiel geprüft**. Statisch: Rojo-Build ok; Typen von `Remotes.luau` konsistent (Feld in `RemotesMap` und im Literal); Tempo-Limit gegen `FlightConfig`/`ArenaConfig` gerechnet (siehe oben). Kriterium „Baseplate (Y ≈ 0) löst keine Rücksetzung aus“: mit `MinHeight = 10` nicht erfüllt (bewusst unverändert).

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- `MinHeight = 10` und Baseplate (Oberkante Y 0): Zuschauer/Spieler auf der Baseplate werden vom Validator sofort zurückgesetzt. Entscheidung M3 (GDD) nötig: Wert senken (Task sah −50 vor) oder Sicherheitsboden/Abgrund festlegen. Der Sicherheitsboden Y 20 aus T-045 fängt Stürze weiterhin ab, bevor `MinHeight` greift – dann löst der Validator nie aus.
- T-033 (Fabian): `FlightValidator.FellOut(player, position)` und `ServerTeleport.Teleported(player, from, to)` stehen bereit; heute lauscht niemand (Kristall-Drop beim Absturz, Segment-Reset des Kristall-Pickups). `ServerTeleport` ist ausserdem der Weg für künftigen Server-Code, der Spieler versetzt.
- Task-Text nennt `TestArena.Bounds` und Baseplate-Spawn (0,5,0); beides ist mit Arenen/`MinHeight` 10 überholt (Rückfall-Spawn jetzt: erster Arena-Spawn-Part).
- **Offene Frage M3 (Runde 2):** `MinHeight` bleibt 10; TestArena ist nicht aktiv. Mit Crosswind/Ringwall ist die Baseplate unerreichbar (Kriterium oben umformuliert). Entscheidung noetig: Baseplate = Abgrund (TestArena-Landung = Absturz-Reset), Baseplate aus `default.project.json` entfernen, oder `MinHeight = -50` (dann greift `CrystalDrops` auf der Baseplate nicht als Abgrund).
- **K4 (Tuning, nur dokumentiert):** Mit dem Budget-Modell ist Dauertempo ueber 187,5 Studs/s nicht mehr unerkannt (excess waechst ohne Grenze). Offen bleibt: ein einmaliger Sprung bis ca. 130 Studs (Budget + Slack-Puffer 85) wird als Stockung toleriert, und Dauertempo knapp ueber 187,5 (z. B. 190) wird erst nach vielen Sekunden erkannt (+2,9 Studs/Probe, ca. 30 Proben bis 85). Bei Bedarf `ReplicationSlack` senken (min. ca. 0,3 s, sonst kippt die 0,5-s-Stockung bei 150 Studs/s) oder `SpeedToleranceFactor` straffen.
- **Ergebnis Runde 2 pro Kriterium:** weiterhin keines im Spiel geprueft (kein Studio-MCP). Statisch: Rojo-Build ok; Rechnungen zu Stockung, Speedhack, harter Grenze siehe Abschnitt Runde 2.
- **Ergebnis Runde 3 pro Kriterium:** weiterhin keines im Spiel geprüft (kein Studio-MCP, kein Playtest). Statisch: Rojo-Build fehlerfrei (`rojo build`), Strict-Typecheck nicht ausführbar; Rechnungen zu Exploit (R2-K1), ehrlichem Absturz, harter Grenze, Takt siehe Abschnitt Runde 3. Schonfrist-Missbrauch (Kriterium): rechnerisch erfüllt, Prüfschritte 16 und 18 für Patrick.

## Review
<!-- reviewer -->

## Review (2026-12-17, Runde 1)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft statisch (kein Studio-MCP): `git diff origin/main...HEAD`, alle 10 Dateien; `rojo build` fehlerfrei; Rechnungen gegen
`FlightConfig`/`ArenaConfig`/Arena-Layouts; Zusammenspiel mit `MatchService`, `RespawnService`, `CrystalField`, `CrystalDrops`.
Strict-Typecheck nicht ausführbar (kein luau-lsp).

### Akzeptanzkriterien
- 2 min Flug alle Manöver: nicht prüfbar (Playtest). Rechnerisch ok: Client klemmt auf 150, Rückdruck hebt nie darüber, 187,5·0,25+10 = 56,9 > 37,5.
- 2 min Boden (Laufen/Springen/Schub/Haken/Segeln/Turm): nicht prüfbar. Rechnerisch ok für Tempo; **aber** siehe W2 (Bodengang in Crosswind-Ecken → harte Grenze).
- Sturz + Doppeltipp + Haken / Schwung-Kette / Boden-Schub + Abheben / 280-Studs-Sturz: nicht prüfbar; rechnerisch ok (alles ≤ 150 durch `Momentum.ClampAbsolute`).
- `AutoCatchFall = false` freier Fall: nicht prüfbar; rechnerisch ok (337 Studs/s Zuschlag abwärts, Fall 300→20 = 331).
- Baseplate (Y ≈ 0) löst keine Rücksetzung aus: **nicht erfüllt** (MinHeight 10 bewusst unverändert, siehe W3). In Crosswind/Ringwall ist die Baseplate allerdings unerreichbar.
- Absturz → Team-Spawn, Ground, Tempo 0, FellOut genau einmal: nicht prüfbar; Code-Pfad plausibel (FellOut vor Teleport, Schonfrist gegen Doppelauslösung).
- Absturz ohne Team → FallbackSpawnPosition: **abweichend umgesetzt** (erster Spawn-Part = Spawn eines Teams; nur ohne Spawn-Part `FallbackSpawnPosition`). Begründung nachvollziehbar, siehe K2.
- Kristall-Pickup nach Teleport unverändert: rechnerisch erfüllt auch ohne Listener – `CrystalField.checkPickups` verwirft Segmente länger als 187,5·Δt+10 (bei 10 Hz ≈ 29 Studs). Korrekturen < 29 Studs könnten theoretisch ein kurzes Segment werten (vernachlässigbar).
- Respawn 5× ohne Verstoss: nicht prüfbar; Code-Pfad ok (neuer Charakter → Schonfrist, `moveToSpawn` → `Teleported`).
- Zyklusstart mit Schwung: nicht prüfbar; Code-Pfad ok (`respawnAll` → `moveToSpawn` → `ServerTeleport`, Client Ground/Tempo 0).
- Replication Lag 0,25 s (konstant): rechnerisch ok. Bei **ungleichmässiger** Replikation nicht erfüllt, siehe W1.
- Cheat-Teleport 300 Studs ×3 → Korrektur: rechnerisch erfüllt (Verstoss 1–3 bei 0,25/0,5/0,75 s). Aber Korrektur wirkungslos, siehe K1.
- LinearVelocity 400 gehalten → Korrektur ≤ 1 s: rechnerisch erfüllt (0,75 s). Danach läuft der Cheat in der Schonfrist ungeprüft weiter, siehe K1.
- 200 über MaxHeight → Korrektur ≤ 1 s: rechnerisch erfüllt.
- Remotes-Ordner / `RemotesMap` + Literal: statisch erfüllt (beide Einträge vorhanden, Kommentar im Kopf).
- Keine Errors: nicht prüfbar.

### Mängel
**Kritisch**
- K1 `src/server/Movement/FlightValidator.luau:127-140` – Nach **jeder** Schonfrist wird `lastValid` verworfen und die erste
  Probe danach ungeprüft als neue Basis übernommen – ohne Tempo- **und ohne Harte-Grenze-Prüfung**. `onTeleported` setzt
  `lastValid = to` zwar, Zeile 128 löscht es in der Schonfrist sofort wieder. Folgen:
  (a) Ein Client kann die Schonfrist beliebig auslösen: eigene Position auf Y < 10 setzen → Absturz (ohne Verstoss, ohne Log)
  → Teleport an den Spawn → 1 s ungeprüft → beliebige Stelle wird gültige Basis. Freier Teleport alle ~1,25 s, z. B. an den
  gegnerischen Hort. (b) Die Cheat-Korrektur ist wirkungslos: Korrektur → 1 s Schonfrist → der Cheat (LV 400, erneuter
  Teleport) läuft weiter und wird als Basis akzeptiert; effektiv bleibt > 200 Studs/s Dauertempo. (c) Liegt die erste Probe
  ausserhalb der harten Grenze, wird sie `lastValid`, und die nächste Korrektur setzt den Spieler **dorthin** zurück (Schleife ausserhalb der Arena).
  Lösung: `lastValid` in der Schonfrist **nicht** löschen. `onTeleported` setzt Basis = Ziel und `lastValidTime` = Teleportzeit.
  In der Schonfrist nur Proben ignorieren, die noch nahe am alten Standort (`from`) liegen (Client hat die Versetzung noch nicht
  übernommen); jede andere Probe normal gegen das Ziel prüfen. Nach Ablauf gegen das Ziel mit der Zeit seit dem Teleport messen.
  Für `CharacterAdded` ohne Teleport die Basis serverseitig beim Spawn setzen (Position direkt im `CharacterAdded`-Handler).
  Zusätzlich die Harte-Grenze-Prüfung auch beim Setzen einer neuen Basis anwenden.

**Wichtig**
- W1 `FlightValidator.luau:135-165` (Messung gegen `lastValid` mit `lastValidTime = now`) – Hoher/schwankender Ping führt zu
  Fehlkorrekturen. Eine veraltete Probe (Client-Paket kommt verspätet, Position steht still) gilt als gültig und setzt
  `lastValidTime` auf „jetzt“, obwohl die Position älter ist. Rechnung bei 150 Studs/s: eine fehlende Replikation (0,25 s) →
  nächste Proben 75 > 56,9 und 112,5 > 103,75 → **2 Warn-Logs**; eine Stockung von 0,5 s (zwei Pakete in einem Intervall) →
  37,5·(n+2) ≤ 46,875·n + 10 erst ab n = 7 → **6 Verstösse in Folge → Korrektur eines normalen Spielers**. Verletzt
  „Normale Spieler – auch mit hohem Ping – werden nie korrigiert“.
  Lösung: Replikations-Puffer als eigener Config-Wert, z. B. `Validation.ReplicationSlack = 0.5` s, erlaubte Strecke
  `MaxPlausibleSpeed × (elapsed + ReplicationSlack) + ExtraDistancePerInterval` (≈ +94 Studs), oder Verstoss erst werten,
  wenn er auch über ein Fenster von ≥ 1 s besteht. Im Lag-Test zusätzlich mit Jitter/Paketverlust prüfen, nicht nur konstantem Lag.
- W2 `FlightValidator.luau:149-152` – Harte Grenze `Radius + HardLimitMargin = 460` gilt auch im Bodengang, der Rückdruck
  (T-011) aber nur für `Flight`/`Descent` (`FlightController.luau:96`). In der aktiven Arena Crosswind ist der
  `SafetyFloor` 820×820 (Ecken bei r ≈ 580): Wer zu Fuss (oder mit Boden-Schub/-Haken) in eine Ecke läuft, liegt jenseits
  r = 460 → 3 Verstösse → Korrektur eines normalen Spielers. Lösung: horizontale harte Grenze aus der begehbaren Geometrie
  ableiten, z. B. beim `start()` `max(ArenaConfig.Radius, halbe Diagonale von SafetyFloor/Floor der aktiven Arena) + HardLimitMargin`
  (oder Bounding-Box von `Workspace.Arena`), alternativ Planner-Entscheidung, den Sicherheitsboden auf den Kreis zu begrenzen.
- W3 `ArenaConfig.MinHeight = 10` / `default.project.json` Baseplate (Oberkante Y 0, 512×512) – Prüfung der Arenen auf main:
  Crosswind (aktiv): Baseplate liegt vollständig unter dem SafetyFloor Y 20 (820 > 512) → unerreichbar, ok. Ringwall: Boden
  Y 100 mit Aussenmauer und Deckel → unerreichbar, ok. `ArenaValidator` erzwingt alle Geometrie/Spawns/SafetyFloor über
  MinHeight. **TestArena** (kein SafetyFloor, Bounds ab Y 50): Baseplate ist begehbar und löst bei jeder Landung eine
  Absturz-Rücksetzung aus → Akzeptanzkriterium „Baseplate“ nicht erfüllt. Kein Code-Fehler des Implementers (Wert bewusst
  belassen), aber offen. Vorschlag: Entscheidung M3 so treffen, dass die Baseplate der Abgrund ist (Kriterium umformulieren:
  „TestArena: Landung auf Baseplate = Absturz-Reset ohne Warn-Log“) oder die Baseplate aus `default.project.json` entfernen
  (shared/Fabian). Andernfalls `MinHeight = -50` wie im Task vorgesehen – dann greift aber `CrystalDrops` (Y < MinHeight = Abgrund) nicht mehr auf der Baseplate.

**Klein**
- K2 `FlightValidator.luau:79-91, 108` – Spieler ohne Team (Zuschauer) landen auf dem **ersten Spawn-Part** (Team-Spawn eines
  Teams) statt auf `FallbackSpawnPosition`. Abweichung vom Task; begründet, aber Zuschauer stehen damit im Spielfeld. Planner soll
  bestätigen oder einen Zuschauerpunkt in den Arena-Layouts vorsehen.
- K3 `FlightValidator.luau:159-161` – Ohne `AutoCatchFall` erhöht der Fall-Zuschlag die erlaubte **Gesamtstrecke**, sobald
  `delta.Y < 0`; damit sind schräg abwärts auch waagrecht ~520 Studs/s erlaubt. Lösung: waagrecht und senkrecht getrennt prüfen
  (Fall-Zuschlag nur auf `-delta.Y`).
- K4 `FlightValidator.luau:155-163` – Schrittgrösse: `ExtraDistancePerInterval` wirkt pro Probe, Dauertempo bis 227 Studs/s
  bleibt unerkannt; Sprünge bis ~150 Studs gehen nach 2 Warn-Logs ohne Korrektur durch (Basis wächst mit der Zeit). Tuning-Frage,
  im Planner-Notizfeld festhalten.
- K5 `src/server/Movement/ServerTeleport.luau:33` – Magic Number `1e6` dreifach, doppelt zu `COORDINATE_LIMIT` im Validator.
  Gemeinsame Konstante (z. B. `Validation.CoordinateLimit`) oder eine benannte lokale Konstante. Ebenso
  `SPAWN_HEIGHT_OFFSET = 3` dupliziert den Wert aus `MatchService`.
- K6 `src/client/Movement/MovementState.luau:340-360` / `FlightController.ApplyCorrection` – Bei `"Correction"` im Flug werden
  Override/Auslauf im Controller gelöscht, die internen Zustände von `Boost`/`Dash` (laufender Schub, `carry`, Tail-Timer) aber
  nicht; ein späteres `RetargetBoostExit`/`StartBoostExit` kann danach noch greifen. Bei Tempo 0 vermutlich folgenlos – im
  Playtest Kriterium „Cheat-Korrektur während Schub“ prüfen, sonst `Boost`/`Dash` per Session-/Korrektur-Rückruf zurücksetzen.

Positiv: MatchService-Änderung exakt im erlaubten Umfang (require + eine Zeile); kein Require-Kreis
(ServerTeleport hängt nur an Remotes); Remotes nach Muster ergänzt; `--!strict`, `task.*`, Services oben; Connections und
`states` werden in `stop()`/`PlayerRemoving` aufgeräumt; Spieler ohne HumanoidRootPart/tot werden übersprungen; FellOut
feuert vor dem Teleport, Schonfrist verhindert Doppelauslösung; keine doppelte Reaktion mit `CrystalDrops` (das wertet
MinHeight nur bei Tod). Kein IP-Problem, kein Scope-Überhang (MovementState-Handler ist begründet).

## Review (2026-12-17, Runde 2)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft statisch (kein Studio-MCP): `git diff 31a1d37..HEAD` (8 Dateien) und `git diff origin/main...HEAD` (12 Dateien);
`rojo build` fehlerfrei; Rechnungen gegen `FlightConfig`/`ArenaConfig`/`Crosswind`/`Ringwall`; Zusammenspiel mit `MatchService`,
`RespawnService`, `CrystalField`, `DepositService`. Strict-Typecheck nicht ausführbar.

### Stand der Mängel aus Runde 1
- K1 (Schonfrist): **teilweise behoben.** `lastValid` bleibt erhalten, keine neue Basis mehr an beliebiger Stelle nach einer
  Versetzung. Neue Lücke durch die Regel „näher am alten Standort als am Ziel“ plus ungemessenen Absturz, siehe R2-K1.
  Rest für neue Charaktere ohne Versetzung, siehe R2-W1.
- W1 (Stockungen): **behoben.** Budget-Modell nachgerechnet: Überschuss baut sich ab (bei 150 Studs/s −9,4 je Probe, im Stand
  −46,9), kein Aufsummieren über Minuten. Stehende Proben werden auf 0 geklemmt, Pausen laden kein Budget auf (Ausnahme
  Schonfrist, R2-K3). 0,5-s-Stockung bei 150: 112,5 − 46,9 = 65,6 ≤ 85, ok. Korrektur eines ehrlichen Spielers erst, wenn die
  Replikationsverzögerung binnen einer Probe um mehr als ca. 0,75 s einbricht (drei Verstösse: Überschuss ≥ 85 + 2·9,4).
  Zwei Stockungen kurz hintereinander addieren sich nicht (die stehenden Proben der zweiten bauen den Rest ab). 300 Studs/s:
  +28,1/Probe → V1 bei 1,0 s, Korrektur 1,5 s; 400 Studs/s: +53,1/Probe → Korrektur nach 4 Proben (siehe R2-K4).
- W2 (harte Grenze): **behoben für Crosswind** (Halbdiagonale 820/2·√2 = 579,8 → 640, Ecken zu Fuss ok). Ringwall-Wert falsch
  dokumentiert, siehe R2-K2. Höhengrenze 360 gilt weiter unabhängig vom Radius: Flug-Exploiter über der Arena wird erfasst.
- W3: **dokumentiert** (M3 offen, Kriterium umformuliert). Ok.
- K2: **behoben.** (0, 250, 0) nachgeprüft: Crosswind Achsturm Fuss Y 40 + 188 + Platte 4 = 232; Ringwall Kernsäule 100 + 130 + 4
  = 234, Deckel bei 320; keine Kristalle/Ringe näher als ca. 40 Studs; 250 < MaxHeight − SoftZoneWidth = 260 (kein Rückdruck),
  > MinHeight. Frei in beiden Arenen.
- K3: **behoben** (Fall-Zuschlag nur auf die Abwärtskomponente).
- K5: **behoben** (`Validation.CoordinateLimit`, `SPAWN_HEIGHT_OFFSET` im Validator entfernt).
- K6: **behoben.** `Boost.Cancel(0)`: Energie unverändert (kein Abzug, keine Erstattung), `IsBoosting` false, `lastEndedAt` nur bei
  laufendem Schub neu (Regen-Verzögerung wie bei Kehre), `lastStored` 0 (passt zu Tempo 0). `Dash`: nur `IsDashing` false,
  Abklingzeit bleibt, `step()` endet sauber. Reihenfolge stimmt: Rückrufe laufen vor `SetActive(…, "Ground")`, daher legt
  `Boost.onStateChanged` beim Teleport kein `carry` an. Registrierung je einmal in `Start()`, kein Leak.
- K4: dokumentiert (Notizen). Ok.

### Akzeptanzkriterien
- Flug/Boden/Schwung-Ketten/280-Studs-Sturz/`AutoCatchFall = false`: nicht prüfbar (Playtest); rechnerisch erfüllt.
- Baseplate: gegenstandslos in Crosswind/Ringwall (M3 offen), ok wie umformuliert.
- Absturz → Team-Spawn / ohne Team → (0, 250, 0), FellOut einmal: nicht prüfbar; Code-Pfad plausibel.
- **Schonfrist-Missbrauch (K1):** **nicht erfüllt** – der Kriteriums-Ablauf selbst führt erst nach 1 s zu Logs, eine Variante
  davon bleibt ganz ohne Log und ohne Korrektur (R2-K1).
- Kristall-Pickup nach Teleport: rechnerisch erfüllt (Segmentprüfung in `CrystalField` verwirft lange Segmente).
- Respawn 5× / Zyklusstart / Lag 0,25 s: nicht prüfbar; Code-Pfad ok bei Deferred-Signalen (siehe R2-W1).
- Cheat-Teleport 300 ×3: rechnerisch erfüllt (Überschuss 253 → V1–V3 in 0,75 s).
- LinearVelocity 400 → Korrektur ≤ 1 s: rechnerisch grenzwertig (4 Proben ≥ 1,0 s, siehe R2-K4).
- 200 über MaxHeight: rechnerisch erfüllt (Y 500 > 360, Korrektur 0,75 s).
- Remotes: statisch erfüllt. Keine Errors: nicht prüfbar.

### Mängel
**Kritisch**
- R2-K1 `src/server/Movement/FlightValidator.luau:201-215` – Die Schonfrist ignoriert jede Probe, die näher an `graceFrom` als an
  `lastPos` liegt: das ist ein **unbegrenzter Halbraum**, und ignorierte Proben überspringen Tempo-, Grenz- und Absturzprüfung.
  `graceFrom` bestimmt der Client selbst, weil der Absturz (Z. 212) **vor** jeder Messung ausgewertet wird. Ablauf ohne ein
  einziges Warn-Log: Client setzt sich unter `MinHeight` direkt unter den gegnerischen Hort (P) → Absturz-Ruecksetzung (kein
  Log) → ignoriert `MovementCorrection` und hält sich 1 s am gegnerischen Hort (näher an P als am eigenen Spawn S → ignoriert)
  → kurz vor Ablauf zurück in ≤ 272 Studs um S (Budget 187,5·1 s + 85) → gültig. Wiederholbar alle ca. 1,25 s, ca. 80 % der Zeit
  am gegnerischen Hort, auf dem Server sichtbar (Kristall-Pickup wertet die kurzen Segmente dort). Bleibt er stehen, folgt
  Korrektur → neue Schonfrist mit `graceFrom` = Hort → wieder 1 s ignoriert (Dauerschleife, nur 3 Logs je 1,75 s).
  Zusätzlich: Der ungemessene Absturz ist für sich ein kostenloser Heim-Teleport ohne Log – mit getragenen Kristallen
  direkt zum eigenen Spawn, der Hort liegt 50 Studs daneben (`VaultOffset`), Einlagern per Nähe (`DepositService`); solange
  T-033 (Kristalle fallen bei `FellOut`) nicht gemerged ist, ein echtes Spiel-Exploit.
  Lösung: (a) Messung **vor** der Absturzprüfung: Absturz nur werten, wenn die Strecke von `lastPos` plausibel ist
  (Überschuss ≤ Grenze); sonst Verstoss + Korrektur auf `lastValid`, kein Spawn-Teleport. (b) In der Schonfrist nur Proben
  ignorieren, die **nahe** an `graceFrom` liegen: `|position − graceFrom| ≤ maxPlausibleSpeed × (now − Teleportzeit) + excessLimit`
  (plausible Fortsetzung des alten Stands), statt „näher als am Ziel“. Kriterium „Schonfrist-Missbrauch“ um die Variante
  „vor Ablauf zurückkehren“ ergänzen.

**Wichtig**
- R2-W1 `FlightValidator.luau:178-186, 219-228, 291-293` – Neuer Charakter: `resetForCharacter` löscht die Basis; kommt danach
  kein `Teleported`, wird die erste Probe nach 1 s **ungemessen** Basis (nur Grenzprüfung) – Rest von K1 (Runde-1-Vorschlag
  „Basis beim Spawn serverseitig setzen“ nicht umgesetzt). Betroffen: Zuschauer bei jedem Respawn; und **alle** Spieler, falls
  `MatchService`s `CharacterAdded` (vorher verbunden) samt `moveToSpawn` → `Teleported` vor dem `CharacterAdded` des Validators
  läuft – bei `SignalBehavior` Immediate der Fall, bei Deferred (Standard, nicht im Projekt gesetzt) nur durch die
  Warteschlangen-Reihenfolge verhindert. Dann: nach jedem Tod 1 s später freier Sprung an jede Stelle innerhalb der Grenze.
  Lösung: im `CharacterAdded`-Handler nicht zurücksetzen, wenn `state.character == character` bereits (durch `onTeleported`)
  gesetzt ist; ohne Versetzung Basis = HumanoidRootPart-Position beim Spawn (serverseitig bekannt), nicht die erste Probe nach der Schonfrist.

**Klein**
- R2-K2 `FlightValidator.luau:111-115` / Task-Text „Ringwall … → 460“ – Die Bounds-Ecken werden auch bei gesetztem `BoundsRadius`
  gezählt; Ringwall-Bounds ±340 → Ecke 480,8 → Grenze **540,8**, nicht 460 (Doku falsch, Grenze 85 Studs weiter als nötig).
  Lösung: Bounds-Ecken nur ohne `BoundsRadius` werten (dort ist die Box laut `ArenaLayout` nur das umschliessende Quadrat).
- R2-K3 `FlightValidator.luau:201-209, 236` – Ignorierte Schonfrist-Proben schieben `lastTime` nicht weiter; die erste gemessene
  Probe erhält das Budget der ganzen Schonfrist (bis 187,5 + 85 = 272 Studs in einem Sprung ohne Log). Mit R2-K1 (b) weitgehend
  entschärft; sonst `lastTime` beim Ignorieren mitführen oder Budget auf `CheckInterval` deckeln.
- R2-K4 `FlightValidator.luau:297-301` – `accumulator = 0` statt `-= CheckInterval`: Proben-Abstand 0,25 s + bis 1 Frame. 400 Studs/s
  wird erst bei der 4. Probe (≈ 1,03–1,07 s) korrigiert – Kriterium „≤ 1 s“ knapp verfehlt. Lösung: `accumulator -= CheckInterval`
  bzw. Kriterium auf „≈ 1 s“ anpassen.
- R2-K5 `src/client/Movement/MovementState.luau:402-415` – Der Kommentar „Registriert den Ziel-Provider eines Zustands…“ steht jetzt
  über `OnCorrection` statt über `RegisterStateProvider`. Kommentarblöcke tauschen.
- R2-K6 (Hinweis) Crosswind: Grenze 640 als Kreis lässt Flieger zwischen r 400 und 640 ausserhalb der Randzone unbeanstandet.
  Option: Quadrat des Sicherheitsbodens (|x|, |z| ≤ 410 + Margin = 470) statt Kreis um dessen Halbdiagonale.

Positiv: MatchService-Änderung weiter exakt im erlaubten Umfang; `--!strict`, `task.*`, Services oben, keine Magic Numbers mehr;
`CharacterAdded`-Verbindung je Spieler wird in `PlayerRemoving`/`stop()` getrennt; Client-Rückrufe ohne Nebenwirkung auf Energie/HUD;
Budget-Modell sauber begrenzt und abbauend. Kein IP-Problem, kein Scope-Überhang.

## Review (2026-12-17, Runde 3)
Urteil: FREIGEGEBEN

Geprüft statisch (kein Studio-MCP): `git diff 36efedf..HEAD` (4 Dateien) und `git diff origin/main...HEAD` (12 Dateien, main =
2a18af0, Merge konfliktfrei); `rojo build` fehlerfrei; Rechnungen gegen `FlightConfig`/`ArenaConfig`/`Crosswind`/`Ringwall`,
Zusammenspiel mit `MatchService` (CharacterAdded → `task.spawn(moveToSpawn)`), `RespawnService`. Strict-Typecheck nicht ausführbar.

### Stand der Mängel aus Runde 2
- R2-K1: **behoben.** Messung vor Absturzwertung (`FlightValidator.luau:279-319`); Absturz nur bei sauberer Probe und sauberer
  Vorprobe. Schonfrist-Kugel um den server-bekannten alten Standort (187,5·t + 85) statt Halbraum; `graceFrom` stammt jetzt aus
  einer gemessenen (plausiblen) Absturzprobe. Nachgerechnet:
  - Ehrlicher Sturz (Sturz 100 + Haken, Gesamtvektor ≤ 150): ≤ 37,5 Studs/Probe < Budget 46,9 → Überschuss 0 → `FellOut` einmal,
    Spawn, kein Log. Stockung bis ca. 0,63 s auch auf der Absturzprobe ok (65,6 ≤ 85).
  - Stockung > 0,63 s direkt vor dem Absturz: V1, danach „Absturz nach unplausibler Bewegung“ V2/V3 → Korrektur auf `lastValid`
    (über MinHeight). Danach höchstens eine zweite Korrektur (veraltete Probe, siehe Klein 1), dann saubere Probe unter MinHeight →
    `FellOut` → Spawn. **Keine Dauerschleife unter der Map**, aber ca. 6 Warn-Logs und 1,5–2 s Verzögerung (Randfall).
  - Exploiter ignoriert die Korrektur unter MinHeight (D > 132 von `lastValid`): Schleife V1–V3 → Korrektur alle 0,75 s, 4 Logs/s,
    nie `FellOut`, nie Spawn. Auf dem Server bleibt er an seiner Stelle – das ist bei Client-Network-Ownership ohne Kick/Owner-Entzug
    unvermeidbar und nicht schlechter als jeder andere ignorierte Korrekturfall (kein Scope dieses Tasks).
  - Absturz-Exploit aus Runde 2 (beliebig ferner Hort → Heim-Teleport): geschlossen, jeder Sprung > 132 Studs ist Verstoss.
- R2-W1: **behoben.** Basis beim Spawn = Root-Position (mit Grenzprüfung); `current.character == character` verhindert das
  Verwerfen nach schnellerem `Teleported`. Beide Reihenfolgen (Immediate/Deferred, `task.spawn(moveToSpawn)`) ergeben Basis = Spawn.
- R2-K2/K6: **behoben.** Ringwall: Kreis max(400, 334, 356) + 60 = 460 (Bounds-Ecken nicht mehr gezählt, kein SafetyFloor).
  Crosswind: Rechteck X/Z ∈ [−410, 410] + 60 = ±470; Sicherheitsboden-Ecken (±410) innen. Höhe 360.
- R2-K3: **behoben** (ignorierte Proben führen `lastTime` mit). R2-K4: **behoben** (`accumulator -= CheckInterval`, Deckel nach
  Lag-Spitze; 400 Studs/s → Korrektur bei ≈ 1,0 s). R2-K5: **behoben.**
- `Teleported` mit 4. Argument: kompatibel – auf main lauscht niemand auf `Teleported`/`FellOut`; zusätzliche Argumente würden von
  Listenern mit 3 Parametern ohnehin ignoriert.

### Akzeptanzkriterien
- Flug/Boden/Schwung-Ketten/280-Studs-Sturz/`AutoCatchFall = false`: nicht prüfbar (Playtest); rechnerisch erfüllt.
- Baseplate: gegenstandslos in Crosswind/Ringwall (M3 offen), wie umformuliert.
- Absturz → Team-Spawn / ohne Team → (0, 250, 0), `FellOut` genau einmal: nicht prüfbar; Code-Pfad korrekt (Schonfrist-Kugel
  verhindert Doppelauslösung).
- Schonfrist-Missbrauch: rechnerisch erfüllt (Sprung unter MinHeight weit weg = Verstoss, kein Spawn/`FellOut`; Rückkehr vor
  Ablauf ebenfalls Verstoss).
- Kristall-Pickup nach Teleport: rechnerisch erfüllt (`CrystalField` verwirft lange Segmente).
- Respawn 5× / Zyklusstart / Lag 0,25 s: nicht prüfbar; Code-Pfad ok.
- Cheat-Teleport 300 ×3, LV 400 → ≤ 1 s, 200 über MaxHeight: rechnerisch erfüllt.
- Remotes: statisch erfüllt (Feld + Literal + Kopfkommentar). Keine Errors: nicht prüfbar.
- **Playtest durch Patrick weiterhin offen** (Prüfanleitung Schritte 1–18); Freigabe gilt für Code/Logik.

### Mängel (nach Schwere)
**Kritisch:** keine. **Wichtig:** keine.

**Klein**
- Klein 1 `src/server/Movement/FlightValidator.luau:343-345` – Nach einer `"Correction"` werden veraltete Proben (Client hat die
  Korrektur bei RTT ≥ 0,25 s noch nicht übernommen) gegen das Ziel gemessen → V1, Rücksprung → V2, Überschuss ≈ 2D − 94 → meist
  eine zweite Korrektur. Konvergiert immer (nach der zweiten steht der Client schon am Ziel), betrifft Ehrliche nur nach einer
  vorherigen Fehlkorrektur. Vorschlag (optional, Tuning-Task): nach Korrektur Proben ignorieren, die ≤ 187,5·t + 85 vom
  Korrektur-`from` liegen **und** dabei weder Zähler zurücksetzen noch `FellOut` auslösen.
- Klein 2 `FlightValidator.luau:327-328` – Warn-Log je Verstoss ohne Drosselung: ein Exploiter, der Korrekturen ignoriert, erzeugt
  dauerhaft 4 Warn-Logs/s. Vorschlag: pro Spieler höchstens ein Log je Korrektur-Zyklus oder je Sekunde.
- Klein 3 `FlightValidator.luau:257-263` – Spieler mit Team, Basis fehlt (Spawn-Position ausserhalb der harten Grenze) und
  `moveToSpawn` findet keinen Spawn: `sendToSpawn` kehrt zurück (Y ≥ MinHeight), ohne Rückfall-Teleport → Warn + Versuch alle
  0,25 s. Nur bei fehlerhafter Arena-Konfiguration; Vorschlag: Rückfall auch, wenn nach `moveToSpawn` keine Versetzung stattfand
  (z. B. Rückgabewert von `ServerTeleport.teleport`/Positionsvergleich statt Y-Prüfung).

### Hinweis für Planner (kein Mangel dieses Tasks)
- **Restexploit Heim-Teleport per Absturz:** Ein plausibler Absturz bleibt ein kostenloser Rückruf zum eigenen Spawn (Hort
  50 Studs daneben). Reichweite für einen Cheater: ein Sprung ≤ 132 Studs (Budget 46,9 + Puffer 85) unter MinHeight, mit
  vorherigem 25-%-Speedhack 187,5·t + 85 (0,75 s → 226). In **Crosswind** reicht das von praktisch überall unter Y ≈ 140: Der
  Sicherheitsboden (Y 20) ist für den Server durchlässig (Client setzt sich 15 Studs tiefer auf Y < 10 = sauberer „Absturz“).
  Mit getragenen Kristallen: gegnerischen Hort plündern → Heim-Teleport → einlagern. Relevant, aber **nicht neu** (auf main gibt es
  gar keine Prüfung) und durch T-033 (Kristalle fallen bei `FellOut` wie beim Tod) entschärft – **T-033 vor dem ersten öffentlichen
  Test mergen.** Danach bleibt nur ein Mobilitätsvorteil (Rückruf ohne Laufweg), den Ehrliche am Sicherheitsboden-Rand auch haben.
  Optionaler Folgetask: beim `FellOut` Raycast `lastPos → Probe` gegen Arena-Geometrie (SafetyFloor/Floor); Treffer = Noclip-Verstoss
  statt Absturz.
- K4 (Puffer 85 / Dauertempo knapp über 187,5) bleibt Tuning-Thema, siehe Notizen.

Positiv: Alle Runde-2-Mängel sauber umgesetzt, Logik jetzt geschlossen (Absturz nur nach plausibler Messung, Schonfrist an
server-bekannte Position gebunden, keine ungemessene Basis). MatchService-Änderung weiter exakt im erlaubten Umfang;
`--!strict`, `task.*`, Services oben, keine Magic Numbers; Connections in `PlayerRemoving`/`stop()` getrennt. Kein IP-Problem,
kein Scope-Überhang.
