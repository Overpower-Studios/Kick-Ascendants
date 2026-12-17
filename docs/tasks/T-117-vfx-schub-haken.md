# T-117: Effekte Schub und Haken (Stoss-Kette, Tempo-Streifen, Nachbild) – ersetzt die T-013-Platzhalter

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17; angepasst an den gemergten T-013-Code am 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-117-vfx-schub-haken
- **Abhängig von:** T-115, T-113 (Haken-Richtung `FxDashDir` und Posen; bringt T-108 und damit T-012 mit), T-116
  (Attachments an Händen/Füssen); T-014 (PR #66, offen) für die Multiplikator-Kriterien. T-004, T-007, T-013 sind gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Schub und Haken sind für alle Spieler auf Distanz klar erkennbar und voneinander unterscheidbar: Der Schub zündet
eine Kette explosiver Stösse aus den Füssen und zieht Tempo-Streifen nach sich, der Haken hinterlässt ein kurzes,
verwischtes Nachbild in Ausweichrichtung. Die Platzhalter-Effekte aus T-013 verschwinden dabei vollständig.

## Was mit dem T-013-Code passiert
| Datei / Teil | Was passiert |
|---|---|
| `src/client/Movement/FlightEffects.luau` (nach T-108 nur noch die Platzhalter `FlightBoostFx` und `FlightDashFx`) | **ersetzt und gelöscht**, samt Start-Zeile in `src/client/init.client.luau` |
| `FlightConfig.Effects.Assets`, `.Boost`, `.Dash`, `.MaxVisibleDashSeconds` + die zugehörigen Typen und Assert-Teile | **entfernt** (die neuen Werte stehen in `VfxConfig`; der Verweis „später Asset A-001“ entfällt, A-001 ist durch A-101/A-103/A-104 ersetzt) |
| `FlightConfig.Effects.Net`, Attribute `FxBoosting`/`FxDashAt`/`FxDashDir`, Remote `MovementFxState`, `MovementFxService`, `MovementSignals` | **bleiben** unverändert – das ist der Kanal, über den dieser Task die Zustände liest |
| `CameraConfig` / FOV in `FlightCamera.luau` | **bleibt** (T-013, nicht Teil dieses Tasks) |

## Umfang
- `src/client/Vfx/Effects/BoostDash.luau` (neu), für alle Charaktere (Distanz-Regeln aus T-115), angemeldet über
  `MovementSignals.Observe` (Arten `Boost` und `Dash`; eigener Charakter ohne Serverrunde, fremde über die
  Fx-Attribute – genau der Weg, den die T-013-Platzhalter heute nutzen):
  - **Schub-Stoss-Kette:** bei `Boost` an `Jet`-Pulse aus beiden Füssen entgegen der Schubrichtung zu den Zeiten
    `BoostPulseTimes` mit Längen `BoostPulseSizes` (erster am grössten) + kleiner `Puff` beim ersten Puls.
    Am Boden/im Segelabstieg waagrecht. Priorität `High`.
  - **Tempo-Streifen (Welt):** 2 `Streak`s hinter dem Körper (von den Füssen/Schultern nach hinten), sichtbar,
    solange Schub läuft oder das (abgeleitete) Tempo ≥ `StreakMinSpeed × speedMultiplier` ist; Länge nach Tempo
    (Grenzen ebenfalls × `speedMultiplier`), Farbe Team-Hell. Positionen der Streifen springen im Takt (choppy),
    nicht flüssig.
  - **Haken-Nachbild:** bei `Dash` 3 `Streak`s in Körperbreite vom Startpunkt in Haken-Richtung (`payload.dir` bzw.
    `FxDashDir`), sichtbar `AfterimageTicks` Takte, Farbe Team-Hell/Team-Hauptton; dazu ein kleiner `Jet` aus der Hand
    **und** dem Fuss der Gegenseite (z. B. Haken nach rechts → Stoss links).
  - Schub und Haken müssen sich in **Form und Rhythmus** unterscheiden (Kette über 0,4 s vs. ein einzelner kurzer
    Streifen), nicht nur in der Farbe.
- **Tempo-Multiplikator (T-014/T-020):** Die Stoss-Kette sieht bei jedem Multiplikator gleich aus (Schub bleibt
  Schub). Nur die Tempo-Schwellen der Streifen werden skaliert, damit ein verlangsamter Spieler im Sturz/mit Schwung
  ebenfalls Streifen zeigt. Kein eigener „verlangsamt“-Effekt.
- **Teleport/Korrektur (T-012):** Art `Teleport` → `VfxService.ClearCharacter` (T-115): Stoss-Kette bricht ab,
  Streifen und Trails werden geleert. Es darf **kein** Streifen quer über die Karte vom alten zum neuen Ort entstehen.
- **Tod/Respawn/Verlassen:** alle Effekte des Charakters weg (wie bisher in T-013).
- Austauschbarkeit: Texturen/Formen an **einer** Stelle referenziert (`VfxConfig`), damit die finalen Texturen aus
  A-101/A-103/A-104 ohne Logik-Änderung eingesetzt werden können (T-123).
- **Nicht** Teil dieses Tasks: Bildschirm-Speedlines (T-118), FOV (T-013, bleibt), Staub bei Boden-Schub (T-119),
  Änderungen am Kanal (`MovementFxService`, Remote).

## Betroffene Dateien (geplant)
- `src/client/Vfx/Effects/BoostDash.luau` (neu)
- `src/client/Movement/FlightEffects.luau` (gelöscht), `src/client/init.client.luau` (Start-Zeile von `FlightEffects` entfernen – gemeinsam genutzt, im PR erwähnen)
- `src/shared/Data/FlightConfig.luau` (Effekt-Platzhalter-Abschnitte entfernen, `Effects.Net` bleibt – shared)
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A schubt im Flug: B sieht 3 Stösse aus A's Füssen (zu ≈ 0 / 0,2 / 0,4 s nach Start, ±1 Takt), der erste sichtbar am grössten.
- [ ] Während A's Schub sind hinter A Tempo-Streifen in A's Team-Hellton sichtbar; 1 Takt nach Ende des Schubs bei < 70 Studs/s verschwinden sie.
- [ ] A fliegt mit Schwung ≥ 70 Studs/s ohne Schub (nach Sturz + Ausklinken): Tempo-Streifen sichtbar; < 70: nicht.
- [ ] A macht Q + D: B sieht ein Nachbild nach rechts (vom Startpunkt aus), sichtbar 2 Takte (≤ 0,2 s), plus einen kleinen Stoss auf A's linker Seite. Gleiches per Controller (R1) und Touch-Button „Haken“.
- [ ] Unterscheidbarkeit auf Distanz: B steht 60 Studs entfernt; eine dritte Person (Playtester) erkennt bei 10 zufälligen Manövern von A (Schub oder Haken) mindestens 9-mal richtig, welches es war.
- [ ] Schub am Boden und im Segelabstieg: Stösse waagrecht nach hinten.
- [ ] Die T-013-Platzhalter sind weg: Im Explorer gibt es an keinem HumanoidRootPart mehr `FlightBoostFx`, `FlightDashFx`, `FlightDashLeft`/`FlightDashRight`; `FlightConfig.Effects` enthält nur noch `Net`; die T-013-Kriterien „B sieht Schub und Haken von A“ und „Haken-Effekt ≤ 0,3 s“ gelten mit den neuen Effekten weiter.
- [ ] Spätbeitritt: Ein dritter Client tritt bei, während A schubt → er sieht A's Tempo-Streifen sofort (ohne auf den nächsten Schub zu warten).
- [ ] Multiplikator 0,5 (`SetModifier(A, "test", 0.5)`): A schubt (≈ 55 Studs/s) → Stoss-Kette in voller Grösse + Streifen; A fliegt ohne Schub mit Grundtempo 30 → keine Streifen; voller Sturzflug (50) → Streifen (≥ 35).
- [ ] Teleport (T-012): A fliegt mit Schub und wird zurückgesetzt (Absturz unter `MinHeight` oder Server-Command-Bar `ServerTeleport.teleport`): Auf A und B ist kein Streifen zwischen altem und neuem Ort zu sehen, die Stoss-Kette bricht ab.
- [ ] Effekte von A sind auf B nicht sichtbar, wenn A > 300 Studs entfernt ist.
- [ ] FPS im 2-Client-Test beim Schub sinkt um höchstens 5 % (Stats-Overlay).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| BoostPulseTimes | 0 / 0,2 / 0,4 s | Planner |
| BoostPulseSizes | 3,0 / 2,0 / 2,0 Studs | Planner |
| StreakMinSpeed | 70 Studs/s (= Grundtempo + 10) × Tempo-Multiplikator | Planner |
| StreakLength | 4–10 Studs nach Tempo (70 → 4, 115 → 10; Tempo-Grenzen × Multiplikator) | Planner |
| AfterimageTicks | 2 | Planner |
| AfterimageWidth | 2 Studs | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
