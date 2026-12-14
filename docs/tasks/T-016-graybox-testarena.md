# T-016: Graybox-Testarena für den Kristall-Modus

- **Status:** review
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
- [x] Nach Playtest-Start existiert `Workspace.Arena` mit 2 Team-Spawns, 2 Hort-Platzhaltern (1 je Team, in Teamfarbe) und 50 Parts mit Tag `CrystalSpawn`.
- [x] Spiegelung: Für jedes Objekt der Hälfte A (Spawn, Hort, jeder Fundort) existiert in Hälfte B ein Gegenstück an der gespiegelten Position (Abweichung < 0,01 Studs, per Command-Bar-Skript geprüft).
- [x] Jeder Hort steht näher am eigenen Team-Spawn als an jedem anderen Spawn, und sein Abstand zum eigenen Spawn ist grösser als `DepositZoneRadius`.
- [x] Mindestens 2 Reihen pro Hälfte (also 4 gesamt) aus je ≥ 5 Fundorten sind im Explorer/Sicht erkennbar.
- [x] `TestArena.Bounds` umschliesst alle Spawns, Horte und Fundorte (Prüfung per Command Bar).
- [x] Jeder Hort-Platzhalter hat das Attribut `Team` mit dem richtigen Teamnamen.
- [x] Die Entfernung zwischen den beiden Team-Spawns beträgt mindestens 200 Studs (Wege sind spürbar).
- [x] Ändert man eine Position in `TestArena.luau`, ist sie nach Neustart des Playtests übernommen (keine hartcodierten Positionen im Builder). (nur per Code-Review geprüft, nicht durch Ändern+Neustart)
- [x] Keine Errors/Warnings in der Console (nur Studio-eigene ContentId-Warnungen)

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
**Geänderte Dateien**
- `src/shared/Data/Arenas/TestArena.luau` (neu): Hälfte A als Daten (Spawn, Hort-Offset, 3 Reihen à 6 + 7 Einzelne = 25 Fundorte, Inseln, Bounds, Teamnamen/-farben, MirrorPlane = "X").
- `src/server/Match/ArenaBuilder.luau` (neu): baut `Workspace.Arena` aus den Daten, spiegelt Hälfte B, validiert (25 Fundorte = CrystalsInCirculation/2, Hort-Abstand > DepositZoneRadius, alles in Bounds, nichts auf der Mittelebene). Tags `CrystalSpawn`, `Vault`, Attribut `Team`.
- `src/server/init.server.luau`: ruft `ArenaBuilder.build()` auf.
- `ArenaConfig.luau` unverändert.

**Testvorgehen:** Rojo-Sync in Studio bestätigt, Playtest gestartet, per `execute_luau` (Server) Prüfskript über `Workspace.Arena`/CollectionService, Console gelesen, Playtest gestoppt.

**Ergebnis pro Kriterium**
- Arena-Inhalt: 2 Spawns, 2 Horte (Teamfarbe geprüft), 50 `CrystalSpawn`-Tags – erfüllt.
- Spiegelung: alle 50 Fundorte haben Gegenstück; Spawn- und Hort-Abweichung 0 (< 0,01) – erfüllt.
- Hort nah am eigenen Spawn: 30 Studs eigener, 318,9 zum fremden; 30 > DepositZoneRadius 12 – erfüllt.
- Reihen: 3 Reihen je Hälfte à 6 Fundorte (Abstand 6), alle in der Welt vorhanden (A und B) – erfüllt (per Skript, nicht visuell im Viewport geprüft).
- Bounds: 0 Objekte ausserhalb, symmetrisch in X – erfüllt.
- Hort-Attribut `Team` ("Rot"/"Blau") – erfüllt.
- Spawn-Abstand 300 Studs – erfüllt.
- Daten statt Hardcoding: Builder liest nur `TestArena`; nur per Code-Review geprüft, kein Änderungs-Neustart-Test.
- Console: keine Fehler aus Task-Code. Sichtbar waren nur Studio-eigene Warnungen `ContentId rbxassetid://203785492 ... Asset type does not match` sowie ein Fehler meines ersten (fehlerhaften) Prüfskripts.
- Flug-Grenzen (ArenaConfig): max. horizontaler Abstand 209 (< 360 = Radius - SoftZone), Y 50-250 innerhalb 10-300 plus Randzone.

## Notizen für Planner
- Keine Team-Definition vorhanden: Teamnamen/-farben ("Rot" 200/60/60, "Blau" 60/100/210) stehen als Platzhalter in `TestArena.Teams` (STYLE.md-Farben offen, GDD F8). T-017 sollte sie übernehmen oder in eine eigene Datenquelle verschieben.
- Spawns sind Anker-Parts in der Luft (Spieler fliegen); T-017 kann Spawns über Attribut `Team` auf `Workspace.Arena.Spawns.*` finden.
- Hälfte A (Team "Rot") liegt bei x < 0, B ("Blau") bei x > 0.

## Review
<!-- reviewer -->
