# T-009: Tod mit Kristallen – Drop am Todesort

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-009-tod-kristall-drop
- **Abhängig von:** T-004, T-005
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-1)

## Ziel
Stirbt ein Träger, fallen seine Kristalle verstreut am Todesort und können von allen eingesammelt
werden; liegen sie zu lange, kehren sie an ihren Fundort zurück.

**Achtung:** Setzt den *Vorschlag* zu GDD K-1 um. Falls die Menschen anders entscheiden, vor
Umsetzung diesen Task anpassen lassen.

## Umfang
- Auf `RespawnService.Died(player, deathPosition)` (T-004): `CarriedCrystals` Kristalle als Drops über
  `CrystalField.spawnAt` in einem Kreis/Kugel mit `DropScatterRadius` um den Todesort erzeugen
  (Attribut `IsDrop = true`, `HomeSpawn` = ein freier Fundort, damit die 50er-Erhaltung stimmt).
- `CarriedCrystals` des Toten = 0.
- Drops laufen nach `DropLifetime` ab → `CrystalField.returnHome` (erscheint wieder am Fundort).
- Drops sind wie normale Kristalle einsammelbar (auch für das Team des Toten).
- `CrystalFeedback` (Dropped) an alle Clients in der Nähe (oder alle – Prototyp).
- Zuordnung des Fundorts: Kristalle merken sich beim Aufsammeln ihren `HomeSpawn` nicht einzeln
  (Spieler trägt nur eine Zahl); Drops wählen beim Ablaufen einen aktuell leeren Fundort. Im PR beschreiben.
- **Nicht** Teil dieses Tasks: Kill-Belohnung für den Besieger, Effekte.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalDrops.luau` (neu)
- `src/server/Modes/CrystalMode/CrystalField.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Spieler mit 6 Kristallen stirbt (Health = 0) → 6 Kristalle erscheinen innerhalb von 6 Studs um den Todesort, `CarriedCrystals` = 0.
- [ ] Ein anderer Spieler (beliebiges Team) kann diese Kristalle einsammeln.
- [ ] Unberührte Drops verschwinden nach 15 s ± 0,5 s und erscheinen an leeren Fundorten wieder.
- [ ] Gesamtzahl aus Feld + getragen + eingelagert + Drops ist zu jedem Zeitpunkt 50 (Debug-Ausgabe oder Command-Bar-Zählung vor und nach 3 Toden).
- [ ] Spieler ohne Kristalle stirbt → keine Drops.
- [ ] Bei Tod über dem Abgrund/ausserhalb der Arena erscheinen Drops nicht ausserhalb der Arena-Grenzen (geklemmt auf Arena-Bounds aus T-002, sonst direkt `returnHome`).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| DropScatterRadius | 6 Studs | Vorschlag (GDD K-1) |
| DropLifetime | 15 s | Vorschlag (GDD K-1) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
