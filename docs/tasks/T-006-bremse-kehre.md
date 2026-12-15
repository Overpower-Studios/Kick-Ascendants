# T-006: Vollbremsung und Kehre

- **Status:** in-arbeit
- **Owner:** Patrick
- **Branch:** feature/T-006-bremse-kehre
- **Abhängig von:** T-003 (Kehre dreht die Kamera), T-004 (Bremse muss laufenden Schub abbrechen; T-004 bringt T-101–T-105 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-je-zustand

## Ziel
Der Spieler kann aus vollem Tempo sehr schnell anhalten (Vollbremsung) und sich blitzschnell um 180° drehen (Kehre),
um z. B. einem Verfolger entgegenzufliegen.

## Umfang
- **Vollbremsung** (Taste X), **nur im Zustand `Flight`** (Annahme GDD F11d; in `Ground`/`Descent` ohne Wirkung):
  **stetige** starke Verzögerung (Annahme GDD F23) mit der Rate `Move.BaseSpeed / Brake.TimeToStop`
  (240 Studs/s²) über die Ziel/Rate-Schnittstelle aus T-104 – **nicht** über `SetSpeedOverride(0, …)`, das wäre
  ein Tempo-Sprung. Beendet einen laufenden Schub (der Abbau startet beim aktuellen Tempo). Solange die Taste
  gehalten wird, ist das Ziel 0 (Bewegungseingabe ignoriert); Loslassen gibt die Steuerung frei.
- **Kehre** (Taste R), **in allen Zuständen** (Annahme GDD F11c): Kamera-Yaw und Charakter drehen sich in
  `Turn.Duration` um 180° um die Hochachse (gleichmässig interpoliert, Neigung bleibt). Abklingzeit `Turn.Cooldown`.
  Die Kehre ändert den Zustand nie.
  - **Flug** (Annahme GDD F24): Die Richtung von `currentVelocity` dreht sich zusammen mit der Kamera um die
    Hochachse, der Betrag bleibt erhalten. Das ist ein **Impuls** (bewusst schnelle Richtungsänderung) und wird als
    solcher markiert (T-104). Schwung-Modell (T-106): Der Überschuss schrumpft dabei um `Turn.ExcessLoss` (61 %, wie
    eine normale 180°-Kurve), damit die Kehre die Kurvenkosten nicht umgeht.
- Die Vollbremsung vernichtet den Überschuss vollständig (sie bremst stetig bis 0).
  - **Bodengang und Segelabstieg:** Nur Blick und Charakter drehen; die Bewegung folgt der neuen Kamerarichtung
    über die normale Trägheit des Zustands (kein Impuls).
- Beide Aktionen als Aktionen in `FlightInput` („Brake“, „Turn“).
- **Nicht** Teil dieses Tasks: Controller/Touch-Belegung, Effekte/Sounds.

## Betroffene Dateien (geplant)
- `src/client/Movement/BrakeAndTurn.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/client/Camera/FlightCamera.luau` (nur Nutzung der Dreh-Schnittstelle aus T-003, falls Anpassung nötig)

## Akzeptanzkriterien (im Playtest prüfbar)
Sprung-Zähler aus T-104 vor jedem Test zurücksetzen; er muss bei allen Kriterien 0 bleiben.
- [ ] Aus 60 Studs/s: X → stetiger Abbau, < 1 Stud/s nach 0,25 ±0,05 s (Bremsweg ≈ 7,5 Studs).
- [ ] Während eines Schubs (110 Studs/s): X → `IsBoosting` wird `false`, stetiger Abbau, < 1 Stud/s nach 0,46 ±0,07 s.
- [ ] X gehalten + W gedrückt: Spieler bleibt stehen; X loslassen bei gehaltenem W: Spieler beschleunigt normal.
- [ ] R: Blickrichtung ist nach 0,2 ±0,05 s um 180 ±2° gedreht (Debug-Overlay oder Kamera-Yaw im Overlay), Neigung unverändert.
- [ ] R während Flug mit 60 Studs/s nach Norden: nach 0,2 ±0,05 s fliegt der Spieler mit 60 ±3 Studs/s nach Süden; der Tempo-Betrag fällt während der Drehung nie unter 55 Studs/s.
- [ ] R im Flug mit 85 Studs/s Schwung: danach 69,8 ±2 Studs/s in Gegenrichtung (Überschuss 25 → 9,8).
- [ ] Bodengang, W gehalten + R: Bewegung kehrt über die Boden-Trägheit um (≈ 0,5 s, stetig), kein Impuls.
- [ ] R zweimal innerhalb 0,5 s: zweiter Druck wird ignoriert; nach > 0,5 s funktioniert er wieder.
- [ ] Bodengang, W gehalten + R: Blick nach 0,2 ±0,05 s um 180 ±2° gedreht, Spieler läuft danach in die neue Richtung, Zustand bleibt `Ground`.
- [ ] Segelabstieg + R: Drehung wie oben, Zustand bleibt `Descent`, Sinkrate unverändert.
- [ ] X im Bodengang und im Segelabstieg: keine Wirkung (Tempo und Zustand unverändert).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Brake.TimeToStop | 0,25 s (definiert die Rate ab Grundtempo: 240 Studs/s²) | Recherche-Vorschlag (Tuning) |
| Turn.Duration | 0,2 s | Recherche-Vorschlag (Tuning) |
| Turn.Cooldown | 0,5 s | Planner (Tuning) |
| Turn.ExcessLoss | 0,61 (Anteil des Überschusses) | Planner (= 1 − e^(−0,3·π), wie normale 180°-Kurve) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Stand:** umgesetzt, **nicht im Studio getestet** (Auftrag: kein Studio-MCP). Statisch geprueft, `rojo build` erfolgreich
(`rojo build -o .../scratchpad/t006.rbxlx`, keine Fehler). Alle Akzeptanzkriterien sind unten nur als **Erwartung** mit Pruefschritten
eingetragen und **nicht abgehakt**; sie muessen im Playtest geprueft werden.

### Geaenderte Dateien
- `src/client/Movement/BrakeAndTurn.luau` (neu): Eingabe/Ablauf von Vollbremsung und Kehre, Debug-Zeile im Overlay.
- `src/client/Movement/FlightController.luau`: neu `SetBrake(rate?)`, `IsBraking()`, `TurnVelocity(angle, excessFactor)`;
  Feld `brakeRate` (von `SetActive` geloescht); Bremse im `step()`.
- `src/client/Movement/Boost.luau`: neu `Boost.Cancel()`; `Boost.Trigger` startet im Flug keinen Schub, solange X gehalten/Bremse aktiv.
- `src/client/Movement/FlightInput.luau`: Taste R meldet `NotifyActionPressed("Turn")` (X wird als gehaltene Taste per `IsActionDown("Brake")` gelesen).
- `src/client/init.client.luau`: `BrakeAndTurn.Start()` nach `Boost.Start()`.
- `src/shared/Data/FlightConfig.luau` (shared): `Turn.ExcessLoss = 0.61` (Typ + Wert) und ein Assert fuer Brake/Turn.
- `src/client/Camera/FlightCamera.luau`: **unveraendert** (die vorhandene `AddRotation`-Schnittstelle reicht).

### Umsetzung (Kern)
- **Vollbremsung:** Pro Frame (Heartbeat) gilt X gehalten + Zustand `Flight` -> `FlightController.SetBrake(BaseSpeed / TimeToStop = 240)`.
  Im `step()` setzt die Bremse Ziel 0 und Rate 240 (normale Rampe `moveToward`, **kein** `SetSpeedOverride(0)`, kein Sprung) und
  verwirft dabei Override, Auslauf (`exitRate`/`exitHold`) und Blend. Die Bremse hat Vorrang vor Eingabe, Hop und Zustands-Ziel.
  Loslassen oder Zustandswechsel loest sie; danach gilt wieder der Schwung-Modus ab dem aktuellen Tempo (stetig).
  Im Zustand Ground/Descent wird nie `SetBrake` gerufen (keine Wirkung). S (W3) ist unveraendert.
- **Schub-Abbruch:** `Boost.Cancel()` setzt `IsBoosting` auf false, startet die Energie-Regeneration (RegenDelay) und verwirft
  `tailUntil`/`lastStored`. Energie wird nicht erstattet. Waehrend der Bremse (und bei gehaltenem X im Flug) startet `Boost.Trigger`
  keinen Schub (sonst verbrannte er Energie wirkungslos).
- **Kehre:** R -> `onTurnPressed` (Abklingzeit `Turn.Cooldown` ab dem Druck, Start nur mit aktiver Kamera). Ein Render-Schritt vor der
  Flugkamera verteilt 180 Grad nach der Uhr auf die Frames (`AddRotation(delta, 0)`, Summe exakt 180 Grad, framerate-unabhaengig,
  Neigung bleibt, Mausbewegung addiert sich). Je Frame:
  - **Flug:** `TurnVelocity(delta, (1 - ExcessLoss)^(delta/pi))`: Richtung um die Hochachse, Betrag erhalten, Impuls-markiert,
    Ueberschuss ueber die ganze Kehre mit 0,39 multipliziert (= 61 % Verlust). Waehrend eines Schubs dreht das Schub-Tempo mit;
    nur der gemerkte Schwung (`hold.excess`) traegt die Kosten und seine Richtung dreht mit. Im Schub-Auslauf dreht der gemerkte
    Schwung mit. So wird Schub-Tempo auch durch die Kehre nie zu Schwung.
  - **Bodengang:** Wurzel um die Hochachse mit der Kamera drehen (nur Ausrichtung, Geschwindigkeit unveraendert); Bewegung folgt der
    Kamera ueber die Boden-Traegheit.
  - **Segelabstieg:** nur Kamera (Charakter folgt der Kamera ohnehin, Segel-Rampe fuehrt die Bewegung).

### Annahmen (konservativ, bitte pruefen)
1. Drehrichtung der Kehre ist immer nach rechts (+180 Grad). Gleichmaessig; egal in welche Richtung bis auf den Blick.
2. Abklingzeit startet beim Druck; ein Druck ohne aktive Kamera (Tod/Respawn) zaehlt nicht.
3. Waehrend der Kehre ignoriert R weitere Druecke (Dauer 0,2 s < Cooldown 0,5 s; Assert erzwingt `Cooldown >= Duration`).
4. X im Flug mit Energie: Schub wird nicht ausgeloest (kein Kostenverlust). Schub-Energie wird beim Abbruch durch X nicht erstattet.
5. Kehre im Schub dreht das Schub-Tempo voll mit (110 Studs/s in Gegenrichtung), der gemerkte Schwung kostet 61 %. Der Schub bleibt ein
   Manoever, kein Schwung.
6. Der Ueberschuss-Verfall (5 bzw. 10 Studs/s^2) laeuft waehrend der 0,2 s weiter: aus 85 wird ca. 68,8 (mit W) bzw. ca. 67,8 (ohne
   Eingabe, Ausgleiten), nicht genau 69,8. Siehe Notizen.
7. Bodengang ohne Eingabe: die Wurzel wird gedreht (Charakter steht danach in der neuen Blickrichtung). Nicht im Studio verifiziert, ob die
   Humanoid-Physik die Ausrichtung beim Stehen haelt.
8. Die Bremse wirkt im Flug auch im Hop (Abheb-Sprung) nach dem Doppeltipp, falls X dann gehalten ist (Bremse hat Vorrang).

### Exploit-Ueberlegungen
- **Schub + Bremse:** Bremse verwirft Override/Auslauf/Blend jeden Frame und `Boost.Cancel` jeden Frame; Schub ist gesperrt. Es bleibt
  kein haengender Auslauf (`exitRate`/`exitHold` werden vom Controller geloescht, `tailUntil`/`lastStored` vom Boost). Release gibt den
  normalen Schwung-Modus ab dem Ist-Tempo frei (stetig).
- **Schub-Spam + Kehre als Schwung-Generator:** Kehre skaliert nur den Ueberschuss (<= 1) und das gemerkte `hold.excess` (<= 1); beides
  kann nie wachsen. Das Schub-Tempo bleibt Schub (Rueckkehr zum gemerkten Schwung).
- **Kehre als kostenloses Umdrehen:** Der Ueberschuss kostet 61 % pro Kehre (pro Cooldown 0,5 s): 85 -> ca. 69, nach der naechsten
  Kehre ca. 61. Unter Grundtempo kostet sie nichts (wie normale enge Kurven). Dazu Cooldown 0,5 s.
- **Kehre waehrend Bremse:** Bremse laeuft weiter, Richtung dreht, Betrag sinkt weiter; kein Gewinn.
- **Zustandswechsel waehrend Kehre:** Velocity-Drehung gilt nur im Zustand `Flight` (pro Frame geprueft); Kamera dreht trotzdem zu Ende.
- **Server:** unveraendert; die Server-Pruefung (T-012) sieht nur stetige Geschwindigkeit bzw. als Impuls markierte Kehre. Keine neuen Remotes.
- Absolute Klemme `Momentum.AbsoluteMaxSpeed` und Sprung-Zaehler bleiben wirksam (Kehre ist als Impuls markiert, Bremse stetig 240 < 600).

### Pruefanleitung (manuell, Studio-Playtest; Overlay an: `FlightConfig.Debug.ShowOverlay`)
Vorher Sprung-Zaehler per Debug-Taste (`InputConfig.Debug.ResetJumpCounter`) zuruecksetzen. Overlay zeigt Tempo, Zustand, Sprung-Zaehler
und (neu) Zeile "Bremse/Kehre/Kamera Yaw/Neigung". Fuer feste Anfangstempi die Debug-Tasten aus `FlightDebugTools` nutzen
(z. B. TestMomentumHorizontal, TestBoostOnDive; Belegung in `InputConfig.Debug`), sonst real fliegen.
1. **Bremse aus 60:** Flug (Doppeltipp Leertaste im Bodengang), W halten bis 60, X halten. Erwartung: Tempo stetig auf 0, < 1 Stud/s
   nach ca. 0,25 s (+-0,05), Weg ca. 7,5 Studs, Sprung-Zaehler 0, Zustandsname "Bremse".
2. **Bremse im Schub:** W, Schub (Shift) und sofort X (Energie voll). Erwartung: `IsBoosting` (Attribut am Player, bzw. Overlay "aktiv: nein")
   wird false, Tempo faellt stetig von ca. 110 auf < 1 in ca. 0,46 s (+-0,07). Danach X loslassen und W halten: normal beschleunigen,
   kein Nachschieben/Ruckeln, kein erneuter Schub. Schub bei gehaltenem X: nichts passiert, Energie unveraendert.
3. **X + W:** beide halten: bleibt stehen. X loslassen bei gehaltenem W: beschleunigt in ca. 0,35 s auf 60.
4. **X im Bodengang und im Segelabstieg:** Tempo/Zustand unveraendert (Segel: Sturz bzw. Anbremsen mit S unveraendert).
5. **S-Abgrenzung (W3):** Mit Schwung (z. B. 85) S halten: Ueberschuss baut mit normaler Rate (171 Studs/s^2) ab, keine 240; nach Ueberschuss weiter
   wie vorher. Mit X statt S: bis 0 in ca. 0,35 s (85/240).
6. **Kehre Blick:** Flug stehend (Schweben), R. Erwartung: Overlay "Kamera Yaw" aendert sich in 0,2 s (+-0,05) um 180 +-2 Grad, "Neigung"
   gleich (Maus waehrend der Kehre nicht bewegen). Zweiter Druck innerhalb 0,5 s: ignoriert (Zeile "Abkling." zaehlt runter, Yaw bleibt);
   nach > 0,5 s funktioniert er wieder.
7. **Kehre im Flug 60:** nach Norden fliegen (W gehalten, bzw. Ausgleiten ohne W), R. Erwartung: nach 0,2 s fliegt der Spieler mit 60 +-3 nach
   Sueden (bei Ausgleiten ohne W ca. 56, nie unter 55), Sprung-Zaehler 0.
8. **Kehre mit Schwung:** Sturz (Debug oder real), mit W bei ca. 85 Studs/s in der Horizontalen ausklinken (Leertaste), R. Erwartung: danach
   ca. 68-70 Studs/s in Gegenrichtung (Ueberschuss 25 -> ca. 9; inkl. 0,2 s Verfall mit W 5 Studs/s^2: ca. 68,8). Ohne W ca. 67,8.
   Zweite Kehre nach > 0,5 s: ca. 61-62. Sprung-Zaehler 0.
9. **Kehre im Schub:** W + Schub, sofort R. Erwartung: Schub-Tempo dreht mit, danach Rueckkehr auf <= 60 (kein bleibender Schwung), kein Absturz
   des Tempos unter 0, Sprung-Zaehler 0.
10. **Bodengang + R:** W gehalten laufen, R. Erwartung: Blick nach 0,2 s um 180 +-2 Grad, Bewegung kehrt ueber die Boden-Traegheit (ca. 0,5 s,
    stetig) um, Zustand bleibt `Ground`, Zaehler 0; stehend + R: Charakter blickt danach in die neue Richtung.
11. **Segelabstieg + R:** Doppeltipp Leertaste im Flug, R. Erwartung: Blickdrehung wie oben, Zustand `Descent`, Sinkrate unveraendert.
12. **Respawn/Tod waehrend Kehre oder gehaltenem X:** keine Fehler, nach dem Respawn funktioniert beides wieder; Console ohne Errors/Warnings.

### Hinweise fuer den PR-Text
- `src/shared/Data/FlightConfig.luau` (gemeinsam): `Turn.ExcessLoss = 0.61` neu (Typ `TurnConfig` und Wert), plus ein Assert fuer
  `Brake.TimeToStop`, `Turn.Duration`, `Turn.Cooldown >= Duration`, `Turn.ExcessLoss in [0, 1)`. Keine anderen Werte geaendert.
- Gestapelt auf T-004 (Branch `feature/T-004-schub`): zuerst T-004 mergen.


## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- AC "R im Flug mit 85 Studs/s: 69,8 +-2" ignoriert den Ueberschuss-Verfall waehrend der 0,2 s (mit W ca. 68,8, ohne Eingabe ca. 67,8). Erwartung im
  Test ggf. auf "68 +-2" anpassen.
- Haken (T-007): muss `FlightController.IsBraking()` pruefen (Bremse verwirft `SetSpeedOverride` jeden Frame; sonst wuerde Energie/Abklingzeit
  ohne Wirkung verbraucht). Dort auch festlegen, ob X einen Haken sperrt.
- Kampf (K1, Kick): Kehre/Bremse sind Eingaben ohne Server-Wirkung; falls der Server Treffer-Winkel prueft, Kehre als schnelle Blickaenderung beruecksichtigen (T-012/Kampf).
- Controller/Touch (T-008/T-010): `FlightInput.NotifyActionPressed("Turn")` und `IsActionDown("Brake")` sind die Einstiegspunkte.
- Bodengang ohne Eingabe: Charakter-Drehung per Wurzel-CFrame ist nicht im Studio verifiziert; bei Problemen stattdessen ueber GroundMovement (T-105) loesen.

## Review
<!-- reviewer -->

### Review Runde 1 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Grundlage: `git diff 289a6ad bef2d5f`, statische Prüfung aller geänderten Dateien plus der berührten Pfade in MovementState,
Descent, GroundMovement, Momentum, FlightCamera und Boost. `rojo build` ohne Fehler. **Kein Playtest** (kein Studio-MCP), daher
ist kein Kriterium im Spiel abgehakt. Die Urteile unten sind statisch: Code-Pfad und Rechnung.

#### Akzeptanzkriterien (statisch)
| # | Kriterium | Urteil | Begründung |
|---|---|---|---|
| 1 | 60 → < 1 in 0,25 ±0,05 s, ≈ 7,5 Studs | erfüllt (statisch) | Rampe 240 auf Ziel 0 (`step`, Bremse-Zweig, `providerActive`, kein Schwung-Modus): 59/240 = 0,246 s, 60²/480 = 7,5 Studs. |
| 2 | Im Schub X → `IsBoosting` false, < 1 nach 0,46 ±0,07 s | erfüllt (statisch) | `Boost.Cancel` in jedem Brems-Frame, Override wird verworfen: 110/240 = 0,458 s (Schub mit Schwung bis 115: 0,48 s). **Aber siehe M1:** Wird X vor dem Stillstand losgelassen, ist das Schub-Tempo Schwung. |
| 3 | X + W stehen bleiben, Loslassen beschleunigt normal | erfüllt (statisch) | Die Bremse hat Vorrang vor der Eingabe. Nach dem Loslassen gilt die Rampe 171 (0 → 60 in 0,35 s). |
| 4 | R: 180 ±2° in 0,2 ±0,05 s, Neigung bleibt | erfüllt (statisch) | Teilwinkel nach der Uhr, Summe genau π, Pitch-Delta 0. Läuft vor der Flugkamera (Camera−1 < Camera+1). |
| 5 | R bei 60 nach Norden → 60 ±3 nach Süden, nie < 55 | erfüllt (statisch) | Bei 60 gibt es keinen Überschuss: Drehung als Impuls, Betrag bleibt. Ohne W gilt CoastDecel: 60 − 20·0,2 = 56. |
| 6 | R bei 85 → 69,8 ±2 | erfüllt (statisch) | Diskret bei 60 FPS gerechnet (pro Frame zuerst ·0,39^(1/12), dann Verfall): mit W **≈ 69,1**, ohne W **≈ 68,4**. Beides liegt im Toleranzband. Die Rechnung in der Prüfanleitung stimmt nicht, siehe M5. |
| 7 | Bodengang W + R: Umkehr über die Boden-Trägheit ≈ 0,5 s | erfüllt (statisch) | GroundMovement bleibt unverändert, das Ziel kippt mit der Kamera: 32/64 = 0,5 s. |
| 8 | R zweimal < 0,5 s ignoriert, > 0,5 s wieder möglich | erfüllt (statisch) | `lastTurnAt` ab dem Druck, Assert `Cooldown >= Duration`. |
| 9 | Boden: Blick 180° in 0,2 s, Zustand bleibt `Ground` | erfüllt (statisch) | Kamera und Wurzel drehen. Ob die Wurzel-Drehung mit dem Humanoid sauber läuft, ist nur im Playtest prüfbar (siehe M6). |
| 10 | Segelabstieg + R: Zustand `Descent`, Sinkrate bleibt | erfüllt (statisch) | Nur die Kamera dreht. Der Descent-Provider führt die Bewegung. |
| 11 | X im Boden/Segel ohne Wirkung | weitgehend erfüllt | `updateBrake` prüft `Is("Flight")`. Ausnahme: Doppeltipp Flug → Segel bei gehaltenem X, dann bremst bis zu ein Frame im Segelabstieg (M3). |
| 12 | Keine Errors/Warnings | nicht prüfbar | Kein Playtest. Statisch fällt kein Fehlerpfad auf. |
| – | Sprung-Zähler bleibt 0 | **nicht erfüllt** (Kehre im Schub) | Siehe M2. |

Unverändert geblieben (geprüft): W2 bis W5. `Momentum.StepExcess`, vor allem das Anbremsen mit S (W3, Rate 171 nur auf den
Überschuss), ist nicht angefasst. Der Bremse-Zweig greift nur bei gesetzter `brakeRate`. K1 ist unberührt (keine Kampf- oder Server-Änderung,
keine Remotes). T-103-Ausklinken und T-105-Bodenlogik sind ohne X unverändert. Mit gehaltenem X gilt M3. Die T-004-Regel
„Schub-Tempo wird nie Schwung“ ist **verletzt** (M1). A1: nichts im Diff berührt es.
Framerate-Unabhängigkeit der Kehre: Winkel nach der Uhr, Überschuss-Faktor multiplikativ (Produkt genau 0,39). Das passt.
`FlightCamera.AddRotation` hat dieselbe Vorzeichen-Konvention wie die Velocity-Drehung (`CFrame.Angles(0, -angle, 0)`), und die
Mausbewegung addiert sich. Aufräumen: `onSession` setzt alles zurück, `AddRotation == false` bricht die Kehre ab, und die
Modul-Verbindungen bestehen wie in Boost einmalig. Das ist in Ordnung.

#### Mängel

**Kritisch**

- **M1 – Kurzes Antippen von X im Schub macht Schub-Tempo zu Schwung (Verstoß gegen T-004 und GDD „Manöver bauen keinen Schwung auf“).**
  `src/client/Movement/FlightController.luau:251-261` verwirft in jedem Brems-Frame `override`, `exitRate` und `exitHold` ersatzlos.
  `src/client/Movement/BrakeAndTurn.luau:54` → `src/client/Movement/Boost.luau:215-219` verwirft zusätzlich `tailUntil` und `lastStored`.
  Ablauf: Schub mit 110 Studs/s, X für einen Frame (−4 Studs/s), loslassen. Danach ist `exitRate` nil, damit läuft der Schwung-Modus,
  und `Momentum.StepExcess` behandelt 106 als Überschuss 46. Ergebnis: 106 → 100 mit 25/s², dann bis 85, dann 5 s Schwung bis 60.
  Ohne X wäre man in ≈ 0,3 s wieder bei 60. Das lässt sich verketten: Der nächste Schub liest `GetHeldMomentum` = 46, also
  `stored` = 46, also Tempo 115 und Rückkehr auf 106. Schub-Spam plus X-Tippen ergibt dauerhaften Überschuss. Dasselbe gilt im
  Schub-Auslauf und im `StartBoostExit`-Auslauf (Boden → Luft). Weil `tailUntil` zurückgesetzt wird, setzt eine schnelle Landung
  danach außerdem kein `carry`, und ein Abheben übernimmt das Bodentempo als Schwung.
  Lösung: Die Bremse darf den gemerkten Schwung nur **verkleinern**, nie löschen.
  - Bei Brems-Beginn den gehaltenen Schwung merken (Semantik von `GetHeldMomentum`: `override.hold.excess`, `exitHold.excess`
    oder der Überschuss des Ist-Tempos).
  - In jedem Brems-Frame `heldExcess = min(heldExcess, Momentum.GetExcess(currentVelocity))` setzen.
  - Beim Lösen, falls `GetExcess(currentVelocity) > heldExcess`: `exitRate = Move.BaseSpeed / Move.AccelTime` und
    `exitHold = { direction = currentVelocity.Unit, excess = heldExcess }` setzen. Das ist ein Auslauf wie in `ClearSpeedOverride`.
  - `Boost.Cancel` setzt `tailUntil` und `lastStored` nicht zurück, solange das Tempo noch Schub-Anteil enthält. Alternativ:
    `lastStored = min(lastStored, heldExcess)` und `tailUntil` belassen.
  - Prüfschritt ergänzen: Schub, X 0,1 s antippen, W halten. Erwartet: in ≤ 0,4 s zurück auf 60 bzw. auf den vorher gemerkten
    Schwung, nie darüber.

**Wichtig**

- **M2 – Kehre im Schub ist nicht als Impuls markiert, der Sprung-Zähler steigt.**
  Im Override-Zweig dreht `src/client/Movement/FlightController.luau:784-790` nur `override.velocity`. Im `step` (Zeile 282-286) gilt
  `isImpulse` nur bei `fresh`. Pro Frame bei 60 FPS: |Δv| = 2·110·sin(7,5°) ≈ 28,7 Studs/s ≈ 1720 Studs/s² > 600. Das ergibt etwa
  12 ungekennzeichnete Sprünge pro Kehre. Das verletzt die GDD-Pflicht zur Impuls-Kennzeichnung, und Prüfschritt 9 („Zähler 0“) schlägt fehl.
  Lösung: Im Override-Zweig zusätzlich `current.pendingInstant = { velocity = override.velocity, impulse = true }` setzen, oder ein
  eigenes Feld `turnImpulse` setzen, das `step` als `isImpulse = true` auswertet.

- **M3 – Zustandswechsel bei gehaltenem X: Die Bremse wirkt einen Frame im Segelabstieg und löscht den T-102-Blend.**
  `SetActive(true, "Descent")` ohne `initialVelocity` löscht `brakeRate` nicht (`src/client/Movement/FlightController.luau:851-864`).
  Beim Einklappen (`MovementState.enterDescent(false)`) bleibt sie stehen, bis `BrakeAndTurn.updateBrake` sie im nächsten Heartbeat
  löst. Die Reihenfolge der Heartbeat-Verbindungen ist nicht garantiert. Läuft `FlightController.step` zuerst, verwirft der
  Bremse-Zweig den eben gesetzten `BlendFromCurrent(Descent.BlendTime)` und den Schub-Auslauf aus `ClearSpeedOverride`. Der
  Übergang läuft dann mit der Provider-Rate statt mit dem Blend. Der Kommentar in Zeile 741 („SetActive löscht sie“) stimmt nur für
  die Fälle Deaktivieren und `initialVelocity`.
  Lösung: Im `step` die Bremse nur bei `current.label == "Flight"` anwenden, sonst `brakeRate = nil`. Alternativ in `SetActive` bei
  jedem Label-Wechsel `brakeRate = nil` setzen.

- **M4 – Kehre-Kosten auf den Schub-Schwung gehen über Landen und Abheben verloren.**
  `TurnVelocity` mindert `override.hold` und `exitHold`, aber `Boost.lastStored` bleibt ungemindert. Beim Landen
  (`src/client/Movement/Boost.luau:302`) bildet das ungeminderte `lastStored` `carry.limit`. Beim Abheben führt `StartBoostExit`
  (`Boost.luau:313`) auf `limit − 60`, also auf den Schwung **vor** der Kehre. Schub, Kehre, Landen und schnelles Abheben umgehen so
  bis zu 61 % Kehre-Kosten (bei gemerkten 25 sind das ≈ 15 Studs/s Überschuss). Der Effekt ist klein, aber genau der gefragte Pfad
  „Schub → Kehre → Zustandswechsel“.
  Lösung: `Boost` liest den gemerkten Schwung vor dem Landen aus dem Controller, oder `BrakeAndTurn` ruft pro Kehre-Frame eine neue
  Funktion `Boost.ScaleStored(factor)` auf (`lastStored *= factor`).

- **M5 – Die Prüfanleitung rechnet falsch und empfiehlt eine unnötige AC-Änderung.**
  `docs/tasks/T-006-bremse-kehre.md` (Annahme 6, Prüfschritt 8, Notiz für Planner) nennt 68,8 mit W und 67,8 ohne W (Grenzfall) und
  schlägt „68 ±2“ vor. Diese Rechnung zieht den Verfall voll ab. Tatsächlich wird jeder früh abgezogene Verfall von den späteren
  Kehre-Faktoren mitskaliert. Richtig ist e(0,2) = 25·0,39 − (d/60)·Σ f^m mit f = 0,39^(1/12) ≈ 0,9245 und Σ ≈ 8,08. Das ergibt
  mit W (d = 5) **≈ 69,1** und ohne W (d = 10) **≈ 68,4**. Kontinuierlich gerechnet: 9,75 − 0,13·d. Beide Werte liegen sicher in
  69,8 ±2, ohne W mit 0,6 Abstand zur Grenze. Die AC bleibt also unverändert.
  Lösung: Werte korrigieren und die Notiz für den Planner streichen. Prüfschritt 9 nach dem Fix von M2 belassen. Für Prüfschritt 8
  empfehlen, mit W zu messen (mehr Abstand zur Grenze).

**Kosmetisch**

- **M6 – Die Boden-Kehre dreht die Wurzel auch beim Sitzen, Klettern oder im Ragdoll** (`src/client/Movement/BrakeAndTurn.luau:88-96`).
  Im Sitz dreht `root.CFrame` die geschweißte Baugruppe (z. B. ein Fahrzeug) mit, am Kletterseil reißt es den Spieler los.
  Lösung: Nur drehen, wenn `GroundMovement.CanImpulse()` true liefert (dieselbe Bedingung wie die Boden-Constraint), sonst nur die
  Kamera drehen. Ob es mit dem Humanoid im Stand einen Konflikt gibt, ist nur im Playtest prüfbar. Statisch sehe ich keinen, weil
  die Default-Controls aus sind (`MoveDirection` ist 0, `AutoRotate` dreht also nicht gegen).
- **M7 – Irreführender Kommentar** in `src/client/Movement/BrakeAndTurn.luau:30`: „Vor der Flugkamera (Camera + 1)“. Gemeint
  ist: Diese Bindung läuft auf Camera−1, also vor der Flugkamera auf Camera+1. Text präzisieren.
- **M8 – Veraltete Kommentare** in `src/client/Movement/FlightController.luau:522-523` („Bremse … z. B. über SetTargetProvider“) und in
  Zeile 935 („Vollbremsung 0“ als Beispiel für `ScaleExcess`). Die Bremse läuft jetzt über `SetBrake`.
- **M9 – Zur Bestätigung durch einen Menschen, kein Code-Mangel:**
  - Annahme 5: Die Kehre im Schub dreht die vollen 110 Studs/s mit. Ohne gemerkten Schwung ist das eine kostenlose Kehrtwende mit
    Schub-Tempo. Nach dem GDD („Betrag bleibt“) ist das gedeckt, es ist aber eine Balance-Entscheidung.
  - Annahme 8: Abheben mit gehaltenem X bremst den Abheb-Sprung weg. Der Spieler schwebt dann in Bodenhöhe.

#### Sicherheit / Scope / IP
- Keine neuen Remotes, keine Server-Änderung. Der Client bleibt unvertraut, die spätere Server-Prüfung kommt mit T-012.
  M1 ist eine Client-Balance-Lücke, die jeder normale Spieler ohne Exploit-Tool nutzen kann.
- Scope: angemessen. Die Schub-Sperre bei gehaltenem X und die Overlay-Zeile sind begründete Ergänzungen. `FlightCamera` ist
  unverändert. Die Änderung an `src/shared/Data/FlightConfig.luau` (gemeinsamer Bereich) ist für den PR-Text vermerkt.
- Konventionen: `--!strict`, `game:GetService`, keine deprecated APIs, keine Magic Numbers (π als Definition, Werte in FlightConfig).
- IP: keine Original-Namen oder -Inhalte.

Status zurück auf `in-arbeit`. Für die nächste Runde: M1 bis M5 beheben, M6 bis M8 nach Ermessen. Danach den Playtest nachholen
(alle Kriterien und der neue Prüfschritt zu M1).
