# T-004: Schub und Schubenergie

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-004-schub
- **Abhängig von:** T-002
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-unsere-namen

## Ziel
Der Spieler kann per Tastendruck einen kurzen Tempostoss („Schub“) auslösen, der Schubenergie kostet.
Die Energie füllt sich nach einer kurzen Pause langsam wieder auf.

## Umfang
- Schub = Stoss fester Dauer (Annahme GDD F2): Tempo `Boost.Speed` für `Boost.Duration`, danach Rückkehr
  zum Grundtempo innerhalb der normalen Beschleunigungszeit.
- Richtung: aktuelle Bewegungseingabe; ohne Eingabe Blickrichtung der Kamera.
- Kosten `Boost.Cost`; bei zu wenig Energie passiert nichts (kein Teil-Schub).
- Regeneration `Boost.RegenPerSecond`, beginnt erst `Boost.RegenDelay` nach dem letzten Schub.
- Zustand für andere Systeme als Attribute am **LocalPlayer** (nur lokal, Namen aus `FlightConfig.Attributes`):
  `BoostEnergy` (Zahl 0..Max), `IsBoosting` (bool). Fabians HUD (T-005) und der FOV-Effekt (T-013) lesen nur diese.
- Debug-Overlay zeigt zusätzlich die Energie.
- Taste: Linke Shift (aus `InputConfig`), Aktion „Boost“ in `FlightInput`.
- **Nicht** Teil dieses Tasks: HUD-Anzeige (T-005), visuelle Effekte (T-013), Controller/Touch-Belegung, Server-Prüfung.

## Betroffene Dateien (geplant)
- `src/client/Movement/Boost.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/client/Movement/FlightDebugOverlay.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Shift während W: Overlay zeigt innerhalb von 0,1 s 110 ±3 Studs/s, für 0,6 ±0,05 s; danach wieder 60 Studs/s.
- [ ] Shift im Stand: Schub geht in Kamera-Blickrichtung.
- [ ] Energie startet bei 100; jeder Schub senkt sie um genau 25.
- [ ] Nach 4 Schüben in Folge (Energie 0) löst ein 5. Shift-Druck nichts aus (Tempo bleibt 60).
- [ ] Energie steigt erst 0,8 s nach dem letzten Schub; von 0 auf 100 in 6,7 ±0,2 s (+0,8 s Pause).
- [ ] Attribut `BoostEnergy` am LocalPlayer ist im Explorer (Client-Ansicht) sichtbar und entspricht dem Overlay; `IsBoosting` ist genau während des Stosses `true`.
- [ ] Nach Respawn ist die Energie wieder 100.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Boost.Speed | 110 Studs/s | Recherche-Vorschlag (Tuning) |
| Boost.Duration | 0,6 s | Planner (Tuning) |
| Boost.Cost | 25 | Recherche-Vorschlag (Tuning) |
| Boost.MaxEnergy | 100 | Recherche-Vorschlag (Tuning) |
| Boost.RegenPerSecond | 15 | Recherche-Vorschlag (Tuning) |
| Boost.RegenDelay | 0,8 s | Recherche-Vorschlag (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
