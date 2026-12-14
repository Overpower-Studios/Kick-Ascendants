# T-005: Kristalle erscheinen und werden eingesammelt

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-005-kristalle-sammeln
- **Abhängig von:** T-001, T-002, T-003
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
  - API für andere Module: `CrystalField.spawnAt(position, homeSpawn)` (für Drops, T-009/T-011),
    `CrystalField.returnHome(crystal)`, `CrystalField.clearAll()`.
  - `CrystalFeedback` (Pickup) an den Sammler feuern.
  - Phase `Ended`/neuer Zyklus: alle Kristalle entfernen, `CarriedCrystals` = 0.
- Erhaltungsregel (GDD K-4): keine neuen Kristalle über die 50 hinaus.
- **Nicht** Teil dieses Tasks: Slowdown (T-006), Einlagern (T-008), Tod (T-009), Anzeige (T-014/T-015).

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalField.luau` (neu)
- `src/server/Modes/CrystalMode/init.luau` (neu, Modus-Einstieg, an MatchService-Phasen gekoppelt)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Bei Phasenwechsel auf `Running` liegen genau 50 Kristalle (Tag `Crystal`) im Workspace.
- [ ] Spieler läuft/fliegt durch eine Reihe aus 5 Kristallen → `CarriedCrystals` steigt um 5, alle 5 sind verschwunden.
- [ ] Kein Limit: Mit `CarriedCrystals = 20` (per Command Bar gesetzt) wird ein weiterer berührter Kristall aufgesammelt → 21.
- [ ] Ein Spieler ohne Team (Zuschauer) sammelt nichts.
- [ ] Ein per Client-Script verschobener Kristall (nur lokal) hat keinen Einfluss: Der Server zählt nur Server-Positionen.
- [ ] Bei Matchende + neuem Zyklus haben alle Spieler `CarriedCrystals = 0` und es liegen wieder 50 Kristalle.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| CrystalsInCirculation | 50 | Recherche (GDD K-4) |
| PickupRadius | 4 Studs | Vorschlag Planner |
| PickupCheckRate | 10 Hz | Vorschlag Planner (neu ergänzen) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
