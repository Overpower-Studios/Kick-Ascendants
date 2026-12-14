# T-012: Server-Plausibilitätsprüfung für den Flug

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-012-server-plausibilitaet
- **Abhängig von:** T-007 (höchstes Tempo = Haken), T-011 (Arena-Grenzen)
- **GDD-Abschnitt:** docs/design/GDD.md#grundprinzip

## Ziel
Der Server erkennt unplausible Bewegungen (zu schnell, Teleport, weit ausserhalb der Arena) und setzt den
Spieler zurück. Normale Spieler – auch mit hohem Ping – werden dabei nie korrigiert.

## Umfang
- Server-Modul `FlightValidator`: prüft alle `Validation.CheckInterval` Sekunden jeden Spieler-HumanoidRootPart.
- Erlaubte Strecke pro Intervall = `MaxPlausibleSpeed × Intervall + Validation.TeleportSlack`, wobei
  `MaxPlausibleSpeed = max(Move-, Boost-, Dash-Tempo, kombiniertes Steig-/Vorwärtstempo) × Validation.SpeedTolerance`
  – berechnet aus `FlightConfig`, nicht fest codiert. (Tempo-Multiplikator kommt in T-014.)
- Harte Arena-Grenze: Position weiter als `ArenaConfig.HardLimitExtra` ausserhalb der weichen Grenze = Verstoss.
- Erst nach `Validation.ViolationsBeforeCorrection` Verstössen in Folge: Korrektur auf die letzte gültige Position.
  Korrektur über neues Remote `MovementCorrection` (Server → Client, Parameter: Ziel-CFrame), Client setzt Position
  und Geschwindigkeit zurück. Server setzt zusätzlich die CFrame.
- `src/shared/Remotes.luau` anlegen (existiert noch nicht): erzeugt/liefert Ordner `ReplicatedStorage.Remotes`
  und das Remote `MovementCorrection`. Shared-Änderung → im PR erwähnen; Fabian sollte das Muster kennen,
  da alle weiteren Remotes dort landen.
- Respawn/Teleport durch den Server selbst (Spawn) ist kein Verstoss (letzte gültige Position beim Spawn neu setzen).
- Verstösse werden mit Spielername und Messwert per `warn` geloggt (kein Kick, kein Bann).
- **Nicht** Teil dieses Tasks: Prüfung der Schubenergie (GDD F6), Kampf-Validierung, Tempo-Multiplikator (T-014).

## Betroffene Dateien (geplant)
- `src/server/Movement/FlightValidator.luau` (neu)
- `src/server/init.server.luau`
- `src/shared/Remotes.luau` (neu)
- `src/client/Movement/FlightController.luau` (auf `MovementCorrection` reagieren)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] 2 Minuten normales Fliegen mit allen Manövern (Schub-Ketten, Haken, Kehre, Randzone): kein einziges Warn-Log, keine Korrektur.
- [ ] Gleiches mit Studio-Netzwerksimulation (Incoming Replication Lag 0,25 s): keine Korrektur.
- [ ] Cheat-Simulation Teleport: in der Client-Command-Bar den eigenen HumanoidRootPart um 300 Studs versetzen → Server loggt Verstoss; bei 3-maliger Wiederholung binnen 1 s wird der Spieler an die letzte gültige Position zurückgesetzt.
- [ ] Client setzt per Command Bar die `LinearVelocity` auf 400 Studs/s und hält sie: nach ≤ 1 s Korrektur (Spieler zurückgesetzt, Warn-Log mit Tempo).
- [ ] Spieler per Client-Command-Bar 200 Studs über `MaxHeight` teleportiert: Korrektur nach ≤ 1 s.
- [ ] Respawn löst keinen Verstoss aus.
- [ ] Ordner `ReplicatedStorage.Remotes` enthält `MovementCorrection`.
- [ ] Keine Errors in der Console (Warnings nur die beabsichtigten Verstoss-Logs).

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` / `ArenaConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Validation.SpeedTolerance | 1,25 | Planner (Tuning) |
| Validation.CheckInterval | 0,25 s | Planner (Tuning) |
| Validation.TeleportSlack | 10 Studs | Planner (Tuning) |
| Validation.ViolationsBeforeCorrection | 3 | Planner (Tuning) |
| ArenaConfig.HardLimitExtra | 60 Studs | Planner (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
