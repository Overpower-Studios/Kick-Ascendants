# T-125: Schneller stoppen, weniger gleiten (Flug-Tuning)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-125-schneller-stoppen
- **Abhängig von:** T-106 (Schwung-Modell), T-004 (Schub), T-007 (Haken)
- **GDD-Abschnitt:** docs/design/GDD.md#f29 (Loslassen = Ausgleiten), Wertetabelle Gleitflug/Schwung

## Ziel
Wunsch von Patrick (2026-12-19): Im Flug soll man beim Loslassen schnell stehen und der Schwung kürzer halten
(„weniger gleiten, schneller stoppen“). Der Flug fühlt sich knackiger an, nicht mehr rutschig.

## Umfang
- Werte in `src/shared/Data/FlightConfig.luau`; ab Runde 2/3 zusätzlich Logik: Ausgleit-Gutschrift im Arena-Rückdruck (`ArenaBounds`, `FlightController`); GDD (F29, Modell-Text, Wertetabelle) auf die neuen Werte.
- **Nicht** Teil dieses Tasks: Segelabstieg (`Descent`, Sinkraten, Segeltempo), `Walk` (Boden, `DecelTime` 0,2 s ist schon knackig),
  Vollbremse (`Brake`), Haken-Auslauf (`Dash.EndDecel`), Schub-Werte. Alte Task-Dateien bleiben unverändert.

## Betroffene Dateien
- `src/shared/Data/FlightConfig.luau`
- `src/client/Movement/ArenaBounds.luau`, `src/client/Movement/FlightController.luau` (Runde 2/3, Arena-Rückdrift beim Ausgleiten)
- `docs/design/GDD.md`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Flug auf Grundtempo (60), alle Tasten loslassen: Stillstand/Schweben nach ca. 0,5 s (ca. 15 Studs Auslauf, vorher 3 s/90 Studs).
- [ ] Mit Schwung 85 losgelassen: ca. 0,9 s / ca. 45 Studs bis Schweben (vorher ca. 5,5 s / 270 Studs).
- [ ] Schwung mit gehaltener Eingabe (W) fällt von 85 auf 60 in ca. 2,5 s (vorher 5 s; Runde 2: SlowExcessDecay 10); von 100 auf 85 in ca. 0,3 s.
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
| `Momentum.SlowExcessDecay` | 5 | 10 Studs/s² (Runde 2, W2; ursprünglich 15) | Überschuss bis Deckel (85) mit Eingabe |
| `Momentum.FastExcessDecay` | 25 | 50 Studs/s² | Überschuss über Deckel (85) ohne Gefälle |

Rechnung (Auslauf aus Tempo v0, Strecke = v²/2a bzw. Mittel):
- Aus 60 ohne Eingabe: t = 60/120 = 0,5 s, s = 60²/(2·120) = 15 Studs (alt: 3 s, 90 Studs).
- Aus 85 ohne Eingabe: Überschuss 25 / 60 = 0,42 s (≈ 30 Studs, Mittel 72,5), dann 0,5 s / 15 Studs = 0,92 s, ≈ 45 Studs (alt 5,5 s, 270 Studs).
- Aus 100 ohne Eingabe: 15 / 50 = 0,3 s (≈ 27 Studs), dann 0,42 s + 0,5 s: gesamt ≈ 1,2 s, ≈ 73 Studs.
- Mit W gehalten: 25 / 10 = 2,5 s (85 → 60; Runde 1 mit 15: 1,67 s); 15 / 50 = 0,3 s (100 → 85).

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


### Umsetzung Runde 2 (Behebung Review Runde 1)
- Geänderte Dateien: `src/client/Movement/ArenaBounds.luau` (`Apply(..., coasting)`, `pushStep` mit Ausgleit-Gutschrift), `src/client/Movement/FlightController.luau` (setzt `coastingForArena = momentumMode and not hasInput`, einziger Aufrufer; Descent ruft `ArenaBounds` nicht direkt auf), `src/shared/Data/FlightConfig.luau` (SlowExcessDecay 10), `docs/design/GDD.md`, diese Task-Datei.
- **K1:** Bei `coasting` gibt `pushStep` `step - sourceInward` zurück (Ausgleit-Verlust als Zusatzraum), weiter begrenzt durch `ReturnSpeed - inwardSpeed`. Ohne Flag unverändert. Simulation (awk `arena125b.awk`, Modus 1): aus Tiefe 35 ohne Eingabe Zone verlassen nach 4,4 s bei 30/60/144 FPS; aus Tiefe 3 nach 0,5 s; max. Frame-Änderung 240/315/315 Studs/s² (< 600 Sprung-Zähler). Nur Rechnung, kein Playtest.
- **W2 (Orchestrator-Entscheidung):** `SlowExcessDecay` 10 statt 15: 85 → 60 in 2,5 s; Profi-Vorteil 85t − 5t² = 150 → 2,0 s gegen 2,5 s = 20 % (Zielband 15–30 %). GDD (Modell-Text, Rechnung Z. 108–113, Z. 99, Wertetabelle) angepasst. F27 vermerkt: „Schwung hält nach 80 Studs Sturz ca. 2,5 s“; **offene Bestätigung durch Patrick** (Abweichung von der F27-Entscheidung „ca. 5 s“).
- **W3:** GDD Z. 99 (0,3 s), 108, 109 (≈ 1,9 s, ca. 25 %), 113, F27 nachgezogen.
- **K4:** FastExcessDecay bleibt 50 (Begründung siehe Notiz). **K5:** In Task und GDD (Ausgleiten und Schweben) dokumentiert: Nur Leertaste/Strg gehalten verliert die waagrechte Fahrt jetzt in 0,5 s (aus 85 in ca. 0,7 s) statt 3–4 s; Playtest-Prüfung offen. **K6:** Arena-Notiz aktualisiert.
- Getestet: statisch, `rojo build default.project.json` ohne Fehler; Playtest nicht durchgeführt (kein Studio-MCP). Akzeptanzkriterien Playtest weiter offen.

### Umsetzung Runde 3 (Behebung Review Runde 2)
- Geänderte Dateien: `src/client/Movement/ArenaBounds.luau` (`Apply(..., coastCredit: number)`, `pushStep`, Kommentare), `src/client/Movement/FlightController.luau` (berechnet `coastCredit`), diese Task-Datei.
- **R2-W1:** `pushStep` schreibt nur `min(max(-sourceInward, 0), coastCredit)` gut. FlightController übergibt den tatsächlich in diesem Frame angewandten waagrechten Tempoverlust (`|v_xz|` vorher minus nachher, Schwung-Modus, ohne waagrechte Eingabe) und 0 bei `pendingInstant` (ApplyImpulse, Debug-Impuls, Debug-Sprung, Kehre), Override, Provider, Auslauf, W/A/S/D. Rechnung: Impuls 100 nach aussen in Tiefe 20 ohne Eingabe: Schritt 3 (bei 60 FPS), Gutschrift 0, also +3 einwärts; danach begrenzt der Ausflug-Deckel (Grenze bei Tiefe 20 ca. 103,9) greift bei 97 nicht; die Auswärtsfahrt baut sich über den Verfall und den Rückdruck ab, wie in T-011 (Korrektur R3-K3, die Angabe 73,5/180 war falsch). Ausgleiten aus Tiefe 35: Simulation (`arena125b.awk`, Modus 1; der Verlust dort ist genau der Verfall, Ergebnis daher gleich) Zone verlassen nach 4,4 s bei 30/60/144 FPS, Tiefe 3 nach 0,5 s, max. 240/315/315 Studs/s².
- **R2-K2:** Behoben: Die waagrechte Gutschrift gilt auch bei Leertaste/Strg allein (nur der waagrechte Anteil; die Vertikale wird nie gutgeschrieben, in der oberen Randzone hebt der Rückdruck die Eingabe also nicht auf). Rechnerisch geprüft, nicht im Playtest.
- **R2-K3:** Kommentare in `ArenaBounds.luau` (Kopf, `pushStep`, Apply) auf `coastCredit` angepasst. **R2-K4:** „Umfang“ und „Betroffene Dateien“ oben angepasst.
- Getestet: statisch, `rojo build default.project.json` ohne Fehler; kein Playtest (kein Studio-MCP). Playtest-Kriterien weiter offen. PR-Text: Movement + `src/shared` erwähnen.

### Umsetzung Runde 4 (Behebung Review Runde 3)
- Geänderte Dateien: `src/client/Movement/FlightController.luau` (`coastLoss: Vector3` statt `coastCredit`), `src/client/Movement/ArenaBounds.luau` (`Apply(..., coastLoss: Vector3)`, Gutschrift = `max(coastLoss:Dot(Einwärtsrichtung), 0)`, Kommentare), diese Task-Datei.
- **R3-W1:** Ohne jede Eingabe (`not hasInput`) wird der ganze Verlust-Vektor `velocity - currentVelocity` übergeben (auch Y), so wirkt die Gutschrift in der oberen Randzone wieder (wie Runde 2). Bei Leertaste/Strg allein nur der waagrechte Anteil (Y = 0).
- **R3-K1/R3-K2:** Statt eines Betrags geht der Verlust-Vektor an `ArenaBounds`; dort zählt nur sein Anteil entlang der Rückdruckrichtung, nie negativ. Leertaste oben: Y = 0, also keine Gutschrift gegen die Steig-Eingabe (Verhalten wie T-011, solange die Rückdruckrichtung rein senkrecht ist; in der Ecke Seite/oben zählt nur der seitliche Anteil). Eine reine Richtungsänderung (Betrag gleich, Richtung dreht) liefert entlang der Einwärtsrichtung höchstens den Anteil des Differenzvektors; weiterhin durch `min(Auswärtsänderung, …)` und `ReturnSpeed` gedeckelt. Restfrage: Differenzvektor einer Drehung kann einen kleinen positiven Anteil entlang der Rückdruckrichtung haben; nur bei Leertaste/Strg-Blend, Deckel wie bisher 8 Studs/s Einwärtsdrift. Playtest offen.
- **R3-K3:** Zahl in „Umsetzung Runde 3“ korrigiert (Ausflug-Deckel bei Tiefe 20 ca. 103,9, greift bei 97 nicht).
- Nachrechnung (awk `r3.awk`, `arena125b.awk`; ohne Eingabe ist der Projektionsfall gleich der 1D-Voll-Gutschrift): aus Tiefe 35 Zone verlassen nach 4,4 s bei 30/60/144 FPS (seitlich und oben identisch, weil die Gutschrift jetzt voll ist); aus Tiefe 3 nach 0,5 s. Impuls 100 nach aussen in Tiefe 20 (Impuls-Frame ohne Gutschrift): max. Tiefe 38,0/38,4/38,7 (< 40), Zone verlassen nach 5,1–5,2 s. Max. Frame-Änderung 240/315/315 (Impuls 342–348) Studs/s², < 600. Steigen mit Leertaste in der oberen Zone: Gutschrift 0 (Y = 0), unverändert gegenüber T-011. Die awk-Simulation ist 1D, die Vektor-Projektion selbst ist nur gelesen/gerechnet, nicht simuliert.
- Getestet: statisch, `rojo build default.project.json` ohne Fehler; kein Playtest (kein Studio-MCP). Playtest-Kriterien weiter offen.

## Notizen für Planner
- **FastExcessDecay (50) < IdleExcessDecay (60):** Ohne Eingabe über dem Deckel (85–100) verfällt der Überschuss langsamer (50) als darunter (60). Harmlos, aber unlogisch; bei Bedarf Idle über Deckel angleichen (Logikänderung in `Momentum.StepExcess`, nicht Teil dieses Tasks). **Runde 2 (K4):** bleibt 50. Review-Rechnung: Netto-Gewinn mit Eingabe im Gefälle über 85 erst ab 33,7° (50) statt 39,5° (70); höher würde den Sturz über 85 praktisch abschaffen, die Umkehrung kostet ohne Eingabe nur ca. 0,05 s.
- **Arena-Rückdruck (T-011), aktualisiert Runde 2 (K1, K6):** Mit Coast 120 allein starb die Rückdrift in der Randzone (man verliess die Zone nie, Review K1). Behoben: `ArenaBounds.Apply` bekommt `coastLoss` (Runde 4: Verlust-Vektor des Frames, nur sein Anteil entlang der Einwärtsrichtung zählt; Nullvektor bei Impuls-Frames); dieser zählt als Zusatzraum für den Rückdruck (weiter durch `ReturnSpeed` begrenzt). Ohne Flag unverändert.
- Onboarding-Hinweis zur Vollbremse (F29) ist durch den schnellen Auslauf weniger dringlich.

## Review (2026-12-19, Runde 1)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft statisch (kein Studio-MCP): `git diff origin/main...HEAD` (FlightConfig 4 Werte, GDD, Task), Wirkorte
Momentum (`StepExcess`, `DiveSpeed`), FlightController (Schwung-Modus, Rampe, Nur-Leertaste/Strg-Zweig, Blend, exitRate,
Bremse), ArenaBounds, Boost, MovementState (Abheb-Blend), FlightValidator. `rojo build` ohne Fehler. Arena-Rückdrift per
awk-Simulation (dt 1/30, 1/60, 1/144; Skript `arena125.awk` im Scratchpad des Reviewers).

### Akzeptanzkriterien
| # | Kriterium | Ergebnis |
|---|---|---|
| 1 | Aus 60 loslassen: 0,5 s / 15 Studs | Rechnerisch erfüllt (60/120, 60²/240). Playtest offen. |
| 2 | Aus 85 loslassen: ≈ 0,9 s / ≈ 45 Studs | Rechnerisch erfüllt (0,42 s mit 60, dann 0,5 s mit 120). Playtest offen. |
| 3 | Mit W: 85 → 60 in ≈ 1,7 s, 100 → 85 in ≈ 0,3 s | Rechnerisch erfüllt. Nebenwirkung auf Balance siehe W2. |
| 4 | Kein Sprung-Zähler-Ausschlag | Rechnerisch erfüllt: grösste neue Rate 120 (Coast), Übergang Überschuss 60 → Rampe 120, Nur-Leertaste-Zweig vektoriell ≈ √(120² + 171²) ≈ 209; alles < 600. |
| 5 | Unverändert: Segelabstieg, Ausklinken-Blend, Vollbremse, Haken-Auslauf, Schub-Rückkehr, Boden | Erfüllt (Code): Descent läuft als Provider (kein Coast), `DiveSpeed` nutzt `FastExcessDecay` nur > 100; Blend-/exitRate-Raten haben Vorrang vor Coast; Bremse 240 > Coast 120; Boost-Auslauf über exitRate + Hold; Walk unberührt. |
| 6 | Arenarand loslassen: nicht hängen, driftet nach innen | **Nicht erfüllt** (siehe K1). Man wird aus dem äusseren Drittel herausgedrückt, bleibt dann aber dauerhaft in der Randzone stehen. Regression von T-011 Kriterium 7. |
| 7 | Keine Errors/Warnings | Nicht prüfbar (kein Playtest); Asserts bleiben wahr (`CoastDecel > 0`; ArenaBounds-Assert verwendet keine geänderten Werte). |

Zusatzfragen des Orchestrators:
- **Sprung-Zähler, Asserts, FlightValidator (T-012):** unberührt. FlightValidator und CrystalField nutzen nur
  `Momentum.AbsoluteMaxSpeed` (unverändert); `Debug.MaxSmoothAcceleration` 600 wird nirgends erreicht.
- **FastExcessDecay ≥ IdleExcessDecay (z. B. 70)?** **Nicht empfohlen.** `FastExcessDecay` wirkt nicht nur ohne Eingabe,
  sondern mit Eingabe im Gefälle zwischen 85 und 100 als `Fast · (1 − down)` gegen den Höhengewinn `40 · down`.
  Netto-Gewinn > 0 erst ab: alt (25) 22,6°, neu (50) 33,7°, mit 70 39,5°. Bei 40° Neigung bräuchte man mit 70 von 85 auf
  100 ≈ 21 s (Netto +0,7 Studs/s²), mit 50 ≈ 1,9 s. 70 würde den Sturz über 85 im normalen Flug praktisch abschaffen
  (senkrecht nach unten bleibt erreichbar). Die Umkehrung 50 < 60 kostet ohne Eingabe nur ≈ 0,05 s auf 15 Studs/s
  Überschuss – vernachlässigbar. Schub über 100 (T-004-Hold) und Segelabstieg-Sturz (`DiveSpeed`) brechen mit keinem
  der Werte. Siehe K4.

### Mängel
**wichtig**
- **K1 – `src/client/Movement/ArenaBounds.luau:76-81` (+ FlightController:368-375) – Rückdrift in der Randzone stirbt
  (Regression T-011 Kriterium 7: „treibt zurück, bis er die Zone verlassen hat“).** Ohne Eingabe nimmt das Ausgleiten
  pro Frame `CoastDecel · dt` von der Einwärtsdrift, der Rückdruck gibt `360 · Anteil · dt` zurück. Netto positiv nur bei
  Anteil > 120/360 = 1/3, also Tiefe > 13,3 Studs (vorher > 2,2 Studs). Darunter oszilliert die Drift pro Frame um
  `360 · Anteil · dt` und ist damit **framerate-abhängig**. Simulation (Start Tiefe 35, loslassen):
  alt (Coast 20) verlässt die Zone bei allen Frameraten nach 4,4 s (Restschwung trägt ≈ 0,5 Studs hinaus);
  neu (Coast 120) **verlässt die Zone nie**: nach 10 s Tiefe 1,3 (30 FPS) / 3,8 (60 FPS) / 7,0 (144 FPS), nach 30 s
  bei 144 FPS noch 2,0. Man hängt also nicht „aussen“, aber dauerhaft in der Randzone (exponentielles Kriechen, τ ≈ 6,7 s
  bei 60 FPS, ≈ 16 s bei 144 FPS). Der Assert `ReturnSpeed >= MIN_RETURN_SPEED` (6) schützt davor nicht mehr; seine
  Herleitung (Kommentar Z. 25-26) galt für Coast 20.
  **Vorschlag (Logik, Patricks Bereich, Task-Umfang erweitern):** Den Verlust, den das Ausgleiten **ohne Eingabe** in
  diesem Frame an der Einwärtskomponente verursacht, beim Rückdruck wieder gutschreiben (nur bis `ReturnSpeed`).
  Z. B. `ArenaBounds.Apply(..., dt, coasting: boolean)`; FlightController übergibt `coasting = momentumMode and not
  hasInput` (bzw. auch im Nur-Leertaste/Strg-Zweig für die Waagrechte). In `pushStep`: wenn `coasting`, dann
  `shortened = step - sourceInward` statt `step - max(sourceInward, 0)` (negatives sourceInward = Coast-Verlust zählt als
  Zusatzraum), weiter begrenzt durch `ReturnSpeed - inwardSpeed`. Simuliert: verlässt die Zone aus Tiefe 35 nach 4,4 s,
  aus Tiefe 3 nach 0,5 s, bei 30/60/144 FPS gleich, Frame-Änderung ≤ 315 Studs/s² (< 600). **Nicht** ohne
  `coasting`-Flag: sonst hebt der Rückdruck eine Auswärts-Eingabe (W nach aussen) bis `ReturnSpeed` auf.
  Assert ergänzen, dass die Rückdrift das Ausgleiten nicht mehr braucht (bzw. Kommentar zu MIN_RETURN_SPEED anpassen).
  Alternative ohne Logik gibt es nicht sinnvoll (`PushbackAcceleration` müsste für die alte 2,2-Studs-Grenze ≈ 2200 sein).
- **W2 – `src/shared/Data/FlightConfig.luau:247` `SlowExcessDecay` 5 → 15 verletzt das GDD-Balanceziel und eine
  Patrick-Entscheidung, ohne dass es dokumentiert ist.** Das ist kein „Gleiten“ (W gehalten), sondern das Kern-Schwung-Modell:
  - Profi-Rechnung (GDD Z. 106-112, Ziel 15–30 %): 85t − 7,5t² = 150 → 2,19 s → **12,5 %** Zeitgewinn, unter dem Ziel
    (vorher 25 %).
  - Mindest-Sinkwinkel, ab dem man mit W Schwung aufbaut: unter dem Deckel 7,2° → **22,0°** (40·sin > 15), zwischen 85 und
    100 22,6° → **33,7°**. Bei 40° Neigung dauert 60 → 85 nun ≈ 2,3 s statt 1,2 s. „Sturz macht schnell“ wird deutlich zäher.
  - F27 (Patrick, „80 Studs Sturz → ca. 5 s mit 85 → 60“) gilt nicht mehr (jetzt ≈ 1,7 s).
  Vorschlag: Patrick explizit fragen. Wenn „schneller stoppen“ nur das Loslassen meint: `SlowExcessDecay` bei **10**
  lassen (85t − 5t² = 150 → 2,0 s, 20 % im Zielband; 85 → 60 in 2,5 s) oder bei 5. Wenn 15 gewollt ist: Balance-Ziel,
  F27 und T-106-Folgewerte im GDD bewusst neu entscheiden lassen und dokumentieren.
- **W3 – `docs/design/GDD.md:99, 108-112, 1547` – veraltete Stellen nicht nachgezogen.** Z. 99 „fällt … in ≈ 0,6 s auf 85“
  (jetzt 0,3 s); Z. 108 „Verfall 5 Studs/s² … 25 %“; Z. 109 „100 → 85 in 0,6 s … 30 %“; Z. 112 „nach ≈ 5 s verbraucht“;
  Z. 1547 (F27) „ca. 5 s lang mit 85 → 60“. Mit „geändert auf Wunsch Patrick, T-125“ aktualisieren (abhängig von W2).

**klein**
- **K4 – `FlightConfig.luau:248` FastExcessDecay 50 < IdleExcessDecay 60:** belassen (siehe Zusatzfrage oben). Falls die
  Umkehrung stört, höchstens auf 60 angleichen (Schwelle 36,9°, bei 40° 85 → 100 in ≈ 3,5 s), **nicht** 70. Planner-Notiz
  im Task entsprechend korrigieren (keine Logikänderung nötig).
- **K5 – `FlightController.luau:353-364` Nur-Leertaste/Strg-Zweig nutzt `CoastDecel` waagrecht:** Wer im Flug nur
  Leertaste/Strg hält, verliert die Waagrecht-Fahrt jetzt in 0,5 s (aus 85 in 0,7 s) statt in 3–4 s. Folgerichtig zum
  Wunsch, aber weder in „Prüfung der Wirkorte“ noch im GDD erwähnt. In Task und GDD (F29/Steigen) ergänzen, im Playtest
  prüfen lassen.
- **K6 – Task „Notizen für Planner“, Arena-Punkt:** Aussage „man bleibt nicht draussen hängen“ ist unvollständig: man
  verlässt die Zone nicht mehr (K1). Nach Behebung von K1 anpassen.

Ohne Befund: `--!strict`/APIs (keine Codeänderung ausser Daten), keine Magic Numbers, Remotes/Sicherheit unberührt
(Server-Plausibilität nur über `AbsoluteMaxSpeed`), Ownership (nur `src/shared/Data`, im PR erwähnen), keine IP-Inhalte,
Scope (nur Werte + GDD) eingehalten.

## Review (2026-12-19, Runde 2)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft statisch (kein Studio-MCP): `git diff 3fbf98c..HEAD` und `git diff origin/main...HEAD`, FlightController `step()`
(alle Zweige vor `ArenaBounds.Apply`, `pendingInstant`, `TurnVelocity`), ArenaBounds, Momentum `StepExcess`, Boost/Dash
(`SetSpeedOverride`). `rojo build` ohne Fehler. Simulation des Implementers (`arena125b.awk`) nachgerechnet: reproduziert
(Tiefe 35 → Zone verlassen nach 4,4 s, Tiefe 3 → 0,5 s, bei 30/60/144 FPS; max. 315 Studs/s²).

### Runde-1-Punkte
| Punkt | Ergebnis |
|---|---|
| K1 Rückdrift | Für den gemeinten Fall behoben (Loslassen in der Randzone, rechnerisch). Gutschrift aber zu breit, siehe R2-W1. |
| W2 SlowExcessDecay | Behoben (10; 85t − 5t² = 150 → 2,0 s, 20 %). Bestätigung durch Patrick (F27) offen, korrekt vermerkt. |
| W3 GDD | Behoben (Z. 66–67, 99, 108–113, Tabelle, F27, F29). |
| K4 | Erledigt (bleibt 50, Notiz korrigiert). |
| K5 | Dokumentiert (Task + GDD „Ausgleiten und Schweben“). Arena-Folge siehe R2-K2. |
| K6 | Erledigt. |

### Prüfung K1 im Detail
- **Nach aussen schieben:** nein. `pushStep` ist ≥ 0 und wirkt nur entlang der Einwärtsrichtung.
- **Über ReturnSpeed:** nein. `min(..., ReturnSpeed − inwardSpeed)` begrenzt die Einwärtskomponente auf 8; der Schwung-Deckel
  (`max(|v|, BaseSpeed)`) verhindert Tempo-Gewinn.
- **Schub/Haken/Override:** sauber getrennt. Override-Zweig setzt `coastingForArena` nicht (bleibt false); Schub-Auslauf und
  Haken-Auslauf laufen über `exitRate` → `momentumMode` false; Vollbremse setzt `providerActive`; Segelabstieg/Boden sind
  Provider. Override-Ende-Frame: `exitRate` wird vor der Prüfung gesetzt → false.
- **Auswärtsflug beim Loslassen:** Verfall verringert die Auswärtskomponente → `sourceInward > 0` → gleiche Rechnung wie
  ohne Flag. Kein Doppelzählen.
- **Schwung ohne Eingabe:** `StepExcess` ohne Eingabe hat weder Höhengewinn noch Kurve; nur der Idle-Verfall (60) wird gutgeschrieben – gewollt.
- **Bedingung `momentumMode and not hasInput`:** für „alle Tasten los“ richtig. Nur Leertaste/Strg ist Eingabe (`target ≠ 0`) und
  bekommt keine Gutschrift. Das ist richtig für die Vertikale (sonst höbe der Rückdruck oben Leertaste auf), lässt aber die
  waagrechte Rückdrift dort sterben (R2-K2).

### Akzeptanzkriterien
| # | Kriterium | Ergebnis |
|---|---|---|
| 1 | Aus 60 loslassen: 0,5 s / 15 Studs | Rechnerisch erfüllt. Playtest offen. |
| 2 | Aus 85 loslassen: ≈ 0,9 s / ≈ 45 Studs | Rechnerisch erfüllt. Playtest offen. |
| 3 | Mit W 85 → 60 in ≈ 2,5 s, 100 → 85 in ≈ 0,3 s | Rechnerisch erfüllt (25/10, 15/50). |
| 4 | Kein Sprung-Zähler-Ausschlag | Rechnerisch erfüllt (Gutschrift-Frames ≤ √(120² + 360²) ≈ 380 < 600; Impuls-Frames sind ohnehin ausgenommen). |
| 5 | Unverändert: Segelabstieg, Ausklinken, Vollbremse, Haken-Auslauf, Schub-Rückkehr, Boden | Erfüllt (Code, siehe oben). |
| 6 | Arenarand loslassen: driftet nach innen | Rechnerisch erfüllt (Simulation nachgeprüft). Playtest offen. |
| 7 | Keine Errors/Warnings | Nicht prüfbar (kein Playtest); Signatur `Apply` hat genau einen Aufrufer, mit 5 Argumenten aufgerufen. |

### Mängel
**wichtig**
- **R2-W1 – `src/client/Movement/ArenaBounds.luau:81` + `FlightController.luau:351` – Gutschrift gilt nicht nur dem
  Ausgleit-Verlust, sondern jeder negativen Einwärtsänderung des Frames.** `sourceInward = (velocity − previous)·n`; `previous`
  ist der Wert **vor** `pendingInstant` (Z. 224 vs. 233–238). In Frames mit sofortiger Änderung (`ApplyImpulse`, Debug-Impuls
  Numpad 6, Debug-Sprung, Kehre `TurnVelocity`) wird die Auswärtsänderung bei `coasting` voll zurückgegeben, gedeckelt nur durch
  `ReturnSpeed − inwardSpeed`, das bei Auswärtsflug gross ist. Beispiel: Tiefe 20, ohne Eingabe, Impuls 100 Studs/s nach aussen:
  `pushStep = min(3 + 100, 8 + 100) = 103` → Ergebnis +3 einwärts, der Impuls ist im selben Frame weg. Ohne Flag (Stand T-011)
  bleibt er (Ausflug-Deckel 104) und wird mit 180 Studs/s² abgebremst. Bei der Kehre (R) ohne Eingabe in der Randzone wird die
  Drehung nach aussen Frame für Frame aufgehoben. Für künftigen Kampf-Rückstoss (über `ApplyImpulse`) würde ein ausgleitender
  Gegner am Rand keinen Rückstoss nach aussen bekommen. Damit ist die T-011-Regel „Impuls-Frames werden nur begrenzt“ stillschweigend geändert.
  **Vorschlag:** Gutschrift auf den Verfall dieses Frames begrenzen und Impuls-Frames ausnehmen, z. B.
  `Apply(..., coastCredit: number)` (Studs/s, 0 = keine Gutschrift) und in `pushStep`
  `shortened = max(0, step − max(sourceInward, 0) + min(max(−sourceInward, 0), coastCredit))`. FlightController übergibt
  `coastCredit = if momentumMode and not hasInput and pending == nil then <angewandte Rate> * dt else 0` (Rampenzweig: `rate`
  inkl. Blend, Schwungzweig: `IdleExcessDecay` bzw. `FastExcessDecay` über dem Deckel). Simulation bleibt dabei gleich (dort ist
  die Änderung genau der Verfall).

**klein**
- **R2-K2 – `FlightController.luau:356-366` – nur Leertaste/Strg in der seitlichen Randzone:** waagrecht `CoastDecel` 120 gegen
  Rückdruck 360 · Anteil → Netto nur für Tiefe > 13,3 Studs; man bleibt beim Halten von Leertaste/Strg in der Zone stehen
  (vorher Grenze 2,2 Studs). Nicht durch ein Kriterium gefordert (T-011 K7 = loslassen). Vorschlag: im selben Zweig nur die
  waagrechte Coast-Gutschrift (Projektion des waagrechten Verlusts) übergeben, nie die vertikale; sonst als bekannte Folge in
  Task/GDD vermerken und im Playtest beobachten.
- **R2-K3 – `ArenaBounds.luau:7-9, 76-77, 97-99`** – Kopf- und Funktionskommentare nennen weiter „Summe ≤ max(Quelle, A·dt)“;
  mit Gutschrift gilt das bei `coasting` nicht mehr. Kommentar anpassen.
- **R2-K4 – Task „Umfang“ / „Betroffene Dateien“** sagen weiter „Nur Werte … (kein Logik-Umbau)“ und listen zwei Dateien;
  seit Runde 2 Logik in `ArenaBounds.luau` und `FlightController.luau`. Abschnitte nachziehen (PR-Text: Movement + `src/shared`).

Ohne Befund: `--!strict`, keine deprecated APIs, keine Magic Numbers (nur Config-Werte), Remotes/Server unberührt
(FlightValidator nur `AbsoluteMaxSpeed`), Ownership (Movement = Patrick, Task-Owner Patrick; `src/shared` im PR erwähnen),
keine IP-Inhalte, keine neuen Connections.

## Review (2026-12-19, Runde 3)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft statisch (kein Studio-MCP): `git diff ba4333c..HEAD` und `git diff origin/main...HEAD`, FlightController `step()` (alle
Zweige zwischen `pendingInstant` und `ArenaBounds.Apply`), ArenaBounds `pushStep`/`Apply`. `rojo build` ohne Fehler.
Eigene 1D-Simulation (Reviewer-Scratchpad `r3.awk`, Verfall 120/60/50 je nach Tempo, dt 1/30, 1/60, 1/144).

### Runde-2-Punkte
| Punkt | Ergebnis |
|---|---|
| R2-W1 Gutschrift zu breit | Behoben. `pending == nil` schliesst ApplyImpulse, Debug-Impuls/-Sprung und Kehre aus; Override, Provider, Bremse, Auslauf (`exitRate`) und W/A/S/D liefern 0; `pushStep` schreibt höchstens `min(Auswärtsänderung, coastCredit)` gut. |
| R2-K2 Nur Leertaste/Strg, Seite | Behoben (waagrechter Verlust wird gutgeschrieben). Nebenwirkung oben siehe R3-K1. |
| R2-K3 Kommentare | Behoben (Kopf, `pushStep`, Apply). |
| R2-K4 Task-Umfang | Behoben. |

### Zusatzfragen
- **Kann `coastCredit` positiv sein ohne echten Verlust?** Kollision: nein, `coastCredit` rechnet mit dem Soll-Tempo
  (`currentVelocity`), nicht mit der Physik. Kurve (`TurnExcessLoss`, `MaxLateralAccel`): ohne waagrechte Eingabe nur über
  zwei Wege: (a) `StepExcess` bei Leertaste/Strg allein mit **scharfem Blend** (`blendArmed`, z. B. nach Abheb-Sprung oder
  Segeln → Flug) und Überschuss, (b) Rampenzweig bei Leertaste/Strg + scharfem Blend (`moveToward` auf das senkrechte Ziel).
  In beiden dreht die Richtung nach oben, `|v_xz|` sinkt, auch wenn der Betrag gleich bleibt → Gutschrift für eine reine
  Richtungsänderung. Folge klein: der Rückdruck bleibt durch `ReturnSpeed − inwardSpeed` auf 8 Studs/s Einwärtsdrift
  gedeckelt, kein Hinausschieben, kein Tempo-Gewinn (Schwung-Deckel). Siehe R3-K2.
- **Gutschrift bei Leertaste/Strg nur waagrecht?** Nur der *Betrag* stammt aus der Waagrechten; angewandt wird er entlang der
  Gesamt-Rückdruckrichtung, also in der oberen Randzone auch senkrecht. Siehe R3-K1.
- **Impuls 100 nach aussen, Tiefe 20 (60 FPS):** Impuls-Frame `pending ≠ nil` → Gutschrift 0, Schritt 3 → 97 nach aussen,
  Ausflug-Deckel greift nicht (`outwardLimit(20)` = √(360·1200/40) ≈ 103,9; die Angabe „73,5“ im Umsetzungsbericht stimmt
  nicht, ist aber folgenlos). Danach `sourceInward > 0` (Verfall verringert die Auswärtsfahrt) → Gutschrift 0, wie T-011.
  Simulation: max. Tiefe 38,0 / 38,4 / 38,7 (< 40, Grenze nicht erreicht), danach Rückdrift, Zone verlassen nach 5,1–5,2 s.
- **Ausgleiten aus Tiefe 35, Seite:** verlässt die Zone nach 4,4 s bei 30/60/144 FPS; max. Frame-Änderung 240/315/315.
- **Sprung-Zähler:** grösste Nicht-Impuls-Änderung 315–348 Studs/s² (Simulation inkl. Impuls-Nachlauf), Netto entlang der
  Rückdruckrichtung ≤ A·dt, da `pushStep − Gutschrift ≤ step`. < 600.

### Akzeptanzkriterien
| # | Kriterium | Ergebnis |
|---|---|---|
| 1 | Aus 60 loslassen: 0,5 s / 15 Studs | Rechnerisch erfüllt. Playtest offen. |
| 2 | Aus 85 loslassen: ≈ 0,9 s / ≈ 45 Studs | Rechnerisch erfüllt. Playtest offen. |
| 3 | Mit W 85 → 60 in ≈ 2,5 s, 100 → 85 in ≈ 0,3 s | Rechnerisch erfüllt. |
| 4 | Kein Sprung-Zähler-Ausschlag | Rechnerisch erfüllt (s. o.). |
| 5 | Unverändert: Segelabstieg, Ausklinken, Vollbremse, Haken-Auslauf, Schub-Rückkehr, Boden | Erfüllt (Code; Gutschrift nur im Schwung-Modus). |
| 6 | Arenarand loslassen: driftet nach innen | **Seitlich erfüllt, oben nicht erfüllt** (R3-W1, Regression gegenüber Runde 2). |
| 7 | Keine Errors/Warnings | Nicht prüfbar (kein Playtest); einziger Aufrufer von `Apply` passt zur Signatur, `rojo build` ok. |

### Mängel
**wichtig**
- **R3-W1 – `src/client/Movement/FlightController.luau:406-411` – obere Randzone: Rückdrift stirbt wieder (Regression zu
  Runde 2, T-011 Kriterium 7 / T-125 Kriterium 6).** `coastCredit` ist jetzt immer nur `|v_xz|` vorher − nachher, auch ohne
  jede Eingabe. In der oberen Randzone wirkt der Rückdruck senkrecht; die Einwärts-(Abwärts-)Drift verliert durch
  `CoastDecel` 120 pro Frame `120·dt`, die waagrechte Fahrt ist nach ≤ 0,5–0,9 s weg → Gutschrift 0 → gleicher Zustand wie
  Review Runde 1 K1. Simulation (Tiefe 35, ohne Gutschrift): Zone **nie** verlassen, nach 10 s Tiefe 1,3 (30 FPS) / 3,8 (60) /
  7,0 (144), framerate-abhängig; aus Tiefe 3 ebenfalls nie (0,2 / 0,7 / 1,6 nach 10 s). In Runde 2 (`coasting` für den
  ganzen Vektor) war das gelöst. Der Kommentar „nie die Vertikale“ war nur für Leertaste/Strg verlangt (R2-K2), nicht für
  „alle Tasten los“.
  **Vorschlag:** ohne Eingabe den ganzen Verlust gutschreiben, nur bei Leertaste/Strg allein den waagrechten:
  ```lua
  if momentumMode and not planarInput and pending == nil then
      if hasInput then -- nur Leertaste/Strg: nur waagrecht
          coastCredit = math.max(flatBefore - flatAfter, 0)
      else
          coastCredit = math.max(velocity.Magnitude - current.currentVelocity.Magnitude, 0)
      end
  end
  ```
  Mit voller Gutschrift (= Simulation Modus 1) verlässt man auch oben die Zone nach 4,4 s bei allen Frameraten.

**klein**
- **R3-K1 – `ArenaBounds.luau:85-86` + `FlightController.luau:406-411` – waagrechte Gutschrift wird oben senkrecht angewandt.**
  Leertaste in der oberen Randzone mit Restfahrt waagrecht: `sourceInward = −Δv_y < 0`, Gutschrift `min(Δv_y, 120·dt)` → der
  Rückdruck nimmt bis zu 120 Studs/s² der Steig-Eingabe (171) zusätzlich weg, solange noch waagrechte Fahrt da ist (≤ 0,7 s).
  Nur restriktiv (kein Entkommen), widerspricht aber dem Task-Text „in der oberen Randzone hebt der Rückdruck die Eingabe
  nicht auf“. Vorschlag: statt eines Betrags den Verlust-Vektor übergeben (`coastLoss = vorher − nachher`, bei Leertaste/Strg
  mit Y = 0) und in `pushStep` `credit = min(max(−sourceInward, 0), max(coastLoss:Dot(direction), 0))` rechnen; das löst
  zugleich R3-K2 (Richtungsänderung liefert entlang der Rückdruckrichtung keinen Verlust). Alternativ in Task/Kommentar
  korrekt beschreiben.
- **R3-K2 – `FlightController.luau:406-411` – Gutschrift für reine Richtungsänderung** bei Leertaste/Strg + scharfem Blend
  (s. o.). Durch `ReturnSpeed` gedeckelt; mit dem Vektor-Vorschlag aus R3-K1 erledigt.
- **R3-K3 – Task „Umsetzung Runde 3“, R2-W1-Rechnung:** „Ausflug-Deckel auf 73,5 … 180 Studs/s²“ stimmt nicht (Grenze ≈ 103,9,
  greift bei 97 nicht; Abbau mit max(Verfall, 360·Anteil)). Korrigieren.

Ohne Befund: `--!strict`, keine deprecated APIs, keine Magic Numbers, keine neuen Connections, Remotes/Server unberührt
(FlightValidator nur `AbsoluteMaxSpeed`), Ownership (Movement = Patrick; `src/shared/Data` im PR erwähnen), keine IP-Inhalte,
Scope: Logik nur für die Arena-Rückdrift, im Task dokumentiert.

## Review (2026-12-19, Runde 4)
Urteil: FREIGEGEBEN

Geprüft statisch (kein Studio-MCP): `git diff 45b7681..HEAD`, `git diff origin/main...HEAD`, FlightController `step()` (alle
Zweige zwischen `pendingInstant` und `ArenaBounds.Apply`, alle Setzer von `pendingInstant`), `Momentum.StepExcess`, ArenaBounds
`pushStep`/`Apply`. `rojo build` ohne Fehler. Neue 3D-Simulation (Reviewer-Scratchpad `r4_2d.awk`: Radial, Tangential, Höhe;
Seite, oben, Ecke; Ausgleiten, Leertaste, Impuls; 30/60/144 FPS; Vergleich ohne Gutschrift `r4_nocred.awk`).

### Runde-3-Punkte
| Punkt | Ergebnis |
|---|---|
| R3-W1 obere Randzone | Behoben. Ohne Eingabe geht der ganze Verlust-Vektor (inkl. Y) an `Apply`. Simulation oben Tiefe 35: Zone verlassen nach 4,4 s bei allen FPS (vorher nie). |
| R3-K1 waagrechte Gutschrift oben senkrecht | Behoben. Leertaste: `coastLoss.Y = 0`, Projektion auf die rein senkrechte Rückdruckrichtung = 0. Simulation oben Tiefe 35 mit Leertaste (auch mit 85 waagrecht): Gutschrift-Summe 0, Verhalten = T-011. |
| R3-K2 Gutschrift für Richtungsänderung | Weitgehend behoben, Rest harmlos (s. u., K1). |
| R3-K3 Zahl 73,5 | Behoben (103,9). |

### Analyse der Projektion
- Bei `pending == nil` ist `velocity == previous`, also `sourceInward = −coastLoss·d`. Damit ist die wirksame Gutschrift in
  `pushStep` genau `max(−sourceInward, 0)` (ohne Eingabe) bzw. höchstens der waagrechte Anteil davon (Leertaste/Strg). Folge:
  Einwärtsänderung entlang `d` pro Frame = `sourceInward + push ≤ max(sourceInward, A·Anteil·dt)` und `push ≤ ReturnSpeed − inwardSpeed`.
  Die Gutschrift kann den Rückdruck also nie über T-011-Stärke netto hinaus treiben, nie auswärts schieben, und der Schwung-Deckel
  verhindert Tempo-Gewinn. In der Simulation 0 Verletzungen dieser Grenze in allen Fällen.
- **Ohne Eingabe, reine Richtungsänderung:** unmöglich. Ohne Eingabe ändern `StepExcess` (kein Drehen, `heightRate ≤ 0`), die
  CoastDecel-Rampe und ein Blend auf Ziel 0 nur den Betrag, `loss ∥ v`. Gutschrift > 0 nur, wenn `v` einwärts zeigt, und dann genau
  der echte Verlust der Einwärtsfahrt (gewollt).
- **Kehre/Impuls/Debug-Sprung/Override-Start:** alle über `pendingInstant` (Zeilen 846–1121) oder Override-Zweig → `coastLoss = 0`.
  Folgeframe nach Auswärts-Impuls: Verlust zeigt auswärts → Projektion negativ → 0. Simulation Ecke 20/20, Impuls 100 diagonal:
  max. Tiefe 30,1–30,8, Zone verlassen 5,6–5,7 s; Seite 20, Impuls 100 schräg nach oben: max. 34,3–34,9, verlassen 4,6–4,7 s.
- **Kollision:** `coastLoss` rechnet mit Soll-Tempo (`currentVelocity`), nicht mit der Physik → keine Gutschrift aus Kollisionen.
- **Ecke Seite+oben ohne Eingabe:** aus 35/35 verlassen nach 6,2 s (ohne Gutschrift nie); aus 3/3 nach 0,6 s. Seite 35 mit 85
  tangential: 4,4 s. Steigflug 85 losgelassen in Seite 30: 3,8 s.
- **Ecke mit Leertaste gehalten:** max. Tiefe oben identisch mit T-011 (37,3/36,9/36,8), Gleichgewicht wie T-011 (Eingabe gehalten).
- **Sprung-Zähler:** max. Nicht-Impuls-Änderung 120–391 Studs/s² (Ecke ohne Gutschrift schon 445 bei Start in Tiefe 35/35, das ist
  der T-011-Eckschritt `A·√2·Anteil`, nicht neu; Maximum an der Grenze 509). Alles < 600.

### Akzeptanzkriterien
| # | Kriterium | Ergebnis |
|---|---|---|
| 1 | Aus 60 loslassen: 0,5 s / 15 Studs | Rechnerisch erfüllt (CoastDecel 120). Playtest offen. |
| 2 | Aus 85 loslassen: ≈ 0,9 s / ≈ 45 Studs | Rechnerisch erfüllt. Playtest offen. |
| 3 | Mit W 85 → 60 in ≈ 2,5 s, 100 → 85 in ≈ 0,3 s | Rechnerisch erfüllt. |
| 4 | Kein Sprung-Zähler-Ausschlag | Rechnerisch erfüllt (< 600, s. o.). Playtest offen. |
| 5 | Unverändert: Segelabstieg, Ausklinken, Vollbremse, Haken-Auslauf, Schub-Rückkehr, Boden | Erfüllt (Code: Gutschrift nur im Schwung-Modus ohne Provider/Auslauf/Bremse/Override). |
| 6 | Arenarand loslassen: driftet nach innen | Rechnerisch erfüllt: Seite, oben und Ecke (Simulation). Playtest offen. |
| 7 | Keine Errors/Warnings | Nicht prüfbar (kein Playtest); einziger Aufrufer von `Apply` passt zur Signatur, `rojo build` ok. |

Die Playtest-Kriterien müssen vor dem Merge im Cross-Review bzw. von Patrick in Studio bestätigt werden.

### Mängel
**kritisch:** keine. **wichtig:** keine.

**klein**
- **R4-K1 – `src/client/Movement/ArenaBounds.luau:113` – Kommentar „nie > 0 für reine Richtungsänderungen“ stimmt nicht ganz.**
  Bei Leertaste/Strg mit scharfem Blend dreht die Richtung nach oben; schrumpft dabei eine einwärts gerichtete waagrechte Fahrt,
  ist die Projektion positiv, obwohl der Betrag gleich bleibt. Wirkung nur: der Rückdruck gleicht den Verlust an Einwärtsfahrt aus
  (netto ≤ A·dt, ≤ ReturnSpeed 8), kein Entkommen. Vorschlag: „nur Verlust an Einwärtsfahrt zählt; ohne Eingabe gibt es keine
  Richtungsänderung“.
- **R4-K2 – `src/client/Movement/FlightController.luau:315-317` – Kommentar veraltet** („waagrechte Tempoverlust (Rate * dt)“).
  Jetzt Verlust-Vektor, ohne Eingabe inkl. Y. Anpassen.
- **R4-K3 – `src/client/Movement/ArenaBounds.luau:80-85` – `pushStep`-Parameter heisst weiter `coastCredit` „Ausgleit-Verlust“**,
  ist aber jetzt die projizierte Gutschrift. Umbenennen/umschreiben (`credit` = Anteil des Verlusts entlang der Rückdruckrichtung).

Ohne Befund: `--!strict`, keine deprecated APIs, keine Magic Numbers, keine neuen Connections, Remotes/Server unberührt,
kein Scope-Zuwachs gegenüber Runde 3, keine Original-Namen/-Inhalte. `src/shared/Data/FlightConfig.luau` geändert → im PR-Text erwähnen.
