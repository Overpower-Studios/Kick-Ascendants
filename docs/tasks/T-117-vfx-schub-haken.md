# T-117: Effekte Schub und Haken (Stoss-Kette, Tempo-Streifen, Nachbild)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-117-vfx-schub-haken
- **Abhängig von:** T-115, T-113 (Signale `BoostStart`/`DashStart` und Posen; bringt T-004/T-007 mit), T-116 (Attachments an Händen/Füssen)
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Schub und Haken sind für alle Spieler auf Distanz klar erkennbar und voneinander unterscheidbar: Der Schub zündet
eine Kette explosiver Stösse aus den Füssen und zieht Tempo-Streifen nach sich, der Haken hinterlässt ein kurzes,
verwischtes Nachbild in Ausweichrichtung. Ersetzt die Effekt-Teile des alten T-013.

## Umfang
- `src/client/Vfx/Effects/BoostDash.luau` (neu), für alle Charaktere (Distanz-Regeln aus T-115):
  - **Schub-Stoss-Kette:** beim `BoostStart` `Jet`-Pulse aus beiden Füssen entgegen der Schubrichtung zu den Zeiten
    `BoostPulseTimes` mit Längen `BoostPulseSizes` (erster am grössten) + kleiner `Puff` beim ersten Puls.
    Am Boden/im Segelabstieg waagrecht. Priorität `High`.
  - **Tempo-Streifen (Welt):** 2 `Streak`s hinter dem Körper (von den Füssen/Schultern nach hinten), sichtbar,
    solange Schub läuft oder das (abgeleitete) Tempo ≥ `StreakMinSpeed` ist; Länge nach Tempo, Farbe Team-Hell.
    Positionen der Streifen springen im Takt (choppy), nicht flüssig.
  - **Haken-Nachbild:** beim `DashStart` 3 `Streak`s in Körperbreite vom Startpunkt in Haken-Richtung, sichtbar
    `AfterimageTicks` Takte, Farbe Team-Hell/Team-Hauptton; dazu ein kleiner `Jet` aus der Hand **und** dem Fuss
    der Gegenseite (z. B. Haken nach rechts → Stoss links).
  - Schub und Haken müssen sich in **Form und Rhythmus** unterscheiden (Kette über 0,4 s vs. ein einzelner kurzer
    Streifen), nicht nur in der Farbe.
- Austauschbarkeit: Texturen/Formen an **einer** Stelle referenziert (Config), damit die finalen Texturen aus
  A-101/A-103/A-104 ohne Logik-Änderung eingesetzt werden können (T-123).
- **Nicht** Teil dieses Tasks: Bildschirm-Speedlines (T-118), FOV (T-013), Staub bei Boden-Schub (T-119).

## Betroffene Dateien (geplant)
- `src/client/Vfx/Effects/BoostDash.luau` (neu)
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A schubt im Flug: B sieht 3 Stösse aus A's Füssen (zu ≈ 0 / 0,2 / 0,4 s nach Start, ±1 Takt), der erste sichtbar am grössten.
- [ ] Während A's Schub sind hinter A Tempo-Streifen in A's Team-Hellton sichtbar; 1 Takt nach Ende des Schubs bei < 70 Studs/s verschwinden sie.
- [ ] A fliegt mit Schwung ≥ 70 Studs/s ohne Schub (nach Sturz + Ausklinken): Tempo-Streifen sichtbar; < 70: nicht.
- [ ] A macht Q + D: B sieht ein Nachbild nach rechts (vom Startpunkt aus), sichtbar 2 Takte (≤ 0,2 s), plus einen kleinen Stoss auf A's linker Seite.
- [ ] Unterscheidbarkeit auf Distanz: B steht 60 Studs entfernt; eine dritte Person (Playtester) erkennt bei 10 zufälligen Manövern von A (Schub oder Haken) mindestens 9-mal richtig, welches es war.
- [ ] Schub am Boden und im Segelabstieg: Stösse waagrecht nach hinten.
- [ ] Effekte von A sind auf B nicht sichtbar, wenn A > 300 Studs entfernt ist.
- [ ] FPS im 2-Client-Test beim Schub sinkt um höchstens 5 % (Stats-Overlay).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| BoostPulseTimes | 0 / 0,2 / 0,4 s | Planner |
| BoostPulseSizes | 3,0 / 2,0 / 2,0 Studs | Planner |
| StreakMinSpeed | 70 Studs/s (= Grundtempo + 10) | Planner |
| StreakLength | 4–10 Studs nach Tempo (70 → 4, 115 → 10) | Planner |
| AfterimageTicks | 2 | Planner |
| AfterimageWidth | 2 Studs | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
