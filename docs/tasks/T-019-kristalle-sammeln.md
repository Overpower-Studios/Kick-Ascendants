# T-019: Kristalle erscheinen und werden eingesammelt

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-019-kristalle-sammeln
- **Abhängig von:** T-015, T-016, T-017
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Zum Matchstart liegen Kristalle an allen Fundorten; Spieler sammeln sie durch Berührung im
Vorbeiflug/-lauf ein und tragen sie – ohne Obergrenze (GDD K-5).

## Umfang
- `src/server/Modes/CrystalMode/CrystalField.luau`: verwaltet alle Kristalle im Feld.
  - Bei Phase `Running` an jedem `CrystalSpawn` einen Kristall (Platzhalter-Part, neutral gefärbt,
    `Anchored`, `CanCollide = false`, Tag `Crystal`, Attribut `HomeSpawn`).
  - Aufsammeln server-autoritativ: Server prüft mit fester Rate (≥ 10 Hz) den Abstand jedes lebenden
    Team-Spielers (HumanoidRootPart) zu jedem Kristall; ≤ `PickupRadius` → aufgesammelt. Abstands-Prüfung
    statt `Touched`, damit schnelle Durchflüge nicht durchrutschen.
  - Getragene Menge als Attribut `CarriedCrystals` am Player (repliziert, wird von UI/Movement gelesen).
  - Kein Tragelimit: Jeder berührte Kristall wird aufgesammelt, egal wie viele man schon trägt.
  - API für andere Module: `CrystalField.spawnAt(position, homeSpawn)` (für Drops, T-023/T-025),
    `CrystalField.returnHome(crystal)`, `CrystalField.clearAll()`.
  - `CrystalFeedback` (Pickup) an den Sammler feuern.
  - Phase `Ended`/neuer Zyklus: alle Kristalle entfernen, `CarriedCrystals` = 0.
- Erhaltungsregel (GDD K-4): keine neuen Kristalle über die 50 hinaus.
- **Nicht** Teil dieses Tasks: Slowdown (T-020), Einlagern (T-022), Tod (T-023), Anzeige (T-028/T-029).

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalField.luau` (neu)
- `src/server/Modes/CrystalMode/init.luau` (neu, Modus-Einstieg, an MatchService-Phasen gekoppelt)

## Akzeptanzkriterien (im Playtest prüfbar)
- [x] Bei Phasenwechsel auf `Running` liegen genau 50 Kristalle (Tag `Crystal`) im Workspace.
- [x] Spieler läuft/fliegt durch eine Reihe aus 5 Kristallen → `CarriedCrystals` steigt um 5, alle 5 sind verschwunden.
- [x] Kein Limit: Mit `CarriedCrystals = 20` (per Command Bar gesetzt) wird ein weiterer berührter Kristall aufgesammelt → 21.
- [x] Ein Spieler ohne Team (Zuschauer) sammelt nichts.
- [ ] Ein per Client-Script verschobener Kristall (nur lokal) hat keinen Einfluss: Der Server zählt nur Server-Positionen.
- [x] Bei Matchende + neuem Zyklus haben alle Spieler `CarriedCrystals = 0` und es liegen wieder 50 Kristalle.
- [x] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| CrystalsInCirculation | 50 | Recherche (GDD K-4) |
| PickupRadius | 4 Studs | Vorschlag Planner |
| PickupCheckRate | 10 Hz | Vorschlag Planner (neu ergänzen) |

---
## Umsetzung
Geänderte Dateien: `src/server/Modes/CrystalMode/CrystalField.luau` (neu), `src/server/Modes/CrystalMode/init.luau` (neu),
`src/server/init.server.luau` (Start des Modus), `src/shared/Data/CrystalMode.luau` (+ `PickupCheckRate = 10`, shared – im PR erwähnen).

Test: Playtest in Studio (1 Spieler, Server-Skripte per execute_luau, Teleport durch Kristallpositionen).
- 50 Kristalle bei `Running`: OK (50 mit Tag `Crystal`).
- Reihe aus 5: OK (CarriedCrystals 0 -> 5, Feld 50 -> 45).
- Kein Limit: OK (auf 20 gesetzt, ein Kristall -> 21).
- Zuschauer (Team = nil): OK (nichts aufgesammelt, Kristall bleibt).
- Lokal verschobener Kristall: NICHT per Client-Script getestet; per Konstruktion erfüllt (Server prüft nur eigene Server-Positionen, Client-Änderungen replizieren nicht).
- Matchende + neuer Zyklus: OK (Ended: 0 Kristalle, carried 0; nächster Zyklus: 50 Kristalle, carried 0).
- Console: keine Errors/Warnings aus dem Task (nur vorhandene ContentId-Meldungen des Avatar-Ladens).
Hinweis: Bei 10 Hz und Radius 4 (Durchmesser 8) werden Durchflüge > ca. 80 Studs/s evtl. verpasst.

## Notizen für Planner
- Erhaltungsregel: `spawnAt` zählt Feld + getragen; eingelagerte Kristalle (T-022) sind nicht berücksichtigt – dort anpassen.
- Drops (T-023): erst `CarriedCrystals` senken, dann `spawnAt`. `HomeSpawn` ist der Name des CrystalSpawn-Parts (String).
- Falls Flugtempo > ca. 80 Studs/s: PickupCheckRate erhöhen oder Segment-Abstandstest ergänzen.

## Review
<!-- reviewer -->
