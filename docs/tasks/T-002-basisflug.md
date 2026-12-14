# T-002: Gleitflug mit Tastatur (kamerarelativ, Schweben)

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
