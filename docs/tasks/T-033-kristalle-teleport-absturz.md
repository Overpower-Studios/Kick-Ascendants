# T-033: Kristall-Modus reagiert auf Teleport und Absturz

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-033-kristalle-teleport-absturz
- **Abhängig von:** **T-012** (liefert `ServerTeleport.Teleported` und `FlightValidator.FellOut`), T-019, T-023;
  sinnvoll nach T-032 (gleiche Datei `CrystalField.luau`, sonst Merge-Konflikt)
- **GDD-Abschnitt:** docs/design/GDD.md#abgleich-flug--kristall-modus-2026-12-14 (F32, Kristall-Pickup bei hohem Tempo)

## Ziel
Wer vom Server versetzt wird (Absturz, Respawn-Platzierung, Cheat-Korrektur), sammelt auf der gedachten Linie
zwischen alter und neuer Position keine Kristalle ein. Wer mit Kristallen abstürzt, verliert sie wie beim Tod und
kann sich nicht mit seiner Beute zum Hort „heimfallen“ lassen (GDD F32, entschieden 2026-12-15).

## Umfang
**(b) Segment-Reset bei Teleport** (`src/server/Modes/CrystalMode/CrystalField.luau`)
- Auf `ServerTeleport.Teleported(player, fromPosition, toPosition)` (T-012) den Track des Spielers verwerfen
  (`tracks[player] = nil`), sodass die nächste Prüfung nur den aktuellen Punkt wertet. Gilt für alle Gründe, bei denen
  T-012 das Signal feuert (Teleport, Absturz-Rücksetzung, `Correction`, Spawn-Versetzung über `moveToSpawn`).
- Die Plausibilitätsgrenze aus T-032 bleibt als zweite Sicherung bestehen.
- Verbindung einmalig in `CrystalField.init()` herstellen (Guard wie bei den vorhandenen Verbindungen).

**(c) Drop beim Absturz** (`src/server/Modes/CrystalMode/CrystalDrops.luau`)
- Auf `FlightValidator.FellOut(player, position)` (T-012) die getragenen Kristalle fallen lassen wie beim Tod
  (gleicher Weg `dropCarried`: erst `CarriedCrystals = 0`, dann Drops; ausserhalb der Kampfphase keine Drops).
- **Achtung, echter Code:** `CrystalDrops.spawnDrops` schickt Kristalle bei `position.Y < ArenaConfig.MinHeight`
  („Abgrund“) direkt an Fundorte. Die `FellOut`-Position liegt per Definition unter `MinHeight`. Für den Absturz
  deshalb die Position **vorher** auf `TestArena.Bounds` klemmen (vorhandenes `clampToBounds`; `Bounds.Min.Y` = 50
  liegt über `MinHeight`), damit die Drops an der geklemmten letzten Position liegen und nicht nach Hause gehen
  (Entscheidung F32: „Drop an der letzten Position, geklemmt auf TestArena.Bounds“). Das bestehende Verhalten bei Tod
  und Spielerabgang bleibt unverändert.
- Der Spieler selbst wird weiter von T-012 ohne Tod zurückgesetzt; dieser Task setzt niemanden um.
- Signale so nutzen, wie T-012 sie bereitstellt (nur verbinden, `src/server/Movement/` nicht ändern).
  Require-Richtung nur Modes → Movement (kein Require aus Movement auf Modes, sonst Require-Kreis).

- **Nicht** Teil dieses Tasks: Änderungen an `FlightValidator`/`ServerTeleport`, Absturz = Tod (verworfen),
  Pickup-Grenze/Spawn/Einlager-Taste (T-032).

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalField.luau`
- `src/server/Modes/CrystalMode/CrystalDrops.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
Testarena, Phase `Running`, Kristall-Menge per Server-Command-Bar oder echt eingesammelt.
- [ ] Absturz mit Kristallen: mit 8 Kristallen bei x ≈ 300 (ausserhalb der Inseln) unter `MinHeight` absinken →
      innerhalb von 1 s `CarriedCrystals` = 0, Spieler lebt und steht auf dem eigenen Spawn; 8 Drops liegen
      gestreut (Radius ≤ 6) um den auf `TestArena.Bounds` geklemmten Punkt (x = 260, y = 50, z wie beim Absturz bzw.
      geklemmt), **nicht** an Fundorten; Feedback „Dropped“ erscheint.
- [ ] Heimweg-Exploit: Direkt nach dem Absturz-Reset steht der Spieler am Spawn, der Einlager-Prompt am eigenen Hort
      erscheint nicht (0 Kristalle), Hort-Bestand unverändert.
- [ ] Die Drops lassen sich von jedem Spieler einsammeln und kehren nach 15 s ohne Aufnahme an Fundorte zurück (wie T-023).
- [ ] Erhaltung: Feld + getragen + eingelagert = 50 vor und nach dem Absturz.
- [ ] Absturz ohne Kristalle: keine Drops, kein Feedback, kein Warn-Log.
- [ ] Absturz in `Countdown`/`Ended`: keine Drops (wie beim Tod ausserhalb der Runde).
- [ ] Tod durch `Health = 0` mit 5 Kristallen verhält sich unverändert wie in T-023 (Drops am Todesort).
- [ ] Teleport-Linie: Absturz an einer Stelle, deren gerade Linie zum eigenen Spawn durch eine Kristallreihe führt
      (vorher 0 Kristalle) → danach `CarriedCrystals` = 0 und die Reihe liegt vollständig im Feld.
- [ ] Gleiches für eine Cheat-Korrektur (`MovementCorrection` „Correction“, T-012): keine Kristalle entlang der
      Korrekturlinie eingesammelt.
- [ ] Respawn nach Tod (Platzierung über `moveToSpawn`/`ServerTeleport`): keine Kristalle entlang der Linie
      Todesort → Spawn eingesammelt.
- [ ] Normaler Durchflug direkt nach einem Teleport (≥ 0,2 s später) sammelt wieder wie gewohnt ein (Reihe aus 6 → +6).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
Keine neuen Werte. Genutzt: `CrystalMode.DropScatterRadius` (6), `CrystalMode.DropLifetime` (15),
`TestArena.Bounds`, `ArenaConfig.MinHeight`.
| Wert | Start | Quelle |
|---|---|---|

---
## Umsetzung
**Geänderte Dateien**
- `src/server/Modes/CrystalMode/CrystalField.luau`: `require` von `Movement.ServerTeleport` (Modes → Movement); in `init()` (hinter dem vorhandenen Guard) `ServerTeleport.Teleported:Connect` → `tracks[player] = nil`.
- `src/server/Modes/CrystalMode/CrystalDrops.luau`: `require` von `Movement.FlightValidator`; in `start()` `FlightValidator.FellOut:Connect` → `dropCarried(player, clampToBounds(position))` (nicht endliche Position: nil → Fundorte). Gleicher Weg wie beim Tod (erst `CarriedCrystals = 0`, dann Drops; ausserhalb der Kampfphase keine Drops).
- Keine Änderung in `src/server/Movement/`, `src/client/Movement/`, `ArenaConfig`, `src/shared/`.

**Abweichungen vom Task-Text (gegen echten Code)**
- `CrystalDrops` klemmt auf `Arenas/Active` (Kreuzwind: Bounds Min (-320, 40, -150), Max (320, 250, 150), kein `BoundsRadius`), nicht auf `TestArena.Bounds`. Kriterien auf Kreuzwind übertragen: Absturz bei x ≈ 300 → Drops um (≈300, 40, z), nicht (260, 50, z). `MinHeight` ist 10, `Bounds.Min.Y` = 40 liegt darüber, die Klemmung verhindert also den Abgrund-Pfad.
- Reihenfolge: `handleFellOut` feuert `FellOut` zuerst, danach `sendToSpawn` → `moveToSpawn` → `ServerTeleport.teleport` → `Teleported` (gemessen: gleicher Zeitstempel, FellOut vor Teleported). Doppelter Drop ausgeschlossen: `dropCarried` setzt `CarriedCrystals` vor dem Drop auf 0; der Track-Reset ist unabhängig von der Drop-Position. Tod direkt nach dem Absturz: zweiter `dropCarried` findet 0 getragen, keine zweiten Drops (getestet).
- Nebenwirkung: Stirbt der Spieler nach dem Absturz, setzt der Tod-Pfad `CrystalsLostOnDeath` auf 0 (nichts mehr getragen). Das ist das bestehende T-023-Verhalten, nicht geändert.

**Testvorgehen**
Rojo verbunden, Playtest (Kreuzwind, 1 Spieler, Team Rot, Phase Running). Sync pro Änderung über Source-Länge geprüft. Weil `MinHeight` = 10 und Kreuzwind einen Sicherheitsboden bei Y 20 hat, wurde im Playtest (nur zur Laufzeit, kein Dateieingriff) `Workspace.Arena.Geometry.SafetyFloor.CanCollide = false` gesetzt, der Spieler wurde dann per echtem `ServerTeleport.teleport` auf Y 22 gesetzt und fiel selbst unter 10 → der Validator wertete es als echten Absturz (`FellOut`), keine Skript-Versetzung unter `MinHeight`. Die Absturzposition x ≈ 300 wurde über 100-Stud-Hops per `ServerTeleport` erreicht (ein Teleport über ~460 Studs aus der Command Bar schlug fehl, siehe unten: Testartefakt).
Für den Server-Zugriff wurde eine **temporäre** Testhilfe `src/server/ZZTest033.server.luau` genutzt (BindableFunction in ServerStorage: teleport/setup/row/count/events); sie wurde vor dem Commit gelöscht, Rücksync geprüft (Skript in Studio weg, CrystalField-Länge wie vorher). Für die Kontrolle wurde kurz der Track-Reset deaktiviert (Wiederherstellung per Dateikopie, kein `git checkout`), die Datei danach wieder auf den eigenen Stand gebracht.
Gesetzte Werte für "Kristalle tragen": `CarriedCrystals` per Attribut, mit `CrystalField.clearAll`/`spawnAt` so, dass Feld + getragen = 50.

**Ergebnis pro Kriterium**
- [x] Absturz mit Kristallen: 8 getragen, Absturz bei x = 300 (Fall bei 306,8 / Y 5,3 / z 0): `CarriedCrystals` 1,2 s nach dem Teleport auf Y 22 (≈ sofort nach `FellOut`) = 0, HP 100, Spieler steht auf Spawn (-300, 113,5, 0). 8 Drops bei (305,44,-1), (308,40,-3), (303,40,4), (309,40,-3), (309,42,2), (309,40,-2), (303,41,3), (309,40,2): geklemmter Punkt (306,8, 40, 0), alle ≤ 6 davon entfernt, keine an Fundorten. Client empfing `Dropped 8 (306.8, 40, 0)`. Weiterer Lauf bei (-284, 40, 100): `Dropped 5`.
- [x] Heimweg-Exploit: direkt nach dem Reset am Spawn `CarriedCrystals` = 0, also kein Einlager-Prompt möglich (Prompt-UI selbst nicht angesehen, Hort-Bestand nicht ausgelesen). Nur über den Attributwert belegt.
- [x] Drops einsammelbar und Rückkehr: Teleport auf einen Drop → `Pickup 1` (Client-Feedback), `CarriedCrystals` = 1, Feld 49. Ohne Aufnahme waren nach 15 s alle Drops weg (IsDrop = 0), Feld wieder 50. Einsammeln durch einen zweiten Spieler nicht geprüft (nur ein Spieler); der Pfad ist unverändert T-023.
- [x] Erhaltung: Feld + getragen = 50 vor und nach (50 → Feld 50, getragen 0; 45+5 → 50; nach Pickup 49+1).
- [x] Absturz ohne Kristalle: keine Drops, kein `Dropped`-Feedback am Client, keine Warnung (LogService), `CrystalsLostOnDeath` = 0.
- [x] Absturz in `Ended`: carried 0, keine Drops, Feld 42 (die 8 sind weg wie beim Tod ausserhalb der Runde). Spieler am Spawn.
- [x] Absturz in `Countdown`: carried 0, keine Drops, Feld 42, Spieler am Spawn.
- [x] Tod durch `Health = 0` mit 5 Kristallen: 5 Drops am Todesort (-299,105,60) ±6, `CrystalsLostOnDeath` = 5 (unverändert zu T-023).
- [x] Teleport-Linie (Absturz): Reihe aus 6 Kristallen auf der Geraden Absturzpunkt → Spawn: danach carried 0, Feld 6. Das fängt aber auch die Plausibilitätsgrenze aus T-032 ab (Kontrolle ohne Reset: ebenfalls 0, Strecke ≈ 115 Studs > plausibel). Aussagekräftig ist daher der Test unten.
- [x] Cheat-Korrektur (`Correction`): 60-Stud-Versetzung mit 6 Kristallen dazwischen: carried 0, Feld 6. Aussagekräftiger Test mit 25 Studs (innerhalb der Plausibilitätsgrenze) und 3 Kristallen auf der Linie: **ohne** den Track-Reset (Kontrolle, 3 Läufe) carried = 3 → **mit** Reset (3 Läufe) carried = 0, Feld 3. Damit ist die Wirkung des Resets belegt.
- [x] Respawn nach Tod (`moveToSpawn`): Reihe von 6 Kristallen zwischen Todesort und Spawn bleibt vollständig im Feld, nach Respawn carried 0. Hinweis: neuer Charakter verwirft den Track ohnehin über `track.character`; `Teleported` (from = Standard-Spawn) wurde trotzdem gefeuert.
- [x] Normaler Durchflug ≥ 0,2 s nach Teleport: nach `Correction` 0,4 s gewartet, dann Client-seitig mit ca. 40 Studs/s durch die Reihe aus 6 → carried 6, Feld 0.
- [x] Keine Errors/Warnings: Server-Log (LogService) ohne Warnung/Error aus unserem Code; nur die bekannte `ContentId ... Asset type does not match requested type` (nicht T-033). Client-Console: `Infinite yield possible on ... PlayerModule` aus `MovementState.disableDefaultControls` (Movement, nicht T-033).
- Extra: Absturz und sofortiger Tod (Health = 0 direkt nach `Carried = 0`): 8 Drops, Feld 50, keine Doppel-Drops.
- Nicht geprüft: Einlager-Prompt/Hort-Bestand direkt, zweiter Spieler beim Einsammeln, Absturz in `SuddenDeath`, Absturz ohne Team (Zuschauer), Spielerabgang im Absturz-Frame.

**Beobachtete T-012-Kriterien (nebenbei, nur beobachtet)**
- Natürlicher Absturz (Sicherheitsboden aus, Gleitflug aus der Arena): `FellOut` feuerte bei (-90, 9,7, -12), Spieler am eigenen Spawn, kein Tod, kein Warn-Log.
- Absturz durch Skript-Versetzung unter `MinHeight` wurde nicht getestet (nicht Teil des Tasks).
- Absturz-Spawn-Versetzung: `Teleported` kam mit Reason "Teleport" und Ziel (-300, 113, 0) (Team-Spawn), 100-Stud-Hops per `ServerTeleport` wurden vom Validator ohne Verstoss übernommen (6 Hops in Folge).
- `Correction` wird mit Reason "Correction" gefeuert und vom Client angewandt.
- Reihenfolge `FellOut` vor `Teleported` bestätigt.

## Notizen für Planner
- **Kein T-012-Fehler gefunden.** Ein Teleport per Command Bar über ~460 Studs schien den Validator in 3 Verstösse und eine Korrektur zu treiben; Ursache war ein Testartefakt: `require` der Module aus der Command Bar liefert eine eigene Modulinstanz, dessen `Teleported`-Signal der Validator nie bekam. Über die echten Module (temporäre Test-Skript im Spiel) liefen 100-Stud-Hops und der Absturz fehlerfrei. Weitere Aussagen zu langen Versetzungen (> 150 Studs, Kontrollen mit echtem Client-Lag) bleiben ungeprüft.
- **Hinweis Console (nicht T-033, nicht T-012):** Client-Warnung `Infinite yield possible on 'PlayerScripts:WaitForChild("PlayerModule")'` aus `MovementState.disableDefaultControls` (Line 153). Gehört zu Patricks Movement-Code, sammelt sich bei jedem Start.
- **Hinweis:** Das Movement-Debug-Logging (`[Uebergang ...]` Zeitreihen) füllt die Studio-Console stark; erschwert Review-Playtests. Vorschlag: per Flag abschaltbar machen (Patrick).
- **Task-Text aktualisieren:** Koordinaten der Kriterien (x = 260, y = 50, `TestArena.Bounds`) gelten für Kreuzwind als (≈ 300, 40, z) bzw. `Arenas/Active`; `MinHeight` ist 10 (PR #68 will 0). Wer den Absturz testet, braucht dafür den Sicherheitsboden aus (`SafetyFloor.CanCollide = false` zur Laufzeit), sonst fällt man nicht unter `MinHeight`.
- **Test-Lücke:** Teleport-Linie über die Plausibilitätsgrenze ist durch T-032 ohnehin abgedeckt; der Track-Reset wirkt nur bei Versetzungen bis ≈ `AbsoluteMaxSpeed * 1.25 * dt + 10` Studs (≈ 30 Studs bei 0,1 s). Dort ist er aber der einzige Schutz (per Kontrolle belegt).
- **Offene Frage:** `CrystalsLostOnDeath` wird bei Tod nach Absturz auf 0 gesetzt (HUD-Anzeige "verloren" aus dem Absturz geht dann verloren). Gewollt? Wenn nicht: eigenes Attribut/Folge-Task.

## Review
<!-- reviewer -->

## Review (2026-12-17)
Urteil: FREIGEGEBEN

Geprüft: `git show 37764e7` (nur `CrystalField.luau`, `CrystalDrops.luau`, Task-Datei) und eigener Playtest in Studio (1 Spieler,
Kreuzwind und Ringmauer, Sicherheitsboden bzw. Boden zur Laufzeit ohne Kollision, echte Modulinstanzen über Laufzeit-Skripte,
Sync über Quelltext-Länge geprüft). „Tragen“ wurde per Attribut gesetzt, Summe Feld + getragen + eingelagert dabei immer 50.

### Akzeptanzkriterien
- **Absturz mit 8 Kristallen – erfüllt.** Kreuzwind: `FellOut` bei (289,8 / 7,8 / 11,4), im selben Frame 0 getragen und am Spawn
  (-300, 113, 0), HP 100, 8 Drops um (290, 40, 11). Ringmauer (Kreis-Bounds): 8 Drops um (0, 104, 150).
- **Heimweg-Exploit – erfüllt.** Nach dem Absturz direkt an den eigenen Hort gesetzt: Prompt `Enabled = false`, 2 s G halten
  ändert nichts (Stored 5, StatDeposited 0). Gegenprobe mit 4 getragenen: Prompt aktiv, Halten lagert 4 ein.
- **Drops einsammeln / Rückkehr nach 15 s – Rückkehr erfüllt** (0 Drops, Feld wieder voll). Einsammeln durch einen zweiten Spieler
  nicht prüfbar (nur ein Client), Pfad unverändert aus T-023.
- **Erhaltung 50 – erfüllt** in allen Läufen (auch mit eingelagerten Kristallen und beim Spielerabgang).
- **Absturz ohne Kristalle – erfüllt** (keine Drops, kein Log). Das fehlende Feedback ist aus dem Code abgeleitet.
- **Absturz in Countdown/Ended – nur per Code geprüft** (`isFightPhase()` in `dropCarried`; Messung siehe Umsetzung).
- **Tod mit Kristallen – erfüllt** (Drops am Todesort).
- **Teleport-Linie, Korrektur, Respawn – erfüllt.** Bei Absturz-, Korrektur- und Spawn-Versetzungen mit vollem Feld blieb
  `StatCollected` 0. Den Kurzstrecken-Kontrolltest (25 Studs, mit/ohne Reset) habe ich nicht wiederholt, der Code passt dazu.
- **Durchflug nach Teleport – nicht selbst wiederholt**; der Track wird bei der nächsten 10-Hz-Prüfung neu angelegt.
- **Keine Errors/Warnings – erfüllt** (nur die bekannte ContentId-Meldung).

Zusätzlich geprüft (Lücken des Implementers):
- **SuddenDeath:** 7 getragen → 7 Drops, 0 getragen, Summe 50, Phase läuft weiter.
- **Ohne Team:** 6 getragen, Team entfernt → Drops, Spieler landet bei (0, 250, 0) auf der Mittelplattform, Summe 50.
- **Spielerabgang im Absturz-Moment** (Kick im `FellOut`-Handler): 8 Drops, Feld 50, keine Doppel-Drops. Der umgekehrte Fall
  (Abgang zuerst) ist durch `CarriedCrystals = 0` vor dem Drop ebenfalls abgedeckt (Code-Analyse).
- **Mit ca. 300 ms Ping:** Absturz mit 8 → ein `FellOut`, 0 getragen, Spawn, Summe 50.

### Bewertung der offenen Fragen
- **`CrystalsLostOnDeath` nach Absturz und Tod = 0: richtig, kein Fehler.** Gemessen 8 nach dem Absturz, 0 nach dem Tod. Das
  Attribut wird nur in der Todesanzeige gezeigt und meint dort „bei diesem Tod verloren“ (T-038). 8 wäre falsch, weil die
  Kristalle schon beim Absturz gefallen sind.
- **Statistik (T-035) beim Absturz: richtig.** `Deaths` bleibt gleich (Absturz ist kein Tod), `Collected`/`Deposited` unverändert;
  der anschliessende Tod zählt genau 1.

### Mängel (nach Schwere: kritisch / wichtig / klein)
Kritisch: keine. Wichtig: keine.
- klein – `CrystalField.luau:41,287` – `teleportConnection` wird nur zugewiesen, nie gelesen oder getrennt. Variable weglassen
  (wie bei `PlayerRemoving` direkt darüber) oder bei einem späteren `stop()` nutzen.
- klein – `CrystalDrops.luau:1-12` – Der Kopfkommentar nennt nur Tod und Abgang als Auslöser; Absturz ergänzen. Bei
  `LostOnDeathAttribute` ebenso: Der Wert wird jetzt auch beim Absturz gesetzt.
- Hinweis (Folge-Task, kein Mangel) – Kein UI-Modul zeigt `CrystalFeedback` „Dropped“ an. Wer abstürzt, sieht nur, dass seine
  Trage-Anzeige auf 0 springt. Eine kurze Meldung „N Kristalle verloren“ auch beim Absturz wäre hilfreich.

Von Hand zu testen: zwei Spieler, einer stürzt ab, der andere sammelt die Drops ein.
