# T-108: Bewegungs-Signale für andere Spieler (Ausbau des Effekt-Kanals aus T-013)

- **Status:** freigegeben (Review Runde 2; Playtest nach Prüfanleitung vor dem Merge)
- **Owner:** Patrick
- **Branch:** feature/T-108-bewegungs-signale
- **Abhängig von:** T-107 (PosePlayer); **T-012 (PR #65, offen)** – Pflicht für den Teleport-Teil
  (`ServerTeleport.Teleported`, Remote `MovementCorrection`); **T-014 (PR #66, offen)** – nur für die Multiplikator-Teile
  (der Attribut-Name `FlightConfig.Attributes.FlightSpeedMultiplier` liegt schon auf main; ohne T-014 mit Default 1
  lesen und das Kriterium unter „Umsetzung“ als übersprungen vermerken). Gemerged und Grundlage: T-101
  (`MovementState`), T-013 (Kanal `MovementFxState`).
- **GDD-Abschnitt:** docs/design/GDD.md#replikation-wie-andere-spieler-die-animation-sehen

## Ziel
Jeder Client kennt für **jeden** Charakter im Spiel den Bewegungszustand, die letzten Manöver und die aus der Physik
abgeleiteten Werte (Tempo, Bodenkontakt …) und hat für jeden fremden Charakter einen PosePlayer. Damit können alle
folgenden Posen- und Effekt-Tasks für alle Spieler gleich arbeiten.

## Grundsatz: ein einziger Kanal
T-013 hat den Replikationsweg für Optik schon gebaut und gemerged:
eigener Client → Remote `MovementFxState` → `MovementFxService` (prüft, Rate-Limit) → **Attribute am Character**
(`FxBoosting`, `FxDashAt`) → jeder Client liest sie und zeigt fremde Charaktere an. Der eigene Charakter reagiert
ohne Serverrunde auf die LocalPlayer-Attribute `IsBoosting`/`IsDashing`.

Dieser Task **baut genau diesen Weg aus**. Es gibt **kein** zweites Remote (`MovementSignal` entfällt), **keinen**
`MovementSignalRelay` und **keine** Weiterleitung Server → Client per Remote. Alles, was andere Clients sehen sollen,
landet als Server-Attribut am Character (Zustände als Wert, Ereignisse als Server-Zeitstempel). Vorteil: auch später
beitretende oder neu gestreamte Spieler lesen den aktuellen Stand.

| Datei | Was passiert |
|---|---|
| `src/shared/Remotes.luau` – Remote `MovementFxState` | **erweitert** (Signatur + Kopfkommentar), kein neues Remote – shared, im PR erwähnen |
| `src/server/Movement/MovementFxService.luau` | **erweitert** (neue Arten, Prüfung, Attribute, Teleport, Tod) |
| `src/client/Movement/FlightEffects.luau` | **aufgeteilt:** Der Kanal-Teil (Spieler-/Charakter-Verfolgung, Melden der eigenen Zustände, Lesen der Fx-Attribute, `Observe`/`IsActive`) zieht nach `MovementSignals.luau` um. In `FlightEffects` bleiben nur die Platzhalter-Instanzen aus T-013 (`FlightBoostFx`, `FlightDashFx`), die sich über `MovementSignals.Observe` anmelden. Für Spieler sieht alles aus wie vorher. Die Datei wird in T-117 gelöscht. |
| `src/client/Movement/MovementSignals.luau` | **neu** (Patrick-Bereich, ersetzt das früher geplante `src/client/Animation/MovementSignals.luau`) |
| `src/client/Animation/MovementPresence.luau` | **neu** |
| `src/shared/Data/FlightConfig.luau` (`Effects.Net`, `Attributes`) | **erweitert** – shared, im PR erwähnen |

## Umfang
- **Remote `MovementFxState`** (Client → Server): `FireServer(kind: string, active: boolean, payload: { dir: Vector3?,
  speed: number? }?)`. Die bestehenden Aufrufe `("Boost", true/false)` und `("Dash", true)` bleiben gültig.
- **Arten** als Liste in `FlightConfig.Effects.Net.Kinds` (nur diese sind gültig; `KindBoost`/`KindDash` bleiben):
  - Zustände (`active = true`): `Ground`, `Flight`, `Descent`, `DescentDive`, `DescentSlow`.
  - Schalter (`active` = an/aus): `Boost` (wie T-013), `Brake` (Vollbremsung).
  - Ereignisse (`active = true`): `Dash` (wie T-013, neu mit `payload.dir` = Haken-Richtung, Einheitsvektor in
    Weltkoordinaten), `Takeoff` (Abheben), `Fold` (Einklappen), `Release` (Ausklinken), `Catch` (Auffangen),
    `Land` (`payload.speed` = Aufprall-Tempo), `Turn` (Kehre).
  - Arten, deren Manöver noch nicht gemeldet werden, werden schon definiert; die Aufrufe bauen T-110–T-114 ein.
- **Server `MovementFxService` (erweitert):**
  - prüft: Art in der Liste; `active` boolean; `payload` nil oder Tabelle; `dir` endlich und Länge ≤ 1,01; `speed`
    endlich und 0 ≤ speed ≤ `Momentum.AbsoluteMaxSpeed × Validation.SpeedToleranceFactor`; eigener lebender Charakter.
    **Ausnahme:** „aus“-Meldungen (`Boost`/`Brake` mit `false`) werden auch bei totem Charakter angenommen
    (T-013-Review, Mangel 1).
  - Rate-Limit: der bestehende Token-Bucket bleibt, die Werte werden für die zusätzlichen Arten angehoben
    (siehe Startwerte). Verworfene Meldungen: höchstens ein `warn` pro Spieler und Minute, nur in Studio.
  - setzt Attribute am Character (Namen in `FlightConfig.Attributes`):
    - Zustand → `FxState` (String; ersetzt das früher geplante `AnimState`).
    - `Boost` → `FxBoosting` (unverändert, inkl. Rückstellung nach `Net.BoostMaxSeconds`).
    - `Brake` → `FxBraking` (bool), gleiche Rückstellung nach `Net.BrakeMaxSeconds`.
    - `Dash` → zuerst `FxDashDir` (Vector3), dann `FxDashAt` (unverändert: Serverzeit).
    - übrige Ereignisse → je ein Zeitstempel-Attribut `FxTakeoffAt`, `FxFoldAt`, `FxReleaseAt`, `FxCatchAt`,
      `FxTurnAt`, `FxLandAt` (Serverzeit, nie Client-Zeit); bei `Land` zuerst `FxLandSpeed`.
  - **Teleport/Korrektur (T-012):** abonniert `ServerTeleport.Teleported` (feuert für `Teleport` und `Correction`) und
    setzt `FxTeleportAt` (Serverzeit) am Character. Der Client kann einen Teleport **nicht** selbst melden (keine Art).
  - **Tod:** bei `Humanoid.Died` setzt der Server `FxBoosting` und `FxBraking` sofort auf `false`.
  - nutzt die Meldungen **für nichts anderes** (keine Prüfung, kein Schaden, keine Punkte) – wie bisher.
- **Client `src/client/Movement/MovementSignals.luau` (neu):**
  - übernimmt den Kanal-Teil aus `FlightEffects` (siehe Tabelle) unverändert im Verhalten.
  - meldet zusätzlich jeden Wechsel des lokalen `MovementState` als Zustands-Art (nicht pro Frame).
  - `Emit(kind, payload?)` für Manöver-Module: wirkt sofort lokal (Beobachter) und meldet an den Server.
  - `Observe(callback(character, kind, active, payload?))` → Abmelde-Funktion; `IsActive(character, kind)`;
    `GetLast(character, kind)` → Zeitpunkt + payload des letzten Ereignisses.
    - Zuerst melden, dann Beobachter aufrufen; ein Fehler in einem Beobachter bricht weder das Melden noch die
      anderen Beobachter ab (T-013-Review, Mangel 3).
    - Ein neuer Beobachter bekommt den aktuellen Stand aller aktiven Zustände/Schalter sofort nachgespielt
      (T-013-Review, Mangel 4).
  - fremde Charaktere: Zustände und Schalter werden auch beim ersten Lesen gemeldet (Spätbeitritt), **Ereignisse nur bei
    einer Änderung** des Attributs (ein Spätbeitritt spielt keine alten Ereignisse ab).
  - **Teleport:** eigener Client: jede `MovementCorrection` (T-012, beide Gründe) meldet lokal die Art `Teleport`;
    fremde: Änderung von `FxTeleportAt`. Folge-Tasks beenden darauf laufende Manöver-Posen und Effekte (siehe dort).
  - **Streaming:** Fehlt der HumanoidRootPart eines fremden Charakters, wird angehängt, sobald er erscheint (statt
    nach 5 s mit `warn` aufzugeben; T-013-Review, Mangel 7).
- **Client `src/client/Animation/MovementPresence.luau` (neu):** pro Charakter (eigener + fremde)
  `Get(character)` → `{ state, subState, lastEvent, lastEventTime, velocity, horizontalSpeed, verticalSpeed,
  turnRate, grounded, speedMultiplier, excessSpeed, lastTeleportTime }`:
  - eigener Charakter: Zustand aus `MovementState` (ohne Netz-Umweg), Tempo aus dem `FlightController`, Multiplikator
    aus dem Client-Modul von T-014 (`SpeedScale`, Name laut PR #66 prüfen);
  - fremde Charaktere: Zustand aus `FxState`, Ereignisse aus `MovementSignals`, Multiplikator aus dem Player-Attribut
    `FlightSpeedMultiplier` (Default 1), alle Bewegungswerte aus der replizierten Physik: Tempo aus
    `AssemblyLinearVelocity`, **nicht** aus der Positions-Differenz (sonst entsteht beim Teleport eine riesige
    Tempo-Spitze); Bodenkontakt per kurzem Raycast **im Takt** (Länge `AnimationConfig.GroundProbeLength`);
  - `excessSpeed` = Tempo − `Move.BaseSpeed × speedMultiplier` (≥ 0) – Überschuss immer relativ zum skalierten
    Grundtempo, wie in T-014.
- Für jeden fremden Charakter, der erscheint (auch Streaming, Respawn, später beitretende Spieler), einen PosePlayer
  anlegen; beim Entfernen aufräumen. Pose vorerst `Neutral` (Posen kommen in T-109+).
- **Debug (nur Studio):** `BillboardGui` über jedem fremden Charakter mit `state / lastEvent / Tempo / grounded /
  Multiplikator`; Debug-Taste sendet 100 Test-Meldungen in 1 s (für den Rate-Limit-Test) und eine Testhilfe für
  ungültige Meldungen; Testhilfe „fehlerhafter Beobachter“ (meldet sich an und wirft bei jedem Aufruf einen Fehler).
- **Nicht** Teil dieses Tasks: Posen, neue Effekte, Entfernen der Platzhalter-Effekte (T-117), `Emit`-Aufrufe in
  Manöver-Modulen (T-110–T-114).

## Betroffene Dateien (geplant)
- `src/shared/Remotes.luau` (shared – nur Kopfkommentar/Signatur von `MovementFxState`, kein neuer Eintrag)
- `src/server/Movement/MovementFxService.luau` (erweitert)
- `src/client/Movement/MovementSignals.luau` (neu), `src/client/Movement/FlightEffects.luau` (Kanal-Teil entfernt)
- `src/client/Movement/Dash.luau` (Runde 2: `Dash.GetLastDirection()`, merkt die gewählte Haken-Richtung; Patrick-Bereich)
- `src/client/init.client.luau` (Start von `MovementSignals` vor `FlightEffects`; eine Zeile, Merge-Nähe zu Fabian beachten)
- `src/client/Animation/MovementPresence.luau` (neu), `src/client/Animation/PosePlayer.luau` (nur Anlegen für fremde Charaktere, falls nötig)
- `src/shared/Data/FlightConfig.luau` (`Effects.Net`, `Attributes`), `src/shared/Data/AnimationConfig.luau`, `src/shared/Data/InputConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; Studio „Start Server“ mit 2 Clients A und B, ausser wo anders genannt)
- [ ] A hebt per Doppeltipp ab: Auf B zeigt das Debug-Billboard über A spätestens 0,5 s später `Flight`; das Attribut `FxState` an A's Charakter ist auf dem Server und auf B `Flight`.
- [ ] A landet bzw. wechselt zurück in `Ground`: B sieht `Ground` ≤ 0,5 s später.
- [ ] Ein dritter Client tritt bei, während A fliegt und gerade schubt: Billboard über A zeigt sofort `Flight`, die Schub-Platzhalter aus T-013 sind sofort sichtbar; es wird **kein** altes Ereignis (z. B. `Takeoff`) abgespielt.
- [ ] Billboard auf B zeigt A's Tempo, das dem Overlay auf A entspricht (±5 Studs/s im ruhigen Flug), und `grounded = true` nur, wenn A steht/läuft.
- [ ] Debug-Taste auf A (100 Meldungen in 1 s): Der Server nimmt in dieser Sekunde höchstens 22 an (Bucket 12 + 10/s), danach höchstens 10 pro Sekunde (Zähler im Billboard auf B); genau ein `warn` im Server-Output, keine Errors.
- [ ] Ungültige Meldungen (Testhilfe: unbekannte Art, `active = "x"`, `payload = "x"`, `dir` mit Länge 5, `speed = NaN`): werden verworfen, kein Error, Attribute unverändert.
- [ ] Der eigene Client nutzt für sich selbst keine Netz-Daten: Zustandswechsel auf A erscheint im eigenen Overlay im selben Frame wie `MovementState`.
- [ ] A stirbt und respawnt 5×: auf B genau ein PosePlayer pro Charakter von A (Debug-Zähler), Billboard folgt dem neuen Charakter.
- [ ] A stirbt mitten im Schub: `FxBoosting` ist auf dem Server ≤ 0,2 s nach dem Tod `false` (nicht erst nach 2 s).
- [ ] T-013 bleibt intakt: Die Prüfanleitung aus T-013 (Schritte 3–7: Linien nur während Schub, Haken-Effekt ≤ 0,3 s, B sieht beides, Respawn, `FxBoosting` nie > 2 s hängend) gilt unverändert.
- [ ] Testhilfe „fehlerhafter Beobachter“ aktiv: A schubt → `FxBoosting` wechselt trotzdem auf dem Server, B sieht den Schub; im Output steht der Fehler des Test-Beobachters, sonst nichts.
- [ ] Ein Beobachter, der sich während eines laufenden Schubs von A anmeldet (Testhilfe), bekommt sofort `Boost, true` für A.
- [ ] Teleport (T-012): A fliegt mit Schwung, Absturz unter `ArenaConfig.MinHeight` oder Zyklusstart (`Countdown`): auf A meldet `MovementSignals` lokal `Teleport`, auf B zeigt das Billboard `Teleport` und danach `Ground`; es erscheint **kein** `Land`-Ereignis, und B's Billboard-Tempo zeigt keine Spitze > 150 Studs/s.
- [ ] Multiplikator (T-014): Server-Command-Bar `SetModifier(A, "test", 0.5)`: B's Billboard zeigt für A Multiplikator 0,5; A fliegt mit W (30 Studs/s) → Überschuss 0 ±2. (Ohne gemergtes T-014: überspringen und vermerken.)
- [ ] Netz-Last: 2 Minuten normales Fliegen auf A erzeugen im Mittel ≤ 3 Meldungen pro Sekunde (Debug-Zähler auf dem Server).
- [ ] `ReplicatedStorage.Remotes` enthält kein Remote `MovementSignal`; Optik läuft nur über `MovementFxState`.
- [ ] Keine Errors/Warnings in der Console (ausser dem einen erwarteten Rate-Limit-`warn` und dem Fehler des Test-Beobachters)

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (`Effects.Net`, `Attributes`) und `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Effects.Net.BucketSize | 12 Meldungen (bisher 6) | Planner (mehr Arten als in T-013) |
| Effects.Net.RefillPerSecond | 10 Meldungen/s (bisher 4) | Planner (früher geplantes `MaxSignalsPerSecond` 10) |
| Effects.Net.BrakeMaxSeconds | 2 s | Planner (wie `BoostMaxSeconds`) |
| Attributes.FxState / FxBraking / FxDashDir / FxLandSpeed | Attribut-Namen | – |
| Attributes.FxTakeoffAt / FxFoldAt / FxReleaseAt / FxCatchAt / FxLandAt / FxTurnAt / FxTeleportAt | Attribut-Namen | – |
| AnimationConfig.GroundProbeLength | 4 Studs unter den Füssen | Planner |

---
## Umsetzung
**Stand:** Branch `feature/T-108-bewegungs-signale`, abgelegt von `origin/feature/T-107-pose-grundgeruest`, danach `origin/main` gemergt (T-012 ServerTeleport/MovementCorrection, T-069-Plan). Merge ohne Konflikte. Kein Studio-MCP: Code **nur statisch** geprüft (`rojo build default.project.json` läuft fehlerfrei durch). **Kein Akzeptanzkriterium ist im Playtest geprüft** (siehe Prüfanleitung; muss ein Mensch oder der Reviewer in Studio nachholen).

### Geänderte Dateien
- `src/server/Movement/MovementFxService.luau` (erweitert): Prüfung (Art in `Net.Kinds`, `active` boolean, `payload` nil/Tabelle, `dir` endlich und Länge <= 1,01, `speed` endlich in 0..`AbsoluteMaxSpeed x SpeedToleranceFactor`), Token-Bucket (12 / 10 pro s), höchstens ein `warn` pro Spieler und Minute (nur Studio), Attribute `FxState`, `FxBoosting`, `FxBraking` (je mit Rückstellung nach `BoostMaxSeconds`/`BrakeMaxSeconds`), `FxDashDir` vor `FxDashAt`, `FxLandSpeed` vor `FxLandAt`, `FxTakeoffAt/FoldAt/ReleaseAt/CatchAt/TurnAt`. `ServerTeleport.Teleported` setzt `FxTeleportAt`. `Humanoid.Died` setzt `FxBoosting`/`FxBraking` sofort false; "aus"-Meldungen werden auch bei totem Charakter angenommen (T-013-Review, Mangel 1). Nur Studio: Attribut `FxDebugAccepted` (Zähler angenommener Meldungen).
- `src/client/Movement/MovementSignals.luau` (neu): Kanal-Teil aus `FlightEffects`. `Observe` (jeder Beobachter in eigenem `task.spawn`, Mangel 3; Nachspielen des aktuellen Stands für neue Beobachter, Mangel 4), `IsActive`, `GetLast`, `GetState`, `Emit`, `SetSwitch`, `OnAttach`. Meldet jeden Wechsel des lokalen `MovementState`, `IsBoosting`, `IsDashing` (mit `dir`), lokal `Teleport` aus `MovementState.OnCorrection` (beide Gründe). Fremde: Zustände/Schalter beim ersten Lesen, Ereignisse nur bei Änderung des Attributs.
- `src/client/Movement/FlightEffects.luau`: nur noch Platzhalter-Instanzen, schaltet über `MovementSignals.OnAttach/Observe`; HumanoidRootPart wird per `ChildAdded` abgewartet statt nach 5 s mit `warn` aufzugeben (Mangel 7).
- `src/client/Animation/MovementPresence.luau` (neu): `Get(character)` mit allen Feldern aus dem Task (+ `groundDistance`), Takt-Abtastung per `PoseClock.OnTick`, Tempo aus `AssemblyLinearVelocity` (eigener Charakter im Flug aus `FlightController.GetVelocity()`), `FlightSpeedMultiplier` aus Player-Attribut mit Standard 1 (**kein** require auf `SpeedScale`). PosePlayer für fremde Charaktere nur bei `AnimationConfig.PosesEnabled` (Standardanimationen der Fremden werden dann gestoppt wie in `Animation/init.luau`).
- `src/client/Animation/PresenceDebug.luau` (neu, nicht im Plan): Debug-Billboard, Tasten und Testhilfen (nur Studio).
- `src/client/init.client.luau`: zwei Zeilen (`MovementSignals.Start()` vor `FlightEffects`, `MovementPresence.Start()` nach `Animation.Start()`).
- **Shared (im PR erwähnen):** `src/shared/Remotes.luau` (nur Kopfkommentar von `MovementFxState`), `src/shared/Data/FlightConfig.luau` (`Attributes` + `Effects.Net`: Kinds-Listen, `EventAttributes`, `BucketSize` 12, `RefillPerSecond` 10, `BrakeMaxSeconds` 2, `WarnIntervalSeconds`, `DirMaxLength`, Asserts), `src/shared/Data/AnimationConfig.luau` (`GroundProbeLength` 4, `GroundContactDistance` 0,6, Debug-Werte), `src/shared/Data/InputConfig.luau` (4 Debug-Tasten).

### Entscheidungen
- `FxState`-Zustände `DescentDive`/`DescentSlow` sind definiert, werden aber noch nicht gemeldet (Descent kennt keinen öffentlichen Unterzustand; Meldung kommt mit T-111). Ebenso `Brake`, `Takeoff`, `Fold`, `Release`, `Catch`, `Land`, `Turn` (T-110-T-114 rufen `Emit`/`SetSwitch` auf).
- Haken-Richtung `dir` = Richtung von `FlightController.GetVelocity()` beim Start von `IsDashing` (Dash.luau nicht angefasst, Patrick-Bereich ohne Auftrag).
- `grounded` = Fuss-Abstand <= `GroundContactDistance` (0,6); `GroundProbeLength` ist die Strahllänge darüber hinaus (liefert `groundDistance`). Ohne diese zweite Zahl würde Schweben in < 4 Studs als "grounded" zählen.
- T-014 nicht auf main: Kriterium "Multiplikator" nicht prüfbar, siehe unten.

### Prüfanleitung (Studio "Start Server", 2 Clients A und B; Debug-Tasten nur im Studio, Posen-Zähler braucht `AnimationConfig.PosesEnabled = true` lokal)
Tasten auf A: `Numpad *` = 100 Meldungen in 1 s, `Numpad /` = ungültige Meldungen, `Numpad Enter` = fehlerhafter Beobachter an/aus, `Home` = Spät-Beobachter (Ausgabe im Output). Über A erscheint auf B ein Billboard (Zustand, letztes Ereignis, Tempo, grounded, Multiplikator, PosePlayer-Zähler, "Server-Meldungen").
1. A hebt per Doppeltipp ab: B-Billboard zeigt <= 0,5 s später `Flight`; Server-Explorer: `FxState` am Character von A = `Flight`.
2. A landet / zurück zu Ground: B zeigt `Ground` <= 0,5 s.
3. Dritten Client C starten, während A fliegt und schubt: Billboard zeigt sofort `Flight`, Schub-Linien sofort sichtbar, kein Ereignis `Takeoff` im Billboard.
4. B-Billboard Tempo gegen A's Overlay vergleichen (+-5 im ruhigen Flug); `grounded` nur beim Stehen/Laufen.
5. A: `Numpad *`. Auf B steigt "Server-Meldungen" in dieser Sekunde um höchstens 22, danach höchstens 10 pro s; im Server-Output genau ein `warn`, keine Errors.
6. A: `Numpad /`. Kein Error, Attribute unverändert (höchstens ein `warn`).
7. Eigener Client: Zustandswechsel im eigenen Overlay im selben Frame wie `MovementState` (kein Netzweg im Code, `MovementState.OnChanged` -> `setState`).
8. A stirbt/respawnt 5x: auf B genau "PosePlayer 1" über A (nur mit `PosesEnabled = true`), Billboard folgt dem neuen Charakter.
9. A stirbt mitten im Schub: `FxBoosting` am Server <= 0,2 s nach dem Tod false.
10. T-013-Prüfanleitung Schritte 3-7 unverändert.
11. `Numpad Enter` auf B (Beobachter aktiv), dann A schubt: Schub bleibt sichtbar, Output zeigt nur den Test-Fehler.
12. Auf B während A schubt: `Home`: Output "Spaet-Beobachter: <A> Boost true".
13. Teleport: A fliegt mit Schwung, Absturz unter `ArenaConfig.MinHeight` oder Zyklusstart: Billboard von B zeigt `Teleport` als letztes Ereignis, dann `Ground`, kein `Land`, Tempo nie > 150.
14. Multiplikator (T-014, nicht auf main): **übersprungen**; Quelle ist das Player-Attribut `FlightSpeedMultiplier`, Standard 1. Nach Merge von PR #66: `SetModifier(A, "test", 0.5)` -> Billboard x0.50, Überschuss 0 +- 2.
15. Netz-Last: 2 min normales Fliegen; "Server-Meldungen" / 120 s <= 3 pro s.
16. `ReplicatedStorage.Remotes` enthält kein `MovementSignal` (im Code nie angelegt).
17. Console: nur das erwartete Rate-Limit-`warn` und der Test-Beobachter-Fehler.

### Ergebnis pro Kriterium
Alle 17 Kriterien: **nicht im Playtest geprüft** (kein Studio-MCP in dieser Sitzung). Statisch begründet: Kriterium 7 (kein Netz im eigenen Pfad), 16 (kein neues Remote), 9 (`Humanoid.Died`-Handler). Kriterium 14 zusätzlich wegen fehlendem T-014 nicht prüfbar. Kein Typ-Check (`luau-analyze` nicht installiert), nur `rojo build`.


### Runde 2 (Nachbesserung nach Review Runde 1)
Kein Studio-MCP: nur statisch geprüft, `rojo build` fehlerfrei. **Kein Kriterium im Playtest geprüft.**
- Mangel 1: `Dash.luau` merkt die Richtung (`lastDirection`, Einheitsvektor, in `triggerFlight`/`triggerGround`/`triggerDescent` bei Erfolg, vor `setDashing(true)`), `Dash.GetLastDirection()`. `MovementSignals` liest sie statt `FlightController.GetVelocity()` (auch am Boden). Kein require-Kreis: Dash und seine Abhängigkeiten (Boost, BrakeAndTurn, FlightController, GroundMovement, MovementState, …) requiren weder MovementSignals noch FlightEffects.
- Mangel 2/3: `AnimationConfig.Debug` um `SignalBurstKind` ("Takeoff"), `LateObserverSeconds`, `PresenceBillboardInterval`, `PresenceBillboardBackgroundTransparency`, `PresenceBillboardBackgroundColor` ergänzt; `PresenceDebug` nutzt sie.
- Mangel 4: API-Doku in `MovementSignals`: Beobachter dürfen nicht yielden; `task.spawn` bleibt.
- Mangel 5: Boden-Strahl-Filterliste wird einmal pro `tick()` gebaut.
- Mangel 6: `PoseClock.OnTick` bleibt bewusst immer angemeldet (Presence-Daten für Billboard und Folge-Tasks unabhängig von `PosesEnabled`), im Kommentar begründet.
- Mangel 7: `reportState` meldet den eigenen Zustand nicht doppelt (`lastReportedState`, bei neuem Character zurückgesetzt).
- Mangel 8: bekannte Lücke bis T-117: Taucht der HumanoidRootPart (nicht-atomares Streaming) wieder auf, werden die Platzhalter-Effekte in `FlightEffects` nicht neu angelegt.

## Notizen für Planner
- `Dash.luau` kennt die Haken-Richtung nicht öffentlich; `MovementSignals` nimmt `FlightController.GetVelocity().Unit` beim Start von `IsDashing`. Besser: Dash/T-113 liefert die Richtung per `MovementSignals.Emit("Dash", { dir = ... })` (dann den Attribut-Zweig in `connectLocalSource` entfernen).
- `Brake` hat kein Attribut; T-114 ruft `MovementSignals.SetSwitch("Brake", active)` auf. `DescentDive`/`DescentSlow`: T-111 ruft `Emit` darauf; Descent braucht dafür einen öffentlichen Unterzustand.
- Fremde PosePlayer stoppen die Standardanimation erst nach dem Anlegen; vor T-109 (PosesEnabled = true) im 2-Client-Test prüfen, dass das Gelenk-Schreiben bei Fremden nicht mit Roblox-Replikation kollidiert (Transform wird lokal geschrieben, T-107-Annahme).
- T-014: Sobald PR #66 gemerged ist, in `MovementPresence` den eigenen Multiplikator optional aus `SpeedScale` lesen (heute: Attribut mit Standard 1 für alle).
- `FlightEffects.luau` bleibt bis T-117; `FlightDebugTools`-Zähler für T-108-Meldungsrate (Mittel pro Sekunde) nur indirekt über `FxDebugAccepted` messbar.


## Review
<!-- reviewer -->

## Review (2026-12-19, Runde 1)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff $(git merge-tree --write-tree origin/main origin/feature/T-107-pose-grundgeruest) HEAD` (nur T-108-Inhalte),
statisch gegen Task, GDD „Replikation – wie andere Spieler die Animation sehen“ und CLAUDE.md. `rojo build` läuft durch.
Kein Studio-MCP in dieser Runde (Vorgabe), kein `luau-analyze` verfügbar → alle Kriterien nur statisch bewertet.

### Akzeptanzkriterien
| # | Kriterium | Ergebnis |
|---|---|---|
| 1 | Abheben → B sieht `Flight` ≤ 0,5 s, `FxState` auf Server und B | nicht prüfbar (Playtest); statisch plausibel: `MovementState.OnChanged` → `report` → `FxState` → `GetAttributeChangedSignal` |
| 2 | Zurück zu `Ground` ≤ 0,5 s | nicht prüfbar; statisch plausibel (gleicher Weg) |
| 3 | Spätbeitritt: sofort `Flight` + Schub-Platzhalter, kein altes Ereignis | nicht prüfbar; statisch plausibel (`readRemote` liest Zustand/Schalter beim Anhängen, Ereignisse nur per Changed-Signal) |
| 4 | Tempo ±5 zum Overlay, `grounded` nur am Boden | nicht prüfbar; statisch plausibel (`AssemblyLinearVelocity`, Strahl `HipHeight + Size.Y/2 + GroundProbeLength`, Kontakt ≤ `GroundContactDistance`) |
| 5 | Burst: ≤ 22 in der ersten s, danach ≤ 10/s, genau ein `warn` | nicht prüfbar; statisch plausibel (Bucket 12/10, `warnDropped` max. 1 pro 60 s, nur Studio). Hinweis: nur „genau ein warn“, wenn in den 60 s davor nicht schon Schritt 6 gelaufen ist |
| 6 | Ungültige Meldungen verworfen, kein Error, Attribute unverändert | nicht prüfbar; statisch erfüllt (Typ-, Art-, Payload-, NaN/inf-, Längen- und Bereichsprüfung vor jedem `SetAttribute`) |
| 7 | Eigener Client ohne Netz-Daten | statisch erfüllt (`MovementState.OnChanged` → `setState` lokal; Presence liest lokal `MovementState`/`FlightController`) |
| 8 | 5× Tod/Respawn: genau ein PosePlayer, Billboard folgt | nicht prüfbar; statisch plausibel (`attach` ruft zuerst `detach`, Cleanup über `OnAttach`, `alive`-Prüfungen nach jedem Yield) |
| 9 | Tod im Schub → `FxBoosting` ≤ 0,2 s false | statisch erfüllt (`Humanoid.Died` setzt sofort false, Generationen ungültig) |
| 10 | T-013-Prüfanleitung unverändert | nicht prüfbar; statisch plausibel (Platzhalter schalten über `Observe`, Dash-Ende lokal über `IsDashing`, fremd über `Dash.Duration`) |
| 11 | Fehlerhafter Beobachter bricht nichts ab | statisch erfüllt (`report` vor `notify`, jeder Beobachter in eigenem `task.spawn`) |
| 12 | Spät-Beobachter bekommt `Boost, true` sofort | statisch erfüllt (Nachspielen in `Observe`) |
| 13 | Teleport: lokal `Teleport`, B `Teleport` dann `Ground`, kein `Land`, keine Tempo-Spitze | nicht prüfbar; statisch plausibel (`ServerTeleport.Teleported` → `FxTeleportAt`; lokal `OnCorrection`-Rückrufe laufen vor `setState("Ground")`; Server nullt die Geschwindigkeit) |
| 14 | Multiplikator (T-014) | nicht prüfbar (T-014 nicht auf main), korrekt als übersprungen vermerkt; Default 1 |
| 15 | Netz-Last ≤ 3 Meldungen/s im Mittel | nicht prüfbar; statisch plausibel (nur Wechsel werden gemeldet) |
| 16 | Kein Remote `MovementSignal` | statisch erfüllt (Remotes.luau nur Kopfkommentar geändert) |
| 17 | Keine Errors/Warnings | nicht prüfbar |

Zusätzliche Prüfpunkte:
- **Server-Sicherheit `MovementFxService`:** gut. `kind`/`active` typgeprüft, Art aus `Net.Kinds`, `payload` nil oder Tabelle,
  `dir` Vector3 mit endlichen Komponenten und Länge ≤ 1,01, `speed` endlich in 0..150×1,25. Ungültige Meldungen kosten kein
  Token und keine Schreibarbeit. Rate-Limit pro Spieler, Bucket bei `PlayerRemoving` gelöscht; `task.delay`-Rückstellungen
  prüfen Generation und `character.Parent`. Keine Rückwirkung auf Gameplay. Zeitstempel ausschliesslich
  `workspace:GetServerTimeNow()` auf dem Server. Teleport kann der Client nicht melden. „Aus“ bei totem Charakter erlaubt.
- **Attribut-Last:** pro angenommener Meldung 1–2 `SetAttribute` (+1 Debug-Zähler nur in Studio). Obergrenze durch den
  Bucket ≈ 10 Meldungen/s → ≤ 20 Attribut-Änderungen/s pro Spieler, bei 8 Spielern ≤ 160/s im Missbrauchsfall, im Normalbetrieb
  wenige pro Sekunde. Unkritisch.
- **Reihenfolge:** `FxDashDir`/`FxLandSpeed` werden vor dem Zeitstempel gesetzt und im Changed-Handler des Zeitstempels gelesen – ok.
  `notify` per `task.spawn` hält die Reihenfolge, solange Beobachter nicht yielden (siehe klein 4).
- **Leaks:** Spieler-Verbindungen bei `PlayerRemoving` getrennt, Charakter-Verbindungen bei `CharacterRemoving`/neuem Charakter,
  Presence-Records und PosePlayer über den `OnAttach`-Cleanup, FlightEffects mit schwachen Schlüsseln und Cleanup. Keine Leaks gefunden.
- **Raycasts:** ein Strahl pro verfolgtem Charakter pro Pose-Takt (nicht pro Frame) – bei 8 Spielern vernachlässigbar.
- **PosePlayer für Fremde nur bei `PosesEnabled`:** erfüllt (`setupPosePlayer` kehrt sonst sofort zurück).
- **PresenceDebug.luau:** Scope ok – der Task verlangt Billboard, Burst-Taste und Testhilfen; nur Studio (`Debug.Enabled` und `ShowOverlay`
  beide `RunService:IsStudio()`), Tasten kollidieren nicht mit vorhandenen Debug-Tasten.
- **FlightEffects/T-013:** Kanal sauber herausgelöst, keine verbliebenen Aufrufer von `FlightEffects.Observe/IsActive`;
  HumanoidRootPart wird per `ChildAdded` abgewartet (Mangel 7 aus T-013).
- **IP:** keine Original-Namen oder -Inhalte.
- **Ownership:** nur Patrick-Bereiche und shared (im PR erwähnen: `Remotes.luau`, `FlightConfig`, `AnimationConfig`, `InputConfig`).

### Mängel (nach Schwere)
**kritisch**
- keine

**wichtig**
1. `src/client/Movement/MovementSignals.luau:330-343` – Haken-Richtung `dir` ist falsch. `Dash.Trigger` setzt `IsDashing` direkt nach
   `FlightController.SetSpeedOverride` (Dash.luau:262); der Override schreibt `session.currentVelocity` aber erst im nächsten
   Physik-Schritt (FlightController.luau:318). `GetVelocity()` liefert im Handler also das Tempo **vor** dem Haken: bei einem
   Seiten-/Rückwärtshaken die alte Flugrichtung statt der Hakenrichtung. Im Bodengang (`triggerGround`, GroundMovement) ist die
   Flug-Session inaktiv und `currentVelocity` = 0 → `dir` fehlt ganz. Damit erfüllt `FxDashDir` die Vorgabe „payload.dir =
   Haken-Richtung“ nicht, und T-113 würde auf falschen Daten aufbauen.
   **Lösung:** Dash.luau (Patrick-Bereich, Movement) merkt sich die gewählte Richtung vor `setDashing(true)` (`direction` aus
   `triggerFlight`, `dashVelocity.Unit` aus `triggerDescent`, `direction` aus `triggerGround`) und stellt sie über
   `Dash.GetLastDirection(): Vector3` bereit; `MovementSignals` liest diese statt `FlightController.GetVelocity()`. Dash.luau in
   „Betroffene Dateien“ nachtragen. (Alternative ohne Dash-Änderung: Richtung erst nach dem nächsten `PostSimulation` aus
   `AssemblyLinearVelocity` lesen – schlechter, weil verzögert und durch Schwung verfälscht.)

**klein**
2. `src/client/Animation/PresenceDebug.luau:75` – Burst sendet `EventKinds[2]` („Takeoff“) per Listen-Index; bei Umsortieren der Liste
   ändert sich die Testart still. Benannte Konstante in `AnimationConfig.Debug` (z. B. `SignalBurstKind = "Takeoff"`).
3. `src/client/Animation/PresenceDebug.luau:115, 184` – Magic Numbers `task.delay(1, …)` (Abmelden des Spät-Beobachters) und `0.1` s
   (Billboard-Takt), dazu Farbe/Transparenz 0,5 inline. In `AnimationConfig.Debug` verschieben.
4. `src/client/Movement/MovementSignals.luau:78-81` – Jede Benachrichtigung läuft in eigenem `task.spawn`. Yieldet ein Beobachter,
   kann er die nächste Meldung (z. B. `Flight,false` → `Descent,true`) vor dem Ende der vorigen bearbeiten. In der API-Doku
   festhalten „Beobachter dürfen nicht yielden“ (oder Reihenfolge nur bis zum ersten Yield garantiert).
5. `src/client/Animation/MovementPresence.luau:122-129` – Filterliste wird pro Charakter und Takt neu gebaut (O(n²)); einmal pro
   `tick()` bauen reicht.
6. `src/client/Animation/MovementPresence.luau:303` – `PoseClock.OnTick` ist jetzt immer angemeldet; die PoseClock-Verbindung läuft
   dadurch auch bei `PosesEnabled = false` dauerhaft. Kosten minimal, aber im Kommentar vermerken (bzw. bewusst so lassen).
7. `src/client/Movement/MovementSignals.luau:241-251` – Beim Respawn meldet `readLocal` den Zustand, und `MovementState.OnChanged`
   meldet einen Wechsel nach `Ground` ggf. zusätzlich → doppelte Meldung (verbraucht nur ein Token, harmlos). Optional über den
   zuletzt gemeldeten Zustand entdoppeln.
8. `src/client/Movement/FlightEffects.luau:89-114` – Verschwindet der HumanoidRootPart (Streaming nicht-atomar) und taucht wieder auf,
   werden die Platzhalter nicht neu angelegt (Warte-Verbindung ist nach dem ersten Treffer getrennt). Betrifft nur nicht-atomares
   Character-Streaming und fällt mit T-117 weg – nur notieren.

### Für Runde 2
- Mangel 1 beheben; 2–3 gern mit erledigen, 4–8 optional.
- Danach Playtest nach Prüfanleitung (mind. Schritte 1, 3, 5, 6, 8, 9, 10, 13) durch einen Menschen oder per Studio-MCP vor dem Merge.

## Review (2026-12-19, Runde 2)
Urteil: FREIGEGEBEN

Geprüft: `git diff d518cf0..HEAD` (Commit 947aaf6), statisch gegen die Mängel aus Runde 1 und CLAUDE.md. `rojo build` läuft durch.
Kein Studio-MCP (Vorgabe) → kein Kriterium im Playtest geprüft. **Bedingung vor dem Merge bleibt:** Playtest nach Prüfanleitung
(mind. Schritte 1, 3, 5, 6, 8, 9, 10, 13, dazu ein Seiten-, ein Rückwärts- und ein Boden-Haken mit Blick auf `FxDashDir`) durch
einen Menschen oder per Studio-MCP.

### Akzeptanzkriterien
Bewertung aus Runde 1 unverändert (statisch plausibel/erfüllt, im Playtest nicht geprüft). Kriterium 10 (T-013-Verhalten des Hakens)
und die Vorgabe „payload.dir = Haken-Richtung“ jetzt statisch erfüllt (siehe Mangel 1).

### Nachprüfung der Mängel aus Runde 1
1. **Haken-Richtung (wichtig) – behoben.** `Dash.luau` setzt `lastDirection` in allen drei Zweigen nur bei Erfolg und vor
   `setDashing(true)` (Dash.luau:175, 197, 235 → 268):
   - Flug: `direction` aus `FlightController.GetInputDirection()` (kamerarelativ in Weltkoordinaten, über `computeTarget`), nach
     `applyForwardFactor`; ohne Eingabe `-camera.CFrame.LookVector`. Seiten-/Rückwärtshaken liefern damit die gewählte
     Richtung, nicht mehr die alte Flugrichtung. `.Unit` normiert auch den Fall, dass `applyForwardFactor` die Eingabe
     unverändert durchreicht.
   - Boden: `horizontalDirection` (waagrecht, Einheitslänge, kamerarelativ) – `dir` ist jetzt auch am Boden gesetzt.
   - Segelabstieg: `dashVelocity.Unit` (waagrechte Haken-Richtung plus Sinkrate, also die tatsächliche Stoss-Richtung); nie Null,
     da `direction` ≠ 0 und `GroundSpeed`/Sinkrate > 0.
   - Einheitslänge besteht die Server-Prüfung (`DirMaxLength` 1,01).
   - `MovementSignals` liest `Dash.GetLastDirection()` synchron im `IsDashing`-Handler. Auch bei verzögerten Signalen
     (Deferred) bleibt der Wert bis zum nächsten Haken stabil (Abklingzeit 1,0 s ≫ Signalverzögerung).
   - Kein require-Kreis: `Dash` → Boost, BrakeAndTurn, FlightController, FlightDebugOverlay, FlightInput, GroundMovement
     (→ FlightController, FlightInput, Momentum), MovementState; keines davon requirt `MovementSignals`, `FlightEffects` oder
     `Animation/*`. Der alte `FlightController`-require in `MovementSignals` ist entfernt, keine Restnutzung.
2. Burst-Art – behoben (`AnimationConfig.Debug.SignalBurstKind`).
3. Magic Numbers – behoben (`LateObserverSeconds`, `PresenceBillboardInterval`, Hintergrund-Transparenz/-Farbe).
4. Yield-Hinweis in der API-Doku – behoben.
5. Filterliste einmal pro `tick()` – behoben.
6. PoseClock immer angemeldet – Begründung tragfähig. Kosten bei `PosesEnabled = false`: eine `PreSimulation`-Verbindung
   (Akkumulator pro Frame), pro Takt (`PoseRate`) einmal die Filterliste und ein Raycast pro verfolgtem Charakter – bei 8 Spielern
   vernachlässigbar. Ausserhalb von Studio hat die Abtastung bis T-109ff. keinen Abnehmer; bewusst so akzeptiert.
7. Respawn-Doppelmeldung – behoben. Ablauf geprüft: `CharacterRemoving` → `FlightController.cleanup` → `MovementState.onSession(false)`
   → ggf. `OnChanged("Ground")` (gilt noch dem alten Character); `CharacterAdded` → `MovementSignals.attach` (vor FlightController
   verbunden) setzt `lastReportedState = nil` und meldet genau einmal `Ground`; `applyStartState` → `setState("Ground")` löst kein
   `OnChanged` aus. Ergebnis: genau eine Zustandsmeldung pro neuem Character. Bei `StartState = "Flight"` zwei verschiedene
   Meldungen (korrekt).
8. Streaming-Lücke `FlightEffects` – als bekannte Lücke bis T-117 notiert, ok.

Keine neuen Fehler gefunden. Ownership: nur Patrick-Bereiche (`src/client/Movement/Dash.luau` jetzt in „Betroffene Dateien“) und
shared `AnimationConfig` (im PR erwähnen). `--!strict` erhalten, keine deprecated APIs. IP: keine Original-Namen/-Inhalte.

### Mängel (nach Schwere)
**kritisch** – keine
**wichtig** – keine
**klein**
1. `docs/tasks/T-108-bewegungs-signale.md`, „Entscheidungen“ (Haken-Richtung über `FlightController.GetVelocity()`, Dash.luau nicht
   angefasst) und „Notizen für Planner“, erster Punkt – nach Runde 2 veraltet. Beim nächsten Anfassen auf `Dash.GetLastDirection()`
   umschreiben bzw. streichen.
2. `src/client/Movement/MovementSignals.luau:92-98` – `reportState` entdoppelt gegen die letzte *gesendete* Meldung. Verwirft der Server
   sie (Rate-Limit), wird derselbe Zustand nicht erneut gesendet; praktisch nur beim Respawn relevant, genauso wie vorher. Nur
   notieren; falls es im Playtest auffällt: Server-Stand nicht entdoppeln, sondern beim Respawn immer senden (ist schon so).
