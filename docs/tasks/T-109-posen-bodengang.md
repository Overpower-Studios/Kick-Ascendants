# T-109: Posen Bodengang (Stehen, Laufen, Sprung, weiche Landung)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-109-posen-bodengang
- **Abhängig von:** T-108 (bringt T-107, T-012 und – für das Multiplikator-Kriterium – T-014 mit; T-101/T-105 gemerged)
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-zustand
- **Hinweis (Planner, 2026-12-19):** Nach dem ersten Playtest hat Patrick entschieden, dass Posen flüssig statt getaktet
  laufen. T-126 baut darauf auf und ersetzt Stufen-/Takt-Logik und die Takt-Kriterien dieses Tasks (Pose-Updates/s 12,
  Standwechsel 0,5 s, `LandSoft` 2 Takte). T-109 bleibt als Zwischenstand freigegeben.

## Ziel
Am Boden stehen, laufen und springen alle Charaktere mit eigenen, getakteten Posen – für den eigenen Spieler und für
alle anderen sichtbar.

## Umfang
- `src/client/Animation/States/GroundPoses.luau` (neu): wählt im Takt anhand `MovementPresence.Get(character)`
  (Zustand `Ground`):
  - **Stehen** (`horizontalSpeed` < `AnimationConfig.Ground.IdleSpeed`): `GroundIdleA`/`GroundIdleB` im Wechsel alle `IdleSwapTime`.
  - **Laufen:** 4 Posen pro Doppelschritt `RunContactL`, `RunPassL`, `RunContactR`, `RunPassR` (rechts = gespiegelt);
    Fortschritt nach gelaufener Strecke: ein voller Doppelschritt pro `StrideLength`. Bei 16 Studs/s sind das
    8 Posenwechsel/s – unter dem Takt von 12, also ohne Aussetzer. Würde der Zyklus schneller als
    `Ground.MaxCycleRate` Posen/s laufen (z. B. Lande-Schwung), wird die Zyklus-Geschwindigkeit dort gedeckelt
    (Rutschen/Sprint übernehmen T-112/T-113).
  - **Sprung** (nicht `grounded`, im Zustand `Ground`): `JumpRise` (vertikal > 0), `JumpApex` (|vertikal| <
    `ApexSpeed`), `JumpFall` (vertikal < 0).
  - **Weiche Landung:** beim Wechsel nicht-grounded → grounded im Zustand `Ground` `PlayOneShot("LandSoft",
    SoftLandTicks)`.
- **Teleport/Korrektur (T-012):** Bei der Art `Teleport` aus `MovementSignals` `PosePlayer.Reset()` und dann
  `GroundIdleA` – **keine** `LandSoft`, auch wenn der Charakter vorher in der Luft war (der Teleport setzt den Zustand
  auf `Ground`, das ist keine Landung).
- **Tempo-Multiplikator (T-014/T-020):** Der Lauf-Zyklus folgt der gelaufenen Strecke und wird dadurch automatisch
  langsamer; `Ground.IdleSpeed` und `ApexSpeed` bleiben absolut.
- Posen-Daten in `Poses.luau` (shared). Spiegelung links/rechts als Hilfsfunktion, nicht doppelt eintippen.
- Rutschen und harte Landung kommen in T-112.
- Nur Zustand `Ground`; andere Zustände behalten bis zu ihren Tasks die Pose `Neutral`.
- **Nicht** Teil dieses Tasks: Effekte (Staub: T-119), Rutschen/harte Landung (T-112).

## Betroffene Dateien (geplant)
- `src/client/Animation/States/GroundPoses.luau` (neu)
- `src/client/Animation/PosePlayer.luau` (nur falls eine Zustands-Auswahl-Schnittstelle fehlt)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A steht still: A's Pose wechselt sichtbar alle 0,5 ±0,1 s zwischen zwei Standposen (auf A und auf B).
- [ ] A läuft mit 16 Studs/s: Debug-Overlay zeigt 2,0 ±0,2 Doppelschritte pro Sekunde; Pose-Wechsel nur im Takt (Pose-Updates/s 12 ±1).
- [ ] A läuft mit halbem Tempo: einmal per Controller/Touch-Joystick halb ausgelenkt (T-008/T-009), einmal mit Tempo-Multiplikator 0,5 (Server-Command-Bar `SetModifier(A, "test", 0.5)`, T-014; Lauftempo 8 ±1 Studs/s): Doppelschritte halbieren sich jeweils (1,0 ±0,2/s), auch auf B.
- [ ] Teleport: A läuft über eine Kante ins Leere und sinkt (Auffangen/Segeln) unter `ArenaConfig.MinHeight` (Rücksetzung auf den Spawn, T-012): A steht auf dem Spawn in Standpose, das Overlay zeigt **keine** `LandSoft` (auf A und B).
- [ ] A springt: Reihenfolge Steigen → Scheitel → Fallen ist auf A und B sichtbar (Debug-Overlay zeigt Posen-Namen); bei der Landung 2 Takte Stauch-Pose.
- [ ] B sieht A's Lauf-Zyklus synchron zur Bewegung (Beine laufen nicht weiter, wenn A anhält: ≤ 2 Takte nach Stillstand Standpose).
- [ ] A in einem anderen Zustand (Doppeltipp → Flug): GroundPoses gibt keine Pose mehr vor.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau` (`Ground`):
| Wert | Start | Quelle |
|---|---|---|
| IdleSwapTime | 0,5 s | Planner |
| Ground.IdleSpeed | 1 Stud/s | Planner |
| StrideLength | 8 Studs pro Doppelschritt | Planner (16 Studs/s → 2 Doppelschritte/s) |
| Ground.ApexSpeed | 4 Studs/s | Planner |
| Ground.MaxCycleRate | 10 Posenwechsel/s | Planner (unter `PoseRate` 12) |
| Ground.SoftLandTicks | 2 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Stand:** gestapelt auf `feature/T-108-bewegungs-signale` (T-107/T-108 noch nicht in main). Kein Studio-MCP, kein `luau-analyze`:
nur statisch geprüft, `rojo build default.project.json` läuft fehlerfrei. **Kein Akzeptanzkriterium ist im Playtest geprüft.**

### Geänderte Dateien
- `src/client/Animation/States/GroundPoses.luau` (neu): ein Datensatz pro Charakter (`MovementSignals.OnAttach`), Takt-Rückruf mit
  Priorität `TickPriority.States` (nach der Presence-Abtastung, vor dem PosePlayer-Takt). Eigener und fremde Charaktere gleich
  (PosePlayer: lokal über `Animation.GetLocalPlayer`, fremd über `MovementPresence.GetPosePlayer`). Stehen, Laufen (Strecke statt Zeit),
  Sprung, `LandSoft`-One-Shot, Teleport (`Observe`, Art `Teleport`: `Reset()` + `GroundIdleA`, danach `TeleportQuietTicks` Takte
  ohne Landungserkennung). Verlässt der Charakter `Ground`, wird einmal `Neutral` gesetzt, danach keine Vorgabe mehr.
- `src/client/Animation/init.luau`: eine Zeile in `Start` (nur bei `PosesEnabled`), reicht `GetLocalPlayer` durch (kein require-Kreis).
- `src/client/Animation/PresenceDebug.luau` (T-108-Debug, nur Studio): Billboard über Fremden zeigt zusätzlich Posen-Name,
  Doppelschritte/s, LandSoft-Zähler. `src/client/Animation/PosePlayer.luau` blieb unverändert.
- `src/shared/Data/AnimationConfig.luau` (shared): `Ground`-Block (alle Startwerte der Tabelle, dazu `MaxStepSeconds` 0.25 s als Hitch-Schutz,
  `TeleportQuietTicks` 2, Pose-Namen), `TickPriority.States = 50`, Asserts, Billboard-Größe 300x120 (5. Zeile).
  `PosesEnabled` bleibt **false** (siehe Offene Punkte).
- `src/shared/Data/Poses.luau` (shared): `GroundIdleA/B`, `RunContactL`, `RunPassL`, `JumpRise/Apex/Fall`, `LandSoft` als eigene Daten;
  `RunContactR`/`RunPassR` per neuer Hilfsfunktion `Poses.Mirror` (Left/Right tauschen, Drehung (x, -y, -z), Versatz-X negiert).
  Alle Winkel liegen unter `TorsoJointMaxAngle` (Waist max 20 Grad). Assert, dass alle Bodengang-Posen existieren.

### Rechenprobe (awk, 12 Takte/s, Zyklus = Tempo*dt/StrideLength, Deckel MaxCycleRate*StrideLength/4 = 20 Studs/s)
| Tempo | Zyklus-Tempo | Doppelschritte/s | Posenwechsel/s |
|---|---|---|---|
| 16 | 16 | 2,00 | 8,0 |
| 8 | 8 | 1,00 | 4,1 |
| 24 | 20 (gedeckelt) | 2,50 | 10,0 |
| 30 | 20 (gedeckelt) | 2,50 | 10,0 |

### Prüfanleitung für Patricks Playtest (Studio, "Start Server", 2 Clients A und B)
Vorher **lokal** `AnimationConfig.PosesEnabled = true` setzen (nicht committen; der Schalter ist im Commit `false`) und Rojo verbinden.
Overlay (eigener Charakter): Zeile "Boden: Modus | Pose | Doppelschritte/s | LandSoft-Zähler". Auf B: Billboard über A zeigt Pose,
Doppelschritte/s, LandSoft-Zähler.
1. A steht: Pose wechselt alle 0,5 ±0,1 s (Overlay A, Billboard auf B).
2. A läuft 16 Studs/s: Doppelschritte/s 2,0 ±0,2; Pose-Updates/s (Zeile aus T-107) 12 ±1.
3. Halbes Tempo (a: Joystick halb, b: `SetModifier(A, "test", 0.5)`): Doppelschritte/s 1,0 ±0,2 auch auf B.
4. Teleport (ins Leere laufen, unter `ArenaConfig.MinHeight`): A steht auf dem Spawn in `GroundIdleA`, LandSoft-Zähler unverändert (A und B).
5. Sprung: JumpRise, JumpApex, JumpFall in dieser Reihenfolge, bei Landung 2 Takte `LandSoft` (A und B; Zähler +1).
6. A bleibt stehen: B sieht ≤ 2 Takte später eine Standpose.
7. Doppeltipp (Flug): Pose wird `Neutral`, GroundPoses gibt nichts mehr vor.
8. Console ohne Errors/Warnings.

### Ergebnis pro Kriterium
Alle acht: **nicht im Playtest geprüft** (kein Studio). Logik 2 und 3 per awk nachgerechnet (siehe Tabelle), der Rest nur gelesen/statisch.

### Offene Punkte
- `PosesEnabled` bleibt `false`: Dieser Task nennt das dauerhafte Einschalten nicht; der Kommentar in `AnimationConfig` und T-107 sagen
  "T-109 schaltet ihn dauerhaft ein". Ohne Playtest (und weil Flug/Segeln bis T-110/T-111 nur `Neutral` zeigen) habe ich es nicht getan.
  Patrick entscheidet nach dem Playtest; Kommentar im Config entsprechend angepasst.
- Posen-Winkel (Vorzeichen Knie/Ellbogen: Knie x negativ = gebeugt, Ellbogen x positiv = gebeugt) sind aus der Achsenkonvention in
  `Poses.luau` abgeleitet, nicht am Rig gesehen. Falls Beine/Arme falsch herum biegen: nur Vorzeichen in `Poses.luau` ändern.
- Auf unebenem Boden (Rampen, Kanten) kann `grounded` kurz kippen und dann `JumpFall` + `LandSoft` auslösen; der Task sieht dafür keine
  Entprellung vor (ggf. Planner-Notiz).

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- Entprellung von grounded (Rampen/Kanten) und Entscheidung zum dauerhaften PosesEnabled = true (siehe Umsetzung, Offene Punkte).

## Review
<!-- reviewer -->

## Review (2026-12-19)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff origin/feature/T-108-bewegungs-signale...HEAD` (2 Commits, 6 Dateien). Kein Studio-MCP, kein `luau-analyze`:
statisch gelesen, `rojo build default.project.json` fehlerfrei, Rechenlogik mit awk nachgerechnet (Simulation PoseClock-Akkumulator
bei 30/60/144 FPS → Takt → GroundPoses mit `MaxStepSeconds`-Deckel; Sprungbahn mit `Walk.JumpHeight` 7,2 und Gravity 196,2).

### Akzeptanzkriterien
Kein Kriterium ist im Playtest geprüft (weder vom Implementer noch vom Reviewer). Die Einschätzung unten beruht auf Code und Rechnung.
- [ ] Stehen, Wechsel alle 0,5 ±0,1 s: **nicht prüfbar (Playtest)**. Rechnung: Abstände 0,417–0,583 s (60/144 FPS), 0,40–0,60 s (30 FPS) – im Rahmen.
- [ ] Laufen 16 Studs/s, 2,0 ±0,2 Doppelschritte/s, Pose-Updates/s 12 ±1: **nicht prüfbar (Playtest)**. Rechnung: 2,000/s, 8,0 Posenwechsel/s, 12 Takte/s bei 30/60/144 FPS. Deckel: 24 und 30 Studs/s → 2,5/s, 10,0 Wechsel/s (= MaxCycleRate). Hitch 0,5 s → höchstens 0,25 s Fortschritt.
- [ ] Halbes Tempo (Joystick / Multiplikator 0,5): **nicht prüfbar (Playtest)**. Rechnung: 8 Studs/s → 1,000/s. Der Zyklus folgt dem gemessenen Tempo, also auch dem Multiplikator.
- [ ] Teleport ohne `LandSoft`: **nicht prüfbar (Playtest)**. Logik: plausibel beim Team-Spawn, Risiko beim Rückfall-Spawn (siehe Mangel K1).
- [ ] Sprung Steigen → Scheitel → Fallen, Landung 2 Takte: **voraussichtlich NICHT erfüllt** (siehe Mangel W1). `LandSoft` 2 Takte: korrekt (`PlayOneShot` bei Prio 50 vor dem PosePlayer-Takt bei Prio 100, ticksLeft 2 → 2 Takte).
- [ ] B sieht den Zyklus synchron, ≤ 2 Takte nach Stillstand Standpose: **nicht prüfbar (Playtest)**. Logik: Standpose ab dem ersten Takt mit horizontalSpeed < 1; hängt davon ab, wie schnell die replizierte Geschwindigkeit auf 0 fällt.
- [ ] Anderer Zustand → keine Vorgabe mehr: Logik erfüllt (einmal `Neutral`, danach `return`). Playtest offen.
- [ ] Keine Errors/Warnings: **nicht prüfbar**. Statisch fand ich keinen Typfehler: Rückrufe mit weniger Parametern als `Observer`/`OnTick` sind in Luau erlaubt (dasselbe Muster wie in MovementPresence). `RunCycle`-Index liegt immer in 1..4 (Fortschritt ≥ 0, `% 1` < 1). Die Asserts in Poses/AnimationConfig sind erfüllt.

### Weitere Prüfpunkte
- **Vorzeichen / Mirror:** stimmen mit der Achsenkonvention in Poses.luau überein. Nachgerechnet mit CFrame.Angles auf die hängende Gliedmasse: Hüfte x>0 → vorn, Knie x<0 → gebeugt, Ellbogen x>0 → Unterarm vorn, Taille x<0 → vorgeneigt, Schulter z<0 links nach aussen. Die Arme laufen gegengleich zu den Beinen. `Mirror` (x, -y, -z), Versatz -x: korrekt für eine Spiegelung an der YZ-Ebene (M·Rx·Ry·Rz·M = Rx(a)·Ry(-b)·Rz(-c)). Die Gelenknamen werden richtig getauscht, Waist bleibt unverändert.
- **TorsoJointMaxAngle:** Waist höchstens |20| (LandSoft) < 35. Root und Neck werden nicht benutzt. Es gibt keine Clamp-Warnung.
- **PosesEnabled = false:** Das Verhalten ist unverändert. `GroundPoses.Start` läuft nur hinter dem Guard in `Animation.Start`. Das Require über PresenceDebug hat keine Seiteneffekte, die neuen Asserts sind erfüllt. Die Abweichung im Debug-Billboard (nur Studio) zeigt „-“/0. Die Entscheidung, den Schalter nicht dauerhaft einzuschalten, ist sauber dokumentiert (Umsetzung → Offene Punkte, Kommentar in AnimationConfig, Planner-Notiz).
- **Aufräumen:** Ein Datensatz pro Charakter. Er wird per `MovementSignals.OnAttach` angelegt und in dessen Cleanup entfernt (CharacterRemoving/PlayerRemoving → detach). Der PosePlayer wird jeden Takt neu geholt und nicht zwischengespeichert, daher bleibt keine Referenz auf zerstörte Player. Tick, Observer und Overlay-Provider sind einmalig angemeldet und leben mit dem Modul (mit Start-Guard). Ich sehe kein Leck.
- **Require-Kreis:** Es gibt keinen. MovementPresence lädt PresenceDebug erst in `Start`, GroundPoses lädt MovementPresence oben.
- **Sicherheit:** Es gibt keine neuen Remotes und nichts Serverseitiges. Alles ist rein kosmetisch und wird von jedem Client lokal berechnet.
- **CLAUDE.md:** `--!strict` ist gesetzt, es gibt keine deprecated APIs, die Zahlen stehen in `AnimationConfig.Ground` bzw. die Posen als Daten in `Poses.luau`. Ownership: Animation und Debug gehören zu Patrick. Shared (Poses, AnimationConfig) muss im PR-Text erwähnt werden.
- **Scope:** Die Zusätze `MaxStepSeconds`, `TeleportQuietTicks`, `TickPriority.States` und die Billboard-Zeile dienen direkt den Kriterien. Ich sehe kein Übermass.
- **IP:** Die Posen und Namen sind eigene, generische Begriffe (Idle, Run, Jump, Land). Es gibt keine Bezüge zum Original.

### Mängel (nach Schwere)
**kritisch:** keine.

**wichtig**
- W1 `src/shared/Data/AnimationConfig.luau` (`Ground.ApexSpeed = 4`) und `src/client/Animation/States/GroundPoses.luau:63` (`pickAirPose`): Das Scheitel-Fenster ist zu kurz für den Takt, deshalb fehlt `JumpApex` in etwa der Hälfte der Sprünge. Rechnung: v0 = √(2·196,2·7,2) ≈ 53 Studs/s. |v| < 4 gilt nur 8/196,2 ≈ 0,041 s, ein Takt dauert aber 0,083 s. Nach der awk-Rechnung über die Takt-Phase erscheint der Scheitel nur in 49 % der Sprünge, bei den übrigen folgt Fallen direkt auf Steigen. Kriterium 5 („Steigen → Scheitel → Fallen sichtbar“) fällt damit im Playtest zufällig durch. Der Startwert kommt zwar vom Planner, der Widerspruch zum Kriterium ist aber nachrechenbar und gehört gelöst. **Vorschlag (eins von beiden):** (a) Ohne Bezug auf die Schwerkraft: im Datensatz die letzte Luft-Pose merken. Wechselt sie von `JumpRise` direkt nach `JumpFall`, in diesem Takt noch `JumpApex` zeigen (bzw. für mindestens 1 Takt halten). (b) `ApexSpeed` auf ≥ Gravity/(2·PoseRate) ≈ 8,2 anheben (z. B. 9; awk: 8 → 98 %, 12 → 100 %). Dazu ein Assert/Kommentar mit der Herleitung, und die Planner-Tabelle als Abweichung vermerken. (a) ist robuster, weil es auch bei anderer Schwerkraft und anderem JumpHeight hält.

**klein**
- K1 `GroundPoses.luau` (`onSignal`, `quietTicks`): Die Teleport-Ruhe ist fest auf 2 Takte (0,17 s) eingestellt. Der Rückfall-Spawn `ArenaConfig.FallbackSpawnPosition` (Spieler ohne Team bzw. ohne gefundenen Team-Spawn) liegt laut Kommentar 10–15 Studs über der Plattform. Der Fall dauert ≈ 0,32–0,39 s (≈ 4–5 Takte), danach folgen `JumpFall` und ein `LandSoft`. Im Kriterium-4-Playtest ohne Team-Zuordnung würde das Overlay also eine LandSoft zeigen. Vorschlag: nach einem Teleport die Landungserkennung aussetzen, bis zum ersten Mal `grounded` gilt (mit Obergrenze in Sekunden statt Takten, aus `AnimationConfig.Ground`). Bei der Bodenrichtung in den Luft-Posen kann man ebenfalls direkt die Standpose zeigen.
- K2 `GroundPoses.luau:onSignal`: Die Art `Teleport` kommt auch bei `reason = "Correction"` (Flug-Verstoss) und setzt dann den PosePlayer per `Reset()` zurück, auch im Zustand Flight/Descent. Heute ist das harmlos. Sobald T-110/T-111 Ebenen oder One-Shots setzen, löscht GroundPoses aber fremde Zustands-Posen. Vorschlag: `Reset()` nur ausführen, wenn der Datensatz `active` ist oder der Zustand `Ground` ist, oder im Kommentar festhalten, dass das so gewollt ist.
- K3 `GroundPoses.luau:onSignal` (eigener Charakter): `MovementState.OnCorrection` meldet den Teleport, bevor `setState("Ground")` läuft. Beim Absturz aus `Descent` wird deshalb `SetPose(GroundIdleA)` übersprungen, `Reset()` setzt `Neutral`, und erst im nächsten Takt erscheint `GroundIdleA`. Das ergibt ≤ 1 Takt Neutral und ist für das Kriterium unkritisch. Vorschlag: im Kommentar erwähnen oder `GroundIdleA` unabhängig vom Zustand setzen, wenn die Art `Teleport` vom Server mit „Teleport“ kommt.
- K4 `GroundPoses.luau` (`Record.alive`): Das Feld wird gesetzt, aber nie gelesen. Entfernen oder in `update`/`onSignal` abfragen.
- K5 Kanten/Rampen-Flackern (vom Implementer gemeldet): Ein einzelner Takt mit `grounded = false` erzeugt einen Luft-Pose-Blitz und danach `LandSoft`. Das ist in der Planner-Notiz erfasst und für diesen Task kein Mangel.

### Für die nächste Runde
W1 beheben. K1 und K2 sind empfohlen, K3 und K4 optional. Danach den Playtest nach der Prüfanleitung mit `PosesEnabled = true` lokal durch einen Menschen. Die Kriterien gelten erst danach als erfüllt.

## Umsetzung Runde 2
Kein Studio-MCP, kein `luau-analyze`: statisch geprüft, `rojo build default.project.json` läuft fehlerfrei. **Kein Playtest.**
Geändert: `src/client/Animation/States/GroundPoses.luau`, `src/shared/Data/AnimationConfig.luau` (shared).
- **W1:** Wechselt die Luft-Pose im Takt direkt von `JumpRise` auf `JumpFall`, zeigt dieser Takt `JumpApex` (Datensatzfeld `lastAirPose`,
  am Boden zurückgesetzt). `ApexSpeed` bleibt 4 (keine Abweichung von der Planner-Tabelle). awk über 1000 Takt-Phasen (12 Takte/s,
  v0 = 53,2 Studs/s, Gravity 196,2): `JumpApex` in 100,0 % der Sprünge (vorher 48,9 %).
- **K1:** `TeleportQuietTicks` ersetzt durch `Ground.TeleportQuietMaxSeconds = 1`. Nach Teleport keine Landungserkennung, bis zum
  ersten Takt mit `grounded` (dieser zählt nicht als Landung) oder bis die Obergrenze erreicht ist.
- **K2:** `Reset()` + `GroundIdleA` nur, wenn `MovementPresence` den Zustand `Ground` meldet; sonst bleiben Flug-/Segel-Posen unberührt.
  Die Landungs-Ruhe wird immer gesetzt.
- **K3:** Erledigt als Nebeneffekt von K2: Kommt das Signal vor dem Wechsel auf `Ground` (Absturz aus Descent), gibt es kein `Reset()`
  mehr (also kein Neutral-Takt); der erste Ground-Takt setzt die Pose selbst.
- **K4:** `Record.alive` entfernt.
- Kriterien: weiterhin nicht im Playtest geprüft. Prüfanleitung (Runde 1) gilt unverändert; Punkt 5: Scheitel muss jetzt immer erscheinen.

## Review Runde 2 (2026-12-19)
Urteil: FREIGEGEBEN

Geprüft: `git diff origin/feature/T-108-bewegungs-signale...HEAD` und gezielt `3748c13..fcd56a3` (GroundPoses.luau, AnimationConfig.luau).
Kein Studio-MCP, kein `luau-analyze`: statisch gelesen, `rojo build default.project.json` fehlerfrei. Keine Reste von
`TeleportQuietTicks`/`quietTicks`/`Record.alive` (die `alive`-Treffer in MovementPresence sind ein eigenes Feld).
Reihenfolge Teleport-Signal → `setState("Ground")` nachgelesen: `MovementState.onCorrection` startet die Rückrufe per
`task.spawn` (läuft sofort) vor `ApplyCorrection`/`setState`. Die Annahme in `onSignal` stimmt also.

### Akzeptanzkriterien
Wie in Runde 1: Kein Kriterium ist im Playtest geprüft. Sie gelten erst nach dem Playtest durch einen Menschen nach der Prüfanleitung
(lokal `PosesEnabled = true`) als erfüllt. Was sich gegenüber Runde 1 ändert:
- [ ] Sprung Steigen → Scheitel → Fallen: **Logik jetzt erfüllt.** Ein Wechsel `JumpRise` → `JumpFall` im selben Takt wird zu
  `JumpApex`. Danach ist `lastAirPose = JumpApex`, und der nächste Takt zeigt `JumpFall`. Der Scheitel steht damit genau 1 Takt,
  unabhängig von Schwerkraft und Sprunghöhe. `LandSoft` bleibt bei 2 Takten.
- [ ] Teleport ohne `LandSoft`: **Logik jetzt erfüllt, auch beim Rückfall-Spawn.** Die Ruhe hält bis zum ersten Takt mit `grounded`
  (Fall aus 10–15 Studs ≈ 0,4 s < 1 s Obergrenze). Dieser Takt zählt nicht als Landung. Während des Falls auf den Spawn sind
  Luft-Posen zu sehen (Start mit v ≈ 0 → `JumpApex`, dann `JumpFall`). Es gibt keinen falschen Zwangs-Scheitel, weil `lastAirPose`
  im Signal auf nil gesetzt wird.
- Übrige Kriterien: unverändert gegenüber Runde 1.

### Prüfung der Punkte aus Runde 1
- **W1 erledigt.** Grenzfälle:
  - Abrutschen von einer Kante (Fallen ohne Steigen): `lastAirPose` ist nil oder `JumpApex`, also kein falscher Scheitel.
  - Kurzer Hüpfer: Steigen → Fallen zeigt den Scheitel korrekt. Steigen → direkt grounded zeigt keinen Scheitel. Das ist bei
    < 2 Takten Flugzeit vertretbar.
  - Rampen-Flackern mit nur einem Luft-Takt: keine Änderung zu vorher.
  - Respawn: Ein neuer Charakter bekommt einen neuen Datensatz mit `lastAirPose = nil`.
- **K1 erledigt.**
  - Ist der Charakter nach dem Teleport nicht im Zustand Ground (Art `Correction` im Flug/Segeln), bleibt `quiet` stehen, bis der
    erste Ground-Takt kommt. Dort endet die Ruhe sofort, wenn `quietUntil` vorbei ist. Das ist harmlos, denn der Eintritt in Ground
    meldet ohnehin keine Landung.
  - Der Charakter wird nach dem Teleport nie grounded: Die Ruhe endet nach 1 s, danach zählt die nächste echte Landung normal.
- **K2 erledigt.** `Reset()` und `GroundIdleA` laufen nur noch, wenn MovementPresence den Zustand Ground meldet.
- **K3 erledigt.** Es gibt keinen Neutral-Takt mehr beim Absturz aus Descent.
- **K4 erledigt.**
- **Neue Fehler:** keine kritischen oder wichtigen. Zwei kleine Punkte stehen unten.
- **CLAUDE.md, Sicherheit, Aufräumen, IP, Scope:** unverändert sauber. `TeleportQuietMaxSeconds` steht in `AnimationConfig.Ground`
  (shared, im PR-Text erwähnen). Es gibt keine neuen Verbindungen, Remotes oder Magic Numbers.

### Mängel (nach Schwere)
**kritisch:** keine. **wichtig:** keine.

**klein** (für die Freigabe nicht nötig, gern bei Gelegenheit)
- N1 `src/client/Animation/States/GroundPoses.luau:97-102` (Eintritt in Ground):
  - Problem: `lastAirPose` wird beim Eintritt und beim Verlassen von Ground nicht zurückgesetzt. Ablauf: Sprung (`JumpRise`) →
    Doppeltipp in der Luft (Flight) → Doppeltipp knapp über dem Boden (`landOnGround`: Ground, aber noch nicht grounded, v < 0).
    Der erste Ground-Takt zeigt dann einen falschen `JumpApex` statt `JumpFall`.
  - Vorschlag: `record.lastAirPose = nil` in den Eintrittsblock schreiben (oder in den Block bei Z. 90–94).
- N2 `GroundPoses.luau:214-219` (`onSignal`):
  - Problem: Im Pfad des Kriteriums 4 (Absturz aus Descent) kommt das Signal vor dem Wechsel auf Ground. Dadurch läuft jetzt gar
    kein `Reset()` mehr, obwohl der Umfang „`Reset()` und dann `GroundIdleA`“ verlangt. Heute ist das folgenlos, weil Descent nur
    `Neutral` zeigt und keine Ebenen oder One-Shots setzt. Sobald T-110/T-111 Ebenen oder One-Shots setzen, könnten diese den
    Teleport überdauern.
  - Vorschlag: In `onSignal` ein Feld `pendingReset = true` setzen und es im ersten Ground-Takt einlösen: `Reset()` vor `SetPose`
    im Eintrittsblock. Alternativ in T-110/T-111 festhalten, dass jeder Zustand seine Ebenen beim Verlassen selbst räumt.
- N3 (Randfall, nur zur Kenntnis): Bei der Art `Correction` im Zustand Ground, wenn der Charakter grounded ist und das Ziel in der
  Luft liegt, kann der erste Takt nach dem Signal noch das alte `grounded = true` lesen (FloorMaterial erst nach dem Physik-Schritt).
  Dann endet die Ruhe zu früh und es folgt später eine `LandSoft`. Das ist kosmetisch und selten.

### Weiter
Den PR auf Basis `main` stellen, sobald T-108 gemergt ist, und shared-Änderungen im PR-Text nennen. Der Playtest nach der
Prüfanleitung durch Patrick ist Voraussetzung dafür, die Kriterien abzuhaken.
