# T-108: Bewegungs-Signale für andere Spieler (Replikation von Zustand und Manövern)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-108-bewegungs-signale
- **Abhängig von:** T-107 (PosePlayer), T-101 (Modul `MovementState`; bringt T-104 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#replikation-wie-andere-spieler-die-animation-sehen

## Ziel
Jeder Client kennt für **jeden** Charakter im Spiel den Bewegungszustand, die letzten Manöver und die aus der Physik
abgeleiteten Werte (Tempo, Bodenkontakt …) und hat für jeden fremden Charakter einen PosePlayer. Damit können alle
folgenden Posen- und Effekt-Tasks für alle Spieler gleich arbeiten.

## Umfang
- **Remote `MovementSignal`** in `src/shared/Remotes.luau` (shared, im PR erwähnen), beide Richtungen:
  - Client → Server: `(code: string, payload: { dir: Vector3?, speed: number? }?)`.
  - Server → Clients: `(player: Player, code: string, payload)` an alle **ausser** dem Absender.
- **Codes** als Liste in `AnimationConfig.Signals` (nur diese sind gültig):
  Zustände `Ground`, `Flight`, `Descent`, `DescentDive`, `DescentSlow`; Ereignisse `Takeoff`, `Fold` (Einklappen),
  `Release` (Ausklinken), `Catch` (Auffangen), `Land` (payload.speed = Aufprall-Tempo), `BoostStart`,
  `DashStart` (payload.dir = Richtung, Einheitsvektor in Weltkoordinaten), `BrakeOn`, `BrakeOff`, `Turn`.
  Codes, deren Manöver es noch nicht gibt, werden schon definiert, aber erst von den jeweiligen Tasks gesendet.
- **Server `src/server/Movement/MovementSignalRelay.luau` (neu, Patrick-Bereich):**
  - prüft: Code in der Liste, `dir` endlich und Länge ≤ 1,01, `speed` endlich und 0 ≤ speed ≤
    `Momentum.AbsoluteMaxSpeed × Validation.SpeedToleranceFactor`, Charakter existiert und lebt;
  - Rate-Limit `AnimationConfig.MaxSignalsPerSecond` pro Spieler (gleitendes Fenster); was darüber liegt, wird
    verworfen, einmal pro Spieler und Minute ein `warn` (nur in Studio);
  - Zustands-Codes: setzt Attribut `AnimationConfig.Attributes.ReplicatedState` am Charakter (für alle sichtbar,
    auch für später beitretende Spieler) und leitet weiter; Ereignis-Codes: nur weiterleiten;
  - nutzt die Signale **für nichts anderes** (keine Prüfung, kein Schaden, keine Punkte).
- **Client `src/client/Animation/MovementSignals.luau` (neu):**
  - sendet beim Wechsel des lokalen `MovementState` den Zustands-Code; bietet `Emit(code, payload?)` für Manöver-
    Module (die Aufrufe in Schub/Haken/Bremse/Kehre/Landung bauen T-111–T-114 ein);
  - empfängt Signale anderer Spieler und meldet sie lokal weiter (Signal pro Charakter).
- **Client `src/client/Animation/MovementPresence.luau` (neu):** pro Charakter (eigener + fremde)
  `Get(character)` → `{ state, subState, lastEvent, lastEventTime, velocity, horizontalSpeed, verticalSpeed,
  turnRate, grounded, excessSpeed }`:
  - eigener Charakter: Zustand aus `MovementState` (ohne Netz-Umweg), Tempo aus dem `FlightController`;
  - fremde Charaktere: Zustand aus dem Server-Attribut, Ereignisse aus `MovementSignals`, alle Bewegungswerte aus
    der replizierten Physik (`AssemblyLinearVelocity`, CFrame), Bodenkontakt per kurzem Raycast **im Takt**
    (Länge `AnimationConfig.GroundProbeLength`), `excessSpeed` = Tempo − `Move.BaseSpeed` (≥ 0).
- Für jeden fremden Charakter, der erscheint (auch Streaming, Respawn, später beitretende Spieler), einen PosePlayer
  anlegen; beim Entfernen aufräumen. Pose vorerst `Neutral` (Posen kommen in T-109+).
- **Debug (nur Studio):** `BillboardGui` über jedem fremden Charakter mit `state / lastEvent / Tempo / grounded`;
  Debug-Taste sendet 100 Test-Signale in 1 s (für den Rate-Limit-Test).
- Neue Config-Werte (shared): `AnimationConfig.Signals`, `MaxSignalsPerSecond`, `Attributes.ReplicatedState`,
  `GroundProbeLength`.
- **Nicht** Teil dieses Tasks: Posen, Effekte, Aufrufe von `Emit` in Manöver-Modulen.

## Betroffene Dateien (geplant)
- `src/shared/Remotes.luau` (shared – Fabians Muster: Feld in `RemotesMap` + Eintrag im Literal)
- `src/server/Movement/MovementSignalRelay.luau` (neu), Start in `src/server/init.server.luau`
- `src/client/Animation/MovementSignals.luau`, `src/client/Animation/MovementPresence.luau` (neu)
- `src/client/Animation/PosePlayer.luau` (nur Anlegen für fremde Charaktere, falls nötig)
- `src/shared/Data/AnimationConfig.luau`, `src/shared/Data/InputConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; Studio „Start Server“ mit 2 Clients A und B, ausser wo anders genannt)
- [ ] A hebt per Doppeltipp ab: Auf Client B zeigt das Debug-Billboard über A spätestens 0,5 s später `Flight`; das Attribut `AnimState` an A's Charakter ist auf dem Server und auf B `Flight`.
- [ ] A landet bzw. wechselt zurück in `Ground`: B sieht `Ground` ≤ 0,5 s später.
- [ ] B tritt erst bei, nachdem A schon fliegt (dritter Client nachträglich starten): Billboard über A zeigt sofort `Flight`.
- [ ] Billboard auf B zeigt A's Tempo, das dem Overlay auf A entspricht (±5 Studs/s im ruhigen Flug) und `grounded = true` nur, wenn A steht/läuft.
- [ ] Debug-Taste auf A (100 Signale in 1 s): Server leitet höchstens 10 pro Sekunde weiter (Zähler im Billboard auf B), genau ein `warn` im Server-Output, keine Errors.
- [ ] Ungültige Signale (per Debug-Hilfe: unbekannter Code, `dir` mit Länge 5, `speed = NaN`): werden verworfen, kein Error, Attribut unverändert.
- [ ] Der eigene Client nutzt für sich selbst keine Netz-Daten: Zustandswechsel auf A erscheint im eigenen Overlay im selben Frame wie `MovementState`.
- [ ] A stirbt und respawnt 5×: auf B genau ein PosePlayer pro Charakter von A (Debug-Zähler), Billboard folgt dem neuen Charakter.
- [ ] Netz-Last: 2 Minuten normales Fliegen auf A erzeugen im Mittel ≤ 3 Signale pro Sekunde (Debug-Zähler auf dem Server).
- [ ] Keine Errors/Warnings in der Console (ausser dem einen erwarteten Rate-Limit-`warn`)

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| MaxSignalsPerSecond | 10 | Planner |
| Attributes.ReplicatedState | "AnimState" | Attribut-Name |
| GroundProbeLength | 4 Studs unter den Füssen | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
