# T-002: Gleitflug mit Tastatur (kamerarelativ, Schweben)

- **Status:** review
- **Owner:** Patrick
- **Branch:** feature/T-002-basisflug
- **Abhängig von:** T-001
- **GDD-Abschnitt:** docs/design/GDD.md#flug

## Ziel
Der Spieler fliegt nach dem Spawn frei in alle Richtungen: W/A/S/D relativ zur Kamera, Leertaste/Strg zum
Steigen/Sinken. Ohne Eingabe schwebt er auf der Stelle. Grundlage für alle weiteren Flug-Tasks.

## Umfang
- Client-Modul `FlightController`: erzeugt beim Spawn `Attachment`, `LinearVelocity` und `AlignOrientation`
  am HumanoidRootPart; räumt beim Tod/Respawn alles auf (keine verwaisten Verbindungen/Instanzen).
- Schwerkraft wirkt nicht (Humanoid darf nicht laufen/fallen; Weg dazu wählt der implementer, z. B. passender
  Humanoid-Zustand – unter „Umsetzung“ begründen).
- Bewegungsrichtung aus `workspace.CurrentCamera` (Standardkamera reicht; eigene Kamera kommt in T-003).
  Vorwärts folgt der Kamera-Neigung, wenn `FlightConfig.Move.FollowCameraPitch = true` (GDD F5).
- Beschleunigen auf Grundtempo in `Move.AccelTime`, Abbremsen ohne Eingabe in `Move.IdleDecelTime`.
- Charakter dreht sich via `AlignOrientation` zur Flugrichtung, im Stand zur horizontalen Kamerarichtung.
- Eingaben über `ContextActionService` bzw. `UserInputService` mit Tasten aus `InputConfig` – als kleines
  Eingabe-Modul `FlightInput`, das einen Bewegungsvektor + Aktionen liefert. T-008/T-009/T-010 hängen
  Controller und Touch an genau dieses Modul an.
- Öffentliche Schnittstelle für Folge-Tasks: Methode zum Setzen eines Tempo-Overrides für eine Dauer
  (genutzt von Schub, Haken, Bremse) – Form legt der implementer fest, unter „Umsetzung“ dokumentieren.
- Debug-Overlay (nur wenn `FlightConfig.Debug.ShowOverlay`): aktuelles Tempo in Studs/s, Höhe, Zustand.
  Dient zum Messen der Akzeptanzkriterien aller Flug-Tasks.
- Client-Einstieg in `src/client/init.client.luau` startet das Movement-Modul.
- **Nicht** Teil dieses Tasks: eigene Kamera, Schub, Bremse, Kehre, Haken, Controller, Touch, Arena-Grenzen, Server-Prüfung.

## Betroffene Dateien (geplant)
- `src/client/Movement/FlightController.luau` (neu)
- `src/client/Movement/FlightInput.luau` (neu)
- `src/client/Movement/FlightDebugOverlay.luau` (neu)
- `src/client/init.client.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Nach dem Spawn fällt der Spieler nicht; ohne Eingabe bleibt die Höhe 10 s lang auf ±1 Stud konstant.
- [ ] W gedrückt: Overlay zeigt nach ≤ 0,4 s das Grundtempo 60 ±2 Studs/s.
- [ ] W loslassen: Tempo fällt in ≤ 0,7 s auf < 1 Stud/s.
- [ ] Kamera 45° nach oben gerichtet + W: Höhe steigt (Spieler fliegt schräg nach oben). Mit `FollowCameraPitch = false` bleibt die Höhe dabei konstant.
- [ ] Leertaste: Spieler steigt mit 45 ±2 Studs/s; Linke Strg: sinkt mit 45 ±2 Studs/s.
- [ ] A/D bewegen seitlich relativ zur Kamera, S rückwärts – in jeder Kamerarichtung korrekt.
- [ ] Der Charakter zeigt innerhalb von ~0,3 s in Flugrichtung; im Stand in horizontale Kamerarichtung, kein Zittern.
- [ ] Nach Tod (z. B. `Humanoid.Health = 0` per Command Bar) und Respawn funktioniert Fliegen wieder; im Explorer gibt es pro HumanoidRootPart genau eine `LinearVelocity` und eine `AlignOrientation`.
- [ ] Werte im Code kommen ausschliesslich aus `FlightConfig`/`InputConfig` (Reviewer prüft: keine Zahlenliterale für Tempo/Zeiten).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Move.BaseSpeed | 60 Studs/s | Recherche-Vorschlag (Tuning) |
| Move.VerticalSpeed | 45 Studs/s | Planner (Tuning) |
| Move.AccelTime | 0,35 s | Planner (Tuning) |
| Move.IdleDecelTime | 0,6 s | Planner (Tuning) |
| Move.FollowCameraPitch | true | Planner (Tuning, GDD F5) |
| Physics.AlignResponsiveness | 25 | Planner (Tuning) |

---
## Umsetzung
**Geänderte Dateien:** `src/client/Movement/FlightController.luau`, `FlightInput.luau`, `FlightDebugOverlay.luau` (neu), `src/client/init.client.luau`.

**Entscheidungen**
- Schwerkraft: `Humanoid.PlatformStand = true` + `AutoRotate = false`. Kein Laufen/Springen/Aufrichten; die Gravitation wird vom `LinearVelocity` (MaxForce = `Physics.LinearMaxForce`, Soll 0 im Schweben) kompensiert. Rig bleibt intakt.
- Beschleunigung: Vektor-Rampe auf die Zielgeschwindigkeit, Rate `BaseSpeed/AccelTime` bei Eingabe, `BaseSpeed/DecelTime` ohne Eingabe (linear, 60 Studs/s -> 0 in 0,6 s).
- Ausrichtung: `AlignOrientation` (OneAttachment) auf horizontale Flugrichtung, im Stand auf horizontale Kamerarichtung; Charakter bleibt aufrecht (kein Pitch-Kippen).
- Cleanup: bei `Humanoid.Died`, `CharacterRemoving`, Entfernen aus Workspace und vor jedem neuen `setup` werden Verbindungen getrennt und Attachment/LinearVelocity/AlignOrientation/Overlay zerstört.
- Config-Name: Task nennt `Move.IdleDecelTime`, die Config heisst `Move.DecelTime` -> diese wird verwendet.
- Eingabe: `FlightInput.GetMove()` liefert `Vector3(rechts, hoch, vor)`; `FlightInput.IsActionDown(action)` für Folge-Tasks; ignoriert Eingabe bei fokussiertem Textfeld. Nur Tastatur.
- **Schnittstelle Tempo-Override:** `FlightController.SetSpeedOverride(speed, duration, direction?) -> boolean` (Tempo sofort ohne Rampe, Richtung default = aktuelle Blickrichtung, danach normale Rampe), `ClearSpeedOverride()`, `GetSpeed()`.

**Test**
- `rojo build default.project.json` erfolgreich.
- **Studio-MCP war NICHT verfügbar, es wurde KEIN Playtest ausgeführt.** Kein Luau-Linter installiert. Alle Akzeptanzkriterien sind UNVERIFIZIERT.

**Manuelle Prüfanleitung (Rojo verbunden, Play in Studio; Overlay oben links zeigt Tempo/Höhe/Zustand)**
- [ ] Kein Fallen: 10 s ohne Eingabe, Höhe im Overlay notieren; Abweichung <= 1 Stud (in ausreichender Höhe über der Baseplate).
- [ ] W halten: Tempo im Overlay <= 0,4 s auf 60 +-2.
- [ ] W loslassen: Tempo < 1 Stud/s nach <= 0,7 s (Zeitlupe/Video).
- [ ] Kamera ~45° nach oben + W: Höhe steigt. Dann `FollowCameraPitch = false` in `FlightConfig` setzen: Höhe konstant.
- [ ] Leertaste halten: 45 +-2 steigend; Linke Strg: 45 +-2 sinkend.
- [ ] A/D/S in mehreren Kamerarichtungen (90°/180° gedreht): seitlich bzw. rückwärts relativ zur Kamera.
- [ ] Charakter dreht in <= ~0,3 s in Flugrichtung; im Stand zur Kamerarichtung; kein Zittern.
- [ ] Command Bar: `game.Players.LocalPlayer.Character.Humanoid.Health = 0`; nach Respawn fliegen; unter dem neuen HumanoidRootPart genau je 1 `FlightLinearVelocity`, `FlightAlignOrientation`, `FlightAttachment`.
- [ ] Keine Zahlenliterale für Tempo/Zeiten (Code-Review; nur benannte Epsilon-/UI-Konstanten).
- [ ] Output ohne Errors/Warnings.

## Notizen für Planner
- Task-Text nennt `Move.IdleDecelTime`, Config heisst `Move.DecelTime` (Task-Text anpassen).
- Overlay zeigt gemessene `AssemblyLinearVelocity` (Physik-Ist); Kollisionen mit Baseplate verfälschen Messungen, in der Höhe testen.
- Standard-Roblox-Kamera/-Steuerskript bleibt aktiv (T-003 ersetzt Kamera).

## Review
<!-- reviewer -->
