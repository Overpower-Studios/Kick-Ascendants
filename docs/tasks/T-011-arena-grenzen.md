# T-011: Weiche Arena-Grenzen (Client)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-011-arena-grenzen
- **Abhängig von:** T-004 (Schub-Test; bringt T-101–T-106 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#arena-grenzen

## Ziel
Der Spieler kann die Arena in der Luft nicht verlassen: Am Rand und oben wird er sanft zurückgedrückt – ohne Tod,
ohne Schaden, ohne harten Stopp. Unten gibt es keinen Rückdruck, dort ist der Boden (Landen und Laufen müssen möglich sein).

## Umfang
- Platzhalter-Arena aus `ArenaConfig`: Zylinder um `Center`, Radius `Radius`, Obergrenze `MaxHeight`.
  Fabians Graybox-Testarena (T-016, gemerged; `TestArena.Bounds` X ±260, Z ±160, Y 50–250) liegt komplett innerhalb
  der Randzone-freien Fläche (Radius − Randzone = 360, Höhe ≤ 260); die Werte bleiben deshalb unverändert.
  `TestArena.Bounds` ist der Spielbereich des Modus (Kristalle, Drops, Minimap), **keine** Flug-Grenze – Spieler
  dürfen darüber hinaus fliegen (z. B. zur Baseplate hinunter).
- Rückdruck nur in den Zuständen `Flight` und `Descent` (aus `MovementState`). Im `Ground` begrenzt die Map-Geometrie.
- In der Randzone (seitlich und oben, `SoftZoneWidth` breit) wirkt eine Rückdruck-Beschleunigung nach innen,
  linear von 0 (Beginn der Zone) bis `PushbackAcceleration` (Grenze). Wirkt als **Beschleunigung** auf
  `currentVelocity` (pro Frame `a · dt`, über die Schnittstelle aus T-104), nicht als Versatz der
  Soll-Geschwindigkeit – so bleibt sie stetig (GDD „Schwung bleibt erhalten“). Wirkt auch während Schub/Haken
  und im Segelabstieg.
- **Kein** Rückdruck nach oben an `MinHeight` (Änderung durch den Bodengang, GDD „Arena-Grenzen“).
  `MinHeight` ist jetzt die Absturzgrenze, die nur der Server auswertet (T-012). Kommentar in `ArenaConfig`
  entsprechend anpassen (shared, im PR erwähnen). Im PR-Text für Fabian: Der Kommentar in
  `TestArena.luau` („Y 10-300“) und eine geplante Bounds-Prüfung gegen `MinHeight + SoftZoneWidth` (Review-Punkt K1
  in T-016) gelten danach nicht mehr – unten begrenzt nur noch die Map-Geometrie.
- Debug: Wenn `FlightConfig.Debug.ShowOverlay`, zeigt das Overlay „Randzone“ an; optional halbtransparente
  Platzhalter-Visualisierung der Grenze (nur Debug).
- **Nicht** Teil dieses Tasks: serverseitige harte Grenze und Absturzgrenze (T-012), echte Map-Geometrie,
  sichtbare Grenz-Optik für Spieler.

## Betroffene Dateien (geplant)
- `src/client/Movement/ArenaBounds.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/shared/Data/ArenaConfig.luau` (nur Kommentar zu `MinHeight`)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Dauerhaft mit W nach oben fliegen: Höhe überschreitet `MaxHeight` (300) nie um mehr als 5 Studs.
- [ ] Mit Schub (110 Studs/s) im Flug waagrecht nach aussen: Abstand zum Mittelpunkt überschreitet 400 + 15 Studs nicht.
- [ ] Mit 100 Studs/s Schwung + Schub (115) waagrecht nach aussen: Abstand überschreitet 400 + 15 Studs nicht.
- [ ] Im Segelabstieg mit W nach aussen: Abstand überschreitet 400 + 5 Studs nicht.
- [ ] Im Flug nach unten fliegen bis zum Boden: kein Rückdruck nach oben, der Spieler kann auf dem Boden aufsetzen und per Doppeltipp in den Bodengang wechseln.
- [ ] Sprung-Zähler (T-104) bleibt bei allen Tests oben 0 (Rückdruck ist stetig).
- [ ] Eingabe in der Randzone loslassen: Spieler treibt von selbst zurück, bis er die Zone verlassen hat.
- [ ] Ausserhalb der Randzone ist der Flug unverändert (Messwerte aus T-002 gelten weiter).
- [ ] Im Bodengang wirkt kein Rückdruck (Tempo 16 Studs/s auch in der Randzone, falls dort Boden ist).
- [ ] Spieler stirbt und verliert keine HP an der Grenze.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/ArenaConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Center | (0, 150, 0) | Planner (Tuning, Platzhalter) |
| Radius | 400 Studs | Planner (Tuning, Platzhalter) |
| MaxHeight | 300 Studs | Planner (Tuning, Platzhalter) |
| MinHeight | nur noch Absturzgrenze (Server); Wert wird in T-012 auf −50 Studs geändert, hier nicht anfassen | Planner (Tuning, Platzhalter) |
| SoftZoneWidth | 40 Studs | Planner (Tuning) |
| PushbackAcceleration | **360** Studs/s² (in diesem Task in `ArenaConfig` von 320 auf 360 ändern) | Planner (Tuning) |

Herleitung: Bei linear ansteigendem Rückdruck über 40 Studs wird ein Tempo bis √(360 · 40) = 120 Studs/s
abgefangen – also auch Schub auf Schwung (max. 115, Schwung-Modell). 360 Studs/s² liegt unter dem Prüfwert
600 Studs/s². Falls die Kriterien damit nicht erreicht werden, Wert erhöhen und unter „Notizen für Planner“ vermerken.

---
## Umsetzung
**Geänderte Dateien**
- `src/client/Movement/ArenaBounds.luau` (neu): reine Rechenfunktion `Apply(position, velocity, previous, dt)` + `GetDebugText()`.
- `src/client/Movement/FlightController.luau`: Aufruf von `ArenaBounds.Apply` in `step()` als letzter Schreibzugriff vor `Momentum.ClampAbsolute`; Zeile „Randzone“ im Overlay (über `momentumText`). Nur in den Labels `Flight` und `Descent`.
- `src/shared/Data/ArenaConfig.luau` (shared): `PushbackAcceleration` 320 → 360, Kommentar zu `MinHeight` (Absturzgrenze, kein Rückdruck unten).
- `FlightDebugOverlay.luau` blieb unverändert (die Zeile kommt über den bestehenden Momentum-Text). Eine Grenz-Visualisierung wurde nicht gebaut (war optional).

**Aufbau (drei Teile pro Frame, in `ArenaBounds.Apply`)**
1. Rückdruck als Beschleunigung: `a = 360 · Anteil` (linear 0 → 1 über 40 Studs), nach innen (radial) bzw. nach unten (oben), `currentVelocity += a · dt`.
2. Schwung-Deckel: Nach dem Rückdruck darf das Tempo nicht über `max(Tempo vor dem Rückdruck, Grundtempo)` liegen (sonst wird skaliert). Rückdruck erzeugt dadurch nie Überschuss.
3. Ausflug-Deckel: Die Auswärtskomponente (radial bzw. nach oben) darf nicht über `v_max(s) = √(A · (W² − s²) / W)` liegen (s = Tiefe in der Zone, W = 40, A = 360; an der Grenze 0). Das ist genau die Kurve, die der lineare Rückdruck bis zum Stillstand an der Grenze abbremst. Pro Frame sinkt die Auswärtskomponente dadurch höchstens um `A · dt` (unter 600). Der Deckel greift nur, wenn eine stärkere Quelle den Rückdruck zurückholt.

**Review Runde 1 (Nachbesserung):** W1: Der Rückdruck-Schritt wird je Achse um die schon im Frame enthaltene Einwärtsänderung gekürzt (`max(0, a·dt − Einwärtsänderung)`), Summe höchstens `max(Quelle, A·dt)` ≤ 450. W2: Neuer Wert `ArenaConfig.ReturnSpeed` = 15 Studs/s; der Rückdruck wirkt je Achse nur, solange die Einwärtskomponente kleiner ist, Auswärtstempo wird immer gebremst. Der Ausflug-Deckel ist unverändert. K2: Assert `AbsoluteMaxSpeed² ≤ 2·A·W` (150² = 22500 ≤ 28800). K5: Kopfkommentar im FlightController ergänzt. K1: Prüfschritte 2, 7, 8, 10, 12 korrigiert.

**Nacharbeit Review Runde 2:** R2-K1: Der Rückdruck wird als ein Vektor (Seite + oben) entlang seiner Gesamtrichtung gekürzt und begrenzt (nicht mehr je Achse), damit auch die Ecke Seite/oben keine Summe über 450 bildet. R2-K2: `ReturnSpeed` = 8, Assert >= 6. R2-K3: Satz zur Bremse korrigiert, GDD-Hinweis ergänzt. Simulation 2D (`sim3.awk`, Haken-Auslauf 450 quer zur Grenze, Tiefe 12/12, 25/25, 38/38, 30/12, 12/30, 20/0): gesamt Spitze 450 in allen Fällen ausser Tiefe 38/38 (509: dort greift der Ausflug-Deckel an beiden Achsen, 2 · 360 vektoriell), 0 Sprünge, max. Tiefe wie je Achse (≤ 42,5 → Abstand 402,5). Je Achse gekürzt war die Spitze bis 463 (ebenfalls ohne Sprünge); die Ecke ist damit nicht schlechter. Radial mit ReturnSpeed 8: W gehalten Tiefe 16,4–21,7, Haken-Auslauf Spitze 450, Bremse 321, Loslassen bei s=20 kehrt mit höchstens 8 Studs/s zurück. Beim Erweitern der Simulation fiel ein Vorzeichenfehler in der ersten Fassung der Kürzung auf (Quelle zählte negativ, Spitze 799); im Code korrigiert, die Simulation bestätigt es.

**Simulation (1D radial, awk, dt = 1/60, Datei `sim2.awk` im Scratchpad):** W gedrückt halten (Rampe 171): max. Tiefe 38,1, 0 Sprünge, Schwingung nur noch Tiefe 14–24 mit ±15 Studs/s (vorher 0–38 mit bis zu 60 Studs/s einwärts). Haken-Auslauf 450 ab 80 bei s = 25: Spitze 450 (vorher 717), 0 Sprünge; bei s = 39: max. Tiefe 45,7 (= Abstand 405,7, innerhalb 415), 0 Sprünge. Haken 110 bei s = 10: Spitze 450, Tiefe 24. Bremse 240 bei s = 30: Spitze 321. Schub 110 und 150 als Dauer-Override: Tiefe 40,3, Spitze 360. Eintritt 169 bei s = 0,1: Tiefe 40,3. Loslassen bei s = 20: kehrt mit höchstens 15 Studs/s zurück. dt 0,1: Tiefe 43; dt 0,5: Tiefe 54 (K3).

**Warum Teil 3 nötig ist (Befund der Überprüfung):** Die Rampe auf ein Eingabeziel (Rate 60/0,35 ≈ 171 Studs/s²) ist schwächer als 360, aber der Auslauf auf gemerkten Schwung, Zustands-Ziele des Segelabstiegs und vor allem ein laufender Override (setzt `currentVelocity` jeden Frame neu auf `override.velocity`) würden einen reinen Beschleunigungs-Rückdruck pro Frame überschreiben. Gegenmassnahmen: (a) Der Rückdruck läuft nach allen anderen Schreibzugriffen. (b) Bei laufendem Override wird das Ergebnis auch in `override.velocity` zurückgeschrieben, so akkumuliert der Rückdruck über die Schub-/Haken-Dauer. (c) Der Ausflug-Deckel garantiert den Halt an der Grenze auch bei stärkeren Quellen (z. B. Hold-Ziel eines Auslaufs, das dauernd nach aussen zieht).

**Nicht verändert:** A1, W2–W5, K1, T-103, T-105, T-004-/T-006-/T-007-Regeln, `Dash.ForwardFactor` 0. Sprung-Zähler-Logik unverändert. Rückdruck und Quelle (Auslauf, Bremse) addieren sich nicht mehr: Einwärtsänderung je Frame ≤ max(Quelle, A·dt) ≤ 450; nur in der Ecke Seite/oben kann der Ausflug-Deckel an beiden Achsen gleichzeitig greifen (≤ 360·√2 ≈ 509, unter 600).

**Exploit-Überlegungen**
- Abstossen von der Grenze: Rückdruck kann Tempo nie über `max(Tempo davor, Grundtempo)` heben (Teil 2). Aus dem Stand an der Grenze entsteht höchstens Grundtempo (60), nie Überschuss; der Rückdruck lenkt nur um und bremst.
- Seitliches Entlangfliegen mit Überschuss: Rückdruck biegt die Richtung nach innen (Betrag bleibt höchstens gleich, wird nicht grösser). Das ist eine kostenlose Richtungsänderung nur dort, wo man nicht hinfliegen darf; kein Tempo-Gewinn.
- Schub/Haken-Kette an der Grenze: Override-Start (110/…) wird im Start-Frame auf den Ausflug-Deckel begrenzt, jeder weitere Override-Frame bekommt Rückdruck in `override.velocity`. Auslauf auf gemerkten Schwung (Hold-Ziel nach aussen) wird vom Ausflug-Deckel gehalten.
- Rückdruck als Antrieb: Der Rückdruck nach unten an `MaxHeight` bringt dem Spieler beim Sinken kein Höhe-Tempo-Gewinn über das Normale hinaus (Teil 2 deckelt); der bestehende Höhe→Tempo-Effekt nutzt die tatsächliche Sinkgeschwindigkeit (T-106) und ist unverändert.
- Unten kein Rückdruck: Boden-Landung und Doppeltipp in den Bodengang bleiben unberührt (kein Eingriff in `Ground`).
- Nicht abgedeckt: Server-Harte Grenze (T-012); wer den Client manipuliert, ist hier nicht begrenzt.

**Test:** Kein Studio-MCP verfügbar. `rojo build` erfolgreich (`C:/Users/patri/AppData/Local/Temp/claude/s/805197492401/scratchpad/t011.rbxlx`), statische Prüfung (`--!strict`-konform von Hand, keine Magic Numbers, keine neuen Verbindungen). **Kein Playtest durchgeführt, kein Akzeptanzkriterium im Spiel geprüft.** Luau-Analyse war nicht verfügbar (kein `luau-analyze`/`selene`).

### Manuelle Prüfanleitung (Playtest, Overlay an)
Vorbereitung: Studio-Playtest, Rojo verbunden. Das Overlay zeigt unten die Zeile `Randzone: …`. Mittelpunkt (0, 150, 0), Radius 400, Zone ab Abstand 360 / Höhe 260. Abstand ≈ `√(X² + Z²)` der Position (Explorer oder Overlay-Höhe + eigener Blick auf HumanoidRootPart.Position).
1. **Oben:** Abheben, W und Leertaste dauerhaft zur Höhe 300 (Kamera steil nach oben). Erwartung: Ab Höhe 260 zeigt das Overlay `oben x%` steigend, Tempo fällt ab, Höhe bleibt ≤ 305, `Randzone … (Deckel)` kann kurz aufleuchten. Sprünge: 0.
2. **Seitlich, Grundtempo:** Auf Höhe ≈ 150 waagrecht nach aussen (W, Blick horizontal). Erwartung: ab Abstand 360 `Seite x%`; W gedrückt halten: Spieler wird langsamer und treibt höchstens mit ReturnSpeed (8 Studs/s) zurück und schwingt nur noch leicht (Simulation: Tiefe ≈ 16–22 Studs, Abstand ≈ 376–382, ±2,6 Studs, ±8 Studs/s), nie über Tiefe 38 (Abstand 398). Sprünge 0.
3. **Schub:** Gleicher Flug, am Rand Schub (110). Erwartung: Abstand ≤ 415. Beim Wiederholen aus Abstand 330 (Schub-Ende liegt in der Zone) das Gleiche.
4. **Schwung + Schub:** Mit Sturzflug auf ca. 100 Studs/s Schwung kommen, waagrecht nach aussen, Schub dazu (≈ 115). Erwartung: Abstand ≤ 415, Spieler wird weich gebremst und zurückgedrückt.
5. **Haken:** Am Rand mehrfach Haken nach aussen (Dash, Cooldown beachten). Erwartung: Abstand ≤ 415; kein Hinausfliegen per Kette.
6. **Segelabstieg:** Segelabstieg einleiten (Einstieg wie in T-102/T-103 beschrieben) in der Nähe des Randes (Abstand ≈ 350, Höhe > 100), W nach aussen. Erwartung: Abstand ≤ 405.
7. **Unten:** Im Flug ohne Rückdruck nach unten bis zum Boden, aufsetzen, Doppeltipp in den Bodengang. Erwartung: kein Rückdruck nach oben, im Flug zeigt das Overlay `Randzone: nein`; im Bodengang gibt es gar keine Randzone-Zeile (der Momentum-Text erscheint nur in Flug-Zuständen).
8. **Loslassen in der Zone:** Tief in der Randzone (Tiefe > 5 Studs, Abstand > 365) Eingabe loslassen (in den ersten ≈ 2 Studs kriecht man wegen CoastDecel 20 nur). Erwartung: Spieler treibt sanft nach innen, bis die Zone verlassen ist (Overlay `Randzone: nein`). Rückdrift-Tempo höchstens 8 Studs/s (ReturnSpeed), keinesfalls über Grundtempo (60).
9. **Ausserhalb der Zone unverändert:** Flugwerte aus T-002 (Rampe 0,35 s, Tempo 60) wie vorher.
10. **Boden:** Im Bodengang (Tempo 16) bleibt das Tempo auch am Rand unverändert (falls Boden vorhanden), im Overlay keine Randzone-Zeile.
11. **HP:** Kein Schaden/Tod an der Grenze.
12. **Sprung-Zähler:** In allen Schritten `Sprünge: 0`. Spitze der Beschleunigung (Overlay) bleibt bei 1–11 unter 600; erwartet höchstens ≈ 450 (Haken-Auslauf Dash.EndDecel, auch im Segelabstieg und beim schnellen Boden-Schub-Übertrag), sonst ≤ 360.
13. **Console:** keine Errors/Warnings.

### Prüfstand Akzeptanzkriterien
Alle Kriterien: **nicht im Spiel geprüft** (kein Studio-MCP). Statische Herleitung: oben/seitlich/Segel bleiben unter den Toleranzen, weil der Ausflug-Deckel die Auswärtskomponente an der Grenze auf 0 bringt; der Rückdruck-Anteil allein braucht √(360·40) = 120 Studs/s bei Zonenbeginn, ≥ 115 (max. Schwung + Schub).

## Hinweise für den PR-Text
- **Shared geändert:** `src/shared/Data/ArenaConfig.luau`: `PushbackAcceleration` 320 → 360, **neuer Wert `ReturnSpeed` = 8 Studs/s** (Assert >= 6) (Typ + Wert; Annahme aus Orchestrator-Entscheidung, Patrick bitte bestätigen), Kommentar zu `MinHeight` (Absturzgrenze, nur Server, T-012).
- **Für Fabian:** (1) Unten gibt es keinen Rückdruck mehr, nur die Map-Geometrie begrenzt. Der Kommentar in `TestArena.luau` („Y 10-300“) und die geplante Bounds-Prüfung gegen `MinHeight + SoftZoneWidth` (T-016 K1) gelten damit nicht mehr. (2) `TestArena.Bounds` (X ±260, Z ±160, Y 50–250) liegt komplett in der Zone ohne Rückdruck (Abstand < 360, Höhe ≤ 260); Spieler dürfen darüber hinaus fliegen. Fabians Dateien wurden nicht geändert.
- Gestapelt auf T-007 (inkl. T-101–T-106, T-004, T-006).

## Notizen für Planner
- Der reine Beschleunigungs-Rückdruck genügt nicht, wenn Override/Auslauf/Zustands-Ziele stärker zurückholen; deshalb der Ausflug-Deckel (Teil 3). Wenn T-012 (Server-Plausibilität) die Klemme übernimmt, Verhältnis zur Client-Zone beachten (HardLimitMargin 60 liegt jenseits der weichen Grenze).
- Sprung-Zähler (Review W1, behoben): Der Rückdruck wird um die schon im Frame enthaltene Einwärtsänderung gekürzt. Bremse (≈ 321) und Haken-Auslauf (450, auch im Segelabstieg und beim schnellen Boden-Schub-Übertrag) bleiben unter 600. Nicht per Playtest verifiziert.
- Annahme (Orchestrator-Entscheidung, W2/R2-K2): `ReturnSpeed` = **8** Studs/s dämpft den Rückdruck (Review-Vorschlag war 15; Assert >= 6, darunter bleibt man nach dem Loslassen in der Zone hängen, Kriterium 7). Wer W gegen die Grenze hält, schwingt nur noch leicht (≈ ±2,6 Studs, ±8 Studs/s). **Patrick bitte bestätigen; im Playtest gegen 15 vergleichen.**
- GDD.md:33 nennt 171 + 360 ≈ 530 als höchste reguläre Rate. Das stimmt nach W1/R2-K1 nicht mehr (Einwärtsänderung ≤ max(Quelle, A·dt) ≤ 450, Ecke Seite/oben ≈ 509). GDD muss angepasst werden (Planner).
- Annahme (K4): Am Rand gibt es keine Kurvenkosten (`TurnExcessLossPerRad`) für das Umlenken durch den Rückdruck, weil dabei kein Tempo gewonnen wird. Bewusst akzeptiert.
- K3: Bei sehr hoher Framezeit (dt 0,5 s: Tiefe ≈ 54 Studs, Abstand ≈ 414) überschiesst der Deckel; das fängt die harte Server-Grenze (T-012) ab.
- Optionale sichtbare Grenz-Visualisierung (Debug) nicht gebaut.

## Review

### Review Runde 1 (2026-12-16)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff 583afa9 0ac786d` (ArenaBounds.luau neu, FlightController.luau, ArenaConfig.luau, Task-Datei).
`rojo build -o …/scratchpad/t011r.rbxlx` lief fehlerfrei durch. Es gibt kein Studio-MCP, deshalb habe ich **keinen
Playtest** gemacht. Die Dynamik habe ich radial (1D) Frame für Frame nachgerechnet, mit einer awk-Simulation von
Rampe, Rückdruck, Schwung-Deckel und Ausflug-Deckel inkl. `previous − A·dt`-Untergrenze, dt = 1/60.

#### Akzeptanzkriterien
Im Spiel konnte ich kein Kriterium prüfen. Die Einschätzung unten ist statisch bzw. aus der Simulation.
| # | Kriterium | Ergebnis |
|---|---|---|
| 1 | Oben ≤ 305 | Statisch erfüllt. Der Ausflug-Deckel hält die Steig-Komponente auf v_max(s) (Simulation: max. Tiefe 40,3 → Höhe ≈ 300,3). |
| 2 | Schub 110 seitlich ≤ 415 | Statisch erfüllt (Simulation: 40,3 Studs Tiefe, auch ohne das Zurückschreiben in `override.velocity`). |
| 3 | Schwung + Schub 115 ≤ 415 | Statisch erfüllt. Selbst 150 (`AbsoluteMaxSpeed`) als Dauer-Override ab Zonenbeginn bleibt bei 40,3. |
| 4 | Segelabstieg ≤ 405 | Statisch erfüllt (Segel- und Sturz-Ziele bleiben unter v_max, sonst greift der Deckel). |
| 5 | Unten kein Rückdruck, Landen + Bodengang | Statisch erfüllt (`depths` kennt nur Seite und oben, `Ground` ruft `Apply` nicht auf). |
| 6 | Sprung-Zähler 0 | Für die Tests der Kriterienliste statisch erfüllt (Spitze ≤ 360 bzw. 171 + 360 gegenläufig). **Nicht erfüllt** für Prüfschritt 5 (Haken), siehe W1. |
| 7 | Loslassen → treibt zurück | Im Wesentlichen erfüllt. Ausnahme: In den ersten ≈ 2,2 Studs der Zone ist `CoastDecel` (20) stärker als A·s/W, dort kriecht der Spieler nur (≈ 0,15 Studs/s), siehe K1. |
| 8 | Ausserhalb der Zone unverändert | Erfüllt. `Apply` kehrt ausserhalb sofort mit unverändertem Vektor zurück, sonst ist der Diff in `step()` leer. |
| 9 | Bodengang ohne Rückdruck | Erfüllt (`step()` endet bei `not current.active` vor dem Aufruf, `Ground` steht nicht in `PUSHBACK_LABELS`). |
| 10 | Kein Tod/HP | Erfüllt (kein Schadens-/Health-Code). |
| 11 | Console sauber | Nicht prüfbar. Kein neues `warn`/`print`, der Build ist ok. |

#### Schwerpunkte (Ergebnis)
- **Zurückschreiben in `override.velocity`** (FlightController.luau:407–412): Ich habe keine schädliche Nebenwirkung gefunden.
  Das Override-Ende (`expiresAt`), `endRate`, `hold`/`endExcess`, `keepRate`/`heldSpeed`, `GetHeldMomentum`,
  `GetDashHeldSpeed` sowie die Boost-/Dash-Merker (`lastStored`, `tailUntil`) lesen `override.velocity` nicht. Die Kehre mit
  Schub übernimmt `override.velocity` als `pendingInstant` und dreht jetzt konsistent das bereits gebremste Tempo. Der Auslauf
  startet stetig ab dem gebremsten Tempo. Ist der Override in diesem Frame abgelaufen, ist das lokale `override` schon nil, es wird
  also nichts geschrieben. Bei der Bremse ist der Override vorher gelöscht.
- **Formel v_max(s) = √(A·(W² − s²)/W):** Sie ist korrekt (½v² = ∫ₛᵂ A·x/W dx). Bei s = 0 ergibt sie √(A·W) = 120. Wegen der Untergrenze
  `previous·r − A·dt` bremst der Deckel höchstens mit A. Ab Zonenbeginn wird damit jedes Eintrittstempo bis √(2·A·W) ≈ 169,7
  abgefangen. Die Klemme liegt bei 150, die Grenze hält also für Schub-/Haken-Ketten, Auslauf- und Segel-Ziele. Bei
  Diskretisierung mit 60 FPS beträgt der Überschuss < 0,3 Studs. Bei Framezeit 0,1 s sind es ≈ 3 Studs, bei 0,5 s ≈ 14 Studs (K3). Teleport oder Respawn
  ausserhalb: Im Flug wirken voller Rückdruck und Auswärts-Deckel 0, der Spieler kommt zurück. Im `Ground` passiert nichts, das ist so beabsichtigt.
- **Zentrum:** `radialOf` liefert unter 1e-3 einen Nullvektor, die Seitentiefe ist dort 0. Es gibt keine Division durch null.
- **Ground:** Landen ausserhalb wirkt nicht. Beim Abheben ausserhalb greift im ersten Flug-Frame voller Rückdruck (stetig, Takeoff-Rate 171).
- **Exploits:** Abstossen bringt höchstens das Grundtempo, Rückdruck erzeugt keinen Überschuss (Schwung-Deckel). Entlangfliegen: siehe K4.
- **PushbackAcceleration 320 → 360:** Der Task schreibt den Wert vor (Balancing-Tabelle, Herleitung 120 ≥ 115), ebenso das GDD. Der Wert wird nur in
  ArenaBounds gelesen, Fabians Dateien bleiben unberührt. Der veraltete Kommentar in `TestArena.luau` („Y 10-300“) wird laut Task nur im PR erwähnt.
- **Unverändert:** Der Diff berührt ausser dem neuen Block in `step()` und der Overlay-Zeile nichts. Keine Werte in FlightConfig sind geändert,
  `Dash.ForwardFactor` bleibt 0. A1, W2–W5, K1, T-103, T-105 und die Regeln aus T-004/T-006/T-007 sind im Code nicht angefasst.
- **Konventionen:** `--!strict`, Services per `GetService`, keine Magic Numbers (`DIRECTION_EPSILON` ist eine numerische Schwelle), keine neuen
  Connections, Ownership eingehalten (Patrick-Bereich + shared nach Task). Neue Remotes gibt es nicht. Keine IP-Treffer.

#### Mängel
**Kritisch:** keine.

**Wichtig**
- **W1 – Sprung-Zähler: Der Haken-Auslauf und der Rückdruck addieren sich über 600.** ArenaBounds.luau:84–88 addiert den Rückdruck
  bedingungslos zu der Änderung, die der Frame schon hatte. Endet ein Haken nach aussen in der Zone, bremst der Auslauf mit `Dash.EndDecel` = 450
  die Auswärtskomponente nach innen. Dazu kommt Rückdruck 360·s/W in dieselbe Richtung. Ab s > 16,7 Studs sind das über 600. In der Simulation
  (80 Studs/s aussen bei s = 25, Auslauf auf 0) ergab das 7 gezählte Frames mit einer Spitze von 717 Studs/s². Das betrifft Prüfschritt 5 (Haken nach aussen, bei
  ForwardFactor 0 seitlich oder rückwärts leicht möglich), den Haken im Segelabstieg (keepRate, 450) und den schnellen Boden-Schub-Übertrag
  (`max(rate, Dash.EndDecel)`, Boost.luau:396). Das GDD (GDD.md:33) nennt 171 + 360 ≈ 530 als höchste reguläre Rate. Die Notiz für den Planner
  (Task:122) nennt nur die Bremse (240 + 360 ≤ 600, Simulation 540) und übersieht den Haken.
  *Lösung:* Den Rückdruck um die Einwärtsänderung kürzen, die der Frame schon hat, z. B. je Achse
  `push = max(0, a·dt − max(0, −(velocity − previous):Dot(radial)))` (oben analog mit Y). Dann ist die Einwärtsänderung pro Frame
  `max(Quelle, a·dt)` ≤ 450. Die Halte-Garantie bleibt, weil die Verzögerung weiter ≥ A·s/W ist und der Ausflug-Deckel unverändert bleibt.
  Danach Prüfschritt 12 und die Planner-Notiz korrigieren.
- **W2 – Ungedämpftes Pendeln bei gehaltener Eingabe nach aussen.** ArenaBounds.luau:84–92: Rampe (171 nach aussen) und linearer
  Rückdruck (9·s nach innen) bilden eine Feder ohne Dämpfung. Der Schwung-Deckel dämpft nicht, weil er nur über max(|v|, 60) greift. Hält man W gegen die Grenze, pendelt der Spieler
  dauerhaft zwischen Abstand ≈ 360 und ≈ 398. Er fliegt dabei mit bis zu 60 Studs/s wieder nach innen, die Periode beträgt ≈ 2,1 s (Simulation: die letzten 3 s
  zwischen s = 0,0 und 38,1). Das widerspricht „sanft zurückgedrückt“ (GDD.md:218) und der Erwartung „Stopp bei Abstand ≈ 400“ in Prüfschritt 2
  (Task:99). Die Kriterien (≤ 415) verletzt es nicht, aber es fühlt sich wie ein Gummiband an.
  *Lösung:* Den Rückdruck bei schon einwärts gerichteter Bewegung (v·r ≤ 0, bzw. v.Y ≤ 0 oben) begrenzen, z. B. nur bis zu einer
  Rückdrift-Geschwindigkeit (neuer Wert in `ArenaConfig`, Planner) oder per Dämpfungsterm. Der Spieler kommt dann an der Gleichgewichtslage
  (Rampe = Rückdruck) zur Ruhe, und ohne Eingabe gibt es weiterhin die Rückdrift (Kriterium 7). Den Wert mit Patrick/Planner abstimmen.

**Kosmetisch**
- **K1 – Prüfanleitung ungenau.** Task:109 (Schritt 12): „typisch ≤ 360–500“ stimmt nicht (Haken ≈ 720, Bremse ≈ 540; nach W1 neu angeben).
  Task:104/107 (Schritte 7, 10): Im Bodengang zeigt das Overlay keine Randzone-Zeile, `momentumText` gibt es nur in Flug-Zuständen
  (FlightController.luau:207–221). Erwartung deshalb „keine Randzone-Zeile“ statt `Randzone: nein`. Task:99 (Schritt 2): siehe W2. Task:105
  (Schritt 8): Hinweis ergänzen, dass man tief in der Zone loslassen soll (in den ersten ≈ 2,2 Studs kriecht man wegen CoastDecel 20 > A·s/W nur).
- **K2 – Die Halte-Garantie hängt still an `AbsoluteMaxSpeed`.** ArenaBounds.luau:24–30: Der Deckel hält nur bei Eintrittstempo ≤ √(2·A·W)
  ≈ 169,7. Wird die Klemme über diesen Wert getunt, fliegt man trotz Deckel hinaus. *Lösung:* Assert
  `AbsoluteMaxSpeed² ≤ 2 · PushbackAcceleration · SoftZoneWidth` mit Meldung ergänzen.
- **K3 – Hohe Framezeit.** ArenaBounds.luau:96–103: Der Deckel nutzt die Tiefe am Frame-Anfang. Bei einem Ruckler (dt 0,5 s) schiesst man in der Simulation
  ≈ 14 Studs über die Grenze, das liegt noch in der Toleranz. Optional die vorhergesagte Tiefe (s + v·dt) verwenden. Sonst fängt T-012 (harte Grenze) das ab. Vermerken.
- **K4 – Kurvenfahrt am Rand ohne Kurvenkosten.** Der Rückdruck dreht die Flugrichtung ohne `TurnExcessLossPerRad`. Wer entlang der Grenze
  kreist und die Kamera mitführt, behält seinen Überschuss, während er normal ≈ 85 % davon pro Vollkreis verlöre. Es gibt keinen Tempo-Gewinn. Unter
  „Notizen für Planner“ als bewusst akzeptiert vermerken oder entscheiden lassen.
- **K5 – Kopfkommentar veraltet.** FlightController.luau:6–8 („Jede Aenderung laeuft über moveToward() … oder ist ein Impuls“): ArenaBounds
  ist jetzt ein weiterer stetiger Schreibzugriff. Einen Satz ergänzen.

### Review Runde 2 (2026-12-16)
Urteil: **FREIGEGEBEN mit Auflagen**: Playtest der Prüfschritte 1–13 (v. a. 2, 5, 8, 12) und Bestätigung von `ReturnSpeed` durch Patrick.

Geprüft: `git diff 792f2e5 df43d58` (ArenaBounds.luau, FlightController.luau Kopfkommentar, ArenaConfig.luau `ReturnSpeed`, Task-Datei).
`rojo build -o …/scratchpad/t011r2.rbxlx` lief fehlerfrei durch. Einen Playtest gab es nicht (kein Studio-MCP). `sim2.awk` des Implementers habe ich gelesen und
ausgeführt, die Ergebnisse stimmen mit der Task-Datei überein. Zusätzlich habe ich `ReturnSpeed` 5/8/15 verglichen.

#### Mängel aus Runde 1
| Punkt | Ergebnis |
|---|---|
| W1 Haken-Auslauf + Rückdruck > 600 | **Behoben.** `pushStep` (ArenaBounds.luau:75–78) kürzt je Achse um die Einwärtsänderung des Frames. Die Einwärtsänderung pro Achse ist jetzt `max(Quelle, a·dt)` ≤ 450 (Simulation: Spitze 450 statt 717, 0 Sprünge). Rest-Risiko nur noch an der Ecke Seite/oben, siehe R2-K1. |
| W2 Ungedämpftes Pendeln | **Behoben bis auf Tuning.** Rückdrift ist auf `ReturnSpeed` begrenzt. Bei gehaltenem W bleibt ein Grenzzyklus zwischen Tiefe 14 und 24 mit ±15 Studs/s (vorher 0–38, bis 60 Studs/s). Siehe R2-K2. |
| K1 Prüfanleitung | Behoben (Schritte 2, 7, 8, 10, 12). Rest siehe R2-K3. |
| K2 Assert AbsoluteMaxSpeed | Behoben (ArenaBounds.luau:31, 150² = 22500 ≤ 28800). |
| K3 Framezeit | Als Planner-Notiz vermerkt (T-012). Ok. |
| K4 Kurvenkosten am Rand | Als bewusst akzeptiert vermerkt. Ok. |
| K5 Kopfkommentar | Behoben (FlightController.luau:8). |

#### Neue Exploits / Regressionen
- **Kann die Kürzung den Ausflug-Deckel aushebeln? Nein.** Der Deckel (ArenaBounds.luau:111–126) ist unverändert und unabhängig vom Rückdruck: Er klemmt
  die Auswärtskomponente auf `max(v_max(s), previous·r − A·dt)`. Die Simulation hält die Grenze selbst dann, wenn eine Quelle jeden Frame das volle Tempo
  zurückholt (Dauer-Override 110/150: Tiefe 40,3). Die Kürzung greift ausserdem nur, wenn die Quelle schon mindestens so stark nach innen bremst
  wie der Rückdruck. Auswärts-Tempo wird also nie schwächer gebremst als mit A·s/W. Täuschen lässt sich die Kürzung nur durch einwärts gerichtete Änderungen (Kehre, Bremse),
  und die bringen den Spieler ohnehin zurück.
- `ReturnSpeed` begrenzt nur die Rückdrift (Einwärtskomponente ≥ 15 → kein Rückdruck). Auswärts-Tempo wird weiter voll gebremst (`15 + v_aussen`
  begrenzt dort nicht). Es gibt keinen neuen Tempo-Gewinn, der Schwung-Deckel ist unverändert.
- Overlay: `stats.pushback = |inward| / dt`, dt > 0 ist durch `step()` garantiert. Ok.
- Unverändert: Zurückschreiben in `override.velocity`, Labels Flight/Descent, Ground ohne Eingriff. A1, W2–W5, K1, T-103, T-105 und T-004/T-006/T-007 sind nicht berührt.
- Konventionen: `--!strict`, kein Magic Number (`ReturnSpeed` steht in `ArenaConfig`), Ownership eingehalten. Die shared-Änderung (`ReturnSpeed`) ist im PR-Hinweis erwähnt.

#### Simulation (Bewertung)
Die Rechnung stimmt mit dem Code überein (Rampe → Kürzung → ReturnSpeed → Schwung-Deckel → Ausflug-Deckel, dt-Floor). Für den radialen Fall reicht sie,
Grenzen hat sie in drei Punkten:
- Sie ist nur 1D. Die Ecke Seite/oben und Quellen quer zur Radialrichtung fehlen (R2-K1).
- Der Fall „Haken-Auslauf ab 80 bei s = 39 → Tiefe 45,7“ startet in einem Zustand, den es nicht gibt: Bei s = 39 erlaubt der Deckel höchstens 26,7 nach aussen.
  Die echte Spitze liegt niedriger. Die Angabe in der Task-Datei ist zu pessimistisch, aber unschädlich.
- Den Override bildet sie als „Quelle holt jeden Frame 110 zurück“ nach statt über das Zurückschreiben. Das ist der härtere Fall, also konservativ.

#### Mängel Runde 2
**Kritisch:** keine. **Wichtig:** keine.

**Kosmetisch / Playtest-Risiko**
- **R2-K1 – Sprung-Zähler an der Ecke Seite/oben** (ArenaBounds.luau:95–99): Die Kürzung wirkt je Achse. Ist die Quelle quer zu beiden Achsen (z. B.
  Haken-Auslauf 450 tangential) und steht der Spieler in beiden Zonen (Anteil f je Achse), ergibt sich |Δv|/dt = √(450² + 2·(360·f)²). Ab f > 0,25,
  also mehr als 10 Studs tief in Seiten- **und** Höhenzone, sind das über 600 (bei f = 1 ≈ 680). Seltener Fall (Kante bei Abstand ≥ 370 und Höhe ≥ 270).
  *Vorschlag:* Den Rückdruck-Vektor gesamt kürzen statt je Achse, z. B. `|inward| ≤ max(0, A·dt − |velocity − previous|)` zusätzlich. Oder im Playtest an der
  Kante prüfen und hinnehmen.
- **R2-K2 – Restschwingung bei gehaltenem W (Tuning).** Mit `ReturnSpeed` 15 schwingt der Spieler zwischen Abstand ≈ 374 und 384 mit ±15 Studs/s. Das ist sichtbar,
  aber weich. Vergleich in der Simulation:
  - 8 → ±2,6 Studs, Loslassen bei s = 20 verlässt die Zone.
  - 5 → ±1,6 Studs, aber Loslassen bei s = 20 bleibt bei Tiefe ≈ 0,3 hängen (CoastDecel 20). Damit wäre Kriterium 7 verletzt.
  *Empfehlung:* Im Playtest 15 gegen ≈ 8 vergleichen. Unter ≈ 6 nicht gehen. Entscheidung durch Patrick (die Bestätigung steht ohnehin aus).
- **R2-K3 – Rest-Texte veraltet.**
  - Task-Datei, Absatz „Nicht verändert“ (Abschnitt Umsetzung): Der Satz „Überlagerung mit Bremse in der Randzone kann rechnerisch an 600 grenzen“
    gilt nach W1 nicht mehr.
  - GDD.md:33 nennt als höchste reguläre Rate „171 + 360 ≈ 530“. Tatsächlich sind es jetzt 450 (Haken-Auslauf) bzw. an der Ecke mehr. Der Planner sollte das beim nächsten GDD-Update anpassen,
    nicht der Implementer.
  - Prüfschritt 2 nennt „375–385“, laut Simulation sind es 374–384. Das ist unerheblich.

### Review Runde 3 (Nachprüfung, 2026-12-16)
Urteil: **FREIGEGEBEN mit Auflagen**. Die Auflagen aus Runde 2 gelten weiter: Playtest der Prüfschritte 1–13 und Bestätigung von `ReturnSpeed` durch Patrick.

Geprüft habe ich nur `git diff b3ed7a1 073a7fe` (ArenaBounds.luau, ArenaConfig.luau, Task-Datei). `rojo build -o …/scratchpad/t011r3.rbxlx` lief fehlerfrei. `sim3.awk`
habe ich ausgeführt, die Ausgabe stimmt mit der Task-Datei überein. Gespielt habe ich nicht (kein Studio-MCP).

**Ergebnis**
- **Vorzeichen korrekt** (ArenaBounds.luau:101–106). `direction` zeigt nach innen (`desired = −radial·… − y·…`). `(velocity − previous)·direction` ist positiv,
  wenn die Quelle schon nach innen geändert hat, und kürzt dann. `velocity·direction` ist positiv bei Einwärtsbewegung, dort begrenzt `ReturnSpeed`. Auswärtsbewegung
  wird ungekürzt gebremst.
- **Grenze und Deckel halten:** Der Ausflug-Deckel (Teil 3) ist unverändert und hält die Grenze unabhängig vom Rückdruck (siehe Runde 2). Der Diff berührt
  ihn nicht. sim3 zeigt max. Tiefe 42,7 (Abstand 402,7).
- **`ReturnSpeed` 8 und Assert ≥ 6:** Das passt zur Empfehlung aus Runde 2. `MIN_RETURN_SPEED` ist benannt und begründet, es ist keine Magic Number.
- **Sprung-Zähler:** In der Ebene radial/vertikal ok (sim3: Spitze ≤ 509, 0 Sprünge). R2-K1 ist aber **nicht vollständig behoben**, siehe R3-K1.

**Mängel**
- **R3-K1 (kosmetisch) – Ecke Seite/oben mit Quelle quer zu beiden Achsen.** ArenaBounds.luau:101–106 kürzt nur um die *Projektion* der Quelle auf die
  Rückdruck-Richtung. Eine tangentiale Quelle (Haken-Auslauf 450 entlang der Grenze) hat die Projektion 0. Dann kommt der volle Rückdruck dazu: |desired| bis
  360·√2 ≈ 509, durch `ReturnSpeed` aus dem Stand auf 8 Studs/s pro Frame (≈ 480/s²) begrenzt. Die Summe ist √(450² + 480²) ≈ 658, also über 600.
  Das tritt nur auf, wenn √(f_Seite² + f_oben²) > 1,10 ist, z. B. mehr als ≈ 31 Studs tief in **beiden** Zonen. Das ist sehr selten.
  - *Korrektur zu Runde 2:* Die dort genannte Schwelle „f > 0,25“ war falsch gerechnet. Richtig ist ≈ 0,78 je Achse.
  - `sim3.awk` rechnet nur radial/vertikal (2D), kann diesen Fall also nicht zeigen.
  - Die Aussagen „Ecke ≤ 509“ (Absatz „Nicht verändert“, Planner-Notiz zu GDD.md:33) gelten nur für Quellen in dieser Ebene.
  - *Vorschlag (optional):* `|desired|` auf `A·dt` begrenzen und um den Betrag der ganzen Frame-Änderung kürzen:
    `push = max(0, min(|desired|, A·dt) − |velocity − previous|)`. Dann ist die Summe in jeder Geometrie ≤ max(|Quelle|, A·dt) ≤ 450, und der Deckel hält die
    Grenze weiter. Sonst im Playtest an der Kante (Abstand ≥ 390, Höhe ≥ 290, Haken entlang der Grenze) prüfen und hinnehmen.
- **R3-K2 (kosmetisch) – Dämpfung an der Ecke etwas schwächer.** `ReturnSpeed` wirkt jetzt entlang der Gesamtrichtung. Wer an der Ecke steigt (vertikal
  nach aussen), kann radial schneller als 8 zurückgedrückt werden. Das ist unschädlich, der Schwung-Deckel greift weiter. Nur vermerken.
