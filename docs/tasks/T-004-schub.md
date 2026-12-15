# T-004: Schub und Schubenergie (Flug, Bodengang, Segelabstieg)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-004-schub
- **Abhängig von:** T-105 (Boden-Schwung und waagrechter Boden-Impuls; bringt T-101–T-104 und T-106 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-je-zustand

## Ziel
Der Spieler kann per Tastendruck einen kurzen Tempostoss („Schub“) auslösen, der Schubenergie kostet – im Flug
in Flugrichtung, am Boden und im Segelabstieg als horizontaler Stoss. Die Energie füllt sich nach einer kurzen
Pause langsam wieder auf.

## Umfang
- Schub = Stoss fester Dauer (Annahme GDD F2) mit `Boost.Duration`.
- **Schwung (GDD, entschieden; Annahme F25):** Der **Start** ist ein als Impuls markierter Sprung auf das Schub-Tempo.
  Das **Ende** ist weich: Das Tempo läuft von 110 aus über die normale Rate des jeweiligen Zustands zurück –
  nie ein abruptes Abschneiden.
- **Flug:** Tempo `max(Boost.Speed, Schwung-Tempo + Boost.MomentumBonus)` (Schwung-Modell T-106; höchstens 115),
  Richtung = aktuelle Bewegungseingabe (3D, kamerarelativ); ohne Eingabe Blickrichtung der Kamera. Nutzt
  `FlightController.SetSpeedOverride` (Impuls-Start aus T-104). Während des Schubs ist der Überschuss-Verfall
  pausiert; danach läuft das Tempo über die Flug-Rampe zurück auf das **gespeicherte Schwung-Tempo** (nicht auf 60,
  aber auch nie darüber). Schub erzeugt **keinen** dauerhaften Überschuss (GDD F27).
- **Bodengang** (entschieden, GDD F11): waagrechter Impuls mit `Boost.GroundSpeed` in Laufrichtung (ohne Eingabe:
  horizontale Kamerarichtung) über die Boden-Impuls-Schnittstelle aus T-105; danach Abbau über `Walk.OverspeedDecel`.
  Der Spieler bleibt im Zustand `Ground`, Schwerkraft wirkt weiter (kein Abheben). Läuft man dabei über eine Kante,
  greift das Auffangen aus T-102 (mit Schwung).
- **Segelabstieg** (Annahme GDD F11a/b): waagrechter Impuls mit `Boost.GroundSpeed`; die aktuelle Sinkrate
  (Segeln/Sturzflug/Anbremsen) bleibt, Zustand bleibt `Descent`. Ende: zurück auf das aktuelle Segel-Ziel mit der
  Rate von `Dive.RecoverTime` (≈ 75 Studs/s²).
- Ein Zustandswechsel während des Schubs (z. B. Doppeltipp) beendet den Schub; das aktuelle Tempo wird als Schwung
  in den neuen Zustand übernommen (kein Stopp).
- Kosten `Boost.Cost` in allen Zuständen; bei zu wenig Energie passiert nichts (kein Teil-Schub).
- Regeneration `Boost.RegenPerSecond`, beginnt erst `Boost.RegenDelay` nach dem letzten Schub (in allen Zuständen).
- Zustand für andere Systeme als Attribute am **LocalPlayer** (nur lokal, Namen aus `FlightConfig.Attributes`):
  `BoostEnergy` (Zahl 0..Max), `IsBoosting` (bool). Fabians HUD (T-005) und der FOV-Effekt (T-013) lesen nur diese.
- Debug-Overlay zeigt zusätzlich die Energie.
- Taste: Linke Shift (aus `InputConfig`), Aktion „Boost“ in `FlightInput`.
- Neuer Config-Wert `Boost.GroundSpeed` (shared, im PR erwähnen).
- **Nicht** Teil dieses Tasks: HUD-Anzeige (T-005), visuelle Effekte (T-013), Controller/Touch-Belegung, Server-Prüfung.

## Betroffene Dateien (geplant)
- `src/client/Movement/Boost.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/shared/Data/FlightConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
Sprung-Zähler aus T-104 vor jedem Test zurücksetzen; er muss bei allen Kriterien 0 bleiben (Schub-Start ist als Impuls markiert).
- [ ] Flug, Shift während W: Overlay zeigt im ersten Frame 110 ±3 Studs/s, für 0,6 ±0,05 s; danach stetiger Abbau auf 60 ±2 in 0,3 ±0,1 s (kein Sprung).
- [ ] **Kein Aufbau durch Spammen:** Waagrecht fliegend 4 Schübe so schnell wie möglich hintereinander: 0,4 s nach dem letzten Schub-Ende ist das Tempo 60 ±2 (kein Überschuss übrig).
- [ ] **Schub auf Schwung:** Mit 85 Studs/s Schwung (z. B. nach Sturz + Ausklinken) Shift: 110 ±3 für 0,6 s, danach stetig zurück auf ≈ 85 (nicht auf 60, nicht darüber). Mit 100 Schwung: 115 ±3.
- [ ] Flug, Shift im Stand: Schub geht in Kamera-Blickrichtung (auch schräg nach oben); danach stetig auslaufen bis Schweben.
- [ ] Bodengang, Shift während W: waagrechtes Tempo 110 ±5 Studs/s für 0,6 ±0,05 s, danach stetiger Abbau auf 16 ±1 in 0,95 ±0,15 s; Zustand bleibt `Ground`, Höhe ändert sich auf ebenem Boden um < 1 Stud.
- [ ] Bodengang, Shift mit Kamera steil nach oben: Stoss bleibt waagrecht (kein Abheben).
- [ ] Segelabstieg (Segeln, ohne W/S), Shift: waagrecht 110 ±5 Studs/s für 0,6 s, Vertikaltempo bleibt −12 ±1 Studs/s, danach stetig zurück auf 20 in 1,2 ±0,2 s; Zustand bleibt `Descent`.
- [ ] Einzeltipp Leertaste (Ausklinken) direkt nach einem Schub im Segelabstieg: Schub endet, Übergang in den Flug mit Schwung wie in T-102.
- [ ] Energie startet bei 100; jeder Schub (egal in welchem Zustand) senkt sie um genau 25.
- [ ] Nach 4 Schüben in Folge (Energie 0) löst ein 5. Shift-Druck nichts aus.
- [ ] Energie steigt erst 0,8 s nach dem letzten Schub; von 0 auf 100 in 6,7 ±0,2 s (+0,8 s Pause).
- [ ] Attribut `BoostEnergy` am LocalPlayer ist im Explorer (Client-Ansicht) sichtbar und entspricht dem Overlay; `IsBoosting` ist genau während des Stosses `true`.
- [ ] Doppeltipp Leertaste während eines Schubs im Flug (hoch oben): Schub endet, `IsBoosting` = `false`, Segelabstieg startet mit ≥ 100 Studs/s (Schwung, T-102).
- [ ] Nach Respawn ist die Energie wieder 100.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Boost.Speed | 110 Studs/s | Recherche-Vorschlag (Tuning) |
| Boost.GroundSpeed | 110 Studs/s | Planner (Tuning, neu) |
| Boost.MomentumBonus | +15 Studs/s (Schub = max(110, Schwung + 15)) | Planner (Tuning; Schub bleibt nützlich, vervielfacht aber keinen Vorteil) |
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
