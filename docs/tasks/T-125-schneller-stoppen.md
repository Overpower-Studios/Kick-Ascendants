# T-125: Schneller stoppen, weniger gleiten (Flug-Tuning)

- **Status:** review
- **Owner:** Patrick
- **Branch:** feature/T-125-schneller-stoppen
- **Abhängig von:** T-106 (Schwung-Modell), T-004 (Schub), T-007 (Haken)
- **GDD-Abschnitt:** docs/design/GDD.md#f29 (Loslassen = Ausgleiten), Wertetabelle Gleitflug/Schwung

## Ziel
Wunsch von Patrick (2026-12-19): Im Flug soll man beim Loslassen schnell stehen und der Schwung kürzer halten
(„weniger gleiten, schneller stoppen“). Der Flug fühlt sich knackiger an, nicht mehr rutschig.

## Umfang
- Nur Werte in `src/shared/Data/FlightConfig.luau` (kein Logik-Umbau); GDD (F29, Modell-Text, Wertetabelle) auf die neuen Werte.
- **Nicht** Teil dieses Tasks: Segelabstieg (`Descent`, Sinkraten, Segeltempo), `Walk` (Boden, `DecelTime` 0,2 s ist schon knackig),
  Vollbremse (`Brake`), Haken-Auslauf (`Dash.EndDecel`), Schub-Werte. Alte Task-Dateien bleiben unverändert.

## Betroffene Dateien
- `src/shared/Data/FlightConfig.luau`
- `docs/design/GDD.md`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Flug auf Grundtempo (60), alle Tasten loslassen: Stillstand/Schweben nach ca. 0,5 s (ca. 15 Studs Auslauf, vorher 3 s/90 Studs).
- [ ] Mit Schwung 85 losgelassen: ca. 0,9 s / ca. 45 Studs bis Schweben (vorher ca. 5,5 s / 270 Studs).
- [ ] Schwung mit gehaltener Eingabe (W) fällt von 85 auf 60 in ca. 1,7 s (vorher 5 s); von 100 auf 85 in ca. 0,3 s.
- [ ] Kein Ruckeln/Sprung-Zähler-Warnung (Debug-Overlay) beim Loslassen, beim Übergang Schwung → Grundtempo → Schweben.
- [ ] Unverändert: Segelabstieg (Sinkrate 12, Tempo 20), Ausklinken Segeln → Flug mit Schwung (Tempo bleibt, 0,8 s Überblendung), Vollbremse (0,25 s), Haken-Auslauf, Schub-Rückkehr auf gemerkten Schwung, Bodengang.
- [ ] Am Arenarand (Randzone) loslassen: man bleibt nicht nach aussen hängen, driftet langsam nach innen (siehe Notiz Rückdruck).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Werte (alt → neu)
In `src/shared/Data/FlightConfig.luau`:
| Wert | Alt | Neu | Wirkung |
|---|---|---|---|
| `Move.CoastDecel` | 20 | 120 Studs/s² | Ausgleiten ohne Eingabe: 60 → 0 in 0,5 s |
| `Momentum.IdleExcessDecay` | 10 | 60 Studs/s² | Schwung-Überschuss ohne Eingabe |
| `Momentum.SlowExcessDecay` | 5 | 15 Studs/s² | Überschuss bis Deckel (85) mit Eingabe |
| `Momentum.FastExcessDecay` | 25 | 50 Studs/s² | Überschuss über Deckel (85) ohne Gefälle |

Rechnung (Auslauf aus Tempo v0, Strecke = v²/2a bzw. Mittel):
- Aus 60 ohne Eingabe: t = 60/120 = 0,5 s, s = 60²/(2·120) = 15 Studs (alt: 3 s, 90 Studs).
- Aus 85 ohne Eingabe: Überschuss 25 / 60 = 0,42 s (≈ 30 Studs, Mittel 72,5), dann 0,5 s / 15 Studs = 0,92 s, ≈ 45 Studs (alt 5,5 s, 270 Studs).
- Aus 100 ohne Eingabe: 15 / 50 = 0,3 s (≈ 27 Studs), dann 0,42 s + 0,5 s: gesamt ≈ 1,2 s, ≈ 73 Studs.
- Mit W gehalten: 25 / 15 = 1,67 s (85 → 60); 15 / 50 = 0,3 s (100 → 85).

## Prüfung der Wirkorte (statisch, `rojo build` ohne Fehler)
- **Asserts (Ende FlightConfig):** `CoastDecel > 0` bleibt wahr; keiner der Asserts verwendet Idle-/Slow-/FastExcessDecay. Kein Bruch.
- **Sprung-Zähler (`Debug.MaxSmoothAcceleration` 600):** grösste neue Rate ist 120 (Coast) bzw. 60/50/15 im Schwung. Auch am Übergang
  Überschuss → Coast (Rate 60 → 120) wächst die Änderung nicht über 120 + Rechenrauschen. Weit unter 600. `Dash.EndDecel` (450) unverändert.
- **Schub (T-004):** Schub-Auslauf läuft über `exitRate` (nicht Schwung-Modus), Verfall pausiert währenddessen. Danach gilt der neue Verfall:
  Schub 115 (MaxDiveSpeed + Bonus) → 100 in 0,3 s statt 0,6 s; gemerkter Schwung darf nie überschritten werden – bleibt erfüllt.
- **Haken (T-007):** Auslauf mit `Dash.EndDecel` 450 (exitRate) – unverändert; danach gilt Coast/Schwung nur mit den neuen Werten.
- **Bremse:** `Brake.TimeToStop` 0,25 s = 240 Studs/s², bleibt doppelt so schnell wie das Ausgleiten (120), also weiter spürbar stärker. `Move.DecelTime`
  (0,6 s, 100 Studs/s²) wirkt nur noch für Zustands-Module/Provider, nicht für das Loslassen.
- **Segeln → Flug (`ExitToFlightTime`):** läuft über Blend (Rate = Abstand / 0,8 s), nicht über `CoastDecel`. Unverändert. Erst nach dem Blend gilt der neue Verfall.
- **Abheb-Sprung (`MovementState` → `BlendFromCurrent(rampTime)`):** Blend-Dauer bleibt rampTime; nur danach wirkt Coast 120 (Schweben kommt eher). T-101-Kriterien nicht berührt.
- **Segelabstieg-Sturz:** `Momentum.DiveSpeed` nutzt `FastExcessDecay` nur für Tempo über `MaxDiveSpeed` (100), also nur nach Schub im Sturz (≤ 115). Dort fällt das Tempo jetzt in 0,3 s statt 0,6 s auf 100. Sinkraten/Segeltempo selbst bleiben unberührt; Folge (nur ein kurzer Spitzenwert) siehe Notiz.
- **Boden:** `Walk.DecelTime` 0,2 s (80 Studs/s²) ist knackig; `Walk.OverspeedDecel` 100 (Abbau nach Landung/Impulsen) und `Dash.EndDecel` 450 bleiben. Keine rutschige Boden-Entsprechung gefunden.

---
## Umsetzung
- Geänderte Dateien: `src/shared/Data/FlightConfig.luau` (vier Werte), `docs/design/GDD.md` (F29, Modell in Kürze, Ausgleiten und Schweben, Wertetabelle; mit Vermerk „geändert auf Wunsch Patrick, 2026-12-19, T-125“).
- Getestet: nur statisch (kein Studio-MCP vorgesehen): Code der Wirkorte gelesen (Momentum, FlightController, Descent, Boost, Dash, BrakeAndTurn, ArenaBounds, MovementState), Rechnungen oben, `rojo build default.project.json` ohne Fehler.
- Ergebnis pro Kriterium: **Playtest-Kriterien nicht geprüft** (kein Studio). Statisch: Asserts, Sprung-Zähler und Übergänge als unkritisch berechnet. Offene Playtest-Prüfung durch Patrick.
- Prüfanleitung (Playtest): Flug starten, auf Grundtempo W halten, loslassen: Stopp nach ca. 0,5 s. Sturz/Schwung auf 85 aufbauen (Numpad 6 Debug-Impuls), loslassen und mit W halten, Zeit vergleichen (Schwung-Log Numpad 5, Mess-Aufzeichnung). Debug-Overlay: Sprung-Zähler bleibt 0. Segelabstieg einklappen/ausklinken, Schub und Haken nach dem Stoppen testen, am Arenarand loslassen.

## Notizen für Planner
- **FastExcessDecay (50) < IdleExcessDecay (60):** Ohne Eingabe über dem Deckel (85–100) verfällt der Überschuss langsamer (50) als darunter (60). Harmlos, aber unlogisch; bei Bedarf Idle über Deckel angleichen (Logikänderung in `Momentum.StepExcess`, nicht Teil dieses Tasks).
- **Arena-Rückdruck (T-011):** `ArenaBounds` kommentiert, das Ausgleiten fresse die Rückdrift. Mit Coast 120 (2 Studs/s pro Frame bei 60 FPS) erreicht eine Ruhe-Drift nach innen `ReturnSpeed` (8) nur noch bei Randtiefe > 1/3 der Zone; weiter aussen ist die Drift klein (a·Anteil·dt, einige Studs/s) und etwas framerate-abhängig. Man bleibt nicht draussen hängen (Auswärts-Tempo wird immer gebremst), aber im Playtest prüfen; ggf. `ReturnSpeed` oder Rückdruck anpassen.
- Onboarding-Hinweis zur Vollbremse (F29) ist durch den schnellen Auslauf weniger dringlich.

## Review
<!-- reviewer -->
