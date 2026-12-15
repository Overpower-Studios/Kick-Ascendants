# T-102: Segelabstieg (Segeln, Aufsetzen, Ausklinken mit Schwung) und Auffangen

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-102-segelabstieg
- **Abhängig von:** T-101 (bringt T-104 Schwung-Kern mit)
- **GDD-Abschnitt:** docs/design/GDD.md#steuerung-im-segelabstieg-entschieden-patrick-2026-12-14-details-als-annahmen-markiert

## Ziel
Wer in grosser Höhe den Flug beendet, gleitet mit seinem Flugtempo in den Segelabstieg hinein und segelt lenkbar
zum Boden, statt abzustürzen. Mit einem einzelnen Tipp auf die Leertaste klinkt er sich mit Schwung wieder in den Flug ein. Wer im Bodengang
über eine hohe Kante läuft, wird stetig aufgefangen. Sturzflug (W) und Anbremsen (S) kommen in T-103, der
waagrechte Lande-Schwung am Boden in T-105.

## Umfang
- **Grundsatz** (GDD „Schwung bleibt erhalten“, entschieden): **Alle** Übergänge dieses Tasks laufen über die
  Schwung-Logik aus T-104 (`currentVelocity` + `BlendFromCurrent` bzw. Ziel/Rate-Schnittstelle). Das Segelabstieg-
  Modul gibt nur Zielgeschwindigkeit und Rate vor und schreibt nie direkt auf die `LinearVelocity`.
- **Bodenabstand:** Raycast vom HumanoidRootPart senkrecht nach unten (eigener Charakter ausgeschlossen,
  Länge `Descent.GroundProbeLength`), Abstand = Fusshöhe bis Treffer. Kein Treffer = „sehr hoch“.
- **Flight → Descent („Einklappen“, mit Schwung, entschieden)** beim Doppeltipp, wenn Bodenabstand ≥ `Descent.MinHeight`:
  aktuelles Flug-Tempo (auch Schub-Tempo, auch steigend/sinkend) bleibt Startpunkt, Übergang auf die Segel-Werte
  über `BlendFromCurrent(Descent.BlendTime)` (1,0 s – man gleitet mit Flugtempo hinein). Sonst direkt `Ground`.
- **Segeln** (Flug-Constraints bleiben aktiv, `PlatformStand` bleibt an):
  - Vorwärts: gleitet in horizontale Kamerarichtung mit `Descent.HorizontalSpeed` – auch ohne Eingabe
    (Gleitschirm-Modell, Annahme GDD F19).
  - A/D: seitlicher Versatz quer zur Blickrichtung; Summe horizontal auf `Descent.HorizontalSpeed` begrenzt.
  - Richtungsänderung (Maus) folgt mit begrenzter Rate (kein Sprung), Rate = `Descent.HorizontalSpeed / Descent.BlendTime`.
  - W und S wirken in diesem Task noch nicht (kommen in T-103); Leertaste halten/Strg wirken nicht (GDD F10).
  - Vertikal: Ziel `-Descent.SinkSpeed`.
  - Charakter bleibt aufrecht und schaut in die horizontale Kamerarichtung.
- **Descent → Ground** bei Bodenkontakt (Bodenabstand ≤ kleiner Schwellwert oder `Humanoid.FloorMaterial ~= Air`;
  Schwellwert als benannter Wert in `FlightConfig.Descent`). Der Abwärtsanteil wird verworfen (als Impuls markiert,
  kein Zurückprallen). Der waagrechte Schwung wird bis T-105 von der einfachen Roblox-Laufbewegung übernommen –
  das ist bekannt und wird in T-105 korrigiert.
- **Auslöser Ausklinken (entschieden, Freigabe 2026-12-14):** **ein** neues Drücken der Aktion `Ascend` (Leertaste,
  Controller-A, Touch „hoch“) im Zustand `Descent` – kein Doppeltipp. Gesperrt für `Descent.ExitLockTime` nach jedem
  Eintritt in `Descent` (Einklappen und Auffangen); nur echte neue Drücke zählen (eine noch gehaltene Taste nicht).
  Nach dem Ausklinken startet die Doppeltipp-Erkennung aus T-101 neu (der Ausklink-Tipp ist kein erster Tipp eines
  Doppeltipps). Siehe GDD „Doppeltipp-Kollision“.
- **Descent → Flight („Ausklinken“, mit Schwung, entschieden):** aktuelle Geschwindigkeit (inkl. Abwärtsanteil)
  bleibt, Übergang ins Flug-Ziel über `BlendFromCurrent(Descent.ExitToFlightTime)`; danach normale Flug-Rampen.
  `SetSpeedOverride` wird hierfür **nicht** benutzt (setzt Tempo sofort, wäre ein Sprung).
  Hinweis: Das Halten von Überschuss über Grundtempo nach dem Ausklinken (langsamer Verfall) kommt erst mit T-106;
  bis dahin läuft das Tempo nach `ExitToFlightTime` über die normale Flug-Rampe. Die Kriterien unten gelten
  für diesen Stand; T-106 prüft das Schwung-Verhalten.
- **Auffangen** (Annahme GDD F16b, Schalter `States.AutoCatchFall`): Im `Ground` im freien Fall
  (`Humanoid`-Zustand Freefall) mit Bodenabstand ≥ `Descent.MinHeight` → `Descent`, Start bei der aktuellen
  Fallgeschwindigkeit (inkl. waagrechtem Anteil), stetiger Übergang über `BlendFromCurrent(Descent.BlendTime)`.
- Kein Boden innerhalb der Abfrage-Länge (Abgrund): Segelabstieg läuft weiter, kein Fehler (Absturzgrenze ist Server-Sache, T-012).
- Debug-Overlay zeigt zusätzlich Bodenabstand sowie Horizontal- und Vertikaltempo getrennt.
- Neue Config-Werte (shared, im PR erwähnen): `FlightConfig.Descent` (ohne die Anbrems-Werte, die kommen in T-103),
  `FlightConfig.States.AutoCatchFall`.
- **Nicht** Teil dieses Tasks: Sturzflug und Anbremsen (T-103), Lande-Schwung am Boden (T-105), Schirm-Optik/
  Animation, Controller/Touch-Belegung, Schaden durch Fall (gibt es nicht).

## Betroffene Dateien (geplant)
- `src/client/Movement/Descent.luau` (neu)
- `src/client/Movement/MovementState.luau`
- `src/client/Movement/FlightController.luau` (nur Nutzung der T-104-Schnittstellen, ggf. kleine Ergänzungen)
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/shared/Data/FlightConfig.luau` (shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar; Testplatz: Baseplate + 60-Studs-Turm – oder in Fabians Testarena die Team-Spawn-Plattform (≈ 100 Studs über der Baseplate, ≈ 28 über der Insel darunter) als „Turm“; Sprung-Zähler aus T-104 vor jedem Test zurücksetzen)
Übergänge (je ein Kriterium, Prüfmittel: Sprung-Zähler bleibt 0 = keine Änderung > 600 Studs/s² ausserhalb markierter Impulse):
- [ ] **Flug (Schweben) → Segeln:** ≥ 50 Studs hoch, Doppeltipp: Zustand `Descent` ≤ 0,1 s nach dem 2. Tipp; nach 1,0 ±0,15 s Segel-Werte 20 ±1 / −12 ±1 Studs/s; Zähler 0.
- [ ] **Flug mit 60 Studs/s → Segeln:** im ersten Frame im `Descent` noch ≥ 57 Studs/s; stetiger Abbau auf 20 ±1 in 1,0 ±0,15 s; kein Aufwärts-Ruck; Zähler 0.
- [ ] **Flug mit Schub (110) → Segeln:** Doppeltipp während des Schubs: erster Frame ≥ 100 Studs/s, stetiger Abbau auf Segel-Werte in 1,0 ±0,15 s; Zähler 0.
- [ ] **Ausklinken per Einzeltipp:** im Segeln (≥ 0,35 s nach Eintritt) Leertaste **einmal** tippen → Zustand `Flight` ≤ 0,1 s nach dem Tipp.
- [ ] **Sperrzeit / Dreifach-Tipp:** im Schweben Leertaste dreimal schnell (Abstände < 0,15 s): Zustand ist danach `Descent` (Tipp 3 ignoriert). Ein weiterer Tipp nach 0,5 s klinkt aus.
- [ ] **Gehaltene Taste:** Doppeltipp zum Einklappen, beim zweiten Tipp Leertaste gedrückt halten (> 1 s): bleibt `Descent`.
- [ ] **Auffangen + Tipp:** vom Turm laufen, sofort nach dem Auffangen (< 0,35 s) tippen: bleibt `Descent`; Tipp danach klinkt aus.
- [ ] **Segeln → Flug (Ausklinken):** ohne Eingabe (Stand vor T-106; mit T-106 gleitet man stattdessen aus, siehe dort): erster Frame ≥ 90 % des Tempos davor, < 1 Stud/s nach 0,8 ±0,1 s, danach Schweben (Höhe 3 s ±1 Stud); Höhe steigt während des Übergangs nicht; Zähler 0.
- [ ] **Segeln → Flug mit W gehalten:** Tempo fällt nie unter 15 Studs/s und erreicht 60 ±2 in ≤ 0,9 s; Zähler 0.
- [ ] **Bodengang → Segeln (Auffangen):** vom 60-Studs-Turm laufen: Zustand `Descent`, bevor das Fall-Tempo −25 Studs/s überschreitet; stetiger Übergang; Zähler 0.
- [ ] **Segeln → Bodengang (Aufsetzen):** Zustand `Ground` ≤ 0,2 s nach Bodenkontakt, kein Zurückprallen > 1 Stud; Zähler 0 (das Verwerfen des Abwärtsanteils ist als Impuls markiert).
- [ ] **Flug knapp über dem Boden → Bodengang:** 4 Studs hoch, Doppeltipp: direkt `Ground`, Landung.

Weitere:
- [ ] Im Segeln ohne Eingabe: Horizontaltempo 20 ±1 Studs/s in horizontale Kamerarichtung; Maus dreht die Gleitrichtung stetig mit (Zähler 0, auch bei schneller 180°-Mausdrehung).
- [ ] A bzw. D halten: Spieler driftet zur Seite; Horizontaltempo insgesamt nie > 21 Studs/s.
- [ ] Leertaste halten bzw. Strg halten ändert die Sinkrate nicht.
- [ ] Normaler Sprung auf ebenem Boden löst **kein** Auffangen aus.
- [ ] Testarena: von der Team-Spawn-Plattform laufen → Auffangen, Segeln, Aufsetzen auf der Insel darunter (Zustand `Ground`); keine Korrektur, keine Errors.
- [ ] Mit `States.AutoCatchFall = false` (lokal, nicht committen): Vom Turm laufen = normaler Fall bis zum Boden.
- [ ] Doppeltipp schwebend über einem Bereich ohne Boden (Baseplate testweise entfernt): Zustand `Descent`, keine Errors.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte (alle Tuning)
In `src/shared/Data/FlightConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Descent.SinkSpeed | 12 Studs/s | Planner |
| Descent.HorizontalSpeed | 20 Studs/s | Planner |
| Descent.BlendTime | 1,0 s (vorher 0,3 s; „mit Flugtempo hineingleiten“, aus Schub 110 nur ≈ 90 Studs/s²) | Planner |
| Descent.ExitToFlightTime | 0,8 s | Planner |
| Descent.ExitLockTime | 0,35 s (> `DoubleTapWindow` 0,3 s) | Planner (GDD „Doppeltipp-Kollision“) |
| Descent.MinHeight | 8 Studs (muss > `Walk.JumpHeight` 7,2 sein) | Planner |
| Descent.GroundProbeLength | 1000 Studs | Planner |
| Descent.<Bodenkontakt-Schwelle> | vom implementer, dokumentiert | Planner |
| States.AutoCatchFall | true | Planner (GDD F16) |
| Debug.MaxSmoothAcceleration | 600 Studs/s² (aus T-104, Prüfwert) | Planner |

---
## Umsetzung
**Stand:** Code geschrieben, `rojo build default.project.json` laeuft fehlerfrei durch. **Kein Playtest** (kein Studio-MCP
in dieser Sitzung): alle Akzeptanzkriterien sind **UNVERIFIZIERT** und muessen manuell geprueft werden (Anleitung unten).
Kein Luau-Analyzer verfuegbar; Typpruefung erfolgt erst beim Oeffnen in Studio (Script-Analyse auf Warnungen achten).

### Geaenderte Dateien
- `src/client/Movement/Descent.luau` (neu): Bodenabstand (Raycast, Fuss-Offset = halbe Root-Hoehe + HipHeight),
  Hoehen-/Kontakt-Tests, Ausklink-Sperre, Ziel-Provider "Segeln" (nur Ziel/Rate/Blickrichtung, schreibt nie auf die LinearVelocity).
- `src/client/Movement/MovementState.luau`: Zustand `Descent` (Einklappen, Ausklinken, Aufsetzen, Auffangen), Heartbeat-
  Beobachter, Descent-Zweig in `RequestToggle`, Provider-Registrierung, Overlay-Zusatzzeile; Review R1 (Geraeteklasse + `task.defer`).
- `src/client/Movement/FlightController.luau` (kleine Ergaenzungen): `SetActive(false, label, nil, exitVelocity)` (optionale
  Uebergabe-Geschwindigkeit, fuer das Verwerfen des Abwaertsanteils) und `GetDebugStats()` (Sprung-Zaehler/Spitze fuer die Mess-Logs).
- `src/client/Movement/FlightInput.luau`: `OnAscendPressed(handler)` – jeder neue Ascend-Druck, vor der Doppeltipp-Logik;
  true = verbraucht (zaehlt nicht fuer den Doppeltipp, Zaehler wird zurueckgesetzt).
- `src/client/Movement/FlightDebugOverlay.luau`: `SetExtraProvider`; Zusatzzeilen Horizontal-/Vertikaltempo, Bodenabstand.
- `src/client/Movement/FlightDebugTools.luau`: Uebergangs-Log (siehe Pruefanleitung).
- `src/shared/Data/FlightConfig.luau` (**shared, im PR-Text erwaehnen**): neu `Descent` (SinkSpeed 12, HorizontalSpeed 20,
  BlendTime 1.0, ExitToFlightTime 0.8, ExitLockTime 0.35, MinHeight 8, GroundProbeLength 1000, ContactDistance 1),
  `States.AutoCatchFall = true`, `Debug.TransitionMeasureSeconds = 3`.

### Entwurfsentscheidungen
- Wechsel Flight -> Descent: `SetActive(true,"Descent")` ohne Startwert (Geschwindigkeit bleibt), laufender Schub-Override wird
  geloescht (currentVelocity ist schon sein Tempo), im selben Frame `BlendFromCurrent(BlendTime)`.
- Auffangen: `SetActive(true,"Descent", Ist-Geschwindigkeit)` (als Start-Impuls markiert, kein Sprung), dann Blend.
- Ausklinken: `SetActive(true,"Flight")` + `BlendFromCurrent(ExitToFlightTime)`; kein `SetSpeedOverride`.
- Aufsetzen: waagrechter Anteil geht an den Charakter, Y = 0 (Abwaertsanteil verworfen); `SuppressAscendUntilRelease`,
  damit ein gehaltener Druck nicht springt. Kontakt = Fusshoehe <= `ContactDistance` oder `FloorMaterial ~= Air` (nur unter MinHeight).
- Ausklink-Tipp laeuft ueber `OnAscendPressed` und wird in `Descent` immer verbraucht (auch gesperrt) -> die Doppeltipp-
  Erkennung startet nach Ausklinken/Sperre neu (sonst wuerde ein Tipp 3 + Ausklink-Tipp innerhalb 0,3 s sofort Flug -> Boden/Segeln ausloesen).
- W/S, Leertaste halten, Strg wirken im Segeln nicht (nur A/D als Seitenversatz).

### Pruefanleitung (manuell, Studio, Rojo verbunden; nach jeder Config-Aenderung Play neu starten)
Vorbereitung: Debug-Overlay zeigt Tempo, Hoehe, Zustand, Sprung-Zaehler, Horizontal/Vertikal, Bodenabstand. **P** setzt den
Sprung-Zaehler zurueck (vor jedem Test). Output: bei jedem Zustandswechsel (ausser Ground -> Flight, das hat die Abheb-
Messung) erscheint `[Uebergang X -> Y] jetzt (...)` und nach 3 s (oder beim naechsten Wechsel) die Zeitreihe mit "Auswertung":
Tempo davor -> erster Frame (%), Zeit bis Segel-Werte (20/-12 +-1), Zeit bis Tempo < 1, Hoehe max/min relativ zum Wechsel,
**Sprung-Zaehler +N (Soll 0)**. Der Zustandswechsel geschieht synchron im Tipp-Ereignis, Tipp->Zustand also im selben Frame.
Ignorierte Ausklink-Tipps: `[Segel] Ausklink-Tipp ignoriert (Sperrzeit nach Eintritt)`.
Client-Kontext fuer Command Bar: Reiter **Test** -> Client waehlen (Hinweis: `require` aus der Command Bar waere eine eigene
Modul-Instanz; Zustand stattdessen am Overlay oder per `print(game.Players.LocalPlayer:GetAttribute("MovementState"))` lesen).
Testplatz: Baseplate + 60-Studs-Turm oder Team-Spawn-Plattform der Testarena.
1. Schweben -> Segeln: >= 50 hoch, Doppeltipp; Log `Flight -> Descent`: Segel-Werte erreicht nach 1,0 +-0,15 s, Zaehler +0.
2. 60 Studs/s -> Segeln: W halten, dann Doppeltipp; Log: erster Frame >= 95 % (>= 57), Abbau stetig, Zaehler +0.
3. Schub: Numpad 1 (Override-Test, 110 Studs/s fuer 0,5 s), waehrenddessen Doppeltipp; erster Frame >= 100, Zaehler +0.
4. Ausklinken: im Segeln > 0,35 s nach Eintritt Leertaste einmal tippen -> Overlay `Flight`.
5. Dreifach-Tipp im Schweben: Ergebnis `Descent`, Output zeigt "ignoriert"; weiterer Tipp nach 0,5 s -> `Flight`.
6. Gehaltene Taste: Doppeltipp, 2. Tipp > 1 s halten -> bleibt `Descent`.
7. Auffangen + Tipp: vom Turm laufen, direkt (< 0,35 s) tippen -> bleibt `Descent`; Tipp spaeter klinkt aus.
8. Segeln -> Flug (ohne Eingabe): Log `Descent -> Flight`: erster Frame >= 90 %, Tempo < 1 nach 0,8 +-0,1 s, Hoehe max <= +0 (steigt nicht), Zaehler +0; danach Schweben.
9. Segeln -> Flug mit W gehalten: Output "Zeitreihe": Tempo >= 15, 60 +-2 in <= 0,9 s (Numpad 4 "Messung" scharf machen vor dem Tipp liefert die `[Messung Eingabe]`-Reihe ab Eingabewechsel).
10. Auffangen: vom Turm laufen; Log `Ground -> Descent`, Zustand Descent, bevor Fall-Tempo -25 ueberschreitet (Zeitreihe: erste Zeile Ist), Zaehler +0.
11. Aufsetzen: Segeln bis zum Boden; Log `Descent -> Ground`: Zustand Ground <= 0,2 s nach Kontakt, Hoehe min >= -1, Zaehler +0.
12. 4 Studs ueber dem Boden schweben, Doppeltipp -> direkt `Ground` (kein Descent-Log).
Weitere: Segeln ohne Eingabe: Overlay Horizontal 20 +-1; Maus schnell 180 drehen, Zaehler 0; A/D halten: Horizontal <= 21;
Leertaste/Strg halten: Sinkrate -12 unveraendert; normaler Sprung (Einzeltipp am Boden): kein Auffangen; Testarena-Plattform ->
Insel; `States.AutoCatchFall = false` lokal -> normaler Fall (nicht committen); Baseplate entfernen + Doppeltipp -> `Descent`,
Bodenabstand "kein Boden", keine Errors; Console ohne Errors/Warnings.

### Ergebnis pro Kriterium
Alle Kriterien: **nicht geprueft** (kein Studio-Zugriff). Nur geprueft: `rojo build` ohne Fehler.

### Fuer den PR-Text
Shared-Aenderung: `src/shared/Data/FlightConfig.luau` (neu `Descent`, `States.AutoCatchFall`, `Debug.TransitionMeasureSeconds`).
Bekannte Annahmen: Fussoffset bei R15 (HipHeight + halbe Root-Hoehe); Bodenstrahl zaehlt andere Spielercharaktere als Boden.

### Nachbesserung Review Runde 1 (ungetestet, nur `rojo build` ohne Fehler)
- **W1:** Ausklinken ruft `FlightInput.SuppressAscendUntilRelease()`; der Tipp zaehlt nicht als Steigen. Nachrechnung: Start
  (20 waagrecht, -12) = 23,3 Studs/s, Ziel 0 (Schweben) -> Blend-Rate 23,3/0,8 = 29 Studs/s^2, Tempo < 1 nach
  0,8 * (1 - 1/23,3) = 0,77 s (Kriterium 0,8 +-0,1 erfuellt), Y bleibt <= 0 (Hoehe steigt nicht). Doppeltipp-Neustart
  unveraendert (Druck wird in `OnAscendPressed` verbraucht). Neuer Prueffall: nach dem Ausklinken Taste gedrueckt halten ->
  kein Steigen, erst ein neuer Druck nach dem Loslassen steigt.
- **W2:** `IsGroundContact` wertet `FloorMaterial` nur bei `not humanoid.PlatformStand`; im Segeln (PlatformStand an) zaehlt
  nur Fusshoehe <= `ContactDistance`. Prueffall: im Segeln in 20 Studs Hoehe (Overlay) darf kein `Descent -> Ground` kommen.
- **K1** Fussoffset je Rig (R15 HipHeight, R6 Beinlaenge 2 als benannte Konstante). **K2** alle Spielercharaktere im Bodenstrahl-
  Filter. **K3** RaycastParams einmal angelegt, Filterliste wiederverwendet. **K4** Overlay zeigt im Bodengang das Ist-Tempo.
  **K5** `%g` statt `%d` fuer Config-Werte. **K6** `string.find("^Mouse"/"^Gamepad")`. **K7** `assert` in FlightConfig
  (`ExitLockTime > DoubleTapWindow`, `MinHeight > Walk.JumpHeight`); FlightConfig requiret dafuer InputConfig (shared, im PR erwaehnen).
- **Fuer den PR-Text (K6):** Die Geraeteklassen-Aenderung in `MovementState` (nur bei Wechsel Tastatur/Gamepad/Touch, `task.defer`)
  ist ein Nachtrag **aus T-101-Review R1**, kein T-102-Umfang.


## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- **R2 (aus T-101-Review):** Bindet kuenftige UI die Leertaste per ContextActionService, wirkt der Doppeltipp/Ausklinken trotzdem. UI, die die Leertaste braucht, muss ueber `isTextInputActive` oder eine neue Sperre in `FlightInput` die Flug-Eingabe sperren (Planner: Hinweis an Fabian/UI-Tasks).
- **T-105:** `SetActive(false, ..., exitVelocity)` ist der Uebergabepunkt fuer den Lande-Schwung; Aufsetzen gibt aktuell nur den waagrechten Anteil mit.
- **T-103/T-106:** Provider `Descent.Provider` ignoriert W/S; T-103 erweitert ihn. Ausklinken nutzt `BlendFromCurrent(ExitToFlightTime)`, T-106 ersetzt das durch Ueberschuss-Verfall.

## Review
<!-- reviewer -->

## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: Diff `origin/feature/T-101-bodengang-abheben...origin/feature/T-102-segelabstieg` (979a42a), jede Datei.
**Kein Studio-MCP in dieser Sitzung, also kein Playtest.** Alle Kriterien sind nur statisch geprüft (Code gelesen,
Übergänge nachgerechnet). `rojo build` läuft ohne Fehler. Luau-Analyzer und Selene sind nicht installiert.
Fabians Bereiche (`src/server/Match|Modes|Guardians`, `src/client/UI`) und `Remotes.luau` sind nicht geändert.
Kein `wait`/`spawn`/`delay`, `--!strict` überall, Services oben. Keine Original-Namen.

### Akzeptanzkriterien
Rechengrundlage: Blend-Rate = |Ziel − Ist| / Dauer, linear im Geschwindigkeitsraum, danach Provider-Rate 20/1,0 = 20 Studs/s².
- Flug (Schweben) → Segeln: **voraussichtlich erfüllt (statisch).** Zustandswechsel synchron im Tipp-Ereignis. Abstand (0 → 20 waagrecht/−12) = 23,3, Rate 23,3 Studs/s², Ziel genau nach 1,0 s erreicht. Liegt weit unter 600, also Zähler 0.
- Flug 60 → Segeln: **voraussichtlich erfüllt.** Abstand 41,8, erster Frame ≈ 59,3 (≥ 57). Y sinkt gleichmäßig von 0 auf −12, kein Ruck nach oben.
- Schub 110 → Segeln: **voraussichtlich erfüllt.** `ClearSpeedOverride` + Blend im selben Frame, Rate ≈ 110–130 Studs/s², erster Frame ≥ 108.
- Ausklinken per Einzeltipp: **voraussichtlich erfüllt.** Der Druck wird über `OnAscendPressed` vor der Doppeltipp-Logik ausgewertet, der Wechsel passiert im selben Frame.
- Sperrzeit / Dreifach-Tipp: **voraussichtlich erfüllt.** Tipp 3 wird verbraucht und ignoriert. Tipp 4 kommt 0,65 s nach Eintritt und klinkt aus.
- Gehaltene Taste: **voraussichtlich erfüllt.** Halten erzeugt kein neues `InputBegan`, der Provider ignoriert Ascend.
- Auffangen + Tipp: **voraussichtlich erfüllt.** `NotifyEntered` wird auch beim Auffangen aufgerufen.
- Segeln → Flug ohne Eingabe: **voraussichtlich NICHT erfüllt.** Siehe W1. „< 1 Stud/s nach 0,8 ±0,1 s“ wird statisch nach ≈ 0,3–0,4 s erreicht, nicht nach 0,8 s.
- Segeln → Flug mit W: **voraussichtlich erfüllt.** Rate ≈ 52–87 Studs/s², 60 nach ≤ 0,8 s, Tempo nie < 15.
- Auffangen vom Turm: **voraussichtlich erfüllt.** Greift im ersten Heartbeat mit Freefall und Abstand ≥ 8, das Fall-Tempo ist dann ≈ 0. Startwert ist als Impuls markiert.
- Aufsetzen: **voraussichtlich erfüllt bei R15** (Fuß-Offset 1 + 2 = 3 stimmt; Kontakt bei ≤ 1 Stud; −12 Studs/s ≈ 0,2 Stud/Frame). Risiko W2 bleibt.
- Flug knapp über dem Boden (4 Studs) → Ground: **voraussichtlich erfüllt.**
- Segeln ohne Eingabe / Maus 180°: **voraussichtlich erfüllt.** Vorwärts = waagrechte Kamerarichtung (F19). Beim Drehen folgt die Geschwindigkeit linear (die Sehne, nicht ein Bogen). Bei 180° fällt sie für ≈ 1 s auf 0 und baut sich danach in Gegenrichtung wieder auf, mit 20 Studs/s². Das ist stetig und so spezifiziert, im Playtest auf Spielgefühl achten.
- A/D: **voraussichtlich erfüllt.** `forward + right·side`, auf Länge 1 begrenzt, also |h| ≤ 20. Seitlicher Versatz quer zur Blickrichtung, wie im GDD.
- Leertaste/Strg halten: **voraussichtlich erfüllt.** Der Provider ignoriert Y.
- Normaler Sprung ohne Auffangen: **voraussichtlich erfüllt** (7,2 < 8, Rand 0,8 Stud bei R15).
- Testarena: **nicht prüfbar.** Die Arena-Marker haben CanCollide/CanQuery = false, statisch also kein Hindernis.
- AutoCatchFall = false: **voraussichtlich erfüllt** (Schalter in `watchStep`).
- Über einem Bereich ohne Boden: **voraussichtlich erfüllt** (nil gilt als „sehr hoch“, kein Kontakt).
- Keine Errors/Warnings: **nicht prüfbar.**

### Mängel
**wichtig**
- W1 – `src/client/Movement/MovementState.luau:274-286` – Der Ausklink-Tipp gilt sofort als „Steigen“. Er ist im ersten Heartbeat gedrückt, das ist nach GDD „Doppeltipp-Kollision“ Punkt 3 gewollt. Dadurch wird der Blend auf das Ziel (0, +45, 0) scharf: Abstand ≈ 60, Rate ≈ 75 Studs/s². Nach dem Loslassen wird die Rate nur erhöht, nie gesenkt (T-104-Vertrag). Ergebnis bei einem normalen Tipp (0,1 s): Tempo < 1 schon nach ≈ 0,33 s, nicht nach 0,8 ±0,1 s. Bei einem Tipp ab ≈ 0,17 s wird Y positiv und die Höhe steigt leicht, womit auch „Höhe steigt nicht“ verletzt wäre. Stetig bleibt es (75 ≪ 600). Lösung (Entscheidung nötig, im Playtest messen): (a) Kriterium mit dem Planner anpassen, z. B. „Tempo < 1 spätestens nach 0,9 s, Höhe steigt nicht bei Tipp < 0,15 s“. Oder (b) für den Ausklink-Tipp das Steigen erst ab einer Mindest-Haltedauer werten bzw. den Blend auf das Ziel ohne Ascend-Anteil scharfstellen.
- W2 – `src/client/Movement/Descent.luau:51-58` – Kontakt über `Humanoid.FloorMaterial ~= Air` (Abstand < MinHeight) während `PlatformStand`. Unbelegt ist, ob der Humanoid `FloorMaterial` im Zustand PlatformStanding aktualisiert. Bleibt der Wert vom Abheben stehen (z. B. Plastic), setzt der Spieler schon bei < 8 Studs auf: Ground mit Y = 0, danach ein normaler Fall von bis zu 8 Studs. Das verletzt Kriterium „Aufsetzen“ (Höhe min ≥ −1). Lösung: Im Playtest prüfen (Overlay: FloorMaterial im Flug in 20 Studs Höhe ausgeben). Ist der Wert nicht verlässlich, den FloorMaterial-Zweig entfernen oder nur werten, wenn `humanoid:GetState() ~= PlatformStanding`. Für Kanten besser 4 Strahlen an den Ecken der Root-Grundfläche.
- W3 – gesamter Task – Kein Kriterium wurde im Playtest verifiziert. Für die Freigabe muss die Prüfanleitung (sie ist ausführbar, Log-Ausgaben passen zu den Kriterien) einmal manuell durchlaufen werden. Die Ergebnisse gehören in „Ergebnis pro Kriterium“, mindestens für die Übergangs-Kriterien und W1/W2.

**klein**
- K1 – `src/client/Movement/Descent.luau:41` – Der Fuß-Offset `Size.Y/2 + HipHeight` stimmt nur für R15. Bei R6 (HipHeight 0, Beine 2 Studs) ist der Abstand um 2 zu groß, Kontakt erst, wenn der Torso aufliegt. Lösung: Rig-Typ prüfen (`humanoid.RigType == R6` → +2 bzw. Beinlänge) oder R15 in den Place-Einstellungen erzwingen und dokumentieren.
- K2 – `src/client/Movement/Descent.luau:33-36` – Andere Spielercharaktere zählen als Boden (bekannt, steht in der Task-Datei). Im 4v4 kann ein Spieler im Segeln auf einem fliegenden Gegner „aufsetzen“ (Ground in der Luft, dann wieder Auffangen und neue Sperrzeit). Lösung (Folge-Task): alle Spielercharaktere in `FilterDescendantsInstances` aufnehmen.
- K3 – `src/client/Movement/Descent.luau:33` – `RaycastParams.new()` wird in jedem Heartbeat neu erzeugt. Lösung: einmal anlegen und nur `FilterDescendantsInstances` beim Charakterwechsel setzen.
- K4 – `src/client/Movement/MovementState.luau:391-402` – Das Overlay zeigt Horizontal/Vertikal aus der Soll-Geschwindigkeit. Im Bodengang steht dort immer 0. Lösung: im Ground `root.AssemblyLinearVelocity` anzeigen.
- K5 – `src/client/Movement/FlightDebugTools.luau:271` – `%d` mit Config-Werten (HorizontalSpeed, SinkSpeed) wirft bei nicht ganzzahligem Tuning-Wert einen Fehler. Lösung: `%g`.
- K6 – `src/client/Movement/MovementState.luau:163-173, 403-413` – Umfang: Die Geräteklassen-Änderung (Review R1 aus T-101) gehört nicht zu T-102. Sie ist harmlos und dokumentiert, im PR-Text bitte als T-101-Nachtrag erwähnen. `string.sub(..., 1, 5/7)`: lieber `string.find(name, "^Mouse")`, dann gibt es keine Längen-Zahlen.
- K7 – `src/shared/Data/FlightConfig.luau` – Die Bedingungen `ExitLockTime > DoubleTapWindow` und `MinHeight > Walk.JumpHeight` stehen nur im Kommentar. Lösung: beim Laden per `assert` prüfen, damit Tuning sie nicht still bricht.

Geprüft und in Ordnung: Verträge aus T-104/T-101 (BlendFromCurrent im selben Frame nach `setState`, Provider-Signatur `(dt, inputTarget, inputMaxRate) -> TargetSpec?`, `SetActive` mit optionaler `exitVelocity` rückwärtskompatibel). Der Descent-Provider schreibt nie auf die LinearVelocity, kein `SetSpeedOverride` beim Ausklinken. Der Ausklink-Tipp wird immer verbraucht, die Doppeltipp-Erkennung startet danach neu (GDD Punkt 3). `SuppressAscendUntilRelease` beim Einklappen und Aufsetzen, nicht beim Ausklinken (GDD Punkt 3). Tod/Respawn: `Died` → cleanup → `onSession(false)` setzt `Descent.Reset()` und den Startzustand, `watchStep` bricht bei Health ≤ 0 ab. Alle neuen Verbindungen werden einmal pro Client angelegt (Start-Guard), kein Leak.

### Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN (Auflagen: manueller Playtest nach Prüfanleitung vor dem Merge; GDD-Abgleich A1)

Geprüft: Diff `ac243ff..9542ea1`. Wieder **ohne Studio-MCP**, also kein Playtest, nur statisch. `rojo build` läuft fehlerfrei.

**Runde-1-Mängel**
- W1 behoben: `MovementState.luau:282`. Ausklinken ruft `SuppressAscendUntilRelease`, der Blend startet von (20 waagrecht, −12) auf 0. Rate 23,3/0,8 = 29 Studs/s², Tempo < 1 nach 0,8·(1−1/23,3) = 0,77 s, Y bleibt ≤ 0. Nachgerechnet, das Kriterium ist erfüllt. Mit W gehalten: Ziel (60, 0), Tempo nie < 15, 60 nach 0,8 s.
- W2 behoben: `Descent.luau:75`. `FloorMaterial` zählt nur ohne `PlatformStand`. Im Segeln (PlatformStand ist immer an) entscheidet allein die Fußhöhe ≤ `ContactDistance`, ein vorzeitiges Aufsetzen ist damit ausgeschlossen.
- W3 offen, wird als Auflage weitergeführt: kein Kriterium ist im Playtest verifiziert.
- K1–K7 behoben. Geprüft wurden: R6-Beinlänge als benannte Konstante, Filter, wiederverwendete RaycastParams, Ist-Tempo im Overlay, `%g`, `string.find`, `assert`.

**Gezielt geprüft**
1. Zirkuläre requires: keine. `InputConfig.luau` requiret nichts. `FlightConfig` requiret nur `InputConfig` und `RunService`, sonst requiret kein Data-Modul ein anderes. Server, Match und Modes requiren weder `FlightConfig` noch `InputConfig` (grep `src/server`). Selbst wenn sie es täten, liefen die asserts problemlos: `RunService:IsStudio()` und die `Enum.KeyCode`-Werte gibt es auch auf dem Server. Beide asserts sind mit den aktuellen Werten erfüllt (0,35 > 0,3 und 8 > 7,2).
2. Filter: Die Liste wird in jedem Heartbeat aus `Players:GetPlayers()` neu gebaut, `table.clear` auf einer wiederverwendeten Tabelle. Bei ≤ 8 Spielern ist der Aufwand vernachlässigbar. Accessoires und Tools im Charakter sind Nachfahren und werden mit ausgeschlossen. Charaktere ohne Player (NPC, später Wächter) werden **nicht** ausgeschlossen und zählen als Boden. Wächter gibt es noch nicht (`src/server/Guardians` fehlt), siehe K8.
3. Doppeltipp-Neustart: weiterhin korrekt. Der Ausklink-Druck wird in `OnAscendPressed` verbraucht, also `lastAscendTap = nil`, und der nächste Druck ist ein erster Tipp. Die Unterdrückung endet beim Loslassen, weil `computeTarget` im Flug jeden Frame `GetMove` und damit `isDown(Ascend)` aufruft. Dreifach-Tipp und Sperrzeit sind unverändert.

**Verbleibende Mängel**
wichtig
- A1 – `src/client/Movement/MovementState.luau:282` gegen `docs/design/GDD.md` „Doppeltipp-Kollision“ Punkt 3 – Das GDD sagt: „Nach dem Ausklinken gilt die Taste im Flug wieder als Steigen, solange sie gehalten wird.“ Jetzt steigt man nach dem Ausklinken erst nach einem neuen Druck. Das ist eine Designänderung, die Task-Datei weist sie als neuen Prüffall aus. Lösung: Patrick bestätigt sie und der Planner passt GDD Punkt 3 an. Alternative: Steigen ab einer Mindest-Haltedauer (> 0,15 s) wieder zulassen, das hält das Ausklink-Kriterium ebenfalls ein.

klein
- K8 – `src/client/Movement/Descent.luau:45-53` – Charaktere ohne Player (künftige Wächter/NPCs) zählen als Boden. Lösung: Sobald es Wächter gibt, sie über ein CollectionService-Tag in den Filter aufnehmen (Hinweis an den Planner für den Wächter-Task).
- K9 – `src/client/Movement/Descent.luau:75` – Der FloorMaterial-Zweig ist im Segeln jetzt wirkungslos, Kanten erkennt nur der Mittelstrahl. Ein Charakter, der auf einer Kante hängt, rutscht wegen der 20 Studs/s Vorwärtsgleiten ab (unkritisch). Optional: mehrere Strahlen an der Root-Grundfläche.

Ergebnis pro Kriterium: wie in Runde 1 (voraussichtlich erfüllt, nur statisch), jetzt einschließlich „Segeln → Flug ohne Eingabe“. Testarena und „keine Errors/Warnings“ sind weiter nicht prüfbar, bis der manuelle Playtest läuft.
