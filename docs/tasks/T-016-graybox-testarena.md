# T-016: Graybox-Testarena für den Kristall-Modus

- **Status:** in-arbeit
- **Owner:** Fabian
- **Branch:** feature/T-016-graybox-testarena
- **Abhängig von:** T-015
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Es gibt eine spielbare Test-Arena aus Platzhalter-Parts mit Team-Spawns, Hort-Positionen und
Kristall-Fundorten, die aus Daten erzeugt wird – damit alle Modus-Tasks ohne fertige Map testbar sind.

## Umfang
- **Gespiegelte Karte (GDD K-11):** Das Layout wird nur für **eine Teamhälfte** als Daten beschrieben,
  der Builder erzeugt die zweite Hälfte durch Spiegelung an der Mittelebene (Ebene und Achse als Datenwert,
  z. B. `MirrorPlane = "X"`, d. h. x → -x). Keine separat gepflegten Positionen für Team B.
- Arena-Layout als Daten: `src/shared/Data/Arenas/TestArena.luau` mit (für Hälfte A):
  1 Team-Spawn, 1 Hort-Position **nahe am Team-Spawn** (`VaultsPerTeam` = 1), Kristall-Fundorte und
  Arena-Grenzen (`Bounds` als Min/Max-Vektor, symmetrisch zur Mittelebene; gebraucht von T-023 und T-030).
- Fundorte: 25 pro Hälfte, gespiegelt → genau `CrystalsInCirculation` (50). Kein Fundort direkt auf der
  Mittelebene (sonst Doppelung). Mindestens 2 **Reihen** pro Hälfte (5+ Fundorte auf einer Linie, Abstand ca. 6 Studs).
- Server-Modul `src/server/Match/ArenaBuilder.luau` baut beim Serverstart unter `Workspace.Arena`
  Platzhalter: Boden/Inseln, Spawn-Markierungen, Hort-Platzhalter (Part, Teamfarbe), unsichtbare
  Fundort-Marker mit CollectionService-Tag `CrystalSpawn`. Horte bekommen Tag `Vault` und Attribut `Team`.
- Hort-Abstand zum eigenen Spawn als Datenwert; er muss grösser als die Einlagerzone sein, damit Spawnende
  nicht automatisch im Prompt stehen.
- Layout eigenständig entwerfen (kein Nachbau einer Original-Map, siehe IP-Richtlinie).
- **Nicht** Teil dieses Tasks: Kristall-Logik, Hort-Logik, finale Optik.

## Betroffene Dateien (geplant)
- `src/shared/Data/Arenas/TestArena.luau` (neu)
- `src/server/Match/ArenaBuilder.luau` (neu)
- `src/server/init.server.luau` (ArenaBuilder aufrufen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Nach Playtest-Start existiert `Workspace.Arena` mit 2 Team-Spawns, 2 Hort-Platzhaltern (1 je Team, in Teamfarbe) und 50 Parts mit Tag `CrystalSpawn`.
- [ ] Spiegelung: Für jedes Objekt der Hälfte A (Spawn, Hort, jeder Fundort) existiert in Hälfte B ein Gegenstück an der gespiegelten Position (Abweichung < 0,01 Studs, per Command-Bar-Skript geprüft).
- [ ] Jeder Hort steht näher am eigenen Team-Spawn als an jedem anderen Spawn, und sein Abstand zum eigenen Spawn ist grösser als `DepositZoneRadius`.
- [ ] Mindestens 2 Reihen pro Hälfte (also 4 gesamt) aus je ≥ 5 Fundorten sind im Explorer/Sicht erkennbar.
- [ ] `TestArena.Bounds` umschliesst alle Spawns, Horte und Fundorte (Prüfung per Command Bar).
- [ ] Jeder Hort-Platzhalter hat das Attribut `Team` mit dem richtigen Teamnamen.
- [ ] Die Entfernung zwischen den beiden Team-Spawns beträgt mindestens 200 Studs (Wege sind spürbar).
- [ ] Ändert man eine Position in `TestArena.luau`, ist sie nach Neustart des Playtests übernommen (keine hartcodierten Positionen im Builder).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Arenas/TestArena.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Abstand Team-Spawns | ≥ 200 Studs | Vorschlag Planner (anpassen, sobald Flug-Tempo feststeht) |
| Abstand Fundorte in Reihe | 6 Studs | Vorschlag Planner |
| Abstand Hort ↔ eigener Spawn | 30 Studs | Vorschlag Planner (nahe am Spawn, GDD K-11) |
| MirrorPlane | X (x → -x) | Vorschlag Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
