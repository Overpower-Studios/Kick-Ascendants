# T-118: Bildschirm-Speedlines (nur eigener Spieler)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-118-vfx-speedlines
- **Abhängig von:** T-115, T-004 (Schub; bringt T-103 Sturzflug und T-106 Überschuss mit)
- **GDD-Abschnitt:** docs/design/GDD.md#performance--und-lesbarkeitsregeln

## Ziel
Der eigene Spieler spürt Tempo: Beim Schub, mit Schwung und im Sturzflug ziehen gezeichnete Linien vom
Bildschirmrand Richtung Mitte – getaktet und ohne die Bildmitte zu verdecken.

## Umfang
- `src/client/Vfx/Effects/Speedlines.luau` (neu), nur für den LocalPlayer, `ScreenGui` mit `IgnoreGuiInset`.
- **Auslöser:** `IsBoosting` (Attribut aus T-004) **oder** Tempo ≥ `SpeedlineMinSpeed` **oder** Unterzustand Sturzflug
  mit Tempo ≥ `SpeedlineMinSpeed`.
- **Aussehen (Platzhalter):** `SpeedlineCount[Stufe]` dünne `Frame`s (Volltonweiss, Deckkraft nach Intensität),
  radial angeordnet, vom Rand nach innen bis höchstens zur freien Mittelzone `InnerClearRadius`. Pro Takt werden
  Winkel, Länge und Dicke **neu gewürfelt** (choppy), keine flüssige Bewegung.
- **Intensität** = (Tempo − 60) / (115 − 60), geklemmt auf 0..1; beim Schub mindestens `BoostMinIntensity`.
  Steuert Deckkraft (`SpeedlineOpacity` min..max) und Länge.
- **Lesbarkeit:** Keine Linie ragt in die freie Mittelzone (dort liegen später Fadenkreuz und Lock-on). Vor hellem
  Himmel dunkle Variante (`SpeedlineDarkColor`), wenn der Bildbereich hinter dem Charakter hell ist – Platzhalter-
  Regel: dunkle Variante, wenn die Kamera mehr als `DarkVariantPitch` nach oben schaut.
- Austauschbar gegen die Overlay-Textur aus A-103 (T-123), Referenz an einer Stelle.
- **Nicht** Teil dieses Tasks: Tempo-Streifen in der Welt (T-117), FOV (T-013).

## Betroffene Dateien (geplant)
- `src/client/Vfx/Effects/Speedlines.luau` (neu)
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Gleitflug mit 60 Studs/s ohne Schub: keine Speedlines.
- [ ] Schub: Speedlines sichtbar ab dem ersten Takt des Schubs, verschwinden ≤ 1 Takt nach Schub-Ende (wenn Tempo < 70).
- [ ] Sturzflug: ab 70 Studs/s Speedlines, bei 100 deutlich dichter/deckender als bei 75 (Overlay zeigt Intensität 0,73 ±0,05 bei 100).
- [ ] Linien wechseln nur im Takt (Overlay „Speedline-Updates/s“ 12 ±1).
- [ ] Keine Linie ragt in die Mittelzone: Debug-Schalter zeigt den Kreis der Mittelzone; bei 20 Stichproben-Screenshots liegt keine Linie darin.
- [ ] Stufe `Low` (Touch-Emulator): 10 Linien, `High`: 18.
- [ ] Andere Spieler sehen die Speedlines des eigenen Spielers **nicht** (2-Client-Test).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| SpeedlineMinSpeed | 70 Studs/s | Planner |
| SpeedlineCount High/Medium/Low | 18 / 14 / 10 | Planner |
| InnerClearRadius | 45 % der halben Bildschirmdiagonale | Planner |
| SpeedlineOpacity (min..max) | 0,35 .. 0,7 | Planner |
| SpeedlineThickness | 2–4 px | Planner |
| BoostMinIntensity | 0,6 | Planner |
| SpeedlineDarkColor / DarkVariantPitch | #1E1F24 / 30° nach oben | STYLE.md-Vorschlag / Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
