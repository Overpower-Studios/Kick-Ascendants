# T-011: Weiche Arena-Grenzen (Client)

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
