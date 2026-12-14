# T-011: Weiche Arena-Grenzen (Client)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-011-arena-grenzen
- **Abhängig von:** T-002
- **GDD-Abschnitt:** docs/design/GDD.md#arena-grenzen

## Ziel
Der Spieler kann die Arena nicht verlassen: Am Rand, oben und unten wird er sanft zurückgedrückt – ohne Tod,
ohne Schaden, ohne harten Stopp.

## Umfang
- Platzhalter-Arena aus `ArenaConfig`: Zylinder um `Center`, Radius `HorizontalRadius`, Höhe `MinHeight`..`MaxHeight`.
- In der Randzone (`SoftZone` breit) wirkt eine Rückdruck-Beschleunigung nach innen, linear von 0 (Beginn
  der Zone) bis `PushAcceleration` (Grenze). Wird in `FlightController` zur Soll-Geschwindigkeit addiert und
  wirkt auch während Schub/Haken.
- Debug: Wenn `FlightConfig.Debug.ShowOverlay`, zeigt das Overlay „Randzone“ an; optional halbtransparente
  Platzhalter-Visualisierung der Grenze (nur Debug).
- **Nicht** Teil dieses Tasks: serverseitige harte Grenze (T-012), echte Map-Geometrie, sichtbare Grenz-Optik für Spieler.

## Betroffene Dateien (geplant)
- `src/client/Movement/ArenaBounds.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Dauerhaft mit W nach oben fliegen: Höhe überschreitet `MaxHeight` (300) nie um mehr als 5 Studs.
- [ ] Mit Schub (110 Studs/s) waagrecht nach aussen: Abstand zum Mittelpunkt überschreitet 400 + 15 Studs nicht.
- [ ] Nach unten fliegen: Höhe unterschreitet `MinHeight` (10) nie um mehr als 5 Studs.
- [ ] Eingabe in der Randzone loslassen: Spieler treibt von selbst zurück, bis er die Zone verlassen hat.
- [ ] Ausserhalb der Randzone ist der Flug unverändert (Messwerte aus T-002 gelten weiter).
- [ ] Spieler stirbt und verliert keine HP an der Grenze.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/ArenaConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Center | (0, 150, 0) | Planner (Tuning, Platzhalter) |
| HorizontalRadius | 400 Studs | Planner (Tuning, Platzhalter) |
| MinHeight / MaxHeight | 10 / 300 Studs | Planner (Tuning, Platzhalter) |
| SoftZone | 40 Studs | Planner (Tuning) |
| PushAcceleration | 320 Studs/s² | Planner (Tuning) |

Herleitung: Bei linear ansteigendem Rückdruck über 40 Studs wird ein Tempo bis √(320 · 40) ≈ 113 Studs/s
abgefangen – also gerade Schub-Tempo (110). Falls die Kriterien damit nicht erreicht werden, Wert erhöhen
und unter „Notizen für Planner“ vermerken.

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
