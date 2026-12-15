# T-106: Schwung-Modell im Flug (Überschuss, Höhe ↔ Tempo, harte Grenzen)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-106-schwung-modell
- **Abhängig von:** T-102 (Zustände + Ausklinken; bringt T-101/T-104 mit). Muss vor T-103 gemerged sein.
- **GDD-Abschnitt:** docs/design/GDD.md#schwung-modell--balance-entschieden-patrick-2026-12-14--zahlen-und-details-sind-tuningannahmen

## Ziel
Im Flug entsteht Schwung durch Höhenverlust und hält lange; Steigen, Kurven und Bremsen kosten ihn. Bis zum
Grundtempo fliegt sich alles wie bisher. Harte Grenzen deckeln den Vorteil (Schwung-Deckel, Sturz-Höchsttempo,
absolutes Höchsttempo).

## Umfang
- **Schwung-Zustand im `FlightController`:** Tempo-Betrag und Richtung werden getrennt geführt, alles weiter über
  `currentVelocity` und die Ziel/Rate-Logik aus T-104 (keine Sprünge). Überschuss = Tempo − `Move.BaseSpeed` (≥ 0).
  Öffentliche Abfrage `GetExcessSpeed()` (für HUD/Effekte/Kampf später) und Funktion zum Skalieren des Überschusses
  (`ScaleExcess(factor)`, für Haken, Kehre, später Treffer/Kick).
- **Bis Grundtempo unverändert:** Anfahren, Abbremsen, Kurven, Steigen/Sinken verhalten sich exakt wie in T-002/T-104
  (Messwerte aus T-002 bleiben gültig). Anfänger-Komfort ist Abnahmekriterium.
- **Höhe → Tempo:** Bewegt man sich im Flug abwärts, steigt der Tempo-Betrag mit `Momentum.HeightToSpeed × (Abwärtsanteil
  der Flugrichtung)`; auch unter Grundtempo erlaubt. Bis `Momentum.CruiseCap` frei, darüber bis `Momentum.MaxDiveSpeed`
  nur solange das Gefälle anhält.
- **Tempo → Höhe:** Bewegt man sich aufwärts **und** hat Überschuss, sinkt der Überschuss mit derselben Rate. Ohne
  Überschuss steigt man wie bisher mit Grundtempo (Antrieb, kostenlos).
- **Verfall:** Überschuss bis `CruiseCap` sinkt mit `SlowExcessDecay`, darüber ohne Gefälle mit `FastExcessDecay`.
- **Ausgleiten ohne Eingabe (entschieden GDD F29, Freigabe 2026-12-14 – bewusste Änderung gegenüber T-002):**
  Lässt man im Flug alle Bewegungstasten los, behält man Richtung und Schwung und wird langsam langsamer:
  Überschuss über `CruiseCap` weiter mit `FastExcessDecay`, Überschuss bis `CruiseCap` mit `Momentum.IdleExcessDecay`,
  unter Grundtempo mit `Move.CoastDecel` bis 0 → Schweben. Die T-002-Regel „Loslassen < 1 Stud/s in ≤ 0,7 s“ gilt
  damit nicht mehr (auch in T-104 vermerkt). Schnell anhalten geht weiter über Gegenrichtung (S, normale
  Richtungswechsel-Rate wie in T-002) und die Vollbremsung (T-006).
  Höhe ↔ Tempo wirkt beim Ausgleiten weiter (wer abwärts gleitet, bleibt schneller); Leertaste/Strg ohne W/A/S/D
  zählen als Bewegungseingabe nur für die Vertikale.
- **Kurven:** Bei Überschuss dreht die Flugrichtung höchstens mit seitlicher Beschleunigung `MaxLateralAccel`; pro
  Radiant Richtungsänderung schrumpft der Überschuss um den Faktor `exp(−TurnExcessLossPerRad × Winkel)`.
- **Vollbremsung** (T-006) vernichtet den Überschuss vollständig (nur Hinweis; T-006 nutzt die Rate).
- **Absolute Klemme:** Der Betrag des Gesamtvektors (inkl. Impulse, Arena-Rückdruck, vertikaler Anteile) wird nie
  grösser als `Momentum.AbsoluteMaxSpeed` (× Tempo-Multiplikator, sobald T-014 existiert). Einzige Quelle für T-012.
- **Ausklinken** (T-102) übernimmt den Überschuss unverändert; mit gehaltenem W bleibt er erhalten und verfällt
  langsam, ohne Eingabe gleitet man aus (F29).
- Debug-Overlay: zusätzlich Überschuss und aktive Verfallsrate.
- Neue Config-Werte (shared, im PR erwähnen): `FlightConfig.Momentum.*` (siehe Tabelle).
- **Nicht** Teil dieses Tasks: Sturzflug im Segelabstieg (T-103 nutzt diese Logik), Schub/Haken-Regeln (T-004/T-007),
  Treffer/Kick-Verlust (Kampf-Feature, Werte liegen schon in der Config), HUD für Schwung.

## Betroffene Dateien (geplant)
- `src/client/Movement/Momentum.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/shared/Data/FlightConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; Sprung-Zähler aus T-104 bleibt bei allen Tests 0)
- [ ] **Anfänger-Komfort:** Messwerte aus T-002 gelten unverändert (W 60 ±2 in ≤ 0,4 s; Leertaste 45 ±2; Richtungswechsel W→S in 0,7 ±0,1 s) – **ausser** Loslassen (bewusst geändert, F29, siehe nächste Kriterien).
- [ ] **Ausgleiten aus Grundtempo:** waagrecht mit 60, alle Tasten los: Tempo sinkt stetig, < 1 Stud/s nach 3,0 ±0,3 s, Strecke bis zum Stillstand 90 ±15 Studs; danach Schweben (Höhe 3 s ±1 Stud).
- [ ] **Schnell anhalten bleibt möglich:** waagrecht mit 60, W los und sofort S halten: Vorwärtstempo 0 nach 0,35 ±0,1 s (danach fliegt man rückwärts).
- [ ] **Anfänger-Stopp:** mit 60 auf eine Wand zufliegen, 40 Studs davor alles loslassen und S antippen (≥ 0,4 s halten): Spieler berührt die Wand nicht.
- [ ] **Höhe → Tempo:** In 250 Studs Höhe senkrecht nach unten schauen und W halten: Tempo steigt stetig über 60 hinaus und erreicht 100 ±3 (nie mehr), bevor man 120 Studs Höhe verloren hat.
- [ ] **Deckel:** Danach waagrecht weiterfliegen (W): Tempo fällt in 0,6 ±0,15 s auf 85 ±2, danach langsam (85 → 65 in 4 ±0,5 s).
- [ ] **Tempo → Höhe:** Mit 85 waagrecht, dann senkrecht nach oben + W: Tempo sinkt auf 60, nachdem man ≈ 45 ±8 Studs gestiegen ist; danach steigt man mit 60 weiter (kein weiterer Verlust).
- [ ] **Steigen ohne Schwung:** Mit 60 senkrecht nach oben + W: Tempo bleibt 60 ±2.
- [ ] **Kurve:** Mit 85 eine 90°-Kurve (Maus) fliegen: danach Überschuss 25 → 15,5 ±2 (Tempo ≈ 75,5); der Kurvenradius ist grösser als bei 60 (sichtbar weiterer Bogen).
- [ ] **Loslassen mit Schwung:** waagrecht mit 85 alle Tasten loslassen: 85 → 60 in 2,5 ±0,3 s, dann < 1 Stud/s nach insgesamt 5,5 ±0,5 s (Strecke ≈ 270 ±30 Studs); Richtung bleibt gleich.
- [ ] **W wieder drücken beim Ausgleiten:** bei ≈ 70 W drücken: Tempo verfällt ab dann mit 5 Studs/s² (langsamer als beim Ausgleiten), kein Sprung.
- [ ] **Ausklinken mit Schwung:** Aus Flug mit 85 einklappen (T-102) und sofort wieder ausklinken mit W gehalten: Tempo danach ≥ 80 % des Tempos vor dem Einklappen, danach langsamer Verfall.
- [ ] **Absolute Klemme:** Test über die Client-Command-Bar: `SetSpeedOverride(300, 0.5)` → Overlay zeigt höchstens 150.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte (alle Tuning, Begründung im GDD „Schwung-Modell & Balance“)
| Wert | Start | Begründung |
|---|---|---|
| Momentum.HeightToSpeed | 40 Studs/s² | 60 → 100 kostet ≈ 80 Studs Höhe, passt zu 300 Studs Arena-Höhe |
| Momentum.CruiseCap | 85 Studs/s | max. 29 % Zeitgewinn auf 150 Studs |
| Momentum.MaxDiveSpeed | 100 Studs/s | Sturz-Rausch, Profi-Vorteil direkt nach Sturz ≈ 30 % |
| Momentum.SlowExcessDecay | 5 Studs/s² | Schwung hält ≈ 5 s |
| Momentum.FastExcessDecay | 25 Studs/s² | 100 → 85 in 0,6 s ohne Gefälle |
| Momentum.IdleExcessDecay | 10 Studs/s² | Ausgleiten 85 → 60 in 2,5 s; doppelt so schnell wie mit W (W halten lohnt sich) |
| Move.CoastDecel | 20 Studs/s² | Ausgleiten 60 → 0 in 3 s / ≈ 90 Studs; S/Vollbremsung stoppen weiter schnell |
| Momentum.TurnExcessLossPerRad | 0,3 | 90° kostet 38 % des Überschusses |
| Momentum.MaxLateralAccel | 171 Studs/s² | = Grundtempo / AccelTime; Radius bei 85 ≈ 42 Studs |
| Momentum.AbsoluteMaxSpeed | 150 Studs/s | einziger Wert für T-012 |
| Momentum.HitExcessFactor / KickExcessFactor | 0 / 0,5 | für das Kampf-Feature, hier ungenutzt |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
