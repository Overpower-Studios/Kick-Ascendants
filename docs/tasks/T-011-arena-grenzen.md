# T-011: Weiche Arena-Grenzen (Client)

- **Status:** umgesetzt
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

**Warum Teil 3 nötig ist (Befund der Überprüfung):** Die Rampe auf ein Eingabeziel (Rate 60/0,35 ≈ 171 Studs/s²) ist schwächer als 360, aber der Auslauf auf gemerkten Schwung, Zustands-Ziele des Segelabstiegs und vor allem ein laufender Override (setzt `currentVelocity` jeden Frame neu auf `override.velocity`) würden einen reinen Beschleunigungs-Rückdruck pro Frame überschreiben. Gegenmassnahmen: (a) Der Rückdruck läuft nach allen anderen Schreibzugriffen. (b) Bei laufendem Override wird das Ergebnis auch in `override.velocity` zurückgeschrieben, so akkumuliert der Rückdruck über die Schub-/Haken-Dauer. (c) Der Ausflug-Deckel garantiert den Halt an der Grenze auch bei stärkeren Quellen (z. B. Hold-Ziel eines Auslaufs, das dauernd nach aussen zieht).

**Nicht verändert:** A1, W2–W5, K1, T-103, T-105, T-004-/T-006-/T-007-Regeln, `Dash.ForwardFactor` 0. Sprung-Zähler-Logik unverändert (Rückdruck ≤ 360 Studs/s² pro Frame, Deckel ≤ 360 pro Frame; Überlagerung mit Bremse in der Randzone kann rechnerisch an 600 grenzen, siehe Notizen).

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
2. **Seitlich, Grundtempo:** Auf Höhe ≈ 150 waagrecht nach aussen (W, Blick horizontal). Erwartung: ab Abstand 360 `Seite x%`, Stopp bei Abstand ≈ 400 (≤ 415). Sprünge 0.
3. **Schub:** Gleicher Flug, am Rand Schub (110). Erwartung: Abstand ≤ 415. Beim Wiederholen aus Abstand 330 (Schub-Ende liegt in der Zone) das Gleiche.
4. **Schwung + Schub:** Mit Sturzflug auf ca. 100 Studs/s Schwung kommen, waagrecht nach aussen, Schub dazu (≈ 115). Erwartung: Abstand ≤ 415, Spieler wird weich gebremst und zurückgedrückt.
5. **Haken:** Am Rand mehrfach Haken nach aussen (Dash, Cooldown beachten). Erwartung: Abstand ≤ 415; kein Hinausfliegen per Kette.
6. **Segelabstieg:** Segelabstieg einleiten (Einstieg wie in T-102/T-103 beschrieben) in der Nähe des Randes (Abstand ≈ 350, Höhe > 100), W nach aussen. Erwartung: Abstand ≤ 405.
7. **Unten:** Im Flug ohne Rückdruck nach unten bis zum Boden, aufsetzen, Doppeltipp in den Bodengang. Erwartung: kein Rückdruck nach oben, Overlay `Randzone: nein`.
8. **Loslassen in der Zone:** In der Randzone Eingabe loslassen. Erwartung: Spieler treibt sanft nach innen, bis die Zone verlassen ist (Overlay `Randzone: nein`). Tempo nach dem Zurückdriften höchstens Grundtempo (60).
9. **Ausserhalb der Zone unverändert:** Flugwerte aus T-002 (Rampe 0,35 s, Tempo 60) wie vorher.
10. **Boden:** Im Bodengang (Tempo 16) bleibt das Tempo auch am Rand unverändert (falls Boden vorhanden), Overlay zeigt keinen Rückdruck.
11. **HP:** Kein Schaden/Tod an der Grenze.
12. **Sprung-Zähler:** In allen Schritten `Sprünge: 0`. Spitze der Beschleunigung (Overlay) bleibt bei 1–11 unter 600 (typisch ≤ ca. 360–500).
13. **Console:** keine Errors/Warnings.

### Prüfstand Akzeptanzkriterien
Alle Kriterien: **nicht im Spiel geprüft** (kein Studio-MCP). Statische Herleitung: oben/seitlich/Segel bleiben unter den Toleranzen, weil der Ausflug-Deckel die Auswärtskomponente an der Grenze auf 0 bringt; der Rückdruck-Anteil allein braucht √(360·40) = 120 Studs/s bei Zonenbeginn, ≥ 115 (max. Schwung + Schub).

## Hinweise für den PR-Text
- **Shared geändert:** `src/shared/Data/ArenaConfig.luau`: `PushbackAcceleration` 320 → 360 (nur Wert und Kommentar), Kommentar zu `MinHeight` (Absturzgrenze, nur Server, T-012).
- **Für Fabian:** (1) Unten gibt es keinen Rückdruck mehr, nur die Map-Geometrie begrenzt. Der Kommentar in `TestArena.luau` („Y 10-300“) und die geplante Bounds-Prüfung gegen `MinHeight + SoftZoneWidth` (T-016 K1) gelten damit nicht mehr. (2) `TestArena.Bounds` (X ±260, Z ±160, Y 50–250) liegt komplett in der Zone ohne Rückdruck (Abstand < 360, Höhe ≤ 260); Spieler dürfen darüber hinaus fliegen. Fabians Dateien wurden nicht geändert.
- Gestapelt auf T-007 (inkl. T-101–T-106, T-004, T-006).

## Notizen für Planner
- Der reine Beschleunigungs-Rückdruck genügt nicht, wenn Override/Auslauf/Zustands-Ziele stärker zurückholen; deshalb der Ausflug-Deckel (Teil 3). Wenn T-012 (Server-Plausibilität) die Klemme übernimmt, Verhältnis zur Client-Zone beachten (HardLimitMargin 60 liegt jenseits der weichen Grenze).
- Überlagert sich die Vollbremsung (T-006) mit dem Rückdruck in der Zone, können Bremse und Rückdruck zusammen über 600 Studs/s² kommen (abhängig von `Brake.TimeToStop`); falls der Sprung-Zähler dort ausschlägt, Bremsrate oder Prüfwert anpassen. Nicht per Playtest verifiziert.
- Optionale sichtbare Grenz-Visualisierung (Debug) nicht gebaut.

## Review
<!-- reviewer -->
