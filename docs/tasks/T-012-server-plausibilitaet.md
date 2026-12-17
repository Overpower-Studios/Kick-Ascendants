# T-012: Server-Plausibilitätsprüfung für den Flug

- **Status:** review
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

### Prüfanleitung für Patrick (manueller Playtest)
Vorbereitung: Rojo verbunden, Studio-Output offen (Filter „FlightValidator“). Debug-Overlay ist in Studio an.
1. **Grundprobe (1 Spieler):** Play. Output darf nur das gewohnte „Hello world…“ und keine `FlightValidator:`-Zeilen zeigen. 2 Minuten Flug mit allem: Schub-Ketten, Haken, Kehre, Bremse, Randzone (Rückdruck bis an die Wand, auch Ecke Seite/oben). Erwartung: kein Warn-Log, kein Zurückspringen.
2. **Boden/Segeln:** Laufen, Springen, Schub und Haken am Boden, Abheben, Segelabstieg aus ca. 250 Studs, Kante ablaufen (Auffangen). Erwartung: kein Warn-Log.
3. **Schwung-Ketten:** Sturzflug (Strg/Neigung) bis 100, Ausklinken, Schub, Haken, Schub; Overlay nie > 150. Aus 280 Studs Sturzflug mit Haken/Schub, kurz über dem Boden ausklinken, sofort Schub. Erwartung: keine Korrektur.
4. **Ohne Auffangen:** lokal `FlightConfig.States.AutoCatchFall = false` (nicht committen), aus 250 Studs im Bodengang frei fallen (nicht unter `MinHeight`, also in der Arena auf eine Insel/den Sicherheitsboden fallen). Erwartung: keine Korrektur.
5. **Absturz (Team):** Aus der Arena seitlich hinaus, unter Y 10 absinken (oder per Command Bar `game.Players.LocalPlayer.Character:PivotTo(CFrame.new(0, 0, 0))` auf dem Client). Erwartung: Spieler steht innerhalb 1 s auf dem Spawn seines Teams, Zustand Ground, Tempo 0, lebt, kein Warn-Log. Für `FellOut`: Server-Command-Bar `require(game.ServerScriptService.Server.Movement.FlightValidator).FellOut:Connect(function(p,pos) print("FellOut", p, pos) end)` vorher, dann genau eine Ausgabe pro Absturz.
6. **Absturz ohne Team:** Server-Command-Bar `game.Players:GetPlayers()[1].Team = nil`, dann Schritt 5. Erwartung: Spieler steht auf dem ersten Spawn-Part der Arena (Rückfall), nicht im Abgrund, kein Dauer-Absturz.
7. **Kristall-Pickup:** Mit Kristallen tragend (T-019) von einer Stelle abstürzen, deren gerade Linie zum eigenen Spawn durch eine Kristall-Reihe läuft. Erwartung: `CarriedCrystals` ändert sich nicht durch die Teleport-Linie (sofern T-019 auf `Teleported` lauscht; sonst als Notiz an Fabian, siehe unten).
8. **Respawn:** 5x Command Bar `Humanoid.Health = 0` (Respawn über RespawnService). Erwartung: keine Verstoss-Zeile, nach Respawn Tempo 0 / Zustand Ground am Spawn.
9. **Zyklusstart:** `MinPlayersToStart = 1`, `MatchDuration` lokal 15 s. Mit Schwung (>= 80 Studs/s) fliegen, bis `Countdown` beginnt. Erwartung: kein Verstoss, Spieler danach am Spawn mit Tempo 0, Zustand Ground.
10. **Cheat Teleport:** Client-Command-Bar (Client-Ansicht in Studio): `game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame += Vector3.new(300, 0, 0)`. Erwartung: Server-Output `FlightValidator: <Name> - zu schnell ...`; bei 3 Wiederholungen binnen ca. 1 s (z. B. in einer Schleife) Rücksetzung an die letzte gültige Position, Tempo 0.
11. **Cheat Tempo:** Client-Command-Bar: `local r = game.Players.LocalPlayer.Character.HumanoidRootPart; local lv = r:FindFirstChild("FlightLinearVelocity"); task.spawn(function() for i=1,300 do lv.VectorVelocity = Vector3.new(400,0,0); task.wait() end end)` (vorher in den Flug wechseln, Doppeltipp). Erwartung: Warn-Log mit Tempo, nach <= 1 s Rücksetzung.
12. **Cheat Höhe:** Client: `...HumanoidRootPart.CFrame = CFrame.new(0, 560, 0)` (200 über `MaxHeight`). Erwartung: Verstoss-Log „ausserhalb der harten Arena-Grenze“ bzw. „zu schnell“, Korrektur nach <= 1 s.
13. **Netzwerk-Simulation, 2 Clients:** Studio „Test“ -> Clients and Servers, 2 Spieler, im Studio-Einstellungsfenster (File > Studio Settings > Network) bzw. Testfenster „Incoming Replication Lag“ auf 0,25 s (alternativ in der Command Bar `settings().Network.IncomingReplicationLag = 0.25`). Dann Schritte 1, 3, 8 und 9 wiederholen, beide Spieler fliegen nebeneinander. Erwartung: keine Korrektur, kein Warn-Log auf dem Server; falls doch Verstoss-Zeilen auftauchen, Zeile (Strecke/Zeit) notieren – dann `ExtraDistancePerInterval` bzw. `SpeedToleranceFactor` prüfen.
14. **Remotes:** Explorer: `ReplicatedStorage.Remotes` enthält `MovementCorrection`, `MatchEnded`, `CrystalFeedback`, `VaultAlert`, `MovementFxState`.
15. **Console:** Während der Läufe keine roten Errors; Warnings nur beabsichtigte `FlightValidator:`-Zeilen (Schritte 10-12) und ggf. `MatchService: kein Spawn...`.

### Ergebnis pro Kriterium (nur statisch)
Alle Playtest-Kriterien: **nicht im Spiel geprüft**. Statisch: Rojo-Build ok; Typen von `Remotes.luau` konsistent (Feld in `RemotesMap` und im Literal); Tempo-Limit gegen `FlightConfig`/`ArenaConfig` gerechnet (siehe oben). Kriterium „Baseplate (Y ≈ 0) löst keine Rücksetzung aus“: mit `MinHeight = 10` nicht erfüllt (bewusst unverändert).

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- `MinHeight = 10` und Baseplate (Oberkante Y 0): Zuschauer/Spieler auf der Baseplate werden vom Validator sofort zurückgesetzt. Entscheidung M3 (GDD) nötig: Wert senken (Task sah −50 vor) oder Sicherheitsboden/Abgrund festlegen. Der Sicherheitsboden Y 20 aus T-045 fängt Stürze weiterhin ab, bevor `MinHeight` greift – dann löst der Validator nie aus.
- T-033 (Fabian): `FlightValidator.FellOut(player, position)` und `ServerTeleport.Teleported(player, from, to)` stehen bereit; heute lauscht niemand (Kristall-Drop beim Absturz, Segment-Reset des Kristall-Pickups). `ServerTeleport` ist ausserdem der Weg für künftigen Server-Code, der Spieler versetzt.
- Task-Text nennt `TestArena.Bounds` und Baseplate-Spawn (0,5,0); beides ist mit Arenen/`MinHeight` 10 überholt (Rückfall-Spawn jetzt: erster Arena-Spawn-Part).

## Review
<!-- reviewer -->
