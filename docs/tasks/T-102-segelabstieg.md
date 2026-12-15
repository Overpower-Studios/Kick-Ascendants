# T-102: Segelabstieg (Segeln, Aufsetzen, Ausklinken mit Schwung) und Auffangen

- **Status:** review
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

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- **R2 (aus T-101-Review):** Bindet kuenftige UI die Leertaste per ContextActionService, wirkt der Doppeltipp/Ausklinken trotzdem. UI, die die Leertaste braucht, muss ueber `isTextInputActive` oder eine neue Sperre in `FlightInput` die Flug-Eingabe sperren (Planner: Hinweis an Fabian/UI-Tasks).
- **T-105:** `SetActive(false, ..., exitVelocity)` ist der Uebergabepunkt fuer den Lande-Schwung; Aufsetzen gibt aktuell nur den waagrechten Anteil mit.
- **T-103/T-106:** Provider `Descent.Provider` ignoriert W/S; T-103 erweitert ihn. Ausklinken nutzt `BlendFromCurrent(ExitToFlightTime)`, T-106 ersetzt das durch Ueberschuss-Verfall.

## Review
<!-- reviewer -->
