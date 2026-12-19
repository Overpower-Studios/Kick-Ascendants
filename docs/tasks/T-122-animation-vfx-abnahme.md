# T-122: Performance- und Lesbarkeits-Abnahme Animation & VFX (8 Spieler, Mobile)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-122-animation-vfx-abnahme
- **Abhängig von:** T-109, T-126 (Posen-LOD), T-110, T-111, T-112, T-113, T-114, T-116, T-117, T-118, T-119, T-120, T-121 (bringen
  T-012 und T-014 mit); T-020 (PR #67, offen) für das Szenario mit Kristallträgern.
- **GDD-Abschnitt:** docs/design/GDD.md#performance--und-lesbarkeitsregeln

## Ziel
Animation und Effekte laufen mit 8 Spielern und auf Mobilgeräten flüssig, halten das Budget ein und verdecken im
Gruppengewimmel keine Gegner. Ergebnis: gemessene Werte und nötige Tuning-Anpassungen in den Config-Dateien.

## Umfang
- **Pose-LOD prüfen** (umgesetzt in T-126, Stand 2026-12-19): fremde Charaktere jedes Frame bis `Lod.NearDistance`,
  `Lod.MidRate` bis `Lod.MidDistance`, darüber und ausserhalb des Kamerabilds `Lod.FarRate` ohne Athletik-Schicht.
  Hier nur messen und Werte nachstellen; die frühere Regel (Takt / halber Takt / Grundpose) entfällt.
- **Messung** mit Studio „Start Server“ und 8 Clients (oder 4 Clients + 4 Test-Dummys, die per Debug-Skript
  Signale und Bewegung abspielen – Weg unter „Umsetzung“ dokumentieren):
  - Skriptzeit Animation + VFX pro Frame (MicroProfiler-Labels `Anim`/`Vfx` setzen),
  - aktive Effekt-Elemente, Pose-Updates/s, FPS, Netz-Signale/s.
- **Mobile:** Studio-Geräte-Emulator (ein Mittelklasse-Telefon, Querformat), Stufe `Low`, Steuerung über die
  Touch-Buttons (T-010).
- **Gemischte Tempi:** Mindestens 2 der 8 Spieler tragen Kristalle (T-020, z. B. 10 Kristalle = Multiplikator 0,7).
- **Rücksetzungen:** Während der Messung werden Spieler per Absturz und Zyklusstart (`Countdown`) zurückgesetzt (T-012).
- **Lesbarkeit:** Szenario „1 gegen 3“: drei Gegner schuben/haken gleichzeitig um den eigenen Spieler; prüfen,
  dass jeder Gegner-Körper sichtbar bleibt und die Mittelzone frei ist.
- Tuning-Werte bei Bedarf in `AnimationConfig`/`VfxConfig` anpassen und begründen (keine Logik-Änderungen ausser LOD).
- **Nicht** Teil dieses Tasks: neue Effekte, Einstellungs-UI.

## Betroffene Dateien (geplant)
- `src/client/Animation/*.luau` (LOD), `src/client/Vfx/VfxService.luau` (nur Tuning/Labels)
- `src/shared/Data/AnimationConfig.luau`, `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] 8 Spieler fliegen 2 Minuten mit allen Manövern: Skriptzeit Animation + VFX zusammen im Mittel ≤ 1,5 ms pro Frame auf dem Studio-Client (MicroProfiler), Spitzen ≤ 4 ms.
- [ ] Gleicher Test: aktive Effekt-Elemente nie über dem Budget der Stufe; keine Warnungen.
- [ ] Mobile-Emulator, Stufe `Low`, 8 Spieler: FPS mit Effekten höchstens 10 % unter FPS mit abgeschalteten Effekten (Config-Schalter), nie unter 30 durch Effekte.
- [ ] Ein Charakter in 300 Studs Entfernung: Overlay zeigt für ihn 10 ±2 Pose-Updates/s ohne Athletik-Schicht, in 200 Studs 30 ±3/s, in 100 Studs jedes Frame (T-126-LOD).
- [ ] „1 gegen 3“: In 20 Screenshots während gleichzeitiger Schübe/Haken ist jeder der drei Gegner mindestens zur Hälfte sichtbar, und kein Effekt liegt in der Mittelzone.
- [ ] Netz: im Mittel ≤ 3 Meldungen pro Spieler und Sekunde über `MovementFxState` (Server-Zähler aus T-108).
- [ ] Kristallträger (T-020): Ihre Posen und Effekte entsprechen ihrem eigenen Tempo (kein Dauer-Rutschen, keine fehlenden Streifen im Sturzflug); keine Server-Korrektur durch Optik.
- [ ] Nach jeder Rücksetzung (Absturz, Zyklusstart): keine hängenden Manöver-Posen, keine Streifen quer über die Karte, kein Staub/Impact am Spawn.
- [ ] Messergebnisse und geänderte Werte unter „Umsetzung“ dokumentiert.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| AnimationConfig.Lod.NearDistance / MidDistance / MidRate / FarRate | 120 / 250 Studs / 30 / 10 pro s | Planner (T-126) |
| AnimationConfig.PoseBudgetMs | 0,6 ms pro Frame (Teil von PerfBudgetMs) | Planner (T-126) |
| VfxConfig.PerfBudgetMs | 1,5 ms pro Frame | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
