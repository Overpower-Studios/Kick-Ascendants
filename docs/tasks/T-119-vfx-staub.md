# T-119: Staubwolken am Boden (Landung, Rutschen, Boden-Schub/-Haken, Abheben)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-119-vfx-staub
- **Abhängig von:** T-115, T-112 (Signal `Land` + Rutschen; bringt T-108/T-012 mit), T-117 (Boden-Schub/-Haken-Erkennung;
  bringt T-113 mit). T-007 ist gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Bodenkontakte mit Tempo wirbeln sichtbar flächige, zweitönige Comic-Staubwolken auf – je härter, desto grösser.

## Umfang
- `src/client/Vfx/Effects/Dust.luau` (neu), für alle Charaktere (Distanz-Regeln aus T-115), alles neutral gefärbt:
  - **Landung** (`Land` mit Aufprall-Tempo): Stufe nach `DustTiers` (klein / mittel / gross). Klein = 2 `Puff`s an
    den Füssen; mittel = Ring aus 5 `Puff`s; gross = Ring aus 8 `Puff`s mit grösserem Radius. Unter der kleinsten
    Stufe kein Staub. Ring flach auf dem Boden ausgerichtet (Bodennormale aus Raycast).
  - **Rutschen** (Pose `Slide` aus T-112): Staubspur – 1 kleiner `Puff` an den Füssen alle `SlideDustTicks` Takte.
  - **Boden-Schub / Boden-Haken:** 2 `Puff`s beim Start hinter den Füssen.
  - **Abheben** (`Takeoff`) mit Boden unter den Füssen (≤ `TakeoffDustMaxHeight`): kleiner Ring aus 5 `Puff`s.
- Priorität: Landung gross = `High`, alles andere `Low`.
- **Teleport/Korrektur (T-012):** Ein Server-Teleport ist keine Landung und kein Abheben: kein Staub am Spawn
  (T-112 sendet dann kein `Land`); laufende Staubspur endet (`VfxService.ClearCharacter`).
- **Tempo-Multiplikator (T-014):** `DustTiers` bleiben absolut (Aufprall-Wucht). Die Staubspur folgt der Pose `Slide`,
  deren Schwelle T-112 schon skaliert.
- **Nicht** Teil dieses Tasks: Impact-Burst und Bild-Akzent der harten Landung (T-121).

## Betroffene Dateien (geplant)
- `src/client/Vfx/Effects/Dust.luau` (neu)
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B, Baseplate + 60-Studs-Turm)
- [ ] Landung aus dem Segeln (Aufprall ≈ 23 Studs/s): kleiner Staub (2 Wolken).
- [ ] Normaler Sprung (≈ 53): mittlerer Ring.
- [ ] Landung aus vollem Sturzflug (≈ 100): grosser Ring; B sieht ihn ebenfalls.
- [ ] Kleiner Hüpfer auf einer Stufe (Aufprall < 20): kein Staub.
- [ ] Rutschen nach Sturz-Landung: Staubspur, bis die Rutsch-Pose endet; danach keine weiteren Wolken.
- [ ] Boden-Schub und Boden-Haken: je 2 Wolken beim Start.
- [ ] Abheben vom Boden: Ring am Boden; Abheben aus einem Sprung > 6 Studs über Boden: kein Ring.
- [ ] Rücksetzung unter `ArenaConfig.MinHeight` aus vollem Sturzflug (T-012): kein Staub am Spawn, auf A und B.
- [ ] Staub ist neutral (weiss/hellgrau), nicht in Teamfarbe; Wolken zerfallen im Takt in Fetzen.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| DustTiers | ≥ 20 / ≥ 50 / ≥ 70 Studs/s Aufprall → klein / mittel / gross | Planner |
| DustRingRadius mittel / gross | 2,5 / 4 Studs | Planner |
| SlideDustTicks | 2 | Planner |
| TakeoffDustMaxHeight | 6 Studs | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
