# T-111: Posen Segelabstieg, Sturzflug, Anbremsen und Schwung-Pose

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-111-posen-segelabstieg-schwung
- **Abhängig von:** T-110 (bringt T-108/T-107/T-012 mit); **T-124** (Physik-Körper unabhängig von Posen – nötig für
  `Dive` 40° und die flache `Arrow`-Pose; über T-110 ohnehin vorausgesetzt); T-014 (PR #66, offen) für das Multiplikator-Kriterium.
  T-102, T-103, T-106 sind gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-zustand

## Ziel
Segeln, Sturzflug und Anbremsen sind auf Distanz an der Körperhaltung unterscheidbar, die Übergänge (Einklappen,
Auffangen, Ausklinken) haben kurze eigene Posen, und wer im Flug Schwung hat, fliegt sichtbar in einer gestreckten
Pfeil-Pose.

## Umfang
- `src/client/Animation/States/DescentPoses.luau` (neu), Zustand `Descent`:
  - **Segeln:** `GlideA`/`GlideB` im Wechsel (`HoverSwapTime`), Seitenneigung bei A/D (aus `turnRate` bzw. Querbewegung).
  - **Sturzflug** (Unterzustand `DescentDive`): `Dive`, Rumpf entlang der Sturzbahn geneigt (`Dive.Angle` aus FlightConfig).
  - **Anbremsen** (`DescentSlow`): `BrakeSpread` (aufgerichtet, gespreizt).
- **Unterzustände senden:** `Descent.luau` (T-102/T-103) meldet Sturzflug/Anbremsen/Segeln über
  `MovementSignals.Emit("DescentDive" | "DescentSlow" | "Descent")` beim Wechsel (nicht pro Frame). Server setzt
  daraus `FxState` (T-108).
- **Übergänge:**
  - Einklappen (Flight → Descent, Signal `Fold`): 2 Takte `FoldOpen`, dann Segeln.
  - Auffangen (Signal `Catch`): 1 Takt `CatchSnap`, dann Segeln.
  - Ausklinken (Signal `Release`): 1 Takt `ReleaseSmear` (Smear nach oben), dann Flug-Auswahl aus T-110.
  - `Emit` an den Stellen in `Descent.luau`/`MovementState.luau`, an denen diese Übergänge passieren.
- **Schwung-Pose im Flug** (Erweiterung von `FlightPoses` aus T-110): ab `excessSpeed ≥ MomentumPoseExcess` Pose
  `Arrow` (gestreckt in Flugrichtung, ein Arm vorn); fällt der Überschuss unter `MomentumPoseExcess − 3`
  (Hysterese), zurück zur Gleitflug-Auswahl. `excessSpeed` kommt aus `MovementPresence` und ist schon relativ zum
  skalierten Grundtempo (T-108/T-014); `MomentumPoseExcess` und die Hysterese werden zusätzlich mit dem Multiplikator
  skaliert (bei 0,5: ab 5 Studs/s Überschuss).
- **Teleport/Korrektur (T-012):** Art `Teleport` → `PosePlayer.Reset()`, laufende Übergangs-Posen (`FoldOpen`,
  `CatchSnap`, `ReleaseSmear`) enden; nach dem Teleport ist der Zustand `Ground` (T-109 übernimmt).
- **Nicht** Teil dieses Tasks: Tempo-Streifen/Speedlines (T-117/T-118), Antriebsstoss beim Ausklinken (T-116).

## Betroffene Dateien (geplant)
- `src/client/Animation/States/DescentPoses.luau` (neu)
- `src/client/Animation/States/FlightPoses.luau`
- `src/client/Movement/Descent.luau`, `src/client/Movement/MovementState.luau` (nur `Emit`-Aufrufe)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B, Start ≥ 250 Studs hoch)
- [ ] A segelt: Pose wechselt zwischen zwei Segel-Posen; A hält D → Seitenneigung nach rechts sichtbar (A und B).
- [ ] A hält W (Sturzflug): Pose `Dive` ≤ 1 Takt nach dem Wechsel auf A; B sieht `Dive` ≤ 0,5 s später; Rumpfneigung 40 ±5° zur Waagrechten.
- [ ] A hält S: Pose `BrakeSpread` (A und B).
- [ ] Doppeltipp im Flug (hoch): `FoldOpen` genau 2 Takte, dann Segeln.
- [ ] Vom Turm laufen: `CatchSnap` genau 1 Takt beim Auffangen.
- [ ] Ausklinken aus dem Sturzflug: `ReleaseSmear` 1 Takt, danach `Arrow` (Überschuss > 10); W gehalten fällt der Überschuss langsam – bei Überschuss < 7 Studs/s wechselt die Pose zurück zum Gleitflug (Debug-Overlay zeigt Überschuss und Pose).
- [ ] Die Messwerte aus T-103 gelten unverändert (Stichprobe: Sturz 100 ±3 Studs/s nach 3,0 ±0,3 s); Sprung-Zähler 0.
- [ ] Multiplikator 0,5 (`SetModifier(A, "test", 0.5)`): Sturzflug (höchstens 50 Studs/s, T-014) → Ausklinken → `Arrow` erscheint (Überschuss ≥ 5); B sieht `Arrow` ebenfalls.
- [ ] Absturz unter `ArenaConfig.MinHeight` im Sturzflug: Nach der Rücksetzung keine `Dive`-, `Arrow`- oder Übergangs-Pose mehr, sondern Bodengang-Standpose (A und B).
- [ ] 2 Minuten Segeln/Stürzen/Anbremsen im Wechsel: Meldungen auf dem Server im Mittel ≤ 3/s (Zähler aus T-108).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| MomentumPoseExcess | 10 Studs/s (Hysterese 3) | Planner |
| Descent.FoldTicks / CatchTicks / ReleaseTicks | 2 / 1 / 1 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
