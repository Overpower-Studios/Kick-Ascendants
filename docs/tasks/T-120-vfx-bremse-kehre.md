# T-120: Effekte Vollbremsung und Kehre

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-120-vfx-bremse-kehre
- **Abhängig von:** T-115, T-114 (Arten `Brake` an/aus und `Turn` + Posen; bringt T-108/T-012 mit), T-116 (Attachments).
  T-006 ist gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Eine Vollbremsung zeigt Gegenstösse nach vorn, eine Kehre zieht einen kurzen halbkreisförmigen Streifen – beides für
alle sichtbar.

## Umfang
- `src/client/Vfx/Effects/BrakeTurn.luau` (neu), für alle Charaktere:
  - **Vollbremsung:** solange aktiv `Jet`-Gegenstösse aus beiden Händen **und** Füssen in Flugrichtung (nach vorn)
    alle `BrakePulseInterval`, dazu pro Puls ein kleiner neutraler `Puff` vorn. Endet mit `Brake` aus
    (`FxBraking = false`), `Teleport` oder dem Sicherheitsnetz aus T-114. Priorität `High` für den ersten Puls, danach `Low`.
  - **Kehre:** `Streak`-Bogen (aus `TurnArcSegments` Segmenten) halbkreisförmig um den Charakter in Drehrichtung,
    sichtbar `TurnArcTicks` Takte, Farbe Team-Hell. Priorität `High`.
  - Tempo-Multiplikator (T-014): keine Änderung (Grösse und Takt unabhängig vom Tempo).
- **Nicht** Teil dieses Tasks: neue Posen oder Mechanik.

## Betroffene Dateien (geplant)
- `src/client/Vfx/Effects/BrakeTurn.luau` (neu)
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A bremst aus 60 Studs/s: Gegenstösse nach vorn aus Händen und Füssen, einer pro 0,1 ±0,09 s, solange gebremst wird (bei ≈ 0,25 s Bremszeit also 2–3 Pulse); B sieht sie.
- [ ] A hält X im Stillstand weiter: keine weiteren Pulse nach dem Stillstand.
- [ ] A macht R: Bogen-Streifen sichtbar 2 Takte (≤ 0,2 s), in Drehrichtung; B sieht ihn.
- [ ] Bremse und Kehre lassen sich auf 60 Studs Distanz voneinander und von Schub/Haken unterscheiden (Playtester ordnet 10 zufällige Manöver mindestens 9-mal richtig zu).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| BrakePulseInterval | 0,1 s | Planner |
| BrakeJetSize | 1,8 Studs | Planner |
| TurnArcSegments / TurnArcTicks / TurnArcRadius | 6 / 2 / 3 Studs | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
