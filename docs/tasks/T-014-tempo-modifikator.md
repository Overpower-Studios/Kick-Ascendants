# T-014: Tempo-Modifikator (Server setzt, Client wendet an)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-014-tempo-modifikator
- **Abhängig von:** T-012 (bringt T-102–T-106 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#tempo-modifikatoren

## Ziel
Spielmodi (Fabian) können das Bewegungstempo eines Spielers serverseitig senken, z. B. beim Tragen von Kristallen.
Der Client läuft und fliegt entsprechend langsamer, und die Server-Prüfung passt ihre Grenze an.

## Umfang
- Server-API in `src/server/Movement/SpeedModifiers.luau`: `SetModifier(player, sourceId: string, multiplier: number)`
  und `ClearModifier(player, sourceId)`. Mehrere Quellen werden multipliziert; Ergebnis auf
  `SpeedModifier.MinMultiplier`..1 geklemmt und als Player-Attribut `FlightConfig.Attributes.FlightSpeedMultiplier`
  gesetzt (repliziert an alle).
- Client: multipliziert in **allen Zuständen** (Annahme GDD F18, angepasst ans Schwung-Modell) alle Tempi **und alle
  Schwung-Grenzen** mit dem Attribut: Flug-Grund-, Steig-, Schub- und Haken-Tempo, `Boost.MomentumBonus`, Lauftempo,
  Boden-Schub/-Haken, Segel-Horizontaltempi, `Momentum.CruiseCap`, `Momentum.MaxDiveSpeed`,
  `Momentum.AbsoluteMaxSpeed`. Unverändert bleiben Sprunghöhe, Abheb-Sprung, Segel-Sinkraten (`Descent.SinkSpeed`,
  `Descent.MinSinkSpeed`) und `Momentum.HeightToSpeed` (man stürzt gleich schnell los, erreicht aber nur den
  kleineren Deckel). So kann ein Spieler den Abzug nicht durch Schwung umgehen.
- `FlightValidator` (T-012) rechnet mit `AbsoluteMaxSpeed × Multiplikator × SpeedToleranceFactor`, mindestens aber
  mit der unveränderten Segel-Sinkrate (eine ggf. erlaubte Fallgeschwindigkeit bei `AutoCatchFall = false` wird
  **nicht** multipliziert). Wird der Multiplikator
  **gesenkt**, gilt für `Validation.CheckInterval × 2` noch der alte, höhere Wert (Ping-Toleranz: der Client
  hat die Änderung evtl. noch nicht erhalten). Eine **Erhöhung** gilt sofort.
- **Senken mit Schwung (GDD F18 + „Schwung bleibt erhalten“):** Sinkt der Multiplikator, während man schneller ist
  als die neuen Grenzen, gibt es keinen Tempo-Sprung: Tempo über dem neuen (skalierten) Schwung-Deckel baut sich mit
  `Momentum.FastExcessDecay` ab, Tempo zwischen neuem Grundtempo und neuem Deckel wie normaler Überschuss. Steigt der
  Multiplikator, beschleunigt man über die normale Rampe auf das neue Grundtempo.
- Debug-Overlay zeigt den Multiplikator.
- Kurze Nutzungsdoku als Kommentar am Modulkopf (für Fabians Modus-Tasks): Modi setzen **nur** über
  `SetModifier`/`ClearModifier` (eigene `sourceId`, z. B. `"CrystalCarry"`), nie das Attribut direkt; Attribut-Name
  immer über `FlightConfig.Attributes.FlightSpeedMultiplier` (wirkt trotz des Namens in allen Zuständen).
- **Abgleich mit T-020 (Trage-Slowdown, Owner Patrick):** Die Kristall-Anbindung macht T-020 serverseitig mit einer Zeile
  `SetModifier(player, "CrystalCarry", CrystalMode.getSpeedMultiplier(carried))` bei jeder Änderung von
  `CarriedCrystals`. Der dort geplante client-seitige `src/client/Movement/SpeedModifiers.luau` und die
  Übergangslösung über `Humanoid.WalkSpeed` entfallen: Der Bodengang (T-101/T-105) steuert das Lauftempo selbst, und
  der Server-Validator sähe einen nur client-seitigen Faktor nicht. (T-020 wurde am 2026-12-15 entsprechend umgeschnitten.)
- **Nicht** Teil dieses Tasks: konkrete Abzüge pro Modus (Kristall-Modus: T-020), Erhöhungen über 1.

## Betroffene Dateien (geplant)
- `src/server/Movement/SpeedModifiers.luau` (neu)
- `src/server/Movement/FlightValidator.luau`
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Server-Command-Bar: `SetModifier(player, "test", 0.5)` → Overlay zeigt 0,5; Grundtempo 30 ±2, Schub 55 ±3 Studs/s.
- [ ] Mit 0,5 im Bodengang: Lauftempo 8 ±1 Studs/s, Sprunghöhe unverändert 7,2 ±1 Studs; im Segelabstieg: horizontal 10 ±1, Sinkrate unverändert 12 ±1 Studs/s; voller Sturzflug: höchstens 50 ±2 Studs/s; nach Ausklinken gehaltener Schwung höchstens 42,5; keine Server-Korrektur.
- [ ] Zwei Quellen 0,5 und 0,8 → Multiplikator 0,4.
- [ ] Senken im Flug: waagrecht mit 60 (W gehalten), Multiplikator 1 → 0,5: Sprung-Zähler (T-104) bleibt 0; Tempo ≤ 43 nach 1,0 s, 30 ±2 nach ≤ 3,5 s.
- [ ] Mit `CrystalMode.getSpeedMultiplier(5)` (= 0,85) als Quelle `"CrystalCarry"`: Grundtempo im Flug 51 ±1, Laufen 13,6 ±0,5 Studs/s (Messwerte passend zu T-020: 85 %).
- [ ] Multiplikator 0,85 → 1 (Einlagern): volles Grundtempo 60 ±2 nach ≤ 0,2 s.
- [ ] Quelle mit 0,1 → Multiplikator wird auf 0,3 geklemmt.
- [ ] `ClearModifier` aller Quellen → Tempo wieder 60 / 110 Studs/s.
- [ ] Modifikator setzen und wieder entfernen, während der Spieler mit Schub fliegt: keine Korrektur durch `FlightValidator`.
- [ ] Mit Multiplikator 0,5: Client-Cheat (LinearVelocity per Command Bar waagrecht auf 150 Studs/s gehalten; ohne Multiplikator erlaubt – 150 × 1,25 = 187,5; mit 0,5 gilt 75 × 1,25 ≈ 94 → Korrektur) wird nach ≤ 1 s korrigiert.
- [ ] Nach Respawn bleibt ein aktiver Modifikator erhalten (er hängt am Player, nicht am Charakter); nach Verlassen des Spielers werden seine Einträge entfernt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| SpeedModifier.MinMultiplier | 0,3 | Planner (Tuning). Untergrenze über **alle** Quellen; liegt bewusst unter `CrystalMode.MinSpeedMultiplier` (0,5), damit die Kristall-Untergrenze unverändert wirkt und nur Kombinationen mehrerer Quellen tiefer gehen |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
