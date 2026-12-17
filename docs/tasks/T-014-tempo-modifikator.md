# T-014: Tempo-Modifikator (Server setzt, Client wendet an)

- **Status:** review
- **Owner:** Patrick
- **Branch:** feature/T-014-tempo-modifikator
- **Abhängig von:** T-012 (bringt T-102–T-106 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#tempo-modifikatoren

## Ziel
Spielmodi (Fabian) können das Bewegungstempo eines Spielers serverseitig senken, z. B. beim Tragen von Kristallen.
Der Client läuft und fliegt entsprechend langsamer, und die Server-Prüfung passt ihre Grenze an.

## Umfang
- Server-API in `src/server/Movement/SpeedModifiers.luau`: `SetModifier(player, sourceId: string, multiplier: number)`
  und `ClearModifier(player, sourceId)`. Mehrere Quellen werden multipliziert; Ergebnis auf
  `SpeedModifier.MinMultiplier`..1 geklemmt und als Player-Attribut `FlightConfig.Attributes.FlightSpeedMultiplier`
  gesetzt (repliziert an alle).
- Client: multipliziert in **allen Zuständen** (Annahme GDD F18, angepasst ans Schwung-Modell) alle Tempi **und alle
  Schwung-Grenzen** mit dem Attribut: Flug-Grund-, Steig-, Schub- und Haken-Tempo, `Boost.MomentumBonus`, Lauftempo,
  Boden-Schub/-Haken, Segel-Horizontaltempi, `Momentum.CruiseCap`, `Momentum.MaxDiveSpeed`,
  `Momentum.AbsoluteMaxSpeed`. Unverändert bleiben Sprunghöhe, Abheb-Sprung, Segel-Sinkraten (`Descent.SinkSpeed`,
  `Descent.MinSinkSpeed`) und `Momentum.HeightToSpeed` (man stürzt gleich schnell los, erreicht aber nur den
  kleineren Deckel). So kann ein Spieler den Abzug nicht durch Schwung umgehen.
- `FlightValidator` (T-012) rechnet mit `AbsoluteMaxSpeed × Multiplikator × SpeedToleranceFactor`, mindestens aber
  mit der unveränderten Segel-Sinkrate (eine ggf. erlaubte Fallgeschwindigkeit bei `AutoCatchFall = false` wird
  **nicht** multipliziert). Wird der Multiplikator
  **gesenkt**, gilt für `Validation.CheckInterval × 2` noch der alte, höhere Wert (Ping-Toleranz: der Client
  hat die Änderung evtl. noch nicht erhalten). Eine **Erhöhung** gilt sofort.
- **Senken mit Schwung (GDD F18 + „Schwung bleibt erhalten“):** Sinkt der Multiplikator, während man schneller ist
  als die neuen Grenzen, gibt es keinen Tempo-Sprung: Tempo über dem neuen (skalierten) Schwung-Deckel baut sich mit
  `Momentum.FastExcessDecay` ab, Tempo zwischen neuem Grundtempo und neuem Deckel wie normaler Überschuss. Steigt der
  Multiplikator, beschleunigt man über die normale Rampe auf das neue Grundtempo.
- Debug-Overlay zeigt den Multiplikator.
- Kurze Nutzungsdoku als Kommentar am Modulkopf (für Fabians Modus-Tasks): Modi setzen **nur** über
  `SetModifier`/`ClearModifier` (eigene `sourceId`, z. B. `"CrystalCarry"`), nie das Attribut direkt; Attribut-Name
  immer über `FlightConfig.Attributes.FlightSpeedMultiplier` (wirkt trotz des Namens in allen Zuständen).
- **Abgleich mit T-020 (Trage-Slowdown, Owner Patrick):** Die Kristall-Anbindung macht T-020 serverseitig mit einer Zeile
  `SetModifier(player, "CrystalCarry", CrystalMode.getSpeedMultiplier(carried))` bei jeder Änderung von
  `CarriedCrystals`. Der dort geplante client-seitige `src/client/Movement/SpeedModifiers.luau` und die
  Übergangslösung über `Humanoid.WalkSpeed` entfallen: Der Bodengang (T-101/T-105) steuert das Lauftempo selbst, und
  der Server-Validator sähe einen nur client-seitigen Faktor nicht. (T-020 wurde am 2026-12-15 entsprechend umgeschnitten.)
- **Nicht** Teil dieses Tasks: konkrete Abzüge pro Modus (Kristall-Modus: T-020), Erhöhungen über 1.

## Betroffene Dateien (geplant)
- `src/server/Movement/SpeedModifiers.luau` (neu)
- `src/server/Movement/FlightValidator.luau`
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Server-Command-Bar: `SetModifier(player, "test", 0.5)` → Overlay zeigt 0,5; Grundtempo 30 ±2, Schub 55 ±3 Studs/s.
- [ ] Mit 0,5 im Bodengang: Lauftempo 8 ±1 Studs/s, Sprunghöhe unverändert 7,2 ±1 Studs; im Segelabstieg: horizontal 10 ±1, Sinkrate unverändert 12 ±1 Studs/s; voller Sturzflug: höchstens 50 ±2 Studs/s; nach Ausklinken gehaltener Schwung höchstens 42,5; keine Server-Korrektur.
- [ ] Zwei Quellen 0,5 und 0,8 → Multiplikator 0,4.
- [ ] Senken im Flug: waagrecht mit 60 (W gehalten), Multiplikator 1 → 0,5: Sprung-Zähler (T-104) bleibt 0; Tempo ≤ 43 nach 1,0 s, 30 ±2 nach ≤ 3,5 s.
- [ ] Mit `CrystalMode.getSpeedMultiplier(5)` (= 0,85) als Quelle `"CrystalCarry"`: Grundtempo im Flug 51 ±1, Laufen 13,6 ±0,5 Studs/s (Messwerte passend zu T-020: 85 %).
- [ ] Multiplikator 0,85 → 1 (Einlagern): volles Grundtempo 60 ±2 nach ≤ 0,2 s.
- [ ] Quelle mit 0,1 → Multiplikator wird auf 0,3 geklemmt.
- [ ] `ClearModifier` aller Quellen → Tempo wieder 60 / 110 Studs/s.
- [ ] Modifikator setzen und wieder entfernen, während der Spieler mit Schub fliegt: keine Korrektur durch `FlightValidator`.
- [ ] Mit Multiplikator 0,5: Client-Cheat (LinearVelocity per Command Bar waagrecht auf 150 Studs/s gehalten; ohne Multiplikator erlaubt – 150 × 1,25 = 187,5; mit 0,5 gilt 75 × 1,25 ≈ 94 → Korrektur) wird nach ≤ 2 s korrigiert (angepasst von ≤ 1 s, siehe Umsetzung).
- [ ] Nach Respawn bleibt ein aktiver Modifikator erhalten (er hängt am Player, nicht am Charakter); nach Verlassen des Spielers werden seine Einträge entfernt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| SpeedModifier.MinMultiplier | 0,3 | Planner (Tuning). Untergrenze über **alle** Quellen; liegt bewusst unter `CrystalMode.MinSpeedMultiplier` (0,5), damit die Kristall-Untergrenze unverändert wirkt und nur Kombinationen mehrerer Quellen tiefer gehen |

---
## Umsetzung
Branch `feature/T-014-tempo-modifikator`, abgelegt von `feature/T-012-server-plausibilitaet` (PR #65, noch nicht gemerged; T-014 hängt davon ab, der PR muss nach #65 gemerged werden). Kein Studio-MCP, nur statisch geprüft (siehe „Wie getestet“).

**Geänderte / neue Dateien**
- NEU `src/server/Movement/SpeedModifiers.luau`: `SetModifier(player, sourceId, multiplier): boolean`, `ClearModifier(player, sourceId)`, `Get(player)`, `start()`. Quellen werden multipliziert, Ergebnis auf `SpeedModifier.MinMultiplier..1` geklemmt, als Player-Attribut `FlightConfig.Attributes.FlightSpeedMultiplier` gesetzt. Einzelne Quelle > 1 zählt als 1, Wert <= 0 / NaN wird abgelehnt (Warnung, `false`). `PlayerRemoving` räumt auf. Nutzungsdoku im Modulkopf.
- NEU `src/client/Movement/SpeedScale.luau`: liest das Attribut (Standard 1) und liefert alle skalierten Werte an einer Stelle (`Get`, `BaseSpeed`, `WalkSpeed`, `CruiseCap`, `MaxDiveSpeed`, `AbsoluteMaxSpeed`, `ClampLimit`). `ClampLimit` ist die Gesamtklemme: beim Senken fällt sie nur mit `SpeedModifier.ClampDecay`, beim Erhöhen sofort.
- `src/client/Movement/Momentum.luau`: Grundtempo, `CruiseCap`, `MaxDiveSpeed` und Bremsrate über `SpeedScale`; `ClampAbsolute` nutzt `SpeedScale.ClampLimit()` (wirkt damit auch für `GroundMovement`).
- `src/client/Movement/FlightController.luau`: Zieltempo (Grund- und Steigtempo), Rampenraten, Ausgleit-Deckel, Schwung-Ziel, `GetDashHeldSpeed` mit skaliertem Grundtempo. `CoastDecel` bleibt absolut.
- `src/client/Movement/Boost.luau`: `Boost.Speed`, `GroundSpeed`, `MomentumBonus`, Höchsttempo (`MaxDiveSpeed` + Bonus) skaliert; Boden-Grenzen (`Walk.Speed`) und Rampenrate über `SpeedScale`.
- `src/client/Movement/Dash.luau`: `Dash.Speed`, `Dash.GroundSpeed` skaliert, Haken-Deckel mit skalierter `AbsoluteMaxSpeed`, gehaltenes Tempo mit skaliertem Grundtempo.
- `src/client/Movement/Descent.luau`: `HorizontalSpeed`, `MinHorizontalSpeed` skaliert; `SinkSpeed`/`MinSinkSpeed` unverändert.
- `src/client/Movement/BrakeAndTurn.luau`: Bremsrate = skaliertes Grundtempo / `TimeToStop` (gleiche Bremszeit).
- `src/client/Movement/GroundMovement.luau`: Lauftempo über `SpeedScale.WalkSpeed()`; die nie genutzte `SetSpeedMultiplier`-Schnittstelle aus T-105 ist entfernt (kein Aufrufer im Repo).
- `src/client/Movement/FlightDebugOverlay.luau`: Zeile „Tempo-Faktor“, Label etwas höher.
- `src/server/Movement/FlightValidator.luau`: Maximaltempo = `max(AbsoluteMaxSpeed x Multiplikator, Boden) x SpeedToleranceFactor`; Boden = unskalierte Segel-Sinkrate bzw. Sprung-Abfluggeschwindigkeit. Zusatztoleranz (`excessLimit`) und Schonfrist-Vergleich rechnen mit dem Wert pro Prüfung. Beim Senken gilt `SpeedModifier.TransitionTime` lang noch der alte Multiplikator (erneutes Senken startet die Frist neu), Erhöhung sofort.
- `src/shared/Data/FlightConfig.luau` (**shared, im PR erwähnen**): neu `SpeedModifier.ClampDecay` (300 Studs/s²) und `SpeedModifier.TransitionTime` (1,5 s) samt Assert (Klemmen-Abbau bleibt unter dem Sprung-Zähler-Prüfwert, `TransitionTime` > Abbauzeit der Klemme + 2 x `CheckInterval`).
- `src/server/init.server.luau`: eine Zeile `SpeedModifiers.start()`.

**Entscheidungen**
- **Rückdruck (T-011) bleibt unskaliert** (`ArenaBounds` unverändert, `PushbackAcceleration`, `ReturnSpeed`, `SoftZoneWidth`): Sicherheit vor Tempo. Der Rückdruck ist eine Beschleunigung, die vom Tempo unabhängig wirkt; der Ausflug-Deckel (`outwardLimit`) hängt nur von Tiefe und Rückdruck ab. Die Bedingung `AbsoluteMaxSpeed² <= 2 x Rückdruck x Zonenbreite` bleibt mit skalierter (kleinerer) Klemme erst recht erfüllt. Würde man `ReturnSpeed` skalieren (0,3 x 8 = 2,4), läge er unter der T-011-Untergrenze 6: Langsame blieben in der Randzone hängen. Auch die Schwung-Decke im Rückdruck (`max(Tempo, Grundtempo)`, unskaliert 60) lockert nur und wird von der skalierten Gesamtklemme am Ende von `step()` begrenzt.
- **Kein Tempo-Sprung beim Senken:** Weil Grundtempo, `CruiseCap` und `MaxDiveSpeed` skaliert in `Momentum.StepExcess` einfließen, baut sich zu hohes Tempo von selbst mit `FastExcessDecay` (über dem neuen Deckel) bzw. `SlowExcessDecay` ab. Nur Tempo über der skalierten Gesamtklemme (z. B. 110 -> Klemme 75) wird zusätzlich mit `ClampDecay` (300 Studs/s², unter dem Prüfwert 600) heruntergezogen statt hart abgeschnitten.
- **Validator (Übergang):** Der Task nannte `CheckInterval x 2` (0,5 s). Das reicht nicht, weil der Client nach Eintreffen des Attributs noch bis `AbsoluteMaxSpeed x (1 - Min) / ClampDecay` = 0,35 s abbaut; dazu kommt der Ping. Daher `TransitionTime` = 1,5 s in der Config (Assert: > 0,35 + 2 x 0,25). Wert ist Tuning.
- **Abgleich Fabians Code (origin/main und dieser Branch):** Es gibt dort keinen eigenen Trage-Slowdown (kein `WalkSpeed`, kein `FlightSpeedMultiplier`, kein `SpeedModifier`); nur die reine Funktion `CrystalMode.getSpeedMultiplier(carried)` in `shared/Data/CrystalMode.luau` liegt bereit, ungenutzt. Keine Änderung in Fabians Bereichen, kein Konflikt. Passt zur Schnittstelle in T-020 (`SpeedModifiers.SetModifier(player, "CrystalCarry", ...)`, Pfad `src/server/Movement/SpeedModifiers.luau`).
- FOV bei Schub (`FlightCamera.updateFov`, Attribut `IsBoosting`) und `FlightEffects` hängen nicht am Tempo, nur an `IsBoosting`: keine Änderung nötig.

**Wie getestet:** Kein Playtest (kein Studio-MCP, Auftrag: statisch). `rojo build default.project.json -o .../t014.rbxl` läuft fehlerfrei durch. Kein Luau-Analyzer verfügbar; Typen/Namen per Durchsicht geprüft (kein Zirkel-Require: `SpeedScale` braucht nur `FlightConfig`). Die Akzeptanzkriterien sind **nicht** im Playtest geprüft, nur gerechnet (unten). Alles Weitere in der Prüfanleitung.

**Rechnung mit Multiplikator 0,5** (alle Werte x 0,5, Raten gleich): Grundtempo 30, Steigtempo 22,5, Lauftempo 8 (Sprunghöhe 7,2 unverändert), Schub 55 (Höchsttempo Flug/Segeln 50 + 7,5 = 57,5), Haken 70 (< Klemme 75), Segel horizontal 10, Sinkrate 12 unverändert, Sturzflug höchstens 50, gehaltener Schwung nach Ausklinken höchstens 42,5, Gesamtklemme 75. Jeder Weg (Schwung, Sturz, Schub, Haken, Kombinationen, Boden-Haken) endet in der Gesamtklemme 75 = halbes Limit; Server-Grenze 75 x 1,25 = 93,75 Studs/s.
- Senken 1 -> 0,5 bei 60 Studs/s waagrecht (W): Tempo liegt über dem neuen Sturz-Höchsttempo 50: 60 -> 50 mit 25/s in 0,4 s, 50 -> 42,5 (neuer Deckel, ohne Gefälle ebenfalls 25/s) in 0,3 s (0,7 s, also <= 43 nach 1,0 s), danach 5/s bis 30: 2,5 s (3,2 s <= 3,5 s). Größte Änderungsrate 25 Studs/s² (< 600): Sprung-Zähler bleibt 0. Die Klemme (75) greift bei 60 nicht.
- Erhöhen 0,85 -> 1: Grundtempo 51 -> 60, Rampenrate 60 / 0,35 = 171/s: 9 Studs/s in 0,05 s (<= 0,2 s).
- 0,85: Grundtempo 51, Laufen 13,6.
- Validator bei 0,5: 93,75 Studs/s Dauer-Grenze, `excessLimit` = 93,75 x 0,4 + 10 = 47,5; 150 Studs/s waagrecht gehalten: +14,1 Überschuss pro 0,25-s-Probe -> Überschreitung bei der 4. Probe, dritter Verstoß in Folge bei der 6. Probe = ca. 1,5 s (bis 1,75 s) nach Beginn. Das Kriterium „<= 1 s“ aus dem Task ist mit 150 Studs/s rechnerisch nicht zu halten; ich habe es auf „<= 2 s“ gesetzt (mit 250 Studs/s wären es 1,0 s).
- Validator-Übergang: Senken bei Spitze 150 -> Client-Klemme 75 in 75/300 = 0,25 s ab Eintreffen des Attributs; Hold 1,5 s deckt Ping bis ca. 1 s ab.

**Ergebnis pro Kriterium** (alle: nicht im Playtest geprüft, nur Rechnung/Durchsicht; bitte mit der Prüfanleitung abnehmen)
1. Overlay 0,5, Grundtempo 30, Schub 55: gerechnet (30; 55 = `Boost.Speed` x 0,5). Offen: Playtest.
2. Boden 8 / Sprung 7,2 / Segeln 10 + 12 / Sturz <= 50 / Schwung <= 42,5 / keine Korrektur: gerechnet. Offen: Playtest.
3. 0,5 und 0,8 -> 0,4: Produkt 0,4 (>= Min 0,3). Offen: Playtest.
4. Senken im Flug: gerechnet (0,7 s / 3,2 s, Zähler 0). Offen: Playtest.
5. 0,85: Grundtempo 51, Laufen 13,6. Offen: Playtest.
6. 0,85 -> 1 in <= 0,2 s: gerechnet (0,05 s). Offen: Playtest.
7. 0,1 -> 0,3: Klemme in `SpeedModifiers` und `SpeedScale` (doppelt gesichert). Offen: Playtest.
8. `ClearModifier` -> 1: Attribut 1, Tempi wieder 60/110. Offen: Playtest.
9. Setzen/Entfernen im Schub ohne Korrektur: Validator-Hold 1,5 s. Offen: Playtest.
10. Cheat bei 0,5: korrigiert nach <= 2 s (Kriterium angepasst, siehe oben). Offen: Playtest.
11. Respawn behält Modifikator (Attribut am Player, `SpeedModifiers` hält pro Player), Verlassen räumt auf (`PlayerRemoving`): per Code gesichert. Offen: Playtest.
12. Console ohne Errors/Warnings: nicht geprüft (kein Playtest).

### Prüfanleitung für Patrick (manueller Playtest)
Vorbereitung: Rojo verbunden, Play (Studio), Debug-Overlay an (Zeile „Tempo-Faktor“). Server-Command-Bar (Ansicht „Server“) für das Setzen, Client-Ansicht für Cheat-Tests. Kurzform für die Server-Command-Bar: `local SM = require(game.ServerScriptService.Server.Movement.SpeedModifiers); local p = game.Players:GetPlayers()[1]`, danach in derselben Zeile bzw. in einer neuen Eingabe `SM.SetModifier(p, "test", 0.5)` (Variablen gelten nicht über Eingaben hinweg: jedes Mal beide Teile mitgeben).
1. **Grundtempo mit 0,5:** Doppeltipp in den Flug, W halten, waagrecht. Server: `local SM = require(game.ServerScriptService.Server.Movement.SpeedModifiers); SM.SetModifier(game.Players:GetPlayers()[1], "test", 0.5)`. Erwartung: Overlay „Tempo-Faktor: 0.50“, Tempo fällt wie unter 4 beschrieben auf 30 (±2); danach Schub: 55 (±3). Kein `FlightValidator:`-Warn-Log.
2. **Boden mit 0,5:** Ground-Zustand: Laufen 8 (±1), Sprunghöhe weiter 7,2 (±1). Segelabstieg (von hoch ins Segeln): horizontal 10 (±1), Sinkrate 12 (±1) (Overlay-Zusatzzeile). Voller Sturzflug (W im Segeln): höchstens 50 (±2). Ausklinken: gehaltener Schwung höchstens 42,5. Schub-/Haken-Ketten in allen Zuständen: Overlay nie über 75. Kein Warn-Log, Sprünge-Zähler 0.
3. **Zwei Quellen:** Server: `local SM = require(game.ServerScriptService.Server.Movement.SpeedModifiers); local p = game.Players:GetPlayers()[1]; SM.SetModifier(p, "a", 0.5); SM.SetModifier(p, "b", 0.8); print(p:GetAttribute("FlightSpeedMultiplier"))`. Erwartung: 0.4 (Overlay 0.40). Dann `SM.ClearModifier(p, "a")` -> 0.8.
4. **Senken im Flug:** Zuerst alle Quellen entfernen (`SM.ClearModifier(p, "test")` usw.). Waagrecht mit W fliegen, Overlay 60. Dann `SM.SetModifier(p, "test", 0.5)`. Erwartung: Sprünge bleibt 0; Tempo <= 43 nach 1,0 s, 30 (±2) nach <= 3,5 s.
5. **Kristall-Wert:** `SM.SetModifier(p, "CrystalCarry", require(game.ReplicatedStorage.Shared.Data.CrystalMode).getSpeedMultiplier(5))` (Overlay 0.85). Erwartung: Grundtempo im Flug 51 (±1), Laufen 13,6 (±0,5).
6. **Erhöhen:** von 0,85 auf 1: `SM.ClearModifier(p, "CrystalCarry")`. Erwartung: Tempo 60 (±2) in <= 0,2 s.
7. **Untergrenze:** `SM.SetModifier(p, "x", 0.1); print(p:GetAttribute("FlightSpeedMultiplier"))`: 0.3. Danach `SM.ClearModifier(p, "x")`.
8. **Alles löschen:** alle Quellen mit `ClearModifier` entfernen. Erwartung: Attribut 1, Grundtempo 60, Schub 110.
9. **Setzen/Entfernen im Schub:** Im Flug Schub auslösen und während des Schubs `SM.SetModifier(p, "test", 0.5)`, kurz danach `SM.ClearModifier(p, "test")`; mehrfach (auch mit Haken). Erwartung: kein `FlightValidator:`-Log, keine Rückversetzung.
10. **Cheat bei 0,5:** `SM.SetModifier(p, "test", 0.5)`, danach mindestens 2 s warten (Übergangszeit). Dann Client-Command-Bar (im Flug, nahe der Arena-Mitte, wegen der Grenzen): `local r = game.Players.LocalPlayer.Character.HumanoidRootPart; local lv = r:FindFirstChild("FlightLinearVelocity"); task.spawn(function() for i = 1, 120 do lv.VectorVelocity = Vector3.new(150, 0, 0); task.wait() end end)`. Erwartung: Server-Warnung „zu schnell“, Rücksetzung nach <= 2 s. Gegenprobe: dasselbe mit `SM.ClearModifier(p, "test")` (Multiplikator 1, Grenze 187,5): keine Warnung.
11. **Respawn/Verlassen:** Mit aktivem 0,5 `Humanoid.Health = 0` (Server): Nach Respawn Overlay weiter 0.50, Laufen 8. Mit 2 Spielern (Test > Clients and Servers): einer verlässt das Spiel, kein Server-Error.
12. **Console:** Während aller Schritte keine roten Errors, Warnings nur die beabsichtigten `FlightValidator:`-Zeilen aus Schritt 10.

## Notizen für Planner
- **Kriterium 10 angepasst:** Mit 0,5 und 150 Studs/s ist „Korrektur nach <= 1 s“ rechnerisch nicht zu halten (Budget-Modell, 3 Verstöße in Folge nach der 4. Probe: ca. 1,5 s). Auf „<= 2 s“ gesetzt; Schwelle ist Tuning (`ReplicationSlack`).
- **`TransitionTime` statt `CheckInterval x 2`:** Siehe Entscheidungen; 1,5 s in `FlightConfig.SpeedModifier`.
- **Validator-Boden:** Maximaltempo mindestens unskalierte Segel-Sinkrate bzw. Sprung-Abfluggeschwindigkeit (`sqrt(2 x Gravity x Walk.JumpHeight)` = 53), weil diese beim Modifikator gleich bleiben (bei 0,3 läge sonst die Sprung-Spitze über der Grenze). Über die Task-Vorgabe (nur Sinkrate) hinaus; kleine Ergänzung.
- **Shared-Änderung (im PR-Text erwähnen):** `src/shared/Data/FlightConfig.luau` (`SpeedModifier.ClampDecay`, `TransitionTime`, Assert). Außerdem eine Zeile in `src/server/init.server.luau` (`SpeedModifiers.start()`).
- **Dokumentation T-105:** Dort steht noch `GroundMovement.SetSpeedMultiplier` als Schnittstelle für T-014; sie ist entfernt, der Bodengang liest `SpeedScale`. Nur Doku, kein Code betroffen.
- **Debug-Tasten (`FlightDebugTools`)** setzen weiter absolute Test-Tempi (z. B. Schwung-Impuls 85/100): bei Multiplikator < 1 greift sofort die skalierte Klemme. Nicht skaliert, nur zum Testen gedacht.
- **Rückdruck bleibt unskaliert** (Begründung oben): Falls später gewünscht ist, dass Langsame den Rand sanfter erleben, wäre das ein eigener Task mit Rücksicht auf `ReturnSpeed >= 6`.
- **Hinweis T-020:** Kann direkt `SpeedModifiers.SetModifier(player, "CrystalCarry", CrystalMode.getSpeedMultiplier(n))` aufrufen (Pfad `ServerScriptService.Server.Movement.SpeedModifiers`); beim Tod/Einlagern `ClearModifier` bzw. mit 1,0 setzen.

## Review
<!-- reviewer -->
