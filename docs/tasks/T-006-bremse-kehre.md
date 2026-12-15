# T-006: Vollbremsung und Kehre

- **Status:** geplant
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

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
