# T-030: Minimap mit Kristallen, Horten und Top-Träger

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-030-minimap
- **Abhängig von:** T-016, T-019, T-021
- **GDD-Abschnitt:** docs/design/GDD.md#ui--feedback

## Ziel
Eine Minimap zeigt Kristalle im Feld, Teamkameraden, alle Horte und hebt den gegnerischen Spieler
mit den meisten Kristallen hervor – damit Teams Wege planen und Träger jagen können.

## Umfang
- `src/client/UI/Minimap.luau`: 2D-Draufsicht (X/Z) als Frame in einer Ecke, nach Spieler-Blickrichtung
  rotiert oder nordfest (Entscheidung des Implementers, im PR begründen); Kartenausschnitt aus Arena-Bounds (T-016).
- Marker (Platzhalter-Formen bis A-005):
  - Kristalle im Feld (inkl. Drops) – klein, neutral
  - eigene Teamkameraden – Teamfarbe; eigener Spieler hervorgehoben
  - die beiden Horte (einer je Team, nahe am jeweiligen Spawn) – Teamfarbe; Bestand (`Stored`) als kleine Zahl
    oder Füllgrad am Marker; leerer Hort blasser dargestellt
  - Gegner **nur** der mit der höchsten `CarriedCrystals` (> 0) – deutliche Markierung; andere Gegner unsichtbar
- Aktualisierung mit fester Rate (Datenwert), nicht jeden Frame für jeden Kristall neu erzeugen (Pooling).
- Höhe (Y) wird ignoriert.
- **Nicht** Teil dieses Tasks: Vollbild-Karte, Zoom, finale Optik.

## Betroffene Dateien (geplant)
- `src/client/UI/Minimap.luau` (neu)
- `src/shared/Data/CrystalMode.luau` (`MinimapUpdateRate` ergänzen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Bei Matchstart zeigt die Minimap 50 Kristall-Marker an Positionen, die dem Layout entsprechen.
- [ ] Eingesammelte Kristalle verschwinden innerhalb von 0,5 s von der Minimap; Drops erscheinen.
- [ ] Teamkameraden sind sichtbar, Gegner ohne Kristalle nicht.
- [ ] Trägt Gegner X 4 und Gegner Y 7 Kristalle, ist nur Y markiert; legt Y ein, wechselt die Markierung innerhalb von 0,5 s zu X.
- [ ] Beide Horte sind in Teamfarbe sichtbar; der Bestand am Marker ändert sich innerhalb von 0,5 s nach Einlagern bzw. Hort-Schaden; ein leerer Hort ist blasser.
- [ ] Wegen der gespiegelten Karte liegen die Marker beider Team-Hälften sichtbar symmetrisch (Plausibilitätscheck der Koordinaten-Umrechnung).
- [ ] Die Client-FPS sinken durch die Minimap um höchstens 5 % (MicroProfiler oder Stats-Overlay vorher/nachher).
- [ ] Im Device-Emulator (Phone) überdeckt die Minimap kein HUD-Element aus T-028.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau`:
| Wert | Start | Quelle |
|---|---|---|
| MinimapUpdateRate | 10 Hz | Vorschlag Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
