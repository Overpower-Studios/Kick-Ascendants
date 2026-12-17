# T-118: Bildschirm-Speedlines (nur eigener Spieler)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17; angepasst an den gemergten T-013-Code am 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-118-vfx-speedlines
- **Abhängig von:** T-115 (Bildschirm-Ebene, Stufen); T-108 (Art `Teleport`, bringt T-012 mit); T-014 (PR #66, offen) für die skalierten Schwellen (ohne T-014:
  Multiplikator 1 annehmen, Kriterium überspringen und vermerken). Gemerged: T-004 (Schub), T-103 (Sturzflug),
  T-106 (Überschuss), T-008–T-010 (Controller/Touch, Querformat), T-013 (FOV + Platzhalter).
- **GDD-Abschnitt:** docs/design/GDD.md#performance--und-lesbarkeitsregeln

## Ziel
Der eigene Spieler spürt Tempo: Beim Schub, mit Schwung und im Sturzflug ziehen gezeichnete Linien vom
Bildschirmrand Richtung Mitte – getaktet und ohne die Bildmitte zu verdecken.

## Verhältnis zu T-013
- Die „Geschwindigkeitslinien“ aus T-013 (`FlightBoostFx`, Partikel am Charakter, für alle sichtbar) sind ein
  **Welt**-Effekt. Sie werden **nicht** von diesem Task ersetzt, sondern von den Tempo-Streifen und der Stoss-Kette
  in T-117. Dieser Task **ergänzt** einen reinen Bildschirm-Effekt; er ändert `FlightEffects.luau` nicht.
- Auslöser für den eigenen Spieler wie beim FOV aus T-013: direkt das LocalPlayer-Attribut `IsBoosting` (keine
  Serverrunde, kein neues Remote). Der FOV-Wechsel (`FlightCamera`) bleibt unverändert und läuft parallel.

## Umfang
- `src/client/Vfx/Effects/Speedlines.luau` (neu), nur für den LocalPlayer, auf der Bildschirm-Ebene aus T-115
  (`ScreenDisplayOrder` unter Touch-Steuerung und HUD, alle Elemente `Active = false`).
- **Auslöser:** `IsBoosting` **oder** Tempo ≥ `SpeedlineMinSpeed × m` **oder** Unterzustand Sturzflug mit
  Tempo ≥ `SpeedlineMinSpeed × m`. `m` = eigener Tempo-Multiplikator (Client-Modul aus T-014, `SpeedScale`; Name laut
  PR #66 prüfen).
- **Aussehen (Platzhalter):** `SpeedlineCount[Stufe]` dünne `Frame`s (Volltonweiss, Deckkraft nach Intensität),
  radial angeordnet, vom Rand nach innen bis höchstens zur freien Mittelzone `InnerClearRadius`. Pro Takt werden
  Winkel, Länge und Dicke **neu gewürfelt** (choppy), keine flüssige Bewegung.
- **Intensität** = (Tempo − 60 × m) / ((115 − 60) × m), geklemmt auf 0..1; beim Schub mindestens `BoostMinIntensity`.
  Steuert Deckkraft (`SpeedlineOpacity` min..max) und Länge. So fühlt sich ein verlangsamter Spieler (Kristallträger,
  T-020) bei seinem eigenen Höchsttempo genauso schnell an.
- **Lesbarkeit:** Keine Linie ragt in die freie Mittelzone (dort liegen später Fadenkreuz und Lock-on). Vor hellem
  Himmel dunkle Variante (`SpeedlineDarkColor`), wenn der Bildbereich hinter dem Charakter hell ist – Platzhalter-
  Regel: dunkle Variante, wenn die Kamera mehr als `DarkVariantPitch` nach oben schaut.
- **Touch/Querformat (T-009/T-010):** Die Linien liegen unter Joystick, Buttons und HUD und fangen keine Eingabe ab.
  `InnerClearRadius` bezieht sich auf die halbe Bildschirmdiagonale und gilt damit auch im Querformat.
- **Teleport/Korrektur (T-012):** Bei der Art `Teleport` (T-108) sofort aus; sie kommen erst wieder, wenn ein
  Auslöser neu erfüllt ist.
- Austauschbar gegen die Overlay-Textur aus A-103 (T-123), Referenz an einer Stelle (`VfxConfig`).
- **Nicht** Teil dieses Tasks: Tempo-Streifen in der Welt und Entfernen der T-013-Platzhalter (T-117), FOV (T-013).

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
- [ ] Touch-Emulator im Querformat, Schub über den Touch-Button: Während der Speedlines bleiben alle sechs Touch-Buttons, der Joystick und das HUD sichtbar (über den Linien) und bedienbar; Kamera-Ziehen auf der rechten Hälfte funktioniert.
- [ ] Multiplikator 0,5 (`SetModifier(player, "test", 0.5)`): Grundtempo 30 → keine Linien; voller Sturzflug (50) → Linien sichtbar, Intensität ≈ 0,73 ±0,05; Schub → Linien ab dem ersten Takt.
- [ ] FOV beim Schub weiter 70 → 80 wie in T-013 (Stichprobe), keine Wechselwirkung.
- [ ] Rücksetzung unter `ArenaConfig.MinHeight` während eines Sturzflugs (T-012): Linien sind ≤ 1 Takt nach der Rücksetzung weg.
- [ ] Andere Spieler sehen die Speedlines des eigenen Spielers **nicht** (2-Client-Test).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| SpeedlineMinSpeed | 70 Studs/s × Tempo-Multiplikator | Planner |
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
