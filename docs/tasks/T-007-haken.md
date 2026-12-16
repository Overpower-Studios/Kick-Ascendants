# T-007: Haken (Ausweich-Dash) in allen Zuständen

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-007-haken
- **Abhängig von:** T-004 (Zusammenspiel mit Schub-Zustand; bringt T-104/T-105 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-je-zustand

## Ziel
Der Spieler kann mit einem kurzen, sehr schnellen Dash ausweichen – im Flug in jede Richtung, am Boden und im
Segelabstieg zur Seite/nach vorn/hinten.

## Umfang
- Taste Q (Aktion „Dash“ in `FlightInput`), Dauer `Dash.Duration`, Abklingzeit `Dash.Cooldown`.
- **Schwung (GDD, entschieden; Annahme F25):** Start = als Impuls markierter Sprung auf das Haken-Tempo
  (`SetSpeedOverride` bzw. Boden-Impuls aus T-104/T-105). Ende = weich: Das Tempo läuft mit der eigenen
  Auslauf-Rate `Dash.EndDecel` auf das Ziel des Zustands zurück (Flug-Eingabeziel, Lauftempo bzw. Segel-Ziel),
  in **allen** Zuständen gleich, damit der Haken kurz und knackig bleibt. Kein abruptes Abschneiden.
- **Schwung-Modell (T-106):** Im Flug kehrt das Tempo nach dem Haken zur vorherigen Schwung-Richtung und zum
  Schwung-Tempo zurück; der Überschuss schrumpft dabei um `Dash.ExcessLoss` (über `ScaleExcess`). Der Haken baut
  keinen Überschuss auf. Das Haken-Tempo zählt zur absoluten Klemme (150).
- **Flug:** Tempo `Dash.Speed` in Richtung der aktuellen Bewegungseingabe (kamerarelativ, inkl. Steigen/Sinken);
  ohne Eingabe nach hinten (von der Kamera weg).
- **Bodengang** (entschieden, GDD F11): nur waagrecht mit `Dash.GroundSpeed`, Steigen-Eingabe wird ignoriert;
  Zustand bleibt `Ground`. Nutzt die Boden-Impuls-Schnittstelle aus T-105.
- **Segelabstieg** (Annahme GDD F11a/b): wie Bodengang waagrecht; die aktuelle Sinkrate (Segeln/Sturzflug/
  Anbremsen) bleibt, Zustand bleibt `Descent`.
- Energiekosten `Dash.EnergyCost` (Start 0, GDD F3) – Code muss Kosten > 0 korrekt behandeln (zu wenig Energie → kein Dash).
- Dash unterbricht einen laufenden Schub (neuer Impuls); danach weich zurück wie oben.
- Neuer Config-Wert `Dash.EndDecel` (shared, im PR erwähnen).
- Lokales Attribut `IsDashing` am LocalPlayer (Name aus `FlightConfig.Attributes`) plus Zeitstempel des letzten
  Dash-Starts, damit das Kampf-Feature später den Konter-Haken prüfen kann.
- Neuer Config-Wert `Dash.GroundSpeed` (shared, im PR erwähnen).
- **Nicht** Teil dieses Tasks: Unverwundbarkeit, Konter-Haken (kommen mit dem Kampf-Feature), Effekte, Controller/Touch.

## Betroffene Dateien (geplant)
- `src/client/Movement/Dash.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/shared/Data/FlightConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
Sprung-Zähler aus T-104 vor jedem Test zurücksetzen; er muss bei allen Kriterien 0 bleiben (Haken-Start ist Impuls).
- [ ] Flug, Q + D: im ersten Frame 140 ±5 Studs/s; in der Impulsphase (0,2 ±0,05 s) 28 ±4 Studs nach rechts; danach stetiger Auslauf: ohne weitere Eingabe < 1 Stud/s nach weiteren 0,31 ±0,08 s (Zusatzweg ≈ 22 Studs).
- [ ] Flug mit 85 Studs/s Schwung vorwärts (W gehalten), Q + D: nach dem Auslauf fliegt man wieder vorwärts mit 82,5 ±2 (Überschuss 25 → 22,5), nicht schneller als vorher.
- [ ] Flug, Q ohne Bewegungseingabe: Dash geht nach hinten (weg von der Bildmitte).
- [ ] Flug, Q + Leertaste: Dash geht nach oben.
- [ ] Bodengang, Q + D: Impulsphase 28 ±4 Studs nach rechts, danach stetiger Auslauf auf das Lauf-Ziel in ≤ 0,35 s; Höhe auf ebenem Boden ±1 Stud, Zustand bleibt `Ground`.
- [ ] Bodengang, Q + Leertaste: kein Dash nach oben (höchstens horizontal bzw. normaler Sprung durch die Leertaste).
- [ ] Segelabstieg (Segeln), Q + A: ca. 28 ±4 Studs nach links (zusätzlich zur Vorwärts-Gleitbewegung), Vertikaltempo bleibt −12 ±1 Studs/s, Zustand bleibt `Descent`.
- [ ] Q zweimal innerhalb 1,0 s: zweiter Druck wird ignoriert; nach > 1,0 s funktioniert er wieder (in jedem Zustand).
- [ ] Mit `Dash.EnergyCost` testweise auf 25 gesetzt: Dash senkt `BoostEnergy` um 25 und ist bei < 25 Energie gesperrt (danach Wert zurück auf 0, nicht committen).
- [ ] Q während eines Schubs: `IsBoosting` wird `false`, Dash wird ausgeführt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Dash.Speed | 140 Studs/s | Planner (Tuning) |
| Dash.GroundSpeed | 140 Studs/s | Planner (Tuning, neu) |
| Dash.Duration | 0,2 s | Planner (Tuning) |
| Dash.Cooldown | 1,0 s | Planner (Tuning) |
| Dash.EndDecel | 450 Studs/s² (140 → 0 in ≈ 0,31 s) | Planner (Tuning, GDD F25) |
| Dash.ExcessLoss | 10 % des Überschusses | Planner (Tuning; Ketten halten das Tempo, kosten aber ein wenig) |
| Dash.EnergyCost | 0 | Planner (Tuning, GDD F3) |
| Dash.InvulnerableTime | 0,2 s | Recherche-Vorschlag – in diesem Task ungenutzt |
| Dash.CounterWindow | 0,15 s | Recherche-Vorschlag – in diesem Task ungenutzt |

---
## Umsetzung
**Stand:** umgesetzt (Review Runde 1 und 2 eingearbeitet), **nicht im Studio getestet** (Auftrag: kein Studio-MCP). Statisch geprueft, `rojo build` erfolgreich
(`rojo build -o .../scratchpad/t007.rbxlx`, keine Fehler). Die Akzeptanzkriterien oben sind **nicht abgehakt**: Sie sind unten als
Erwartung mit Pruefschritten eingetragen und muessen im Playtest geprueft werden.

### Geaenderte Dateien
- `src/client/Movement/Dash.luau` (neu): Eingabe, Abklingzeit, Energie, Richtung je Zustand (inkl. `Dash.ForwardFactor`), Attribute `IsDashing`/`LastDashTime`, Debug-Zeile.
- `src/client/Movement/FlightController.luau`: `SetSpeedOverride` bekommt `endOptions` (`direction`, `keepRate`, `heldSpeed`); neu
  `IsSpeedOverrideActive()` und `GetDashHeldSpeed()`; `RetargetBoostExit` laesst `keepRate`-Ausläufe in Rate und Richtung unveraendert;
  `TurnVelocity` reicht `keepRate`/`heldSpeed` durch. In `SetActive(false)` steht nur ein zusaetzlicher Kommentar (die Zeile `exitHold = nil`
  existierte schon, K-R2-2 aus dem T-004-Review war bereits erledigt).
- `src/client/Movement/Boost.luau`: neu `NoteDashAir`, `NoteDashGround`, `SpendEnergy`, `RefundEnergy`; `carry` bekommt `fast`; neue Merker `carryHoldUntil`, `dashTailUntil`;
  Schub waehrend/nach einem Haken startet vom Tempo vor dem Haken (M1); Landen waehrend eines Luft-Hakens begrenzt das Bodentempo (M2).
- `src/client/Movement/GroundMovement.luau`: neu `SetExitRate(endRate)` und `IsImpulseActive()`; die erhoehte Constraint-Kraft gilt nur beim Bremsen eines Auslaufs (Ist >= Soll).
- `src/client/Movement/Descent.luau`: der Segel-Provider deckelt waehrend eines Hakens das Tempo, das in `Momentum.DiveSpeed` eingeht.
- `src/client/Movement/BrakeAndTurn.luau`: neu `IsTurning()`.
- `src/client/Movement/FlightInput.luau`: Taste Q meldet `NotifyActionPressed("Dash")`.
- `src/client/init.client.luau`: `Dash.Start()` nach `BrakeAndTurn.Start()`.
- `src/shared/Data/FlightConfig.luau` (shared): siehe "Hinweise fuer den PR-Text".

### Umsetzung (Kern)
- **Flug:** `SetSpeedOverride(Dash.Speed, Dash.Duration, Eingaberichtung, Dash.EndDecel, stored, { direction = vorherige Schwung-Richtung, keepRate = true, heldSpeed })`
  mit `stored = GetHeldMomentum() x (1 - Dash.ExcessLoss)`. Der Start ist ein Impuls (Override `fresh`), der Auslauf rampt mit 450 auf
  Grundtempo + `stored` in der **vorherigen** Schwung-Richtung (ohne Schwung: auf das Eingabeziel). Ohne Eingabe: `-Kamera-Blickrichtung` (3D).
- **Bodengang:** `GroundMovement.SetImpulse(max(GroundSpeed, Ist-Tempo), waagrechte Eingabe, Duration, EndDecel)`; Steigen wird nie gelesen;
  ohne Eingabe nach hinten (bei senkrechtem Blick: Rueckseite des Charakters). Abbau auf `Walk.Speed` mit 450.
- **Segelabstieg:** wie Boden waagrecht, Sinkrate bleibt (`velocity.Y`), Gesamttempo <= `Momentum.AbsoluteMaxSpeed` (im Sturz horizontal ca. 135);
  als Override mit `endRate = EndDecel`, damit `GetHeldMomentum` waehrend des Hakens den gehaltenen Schwung statt des Haken-Tempos liefert.
- **Energie:** Abklingzeit und `Boost.GetEnergy() >= Dash.EnergyCost` werden vorab geprueft. Die Kosten werden VOR dem Start per `Boost.SpendEnergy` reserviert (Ergebnis wird
  ausgewertet; false = kein Haken); scheitert der Start danach, erstattet `Boost.RefundEnergy`. Kosten 0 aendern nichts (Regeneration startet `RegenDelay` nach dem Abzug).
- **Ersetzt Schub:** `Boost.NoteDashAir/NoteDashGround` beenden `IsBoosting` (Energie wird nicht erstattet) und ersetzen die Merker `lastStored`/`tailUntil`/`carry`.
- **Attribute:** `IsDashing` (Stoss-Dauer; endet sofort bei jedem vorzeitigen Ende des Stosses in ALLEN Zustaenden: Flug/Segel ueber `IsSpeedOverrideActive`, Boden ueber
  `GroundMovement.IsImpulseActive`, dazu Zustandswechsel und Schub-Start), `LastDashTime` = `workspace:GetServerTimeNow()`.

### Aenderungen Review Runde 1
- **M1 (Haken-Tempo wird Schub-Tempo):**
  - Segelabstieg (`Boost.triggerDescent`): das aktuelle waagrechte Tempo ist hoechstens `FlightController.GetDashHeldSpeed()` (Tempo vor dem Haken); zusaetzlich ist die waagrechte Schub-Basis
    auf `capped` (T-004-Deckel, 115 gesamt) begrenzt, unabhaengig vom Ist-Tempo.
  - Boden (`Boost.triggerGround`): bei `carry.fast` (Haken oder Auslauf) wird `before = min(before, carry.limit)` (Tempo vor dem Haken). Der Schub startet davon (110, nicht 140).
  - Flug: unveraendert sauber (Schub liest `GetHeldMomentum`, nie das Ist-Tempo). Neue Prüfschritte 19 bis 21.
- **M2 (Landen im Luft-Haken, Runde 2 angepasst, R2-1):** `Boost.NoteDashAir` merkt `dashTailUntil`. Bei Luft -> Boden innerhalb des Fensters ist `carry.fast = true`, und `GroundMovement.SetExitRate(Dash.EndDecel)`
  setzt NUR die Auslauf-Rate: Das Tempo springt nicht (F22), es laeuft stetig mit 450 auf `Walk.Speed` aus (nicht mit `Walk.OverspeedDecel`). Die Kraftanhebung (M3) greift beim Bremsen von selbst. Ein spaeteres Abheben
  nutzt wegen `fast` mindestens 450, ein Schub waehrend dieses Auslaufs startet von `carry.limit` (M1). Ein Schub nach dem Haken loescht das Fenster. Prüfschritt 22.
- **M3 (Bodenkraft):** Die erhoehte Kraft gilt nur beim Bremsen: `exitRate` gesetzt UND Ist >= Soll in Bewegungsrichtung. Liegt das Soll ueber dem Ist (Gegner, Teil, Wand im Weg), gilt `Walk.MaxForce`.
  Der Faktor ist jetzt `Walk.ExitForceHeadroom` (1,5) in `FlightConfig` (Typ, Wert, Assert >= 1). Prüfschritt 23.
- **M4 (Balance, Orchestrator-Entscheidung):** `Dash.ForwardFactor` (0, Assert 0..1). Siehe Annahme 11.
- **K1:** Prüfschritt 2 korrigiert. **K2:** Prüfschritt 7 praezisiert, Verhalten dokumentiert (Annahme 12). **K3:** Annahme 6 und Prüfschritt 16 neu gerechnet. **K4:** Prüfschritt 1 ergaenzt.
  **K5:** `IsDashing` endet ueberall sofort bei Abbruch. **K6:** `SpendEnergy`-Ergebnis wird ausgewertet (Reservieren/Erstatten). **K7:** Text bei `FlightController.luau` korrigiert (s. o.).

### Aenderungen Review Runde 2
- **R2-1 (Landen im Luft-Haken):** `GroundMovement.LimitSpeed` entfernt, stattdessen `GroundMovement.SetExitRate(rate)`: Beim Landen im Haken-Fenster setzt `Boost.onStateChanged` nur die Auslauf-Rate `Dash.EndDecel` (450).
  Betrag und `AssemblyLinearVelocity` bleiben, das Tempo laeuft stetig auf `Walk.Speed` aus (140 -> 16 in ca. 0,28 s, ca. 21 Studs; 450 < 600, Sprung-Zaehler 0). Danach gilt das normale Bodenverhalten.
  M1 bleibt zu: `carry.fast` ist gesetzt, ein Schub waehrend des Auslaufs nimmt `before = min(before, carry.limit)` und startet mit 110, nicht vom Ist-Tempo.
- **R2-2:** `Dash.ForwardFactor` ist ein Schalter, Assert nur 0 oder 1, Begruendung im Config-Kommentar (skalierte Richtung wird neu normiert, bei reinem W ergibt jeder Wert > 0 den vollen Vorwaerts-Haken).
- **R2-3:** `pureForward` ueber die Totzone `Dash.InputDeadzone` (0,3, Assert 0..1): Seiten- und Vertikalanteil darunter. Gilt auch fuer Analogstick (T-008).
- **R2-4:** Prüfschritte 2, 16 und 24 nennen "D nur mit Q antippen, W gehalten".
- **R2-5:** `Boost.SpendEnergy` merkt `lastEndedAt`, `Boost.RefundEnergy` stellt es wieder her: ein abgelehnter Haken verschiebt die Regeneration nicht.
- **R2-6:** Annahme 11 nennt den schraegen Versatz beim Spam (ca. 63-64 Studs/s, +4-7 %); "nicht schneller" gilt nur fuer den Vorwaertsanteil.
- **K2 (Entscheidung Orchestrator):** Die Gleitbewegung im Segelabstieg pausiert waehrend der Impulsphase und kehrt im Auslauf zurueck (Annahme 12).

### Annahmen und Entscheidungen (konservativ, bitte pruefen)
1. **Richtung Auslauf = vorherige Schwung-Richtung** (nicht die Haken-Richtung). Dafuer das neue `endOptions.direction`. Ohne Schwung irrelevant.
2. **Kein Haken bei gehaltenem X oder laufender Bremse (nur Flug)** und **nicht waehrend einer Kehre (alle Zustaende)**. Gruende: Die Bremse verwirft jeden Override
   (Notiz T-006), die Kehre beendet einen Override mit Schwung-Merker im naechsten Frame. Sonst verbraeuchte der Haken Abklingzeit/Energie ohne Wirkung. Keine Kosten bei Ablehnung.
3. **Kehre waehrend eines Flug-Hakens beendet ihn** (wie einen Schub, `TurnVelocity`-Zweig "Override mit Schwung-Merker"): Das Tempo laeuft mit 450 auf den Schwung aus, der gedrehte
   Ueberschuss kostet den Kehre-Faktor 0,39. Der Zweig "Override ohne hold nur mitdrehen" wird vom Haken nicht benutzt, weil der Haken immer einen Schwung-Merker braucht (Rueckkehr in die Schwung-Richtung).
4. **Zustandswechsel waehrend des Hakens behaelt `Dash.EndDecel`** (`keepRate`), nicht die Schub-Rate des neuen Zustands (sonst glitte man mit 140 im Segelabstieg ca. 2 s mit Rate 60 aus). Der gemerkte
   Schwung wird dabei nicht neu auf die Haken-Richtung bezogen (er ist schon gemindert). Am Boden -> Luft (Abheben) gilt dasselbe ueber `carry.fast` (Rate mindestens 450).
5. **Landen waehrend eines Luft-Hakens:** Das Bodentempo springt nicht; es laeuft ab der Landung stetig mit `Dash.EndDecel` (450 < 600, Sprung-Zaehler 0) auf `Walk.Speed` aus (R2-1). Ein Abheben setzt die Grenze Grundtempo + `stored`
   (`carry`, `fast` mit 450), ein Schub waehrend des Auslaufs startet von `carry.limit`; das Haken-Tempo wird nie Schwung.
6. **Ketten:** Abklingzeit 1,0 s > Stoss 0,2 s + Auslauf. Pro Haken -10 % Ueberschuss; waehrend Stoss und Auslauf pausiert der Verfall (wie beim Schub). Rechnung (Q + D bei 85, Ueberschuss 25, alle 1,05 s):
   Auslauf 140 -> 82,5 vorwaerts dauert ca. 0,36 s, Verfall pausiert ca. 0,56 s, danach 0,49 s x 5 = -2,45. Ueberschuss: 25 -> 22,5 (Tempo 82,5) -> 20,05 -> 18,05 (78,1) -> 15,6 -> 14,0 (74,0).
   Das ist kein Aufbau (monoton fallend). Bei kleinem Ueberschuss verlaengern Ketten den Schwung (Verfall pausiert ca. 0,56 s pro Sekunde: bei 10 Ueberschuss ca. -3,2/s statt -5/s). "Ketten halten das Tempo,
   kosten aber ein wenig" (GDD) stimmt also; sie halten aber **nicht** "nicht mehr als Fliegen ohne Haken" (alte Behauptung entfernt). Planner bestaetigt.
7. **Sturzflug im Segelabstieg:** Haken-Tempo wuerde sonst Ausgangswert fuer `Momentum.DiveSpeed` (Ziel bis ca. 150, Verfall nur 25/s^2). Der Provider deckelt das Tempo waehrend Haken und Auslauf auf `min(Ist-Tempo vor dem Haken, 60 + stored)`.
8. **Haken-Tempo bei Ist-Tempo ueber `GroundSpeed`** (Boden): `max(GroundSpeed, Ist-Tempo)` wie beim Schub, nie langsamer als vorher.
9. **Bodenkraft:** Die Boden-Constraint hat `Walk.MaxForce` = 150 Studs/s^2, der Haken-Auslauf 450. Ohne Anpassung hinkte das Ist dem Soll hinterher (Blockade-Erkennung, Auslauf ca. 0,8 s statt 0,3 s).
   Nur beim Bremsen eines Auslaufs (Ist >= Soll) wird die Kraft auf `exitRate x Walk.ExitForceHeadroom` angehoben. `Walk.MaxForce` selbst bleibt unveraendert. Nicht im Studio verifiziert.
10. **Server:** nichts Serverseitiges im Task (i-frames, Konter-Haken gehoeren zum Kampf). Keine neuen Remotes. Notiz fuer T-012 unten.
11. **Haken ist ein Ausweichmanoever, kein Tempo-Werkzeug (M4).** *Von Patrick bestaetigt (`Dash.ForwardFactor` = 0); mit `Dash.ForwardFactor` = 1 kehrt der Vorwaerts-Haken zurueck. Der Wert ist ein Schalter (nur 0 oder 1, Assert): Werte dazwischen waeren nicht monoton, weil die skalierte Richtung neu normiert wird.* Der Vorwaertsanteil der Haken-Richtung (relativ zur aktuellen Flug-/Bewegungsrichtung,
    ohne Bewegung < 1 Studs/s relativ zur Kamera) wird mit `ForwardFactor` (Standard 0) skaliert und neu normiert; Rueckwaerts-Anteile bleiben. Bei 0: Q + W + D wird ein reiner Seiten-Haken, Q + W + Leertaste ein Haken nach oben;
    Q + W allein geht nach hinten, wie ohne Eingabe; "ohne Seiten- und Vertikalanteil" heisst: beide Anteile unter `Dash.InputDeadzone` (0,3, Assert 0..1; Analogstick-tauglich, R2-3). Gilt in allen Zustaenden (am Boden und im Segelabstieg waagrecht, Bezug = waagrechtes Tempo).
    Rechnung Haken-Spam mit Q + D (Tempo 60, W gehalten, alle 1,05 s): Stoss 0,2 s (kein Vorwaertstempo), Auslauf (140 seitlich -> 60 vorwaerts) 0,34 s mit im Mittel 30 Vorwaerts, danach 0,51 s x 60: Vorwaerts
    ca. 41 Studs pro Zyklus = **39 Studs/s (-35 %)**, seitlich 28 + 24 = 52 Studs pro Zyklus (**49/s**). Der **Vorwaertsanteil** ist damit nicht schneller als normales Fliegen. Der resultierende Versatz betraegt schraeg ca. 63-64 Studs/s (Tempo laengs A, Haken quer nach B, Auslauf zurueck auf A), also **ca. +4-7 % gegenueber 60** (R2-6); unkritisch gegenueber +38 % mit Vorwaerts-Haken. Zickzack (abwechselnd A/D) gewinnt nichts.
    Aus dem Stand: Q + D alle 1,05 s: 28 + 22 = 50 Studs seitlich pro Zyklus (48/s) < 60. Mit Schwung 85 faellt der Vorwaertsfortschritt noch staerker (Auslauf 140 -> 82,5 in 0,36 s).
    Vorher (Reviewer): Q + W alle Sekunde brachte ca. 83 Studs/s aus dem Stand (+38 %), mit 85 Schwung ca. 96 Studs/s.
12. **Segelabstieg (K2):** Der Haken ersetzt die Segel-Geschwindigkeit waehrend des Stosses (140 waagrecht, Sinkrate bleibt), die Vorwaerts-Gleitbewegung (20 Studs/s) pausiert 0,2 s und kehrt im Auslauf zurueck. Impulsphase 28 Studs,
    gesamt ca. 50 Studs seitlich (28 + Auslauf ca. 22). **Entscheidung (Orchestrator): Die Gleitbewegung pausiert waehrend der Impulsphase und kehrt im Auslauf zurueck (heutiger Stand).** Eine Addition (Haken-Vektor = Seite x 140 + Gleitanteil, gedeckelt) ist nicht umgesetzt.

### Exploit-Ueberlegungen (je Kombination, statisch durchgerechnet)
- **Haken + Schub:**
  - Flug: Haken im Schub liest den Schwung VOR dem Schub (`override.hold.excess`), `stored` = 0,9 davon. Schub nach Haken (auch im Auslauf) liest `exitHold.excess`, nie das Haken-Tempo.
  - Segelabstieg: Schub waehrend Haken/Auslauf nimmt als "aktuelles Tempo" hoechstens `GetDashHeldSpeed()`, die Basis ist auf `capped` begrenzt (T-004: gesamt <= 115). Boden: `before <= carry.limit`, Schub 110 statt 140.
  - Schub-Spam + Haken-Spam baut nichts auf. Haken ersetzt den Schub (`IsBoosting` false, Energie weg).
- **Haken + Kehre:** Kehre im Flug-Haken -> `TurnVelocity` wandelt in den Auslauf auf den mit 0,39 gedrehten `stored` (inkl. `keepRate`), `Boost.ScaleStored` mindert `lastStored` mit. Nur kleiner. Kehre-Druck vor dem Haken blockiert den Haken.
- **Haken + Bremse:** X gehalten blockiert den Haken. X waehrend des Hakens: `SetBrake` merkt `GetHeldMomentum` = `stored`, verwirft den Override; Loslassen -> Auslauf auf `stored`. `Boost.Cancel` senkt `lastStored` weiter. Nur kleiner.
- **Haken + Zustandswechsel:** Flug->Segel/Boden: `RetargetBoostExit` wandelt den Override in einen Auslauf mit 450 auf `stored` (Boden: `SetActive(false)` loescht Override/Auslauf, `carry` greift ueber `tailUntil`). Segel->Flug: dito.
  Boden->Luft waehrend des Impulses oder Abbaus: `carry` (Tempo vor dem Stoss) -> `StartBoostExit(max(Rate, 450), limit-60)`. Haken-Tempo wird nie Schwung.
- **Haken + Landen/Abheben:** `tailUntil`/`dashTailUntil` (Stoss + Auslauf) bzw. `carry` mit `carryHoldUntil` (Boden-Impuls, Ist-Tempo hinkt einen Frame) verhindern, dass Landen+sofortiges Abheben das Haken-Tempo als Schwung uebernimmt;
  die Landung selbst begrenzt das Bodentempo (M2).
- **Haken-Ketten:** siehe Annahme 6 und 11. Pro Haken multiplikativ 0,9, `stored` wird nie aus dem Haken-Tempo gelesen; ohne Vorwaertsanteil kein Wegstrecken-Gewinn.
- **Deckel/Klemme:** Haken-Tempo 140 <= `AbsoluteMaxSpeed` 150 (Assert), `ClampAbsolute` im `step` bleibt. Auslauf 450 < `Debug.MaxSmoothAcceleration` 600 (Assert), der Sprung-Zaehler bleibt 0. Segel: Gesamttempo vor dem Override auf 150 geklemmt.
- **Eingabe-Missbrauch:** Abklingzeit ab Start, in der Abklingzeit keine Kosten. Kosten > 0: Pruefung vorab, Reservieren vor dem Start, Erstatten bei Fehlschlag.
- **Bodenkraft:** erhoehte Kraft nur bei Ist >= Soll; kein Schieben von Gegnern/Teilen durch den Haken-Auslauf.
- **Server (offen):** siehe Notiz T-012.

### Pruefanleitung (manuell, Studio-Playtest; Overlay an)
Vorher Sprung-Zaehler zuruecksetzen (`InputConfig.Debug.ResetJumpCounter`). Overlay zeigt neu "Haken: bereit/aktiv, Abkling.". Fuer 85 Studs/s Schwung die Debug-Tasten
(`TestMomentumHorizontal`, Belegung in `InputConfig.Debug`) oder real fliegen (Sturz, mit W ausklinken).
1. **Flug, Q + D (aus dem Schweben):** im ersten Frame 140 +-5 nach rechts, nach 0,2 +-0,05 s ca. 28 +-4 Studs Weg, danach < 1 Stud/s nach weiteren 0,31 +-0,08 s (Zusatzweg ca. 22). **D unmittelbar nach dem Druck loslassen**
   (mit gehaltenem D laeuft der Haken auf 60 nach rechts aus). Sprung-Zaehler 0, `IsDashing` true fuer 0,2 s.
2. **Schwung 85 vorwaerts (W gehalten), Q + D (D nur mit Q antippen, W gehalten):** Haken geht rein nach rechts (ForwardFactor 0), Auslauf 140 rechts -> 82,5 vorwaerts dauert ca. 0,36 s, danach Flug vorwaerts mit **82,5 +-2**
   (Ueberschuss 25 -> 22,5), nie ueber 85. Danach normaler Verfall. Gegenprobe: Q + W allein: Haken nach hinten, nicht nach vorn.
3. **Flug, Q ohne Eingabe:** Haken nach hinten (von der Kamera weg), auch bei Blick nach oben/unten (3D).
4. **Flug, Q + Leertaste:** nach oben. Q + W + Leertaste: ebenfalls nur nach oben (ForwardFactor 0).
5. **Bodengang, Q + D (ebener Boden):** 28 +-4 Studs nach rechts, Auslauf auf Lauftempo in <= 0,35 s (Erwartung 0,28 s), Hoehe +-1 Stud, Zustand `Ground`, Zaehler 0.
   Gegenprobe zur Kraftanhebung (Annahme 9): ist der Auslauf auf dem Boden deutlich laenger (ca. 0,8 s), `Walk.MaxForce` im Task-Review anheben.
6. **Bodengang, Q + Leertaste:** kein Haken nach oben (waagrecht rueckwaerts, bzw. normaler Sprung durch die Leertaste).
7. **Segelabstieg (Segeln), Q + A:** Impulsphase (0,2 s) ca. 28 +-4 Studs nach links, danach Auslauf (Gesamtweg seitlich ca. 50 Studs); die Vorwaerts-Gleitbewegung pausiert waehrend des Stosses und kehrt im Auslauf zurueck (Annahme 12).
   Vertikaltempo bleibt -12 +-1, Zustand `Descent`. Gegenprobe Sturzflug (W halten, ca. 100 Studs/s): Q + D, danach geht das Tempo in <= 0,4 s zurueck auf den Sturzflug-Wert, **nicht darueber** (kein Anstieg ueber 100).
8. **Abklingzeit:** Q zweimal innerhalb 1,0 s in jedem Zustand: zweiter Druck ignoriert (Overlay "Abkling." zaehlt runter); nach > 1,0 s wieder moeglich.
9. **Energie:** `Dash.EnergyCost` testweise auf 25 setzen: Haken senkt `BoostEnergy` um 25, bei < 25 Energie kein Haken (und keine Abklingzeit); Wert danach zurueck auf 0, nicht committen.
10. **Q im Schub:** `IsBoosting` wird false, Haken laeuft. Danach Tempo <= Schwung vor dem Schub (mit 0 Schwung: 0 bzw. Eingabeziel 60, nie darueber haengen).
11. **Haken + Schub-Spam:** Ohne Schwung W halten, abwechselnd Schub und Haken (Energie nachfuellen mit `RefillBoostEnergy`): Ueberschuss bleibt 0, Tempo faellt immer auf 60 zurueck.
12. **Haken + Kehre:** Kehre (R) und innerhalb 0,2 s Q: kein Haken. Q und sofort R (im Flug mit 85): Haken endet frueh, Tempo faellt stetig, danach hoechstens ca. 69 (60 + 25 x 0,9 x 0,39 = 68,8; ohne Schwung <= 60), Zaehler 0.
13. **Haken + Bremse:** X halten + Q: kein Haken. Q, dann sofort X: Tempo faellt stetig auf 0, nach Loslassen kein Ueberschuss ueber dem Schwung vor dem Haken.
14. **Haken + Zustandswechsel:** Flug, Q, sofort Doppeltipp Leertaste (Segelabstieg): Tempo faellt mit 450 (nicht 60/s^2) auf das Segel-Ziel, in <= 0,4 s, Zaehler 0. Segel, Q, sofort Ausklinken: kein Ueberschuss ueber dem Schwung davor.
15. **Haken + Landen/Abheben:** Flug dicht ueber dem Boden, Q nach unten/zur Seite, landen und sofort Doppeltipp: 1 s nach dem Abheben <= 62 (mit W). Boden: Q, sofort Doppeltipp (Abheben): Tempo faellt in <= 0,5 s auf <= 62, nie Haken-Tempo als Schwung.
16. **Haken-Kette:** Mit Schwung 85 alle 1,05 s Q + W + D (D nur mit Q antippen, W gehalten; gehaltenes D lenkt nach dem Auslauf schraeg und kostet Kurvenverlust): Tempo nach jedem Haken ca. **82,5 / 78 / 74** (Verfall + 10 %), nie ueber 85, fallend (Annahme 6).
17. **Sitz/Leiter:** Q im Sitz oder an einer Leiter: kein Haken, keine Abklingzeit (`CanImpulse`).
18. **Respawn waehrend Haken:** keine Errors, `IsDashing` false, danach funktioniert Q wieder; Console ohne Errors/Warnings.
19. **Haken + Schub am Boden (M1):** Boden, Q + D und sofort Shift (innerhalb 0,2 s und im Auslauf bis 0,3 s danach): der Schub haelt 110 (nicht 140) fuer 0,6 s und baut dann mit 100 Studs/s^2 ab
    (Gesamtweg wie Schub allein, ca. 125 Studs, nicht ca. 195). Sprung-Zaehler 0.
20. **Haken + Schub im Segelabstieg (M1):** Segeln, Q + D und sofort Shift: Gesamttempo waehrend des Schubs <= 115, nicht ca. 140; danach Rueckkehr auf das Segel-Ziel mit `Dive.RecoverRate` (Gesamtweg wie Schub allein, ca. 164 Studs, nicht ca. 240).
    Gleiches im Sturzflug (W): nie ueber 115.
21. **Haken + Schub im Flug (M1):** Q + D und sofort Shift: Schub 110 mit Schwung-Merker vor dem Haken; danach <= 60 + Schwung vor dem Haken (ohne Schwung: 60).
22. **Landen im Luft-Haken (M2):** Flug knapp (< 8 Studs) ueber dem Boden, Q zur Seite/schraeg nach unten, sofort Doppeltipp (Landen): das Bodentempo faellt in <= 0,35 s auf Lauftempo (nicht ca. 1,2 s Rutschen mit 100), Weg ca. 22 Studs; kein Tempo-Sprung bei der Landung (Overlay), Sprung-Zaehler 0. Schub waehrend dieses Auslaufs: startet mit 110, nicht vom Ist-Tempo.
    Danach Doppeltipp (Abheben): 1 s nach dem Abheben <= 62 (mit W).
23. **Bodenkraft (M3):** Boden-Haken in ein unverankertes Teil und in einen zweiten Spieler: kein Wegschleudern, der Haken-Auslauf drueckt nicht staerker als normales Laufen. Auf freier Strecke: Auslauf <= 0,35 s (Schritt 5).
24. **ForwardFactor (M4):** Q + W (nur W) im Flug und am Boden: Haken nach hinten. Q + W + A: nach links. Spam Q + D alle 1,05 s (D nur mit Q antippen, W gehalten): Fortschritt nach vorn ca. 39 Studs/s (nicht schneller als 60), seitlich ca. 49/s (Wegstrecke schraeg ca. 63-64, +4-7 %).
    `Dash.ForwardFactor` testweise auf 1 setzen: Q + W geht wie urspruenglich nach vorn (danach zurueck auf 0).
25. **IsDashing (K5):** Kehre im Segelabstieg oder Sitzen/Ragdoll am Boden waehrend des Stosses: `IsDashing` wird sofort false.

### Hinweise fuer den PR-Text
- `src/shared/Data/FlightConfig.luau` (gemeinsam): `Dash.GroundSpeed` (140), `Dash.EndDecel` (450), `Dash.ExcessLoss` (0,1), `Dash.ForwardFactor` (0, nur 0 oder 1), `Dash.InputDeadzone` (0,3) neu (Typ `DashConfig` + Wert), `Walk.ExitForceHeadroom` (1,5) neu (Typ `WalkConfig` + Wert),
  `Attributes.LastDashTime` (Typ + Wert), neuer Assert fuer alle Dash-Werte (u. a. Tempi <= `Momentum.AbsoluteMaxSpeed`, `EndDecel` <= `Debug.MaxSmoothAcceleration`, `ForwardFactor` genau 0 oder 1, `InputDeadzone` in (0, 1), `ExitForceHeadroom` >= 1). Keine anderen Werte geaendert.
- Ausserhalb der Ownership-Liste, aber noetig: `src/client/init.client.luau` (eine Zeile `Dash.Start()`).
- Gestapelt auf T-006 (`feature/T-006-bremse-kehre`): zuerst T-006 (und T-004) mergen.

## Notizen für Planner
- **T-012 (Server-Pruefung):** Der Haken springt in einem Frame von <= 115 auf 140 Studs/s und zurueck mit 450 Studs/s^2 (als Impuls markiert, Auslauf unter 600). Der Server darf das nicht als Teleport/Speedhack werten:
  legale Obergrenze bleibt `Momentum.AbsoluteMaxSpeed` (150) x Toleranz. Haken-Abklingzeit/Energie sind rein clientseitig und manipulierbar (wie Schub); falls das ein Thema wird, braucht es einen Remote mit Server-Zaehlung. `LastDashTime`/`IsDashing` sind nur lokal.
- **Kampf-Feature:** Unverwundbarkeit (`Dash.InvulnerableTime`) und Konter-Haken (`Dash.CounterWindow`) lesen `IsDashing`/`LastDashTime`. Der Server braucht fuer i-frames einen eigenen Remote (Haken-Start melden, Server prueft Abklingzeit), sonst ist er vom Client faelschbar.
- **Walk.MaxForce:** Der Haken hebt die Bodenkraft waehrend des Auslaufs lokal an (Annahme 9). Falls das beim Playtest nicht reicht oder Probleme macht (Schieben von Gegnern), `Walk.MaxForce` anheben oder das Soll koppeln - Planner-Entscheidung.
- **T-014 (Tempo-Modifikator):** `Dash.Speed`/`GroundSpeed` mit dem Multiplikator skalieren, sonst umgeht man den Abzug (z. B. Kristalle tragen) per Haken. Dort auch `Boost`-Werte (siehe T-004).
- **Haken waehrend Hop (Abheben):** Der Override geht vor den Abheb-Provider; der Hop bricht ab. Nicht gesondert behandelt.
- **GDD:** F25-Text ("Haken-Tempo kehrt zum Schwung zurueck") um "kein Haken waehrend Kehre/Bremse" und "Ausnahme: Zustandswechsel behaelt Rate 450" ergaenzen.
- **Controller/Touch (T-008/T-010):** `FlightInput.NotifyActionPressed("Dash")` ist der Einstiegspunkt.
- **Balance (M4, vorlaeufig):** `Dash.ForwardFactor` = 0 (kein Vorwaerts-Haken) ist eine Orchestrator-Entscheidung, Patrick entscheidet endgueltig; mit > 0 kehrt der Vorwaerts-Haken zurueck (Spam-Rechnung in Annahme 11). Alternativen: F3 neu (`EnergyCost` > 0), laengere Abklingzeit. Im GDD festhalten.


## Review
<!-- reviewer -->

### Review Runde 1 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: Commit f22f91a gegen e0d8a6a, also alle zehn geänderten Dateien. Es gab **kein Studio-MCP** und damit **keinen Playtest**.
Alle Urteile unten sind statisch: Code-Pfad und Rechnung. `rojo build -o .../scratchpad/t007r.rbxlx` läuft ohne Fehler durch.
Typecheck und Linter waren nicht verfügbar.

#### Akzeptanzkriterien
| # | Kriterium | Urteil | Begründung |
|---|---|---|---|
| 1 | Flug Q + D: 140, 28 Studs, Auslauf 0,31 s | rechnerisch erfüllt, nicht im Spiel geprüft | Override `fresh` setzt den Impuls, dann 140 × 0,2 = 28 Studs. Der Auslauf läuft mit 450 auf das Eingabeziel 0: 0,311 s, ≈ 21,8 Studs. Gilt nur, wenn D nach dem Druck losgelassen wird (K4). |
| 2 | 85 Schwung, W, Q + D → 82,5 ±2 | rechnerisch erfüllt, nicht im Spiel geprüft | `stored` = 25 × 0,9 = 22,5. Der Auslauf zielt in die alte Schwung-Richtung (`endOptions.direction`). Die Auslaufdauer in Prüfschritt 2 ist falsch (K1). |
| 3 | Q ohne Eingabe → nach hinten | rechnerisch erfüllt | `-camera.CFrame.LookVector` (3D) |
| 4 | Q + Leertaste → nach oben | rechnerisch erfüllt | `GetInputDirection` mit reinem Y-Anteil |
| 5 | Boden Q + D: 28 Studs, Auslauf ≤ 0,35 s, `Ground` | rechnerisch erfüllt (0,276 s), physisch nicht verifiziert | Die Rechnung setzt voraus, dass die Kraftanhebung reicht (Annahme 9). Diese Anhebung bringt selbst ein Risiko mit (M3). |
| 6 | Boden Q + Leertaste: kein Haken nach oben | rechnerisch erfüllt | `horizontalDirection` liest Y nie |
| 7 | Segeln Q + A: 28 ±4 nach links, −12, `Descent` | teilweise | Vertikaltempo und Zustand stimmen. In der Impulsphase sind es 28 Studs, insgesamt aber ≈ 50 Studs (dazu ≈ 22 im Auslauf). Die Vorwärts-Gleitbewegung steht während des Stoßes still, statt weiterzulaufen (K2). |
| 8 | Abklingzeit 1,0 s in jedem Zustand | rechnerisch erfüllt | `lastDashAt` gilt zustandsübergreifend. Ein abgelehnter Haken kostet keine Abklingzeit. |
| 9 | EnergyCost 25 | rechnerisch erfüllt | Die Energie wird vorab geprüft und nach dem Start abgezogen. Unter 25 gibt es keinen Haken. |
| 10 | Q im Schub → `IsBoosting` false | rechnerisch erfüllt | `NoteDashAir`/`NoteDashGround` rufen `endBoost` auf |
| 11 | Keine Errors/Warnings | nicht prüfbar | kein Playtest |
| – | Sprung-Zähler 0 | rechnerisch erfüllt | Der Start ist als Impuls markiert. Alle Ausläufe laufen mit 450 < 600. Die Blockade ist als Impuls markiert. |

#### Geprüfte Schwerpunkte (ohne Mangel)
- **`endOptions`, `GetDashHeldSpeed`, `IsSpeedOverrideActive`: rückwärtskompatibel.**
  - Boost übergibt keine `endOptions`. Dann ist `hold.keepRate` = false und `heldSpeed` = nil, die Richtung bleibt die Override-Richtung. Das entspricht dem alten Stand.
  - `RetargetBoostExit` verhält sich für Schub-Holds unverändert.
  - `turnedHold` kopiert nur die zwei neuen Felder.
  - `GetHeldMomentum` und `step()` sind nicht angefasst.
  - Die Debug-Taste (`FlightDebugTools:609`) hat keine `endExcess` und ist unberührt.
- **Unverändert:**
  - A1: Der Ascend-Zweig in `FlightInput` ist gleich, nur der Dash-Zweig ist neu.
  - W2–W5 und K1: `step()`, `StepExcess` und der Rampenziel-Deckel sind nicht geändert.
  - T-103-Ausklinken: Der Code ist unverändert. Nur im Auslauf-Fenster eines Hakens gilt 450 vor dem Blend, wie beim Schub.
  - T-105-Bodenlogik: Die Kraftanhebung greift nur bei gesetzter `exitRate`, und die setzt bisher kein anderer Aufrufer (Boost übergibt `endRate = nil`).
  - T-004-Regel „Schub-Tempo wird nie Schwung“: Kein Pfad gefunden, auf dem Haken-Tempo zu **Schwung** wird.
    - Landen und Abheben: `carry` mit der Grenze 60 + `stored`.
    - Boden und Abheben: `carry.fast`.
    - Bremse: `brakeHeld` = `stored`.
    - Kehre: Hold × 0,39 und `ScaleStored`.
    - Zustandswechsel: `keepRate` behält Ziel und Rate.
  - T-006-Regeln: Die Bremse hat Vorrang (ein Haken bei Bremse wird abgelehnt). Eine Kehre beendet den Override mit Hold.
- **Sturzflug-Deckel:** `heldSpeed` = min(Ist, 60 + 0,9 × Überschuss). Aus 100 im Sturz werden ≈ 96, kein Anstieg über 100. Die Gesamtklemme liegt bei 150, der Haken im Sturz waagrecht bei ≈ 136.
- **Haken-Ketten bauen nichts auf:** Pro Zyklus gilt e → 0,9·e − Verfall. Der Wert fällt also monoton. Die Begründung in Annahme 6 stimmt trotzdem nicht ganz (K3).
- **Respawn:** `onSession(false)` setzt `IsDashing` auf false und die Abklingzeit zurück.
  - Boost setzt `carry`, `carryHoldUntil` und `tailUntil` zurück.
  - `GroundMovement.Reset` läuft bei `CharacterRemoving`.
  - Alle Verbindungen in Dash sind modulweit und werden einmal angelegt (`started`), es gibt kein Leck.
- **Attribute:** `IsDashing` und `LastDashTime` (`GetServerTimeNow`) liegen nur lokal am LocalPlayer, die Namen kommen aus `FlightConfig.Attributes`. Die fehlende Replikation ist in den Notizen für T-012 festgehalten. Zu einer kleinen Ungenauigkeit siehe K5.
- **Konventionen:**
  - `--!strict` ist gesetzt, `task`-API und Services stehen oben.
  - Es gibt keine neuen Remotes und keine deprecated APIs.
  - `init.client.luau` liegt außerhalb der Ownership-Liste. Die eine Zeile ist nötig und im PR-Hinweis erwähnt.
  - Die Shared-Änderungen in `FlightConfig` sind für den PR-Text notiert.
- **Scope:** Es gibt keinen Mehrumfang. Unverwundbarkeit und Konter-Haken sind nicht gebaut.
- **IP:** Es kommen keine Original-Namen oder -Inhalte vor.

#### Mängel

**Kritisch**
- **M1 – Haken-Tempo wird zu Schub-Tempo (Boden und Segelabstieg). Im Segelabstieg verletzt das den T-004-Deckel von 115.**
  - Ort Segelabstieg: `src/client/Movement/Boost.luau:176-177`.
    - `current` ist dort das waagrechte Ist-Tempo, während eines Hakens also 140.
    - Daraus folgt `horizontalSpeed = max(min(110, capped), 140) = 140`.
    - Der Schub läuft dann 0,6 s mit ≈ 140,5 gesamt, obwohl `maxBoostSpeed()` = 115 gilt. Danach läuft er mit `Dive.RecoverRate` 60 etwa 2 s aus.
    - Strecke grob: ≈ 240 Studs statt ≈ 164 Studs mit einem normalen Segel-Schub.
  - Ort Boden: `src/client/Movement/Boost.luau:143-144`.
    - `before` ist das Haken-Tempo 140, also wird der Schub `max(110, 140) = 140`.
    - Er hält 140 für 0,6 s und baut dann mit `OverspeedDecel` 100 ab (≈ 1,24 s).
    - Haken plus Schub am Boden ergibt so ≈ 195 Studs statt ≈ 125 Studs mit Schub allein. Der schnelle Haken-Auslauf (450) entfällt dabei.
    - Derselbe Weg öffnet sich nach dem Landen während eines Luft-Hakens (M2).
  - Die Exploit-Liste der Umsetzung prüft „Haken + Schub“ nur im Flug.
  - **Lösung:**
    - Segelabstieg: `current = math.min(current, FlightController.GetDashHeldSpeed() or math.huge)`. Zusätzlich `horizontalSpeed` auf `capped` begrenzen, damit der 115-Deckel unabhängig vom Ist-Tempo gilt.
    - Boden: Mit `carry` (Tempo vor dem Stoß) gilt `before = math.min(before, carry.limit)`.
    - Alternative: kein Schub, solange `Dash.IsDashing()` oder der Haken-Auslauf läuft. Das kostet dann keine Energie.
    - Prüfschritt ergänzen: Haken und sofort Schub in jedem Zustand. Danach höchstens Schub-Tempo des Zustands, im Segelabstieg ≤ 115.

**Wichtig**
- **M2 – Landen während eines Luft-Hakens: Statt mit 450 läuft das Tempo mit 100 aus („Haken-Rutschen“).**
  - Ort: `src/client/Movement/Boost.luau:352-356` (`carry` mit `fast = false`) und `src/client/Movement/GroundMovement.luau:318` (`Enter` setzt `exitRate = nil`).
  - Ablauf: Man fliegt knapp über dem Boden, drückt Q (seitlich oder schräg nach unten) und landet per Doppeltipp (`foldOrLand` → `landOnGround`). Der Bodengang übernimmt bis zu 140 waagrecht und baut sie mit `Walk.OverspeedDecel` 100 ab.
  - Folgen:
    - Ergebnis: ≈ 1,24 s Rutschen und ≈ 97 Studs statt ≈ 22 Studs Auslauf. Ein Boden-Haken ist damit 2- bis 3-mal so weit wie vorgesehen.
    - Das widerspricht dem Umfang: „Ende … mit `Dash.EndDecel` … in **allen** Zuständen gleich“.
    - Abheben danach: `fast` ist false, also läuft der Auslauf mit 171 statt 450.
    - Der Fall steht als Annahme 5 in der Umsetzung, ist aber kein vertretbares Verhalten. Zusammen mit M1 wird daraus ein Schub mit 140.
  - **Lösung:**
    - `Boost.NoteDashAir` merkt sich zusätzlich `dashTailUntil`.
    - Bei Luft → Ground innerhalb dieses Fensters gilt `carry.fast = true`. Der Bodengang bekommt die Auslauf-Rate `Dash.EndDecel`, etwa über einen neuen Parameter für `GroundMovement.Enter` oder `GroundMovement.SetExitRate(rate)`. Bereich Patrick.
    - Prüfschritt ergänzen: Luft-Haken knapp über dem Boden und Landen. Das Bodentempo fällt dann in ≤ 0,35 s auf Lauftempo.
- **M3 – Die Kraftanhebung im Boden-Auslauf drückt auch gegen Gegner und Teile, nicht nur beim Bremsen.**
  - Ort: `src/client/Movement/GroundMovement.luau:216-220`. Dazu die Konstante `EXIT_FORCE_HEADROOM` in `:43`.
  - Die Anhebung gilt, solange `exitRate` gesetzt ist, also ≈ 0,28 s. Sie wirkt in jede Richtung der Ebene.
  - Wenn das Soll über dem Ist liegt (man läuft in einen Gegner oder in ein unverankertes Teil), drückt die Constraint mit bis zu 675 × Masse statt 150 × Masse.
  - Die Blockade-Erkennung greift erst nach 0,15 s. Gibt das Hindernis nach, so dass die Lücke unter 8 Studs/s bleibt, greift sie gar nicht.
  - Teile in Spielernähe gehen per Auto-Ownership an diesen Client und lassen sich so wegschleudern. Bei 4v4 ist das ein ungewollter Knockback ohne Kampfsystem.
  - Das Zurücksetzen ist sicher: Die Kraft wird jeden Frame aus `exitRate` neu berechnet, und `Enter`, `Exit`, `Reset`, Sitzen/Ragdoll sowie `exitRate = nil` unter Lauftempo führen zurück auf `Walk.MaxForce`.
  - `EXIT_FORCE_HEADROOM` ist ein Balancing-Wert (Schiebekraft) im Code. Laut CLAUDE.md gehört er in die Daten.
  - **Lösung:**
    - Die erhöhte Kraft nur verwenden, wenn gebremst werden muss: Ist längs der Bewegung ≥ Soll, also `actualHorizontal(root):Dot(unit) >= velocity.Magnitude`. Sonst gilt `Walk.MaxForce`.
    - Den Faktor als `Walk.ExitForceHeadroom` nach `FlightConfig` (shared) verschieben.
    - Im Playtest prüfen: Boden-Haken in ein unverankertes Teil und in einen zweiten Spieler. Kein Wegschleudern.
- **M4 – Balance 4v4 (Planner-Entscheidung, kein Umsetzungsfehler): Haken-Spam vorwärts ist eine kostenlose Reise-Beschleunigung.**
  - Ort: Umfang und `src/shared/Data/FlightConfig.luau` (`Dash`). Im Code: `src/client/Movement/Dash.luau:104-107`, die Richtung darf die Flugrichtung sein.
  - Rechnung: Mit Q + W jede Sekunde ergibt sich ein Zyklus aus 0,2 s mit 140 (28 Studs), dem Auslauf 140 → 60 (0,18 s, ≈ 18 Studs) und 0,62 s mit 60 (≈ 37 Studs).
  - Das macht ⌀ ≈ 83 Studs/s aus dem Stand (+38 %), ohne Energie.
  - Zum Vergleich im GDD (Schwung-Modell, Rechnung):
    - Anfänger mit voller Schub-Uptime ⌀ ≈ 79 Studs/s.
    - Profi-Vorteil durch Schwung 15–30 %.
  - Mit Schwung 85 kommt der Haken-Spam auf ⌀ ≈ 96 Studs/s.
  - Das liegt über dem Rahmen „Schwung und Schub multiplizieren keinen Vorteil“.
  - **Vorschlag an Planner und Patrick:** Eine der folgenden Optionen wählen und im GDD festhalten.
    - F3 neu entscheiden (`EnergyCost` > 0).
    - Kein Haken-Anteil in Flugrichtung, etwa nur der Querteil oder vorwärts gedeckelt.
    - Längere Abklingzeit.
    - Das Verhalten bewusst akzeptieren.
  - Allein blockiert dieser Punkt die Umsetzung nicht.

**Kosmetisch**
- **K1 – Prüfschritt 2 (`docs/tasks/T-007-haken.md:137`): Bei gehaltenem W geht Q + D diagonal.**
  - Mit W + D zeigt die Eingabe nach vorn-rechts (45°).
  - Der Auslauf von 140 diagonal auf 82,5 vorwärts dauert ≈ 0,22 s, nicht 0,36 s. Die 0,36 s gelten nur für einen reinen Rechts-Haken.
  - Lösung: Zahl korrigieren oder „W kurz loslassen, Q + D“ vorgeben. Das Kriterium im Umfang ebenso präzisieren.
- **K2 – Prüfschritt 7 (`docs/tasks/T-007-haken.md:143`) und `src/client/Movement/Dash.luau:165`: Seitenweg und Gleitbewegung im Segelabstieg.**
  - Die 28 ±4 Studs gelten nur für die Impulsphase. Insgesamt sind es ≈ 50 Studs (Auslauf 140 → Segel-Ziel in ≈ 0,28 s).
  - Die Vorwärts-Gleitbewegung (20 Studs/s) wird während des Stoßes ersetzt, nicht addiert. Das Kriterium sagt „zusätzlich zur Vorwärts-Gleitbewegung“.
  - Lösung: Den Prüfschritt präzisieren (Impulsphase 28, gesamt ≈ 50). Ob die Gleitbewegung erhalten bleiben soll, entscheidet Planner. Falls ja: Haken-Vektor = Seitenrichtung × 140 + Gleitanteil, gedeckelt.
- **K3 – Annahme 6 (`:112`) und Prüfschritt 16 (`:153`): Rechnung falsch.**
  - Q + W bei 85: Der Auslauf 140 → 82,5 dauert nur ≈ 0,13 s, der Verfall läuft also ≈ 0,72 s × 5 = 3,6 pro Zyklus.
  - Erwartung damit: 82,5 / ≈ 77 / ≈ 72, nicht 82,5 / 80 / 78.
  - Bei kleinem Überschuss verlängern Ketten den Schwung. Bei 10 Überschuss verliert eine Kette ≈ 3,2 pro s statt 5. Mit Q + S (Auslauf ≈ 0,49 s) dauert der Schwung etwa doppelt so lange.
  - Das ist kein Aufbau, aber „hält nicht mehr als Fliegen ohne Haken“ stimmt nicht. GDD-konform ist es vermutlich („Ketten halten das Tempo“), Planner sollte es bestätigen.
  - Lösung: Text und Zahlen korrigieren.
- **K4 – Prüfschritt 1 (`:136`): Die Eingabe muss nach dem Druck losgelassen werden.**
  - „< 1 Stud/s nach 0,31 s“ gilt nur, wenn D losgelassen wird. Mit gehaltenem D läuft der Haken auf 60 nach rechts aus.
  - Lösung: „D nach Q loslassen“ ergänzen.
- **K5 – `src/client/Movement/Dash.luau:225`: `IsDashing` endet vorzeitig nur im Flug.**
  - Im Segelabstieg beendet eine Kehre den Override, und am Boden verwirft Sitzen oder Ragdoll den Impuls. `IsDashing` bleibt dann bis zu 0,2 s true.
  - Für die späteren i-frames ist das relevant.
  - Lösung: Die Override-Prüfung auf `dashState ~= "Ground"` ausweiten. Für den Boden eine Abfrage nach dem Muster `GroundMovement.IsImpulseActive()` ergänzen.
- **K6 – `src/client/Movement/Dash.luau:206`: Das Ergebnis von `Boost.SpendEnergy` wird ignoriert.**
  - Ist `alive` in Boost schon false, läuft der Haken trotzdem und kostet nichts. Das ist praktisch irrelevant (Kosten 0, gleiche Session-Rückrufe).
  - Lösung: Das Ergebnis prüfen oder den Abzug vor dem Auslösen reservieren.
- **K7 – Umsetzungstext (`:80`): „`SetActive(false)` löscht `exitHold` (K-R2-2)“ ist irreführend.**
  - Die Zeile existierte schon, im Diff ist nur ein Kommentar dazugekommen.
  - Lösung: Den Text korrigieren.

#### Auflagen für Runde 2
- M1–M3 beheben und die Prüfanleitung um die neuen Prüfschritte ergänzen (Haken plus Schub je Zustand, Landen im Haken, Schieben).
- M4 von Planner und Patrick entscheiden lassen.
- K1–K4 und K7 in der Task-Datei korrigieren.
- Vor der Freigabe des PRs ist ein Playtest nötig. Bisher ist kein Kriterium im Spiel geprüft, auch nicht die physische Wirkung der Bodenkraft (Annahme 9).

### Review Runde 2 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: Commit 43eba6d gegen 696989e, also `Boost`, `Dash`, `GroundMovement`, `FlightConfig` und die Task-Datei. Es gab wieder **kein Studio-MCP**
und keinen Playtest, alle Urteile sind statisch. `rojo build -o .../scratchpad/t007r2.rbxlx` läuft ohne Fehler durch.
Die Reihenfolge stimmt: `MovementState.setState` ruft `GroundMovement.Enter` **vor** den `OnChanged`-Rückrufen auf. `LimitSpeed` greift beim Landen also auf einen aktiven Bodengang zu.

#### Mängel aus Runde 1
| # | Stand | Begründung |
|---|---|---|
| M1 | behoben | Segelabstieg: `current` ≤ `GetDashHeldSpeed()`, die Basis ist auf `capped` begrenzt. Haken plus Schub ergibt dann 110 waagrecht beim Segeln, im Sturz 115 gesamt. Boden: Bei `carry.fast` gilt `before ≤ carry.limit`, der Schub startet also mit 110. Prüfschritte 19–21 rechnen richtig (≈ 125 bzw. ≈ 164 Studs). |
| M2 | teilweise | Das Rutschen ist weg, dafür schneidet die Landung das Tempo jetzt hart ab, siehe R2-1. `dashTailUntil` und `carry.fast` sind korrekt gesetzt und werden zurückgesetzt: bei Schub, Landung und Respawn. |
| M3 | behoben | Die Kraft steigt nur bei `exitRate` und Ist ≥ Soll. Beim Schieben (Soll > Ist) gilt `Walk.MaxForce`. Der Faktor steht als `Walk.ExitForceHeadroom` in der Config, mit Assert. Physisch ist das nicht verifiziert (Prüfschritte 5 und 23). |
| M4 | behoben, **von Patrick bestätigt** | Der Haken ist nur ein Ausweichmanöver, `Dash.ForwardFactor` bleibt 0. Damit ist Annahme 11 entschieden. Mit 0 bleibt vom Haken-Spam kein Tempo-Werkzeug. Zu Werten zwischen 0 und 1 siehe R2-2. |
| K1 | behoben | Prüfschritt 2 rechnet für einen reinen Rechts-Haken: 0,36 s stimmt. Eine Rest-Bedingung steht in R2-4. |
| K2 | behoben | Prüfschritt 7 und Annahme 12 sind präzisiert. Ob die Gleitbewegung erhalten bleiben soll, entscheidet weiter der Planner. |
| K3 | behoben | 82,5 / 78 / 74 nachgerechnet und richtig (Q + W + D, Auslauf 0,36 s, Verfall 2,45 pro Zyklus). |
| K4 | behoben | – |
| K5 | behoben | Boden: `IsImpulseActive`, Segelabstieg: `IsSpeedOverrideActive`, dazu der Schub-Start (`OnStarted`). |
| K6 | behoben | Reservieren und Erstatten ist umgesetzt. Ein Rest steht in R2-5. |
| K7 | behoben | – |

#### Neue Teile ohne Mangel
- **`IsImpulseActive`** ist korrekt: `active and override ~= nil`. Das Sitzen-, Ragdoll-, `Exit`- und `Reset`-Verhalten löscht `override`.
- **`RefundEnergy`** ist korrekt: `setEnergy` begrenzt auf `MaxEnergy`, bei Kosten 0 passiert nichts.
- **`ForwardFactor` = 0 und die Bezugsrichtung:**
  - Flug: 3D-Ist-Tempo, im Stand (< 1 Stud/s) die Kamera.
  - Boden und Segelabstieg: waagrechtes Tempo bzw. die waagrechte Kamerarichtung.
  - Q + W allein (`pureForward`) geht nach hinten, Q + W + D rein seitlich.
  - Q + W + Leertaste geht im Geradeausflug rein nach oben. Im Stand geht der Haken senkrecht zur Kamera, nach oben und leicht zurück. Das ist plausibel.
  - Bei senkrechtem Blick am Boden ist die Bezugsrichtung der Nullvektor, die Richtung bleibt dann ungeändert. Kein Fehler.
- **Haken-Spam nachgerechnet** (Annahme 11): Mit Q + D bei W, D sofort losgelassen, ergeben sich vorwärts ≈ 39 Studs/s und seitlich ≈ 49 Studs/s. Das stimmt.
  - Der **resultierende** Versatz liegt aber bei √(39² + 49²) ≈ 63 Studs/s, und zwar schräg.
  - Bestes Muster: Tempo längs A, Haken quer nach B, Auslauf zurück auf A. Das ergibt ≈ 64 Studs/s in fester Richtung, also ≈ +4–7 % gegenüber 60.
  - Der Haken muss immer senkrecht zur aktuellen Bewegung oder nach hinten gehen. Dadurch bringen weder Zickzack noch der Trick „erst senkrecht steigen, dann Q + W + Leertaste“ mehr; der Trick liegt bei ≈ 51 vorwärts.
  - Gegenüber +38 % in Runde 1 ist das unkritisch. Den Satz „nicht schneller als normales Fliegen“ siehe R2-6.
- **Keine Regressionen gefunden:**
  - Flug-Schub, T-004 und T-006 sind unberührt.
  - `GroundMovement.step` ändert sich nur in der Kraftzeile.
  - Ein Boden-Schub ohne Haken (`carry.fast` = false) ist unverändert.
  - Die Abklingzeit wird erst nach erfolgreichem Start gesetzt.
- **Neue Exploit-Pfade:** keine gefunden.
  - Geprüft: Haken plus Schub je Zustand.
  - Landen bzw. Aufsetzen aus Flug und Segelabstieg im Haken, danach Abheben.
  - Schub zwischen Haken und Landung (`dashTailUntil` wird gelöscht, `tailUntil` des Schubs übernimmt).
  - Kehre bzw. Sitzen im Stoß.
  - Haken-Spam mit wechselnder Bezugsrichtung.
- Unverändert geblieben (geprüft): A1, W2–W5, K1, das T-103-Ausklinken, die T-105-Bodenlogik außer der Kraftzeile (M3), die T-004- und die T-006-Regeln.
- **Ownership, Konventionen, IP:**
  - Es wurden nur Patricks Bereiche und `src/shared` (für den PR notiert) geändert.
  - `--!strict` ist gesetzt.
  - `MOVING_SPEED` ist eine numerische Schwelle und kein Balancing-Wert. Das ist vertretbar.
  - Es gibt keine Original-Namen.
- **Scope:** `ForwardFactor` geht über den Task hinaus. Patrick hat es zu M4 bestätigt (Wert 0), für den PR ist es dokumentiert.

#### Mängel Runde 2

**Wichtig**
- **R2-1 – Landen im Luft-Haken schneidet das Tempo jetzt hart ab, statt es weich auslaufen zu lassen.**
  - Ort: `src/client/Movement/GroundMovement.luau:426-430` (`LimitSpeed`) und `src/client/Movement/Boost.luau:380`.
  - `LimitSpeed` setzt Soll **und** `AssemblyLinearVelocity` in einem Schritt von bis zu 140 auf `carry.limit` (60 bzw. 60 + Schwung).
  - Das verletzt den Umfang („Ende = weich … **kein abruptes Abschneiden**“) und GDD F22 (der waagrechte Schwung bleibt bei der Landung).
  - Der Sprung-Zähler sieht es nicht: Das Soll wird außerhalb von `step` geändert, und `previous` ist dann schon der begrenzte Wert.
  - Prüfschritt 22 erwartet ≈ 22 Studs und ≤ 0,35 s. Das wäre der weiche Auslauf 140 → 16 mit 450 (0,28 s, ≈ 21 Studs). Der Code liefert dagegen einen Sprung auf 60 und dann 60 → 16 in ≈ 0,1 s mit ≈ 4 Studs. Erwartung und Code passen nicht zusammen.
  - Die Begrenzung ist auch nicht nötig: Das Abheben sichert schon `carry` (Grenze 60 + Schwung, `fast` mit 450). Das Tempo am Boden ist dann wie beim Boden-Haken Haken-Tempo, das mit 450 abgebaut wird.
  - **Lösung:** Beim Landen im Haken nur die Auslauf-Rate setzen, also `GroundMovement.SetExitRate(Dash.EndDecel)`, ohne Betrag und `AssemblyLinearVelocity` zu ändern. Die Kraftanhebung aus M3 greift dann beim Bremsen von selbst. Prüfschritt 22 bleibt so wie er ist.

**Kosmetisch**
- **R2-2 – `ForwardFactor` zwischen 0 und 1 wirkt nicht monoton. Bei reinem W ergibt jeder Wert > 0 den vollen Vorwärts-Haken.**
  - Nach Patricks Bestätigung (Wert bleibt 0) als **Kosmetisch** eingestuft. Mit 0 ist das Verhalten korrekt; es betrifft nur späteres Tunen.
  - Ort: `src/client/Movement/Dash.luau:76-87`.
  - Ursache: Die skalierte Richtung wird neu normiert (`scaled.Unit`). Bei Q + W bleibt nur der Vorwärtsanteil übrig, also wieder 140 vorwärts, egal ob der Faktor 0,1 oder 1 ist.
  - Bei Q + W + D und Faktor 0,5 ergibt sich ≈ 63 vorwärts, also **weniger** als bei Q + W allein.
  - Als Stellschraube taugt der Wert so nur für 0 und 1. Die Config-Beschreibung („Faktor auf den Vorwärtsanteil“) trifft nicht zu.
  - **Lösung:** Den Vorwärtsanteil der Haken-**Geschwindigkeit** skalieren, ohne neu zu normieren: `velocity = Speed × (dir − ref × fwd × (1 − factor))`. Den Seitenanteil dabei nicht verkleinern. Bei reinem W gilt dann `factor × Speed`, darunter der Rückfall „nach hinten“ wie heute.
  - Einfachste Lösung jetzt: im Assert nur 0 oder 1 zulassen und den Wert als Schalter beschreiben.
- **R2-3 – `pureForward` funktioniert nur mit Tastatur** (`src/client/Movement/Dash.luau:76-78`, `:110`, `:146`).
  - Ein Analogstick (T-008) liefert bei „W“ fast nie `move.X == 0`. Der kleine Rest quer wird neu normiert und ergibt einen vollen Seiten-Haken in eine zufällige Richtung.
  - Lösung: Den Vergleich mit einer Totzone machen (z. B. `math.abs(move.X) < Descent.InputThreshold` oder ein eigener Wert in `InputConfig`), oder die Lösung aus R2-2 übernehmen. Spätestens mit T-008 erledigen.
- **R2-4 – Prüfschritte 2, 16 und 24 (`docs/tasks/T-007-haken.md:171`, `:188`, `:199`): D nach dem Druck loslassen.**
  - Wer D hält, lenkt nach dem Auslauf im Schwung-Modus schräg. Das kostet Kurvenverlust (45° ≈ −21 % Überschuss) bzw. verschiebt das Auslaufziel.
  - Dann passen weder 82,5 noch 78 / 74 noch 39 Studs/s vorwärts.
  - Lösung: „D nur mit Q antippen, W halten“ ergänzen.
- **R2-5 – Ein abgelehnter Haken bei Kosten > 0 verzögert die Regeneration** (`src/client/Movement/Boost.luau:274`, `Dash.luau:247-252`).
  - `SpendEnergy` setzt `lastEndedAt`, `RefundEnergy` nimmt das nicht zurück. Jedes Q bei gehaltenem X verschiebt die Regeneration um 0,8 s.
  - Bei Kosten 0 hat das keine Wirkung.
  - Lösung: `lastEndedAt` beim Erstatten wiederherstellen, oder Abzug und Regenerationspause erst nach dem erfolgreichen Start setzen.
- **R2-6 – Annahme 11 (`:139`): Die Aussage „nicht schneller als normales Fliegen“ gilt nur für den Vorwärtsanteil.**
  - Schräg beträgt der Versatz beim Spam ≈ 63–64 Studs/s, also +4–7 %.
  - Das ist unkritisch, sollte aber so im Text stehen.

#### Auflagen für Runde 3
- R2-1 beheben.
- R2-2 bis R2-6 sind optional, R2-3 spätestens mit T-008.
- M4 und Annahme 11 sind entschieden (Patrick: nur Ausweichmanöver, `ForwardFactor` = 0). Offen ist nur noch K2 (Gleitbewegung im Segelabstieg) beim Planner.
- Vor der Freigabe des PRs ist ein Playtest nötig, mit den Prüfschritten 1–25, besonders 5, 22 und 23 (Bodenkraft).

### Review Runde 3 (2026-12-16)
Urteil: **FREIGEGEBEN** (mit Auflagen, siehe unten)

Geprüft: Commits da7cac0 und 007b8fa gegen 69a7b1b, also `Boost`, `Dash`, `GroundMovement`, `FlightConfig` und die Task-Datei. Es gab wieder
**kein Studio-MCP** und keinen Playtest, alle Urteile sind statisch. `rojo build -o .../scratchpad/t007r3.rbxlx` läuft ohne Fehler durch.
`LimitSpeed` wird nirgends mehr verwendet.

#### Mängel aus Runde 2
| # | Stand | Begründung |
|---|---|---|
| R2-1 | behoben | `GroundMovement.SetExitRate` (`GroundMovement.luau:420`) setzt nur `exitRate`. Betrag und `AssemblyLinearVelocity` bleiben (F22). Aufruf in `Boost.luau:383`, nach `GroundMovement.Enter` (dort war `setState` schon in Runde 2 in der richtigen Reihenfolge). Rechnung: 140 → 16 mit 450 dauert 0,28 s, ≈ 21 Studs. 450 < 600, also kein Treffer im Sprung-Zähler. |
| R2-2 | behoben | Der Assert erlaubt nur 0 oder 1, der Config-Kommentar beschreibt den Wert als Schalter. Patrick hat 0 bestätigt. |
| R2-3 | behoben | `Dash.InputDeadzone` (0,3, Assert (0, 1)) in `Dash.luau:109` und `:147`. Bei Tastatur unverändert. |
| R2-4 | behoben | Die Prüfschritte 2, 16 und 24 sagen jetzt „D nur mit Q antippen, W gehalten“. |
| R2-5 | behoben | `lastEndedBeforeSpend` (`Boost.luau:274`, `:284`). Bei Kosten 0 passiert weder Abzug noch Rücknahme, also kein Effekt. |
| R2-6 | behoben | Annahme 11 nennt +4–7 % schräg. |
| K2 | entschieden (Orchestrator) | Die Gleitbewegung pausiert in der Impulsphase. Prüfschritt 7 und Annahme 12 passen dazu. |

#### Geprüfte Schwerpunkte
- **M1 hält weiterhin.**
  - Landen im Haken setzt `carry.fast = true`. Ein Schub im Auslauf nimmt deshalb `before = min(before, carry.limit)`.
  - `carry.limit` = max(60 + gemerkter Schwung, 16), also ≤ ≈ 96. Der Schub startet damit mit `max(110, …)` = 110.
  - Sein `SetImpulse` setzt `exitRate = nil`. Danach baut er wie jeder Boden-Schub mit `OverspeedDecel` 100 ab.
  - Boden-Haken plus Schub und Segelabstieg plus Schub sind gegenüber Runde 2 unverändert, also weiter in Ordnung.
- **`SetExitRate` und die T-105-Logik:**
  - Überschuss-Abbau: Im Zweig `speed > walk` gilt `exitRate` statt `OverspeedDecel`. Unter Lauftempo setzt der Zweig `exitRate = nil`, die Rate kann also nicht hängen bleiben.
  - Blockade: Sie greift unverändert. Das begrenzte Soll fällt unter Lauftempo, damit endet die Rate.
  - Zurückgesetzt wird die Rate bei `Enter`, `Exit`, `Reset`, `ApplyImpulse`, `SetImpulse` und bei Sitzen/Ragdoll.
  - M3: Die erhöhte Kraft greift nur bei Ist ≥ Soll. Nach der Landung bremst sie, beim Schieben gilt `Walk.MaxForce`.
- **Keine neuen Exploits und keine Regressionen gefunden.**
  - Geprüft: Landen und Aufsetzen aus Flug und Segelabstieg im Haken, danach Schub bzw. Abheben (`carry.fast` mit 450).
  - Haken-Spam mit Totzone.
  - Abgelehnter Haken bei Kosten > 0.
  - Flug-, Schub- und Kehre-Pfade sind gegenüber Runde 2 nicht angefasst.
  - A1, W2–W5, K1, das T-103-Ausklinken, die T-105-Bodenlogik (außer der bekannten Kraftzeile aus M3 und der neuen Rate) sowie die T-004- und T-006-Regeln sind unverändert.
- **Prüfschritte:** Die Rechnungen stimmen.
  - 2: 0,36 s und 82,5.
  - 16: 82,5 / 78 / 74.
  - 19–21: 110, ≤ 115, ≈ 125 bzw. ≈ 164 Studs.
  - 22: ≈ 21 Studs in ≤ 0,35 s, ohne Sprung.
  - 24: 39 Studs/s vorwärts, 49 seitlich, 63–64 schräg.
- **Konventionen, Ownership, IP:**
  - Es wurden nur Patricks Bereiche und `src/shared` geändert. Für den PR notiert sind `InputDeadzone`, die Bedeutung von `ForwardFactor` und `ExitForceHeadroom`.
  - `--!strict` ist gesetzt, es gibt keine Magic Numbers.
  - Es kommen keine Original-Namen vor.

#### Restliche Punkte (nicht blockierend)
- **R3-1 (Kosmetisch / Risiko):** `Boost.luau:377-384`. Das Haken-Fenster (`dashTailUntil`, 0,2 s + Speed/450 ≈ 0,51 s) gilt ab dem Haken-Start, auch wenn der Auslauf schon fertig ist.
  - Landet man in diesem Fenster mit normalem Flugtempo (z. B. 60 bzw. 82,5 mit Schwung), baut das Bodentempo mit 450 statt mit 100 ab. Der Landeschwung ist dann nach ≈ 0,1–0,15 s weg statt nach ≈ 0,5 s.
  - Das ist nie ein Gewinn, nur etwas strenger. Gegen das Haken-Fenster sehr kurz vor dem Aufsetzen ist es kaum zu unterscheiden.
  - Optional: das Fenster am tatsächlichen Auslauf-Ende festmachen (`FlightController.GetDashHeldSpeed() ~= nil` beim Landen).
- **R3-2 (Kosmetisch):** Die Kopfzeile der Task-Datei stand nach Runde 2 schon auf `umgesetzt`. Bei FREIGEGEBEN ist das jetzt `freigegeben`.

#### Auflagen
1. **Playtest vor dem Merge**, mit den Prüfschritten 1–25. Bisher ist kein Kriterium im Spiel geprüft. Besonders wichtig sind:
   - 5 und 23: Reicht die Bodenkraft für ≤ 0,35 s Auslauf, ohne dass Gegner oder Teile geschoben werden (M3)?
   - 22: Landen im Haken ohne Tempo-Sprung.
   - 19–21: Haken plus Schub.
   - „Keine Errors/Warnings“.
   - Schlägt 5 oder 23 fehl, gehen `Walk.ExitForceHeadroom` bzw. `Walk.MaxForce` an den Planner.
2. Den PR-Text mit den Shared-Änderungen in `FlightConfig` (siehe „Hinweise für den PR-Text“) und der Zeile in `init.client.luau` (außerhalb der Ownership-Liste) erstellen.
3. Merge-Reihenfolge: zuerst T-004 und T-006, dann T-007 (gestapelt).
4. Die GDD-Nachträge aus den Notizen für den Planner einpflegen: F25-Ergänzungen, M4 „nur Ausweichmanöver“ und K2 „Gleitbewegung pausiert“.
