# T-050: Höhenschichten in der Ringmauer (Heimbrücken, Frontkanzeln)

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-050-ringmauer-hoehenschichten
- **Abhängig von:** T-046, T-047 (die neuen Teile müssen durch die genaue Prüfung)
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (Abschnitt „Höhenschichten“)

## Ziel
Die Gänge bekommen Zwischenebenen: Brücken quer durch den Heimgang und Kanzeln an der Mauer vor den Fronttoren. Man
kann dort landen, darunter durchfliegen, sich vor Stürzen von oben decken und hat Aussichtspunkte an der Front.

## Umfang
- **Heimbrücken:** reine Daten. Zwei `Spokes` der Hälfte A im Aussengang (θ 145 und 215, `RadiusFrom` 284,
  `RadiusTo` 340, `Thickness` 20, `YMin` 150, `YMax` 154). Der Builder aus T-046 baut sie schon.
- **Bogen-Plattformen (neu):** Typ `Ledge` in `ArenaLayout` (`Name`, `Angle`, `ArcLength`, `RadiusFrom`, `RadiusTo`,
  `YMin`, `YMax`), Listen `Ledges` (gespiegelt) und `CenterLedges` (auf der Mittelebene, einmal gebaut, müssen
  symmetrisch zur Ebene liegen). Gebaut mit `RingGeometry.arcSegments`, Tag `ArenaSolid`, Farbe `Colors.Platform`.
- **Frontkanzeln:** zwei `CenterLedges` bei θ 90 und 270 an der Innenseite des Aussenrings (`RadiusFrom` 256,
  `RadiusTo` 268, `ArcLength` 40, `YMin` 166, `YMax` 170).
- **Prüfung erweitern** (`ArenaValidator`): `Ledges` zählen als Mauer-Bauteile für die Spalt-Regel aus T-047 und für
  Fundort-Freiraum, Flug-Zone und Mittelebene (`CenterLedges` auf 90/270, Toleranz 0,01°).
- Falls T-048 schon gemerged ist: Plattformen ändern die Abschnitte nicht (sie trennen nichts).
- **Nicht** Teil dieses Tasks: neue Kristall-Fundorte (Anzahl bleibt 25 pro Hälfte), finale Optik der Plattformen,
  Geländer.

## Betroffene Dateien (geplant)
- `src/shared/Data/Arenas/ArenaLayout.luau` (Typ `Ledge`, shared)
- `src/shared/Data/Arenas/Ringwall.luau` (Daten, shared)
- `src/server/Match/ArenaBuilder.luau`
- `src/server/Match/ArenaValidator.luau`
- ggf. `src/client/UI/Minimap.luau` (Plattformen als Bögen mit Höhenstufung, falls T-049 gemerged ist)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] `Workspace.Arena.Geometry` enthält 4 Heimbrücken und 2 Frontkanzeln mit Tag `ArenaSolid`. Die Kanzeln
      existieren je einmal und sind symmetrisch zu x = 0 (Prüfskript, Abweichung < 0,01).
- [ ] Auf jeder Brücke und jeder Kanzel kann man im Segelabstieg landen und im Bodengang stehen (Oberkante 154 bzw.
      170 laut Debug-Overlay ± 3 für die Fusshöhe).
- [ ] Unter einer Heimbrücke im Flug mit Schub (110) hindurch und darüber hinweg: kein Kontakt.
- [ ] Von einer Frontkanzel bis zum gegenüberliegenden Mittelring bleibt ≥ 44 Studs frei (Raycast), die Kanzel
      blockiert das Fronttor nicht (Durchflug mit Schub ohne Kontakt).
- [ ] Absichtlicher Fehler: Frontkanzel `RadiusFrom` 240 (Spalt zum Mittelring 28 → zulässig) und 225 (Spalt 13 →
      genau eine Meldung). Danach zurücksetzen.
- [ ] Alle 50 Kristalle sind weiter einsammelbar; Validator ohne Error; Teile in `Geometry` ≤ 300.
- [ ] Keine Errors/Warnings in der Console (ausser dem absichtlich ausgelösten)

## Testanleitung
1. `Active` lokal auf `Ringwall`, Playtest 1 Spieler, Landen und Durchfliegen mit Debug-Overlay.
2. Prüfskript für Symmetrie und Anzahl in der Command Bar.
3. Fehlerfall per Tabellenkopie oder in der Datei, danach zurücksetzen.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Ringwall.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Heimbrücken | θ 145 / 215, r 284–340, Breite 20, Y 150–154 | P |
| Frontkanzeln | θ 90 / 270 (Mitte), r 256–268, Bogen 40, Y 166–170 | P |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
