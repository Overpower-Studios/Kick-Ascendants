# T-037: Ergebnis-Bildschirm mit bestem Spieler und Statistik

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-037-ergebnis-mvp-statistik
- **Abhängig von:** T-035 (MatchStats), T-036 (wiederverwendbare Spielerzeilen); baut auf T-027/T-028 auf (gemerged)
- **GDD-Abschnitt:** docs/design/GDD.md#game-ui-im-match-prototyp

## Ziel
Am Matchende sieht jeder Spieler nicht nur Sieg/Niederlage und Endstand, sondern auch, was jeder Spieler beigetragen
hat, und der beste Spieler wird hervorgehoben.

**Hinweis aus dem T-035-Review:** `MatchStats` verwirft die Zähler eines Spielers, der das Spiel verlässt
(`MatchStats.luau`, PlayerRemoving), und `snapshot()` enthält ihn dann nicht mehr. Hier bewusst entscheiden, z. B.
Werte beim Verlassen während des Matches bis `Ended` aufbewahren und den Snapshot bei `Ended` einfrieren.

## Umfang
- **Server** (`src/server/Modes/CrystalMode/CrystalOutcome.luau` + `src/server/Match/MatchStats.luau`):
  - Neue Funktion `MatchStats.pickBest(winnerTeamName: string?): number?` (UserId oder nil) nach der Regel unten.
  - `report()` erweitert das `MatchEnded`-Payload um `players` (Liste aus `MatchStats.snapshot()`, Werte zum Zeitpunkt
    des Abpfiffs) und `best` (UserId oder nil). Bestehende Felder `winner`, `scores`, `reason` bleiben unverändert.
  - Kommentar in `src/shared/Remotes.luau` (shared → im PR-Text erwähnen) beschreibt das erweiterte Payload.
- **Regel „Bester Spieler“** (Werte in `Match.Stats`, Startvorschlag siehe Offene Entscheidung U5):
  - Punkte = Σ (Zähler × Gewicht) aus `Match.Stats.BestWeights` (Start: Eingelagert × 1, Herausgeschlagen × 1,
    K.O. × 2; Rest 0).
  - Kandidaten: Spieler des Siegerteams; bei Unentschieden alle Spieler.
  - Gleichstand: mehr Eingelagert → weniger Tode → kleinere UserId (deterministisch).
  - Hat der Beste 0 Punkte, gibt es keinen besten Spieler (`best = nil`).
- **Client:** Ergebnis-Overlay aus `CrystalHud.luau` in ein eigenes Modul `src/client/UI/ResultScreen.luau` verschieben
  (CrystalHud ist bereits ca. 800 Zeilen) und erweitern:
  - Oben wie bisher: Sieg / Niederlage / Unentschieden + Endstand.
  - Darunter beide Teams mit den Zeilen aus T-036 (`PlayerStatsTable`), Spalten: Eingelagert, Eingesammelt,
    Herausgeschlagen, Tode (K.O./Kicks nach `ShowCombatColumns`). Werte aus dem Payload, **nicht** aus den
    Live-Attributen (Abpfiff-Stand).
  - Bester Spieler: Zeile mit Hervorhebung (Farbe + Rahmen) und Kennzeichnung (Text „Bester Spieler“ und
    Platzhalter-Symbol, z. B. Stern aus Frames/Text-Zeichen); zusätzlich eine Zeile unter dem Titel
    „Bester Spieler: <Name>“. Ohne besten Spieler entfällt beides.
  - Eigene Zeile wie in T-036 markiert.
  - Spieler, die vor dem Abpfiff gegangen sind, fehlen (kein Fehler).
  - CrystalHud blendet den Respawn-Text weiter aus, solange das Ergebnis sichtbar ist – über eine Funktion von
    `ResultScreen` (z. B. `ResultScreen.IsVisible()`), nicht über GUI-Namen.
  - Layout: quer Teams nebeneinander, hochkant untereinander (gleiche Regel wie T-036); nichts ausserhalb des Bildes.
- **Nicht** Teil dieses Tasks: Belohnungen/Währung, Button „Zur Lobby“, Rang-Punkte (kommen mit Lobby-Place/
  Fortschritt), Animationen, Statistik über mehrere Matches.

## Betroffene Dateien (geplant)
- `src/server/Match/MatchStats.luau`, `src/server/Modes/CrystalMode/CrystalOutcome.luau`
- `src/client/UI/ResultScreen.luau` (neu), `src/client/UI/CrystalHud.luau` (Ergebnis-Teil entfernen),
  `src/client/UI/PlayerStatsTable.luau` (aus T-036, ggf. erweitert), `src/client/init.client.luau`
- `src/shared/Remotes.luau` (nur Kommentar), `src/shared/Data/Match.luau` (`Stats.BestWeights` aus T-035, nur falls
  Anpassung nötig), `src/shared/Data/HudConfig.luau` (Abschnitt `Result`)

## Akzeptanzkriterien (im Playtest prüfbar)
Zum schnellen Testen lokal (nicht committen) `Match.MatchDuration` auf 30 s setzen.
- [ ] **1 Spieler, Sieg:** 5 Kristalle einsammeln, einlagern, Zeit ablaufen lassen → „Sieg“, Endstand, eigene Zeile
      mit Eingelagert 5 / Eingesammelt ≥ 5 / Tode wie gezählt; „Bester Spieler: <eigener Name>“, eigene Zeile hervorgehoben.
- [ ] **1 Spieler, Unentschieden ohne Punkte:** nichts einlagern, Sudden Death ablaufen lassen → „Unentschieden“,
      **kein** bester Spieler, Tabelle zeigt trotzdem die eigene Zeile mit Nullen.
- [ ] **1 Spieler, Niederlage:** in den eigenen Hort (Team A) 5 einlagern, per Command Bar zu Team B wechseln, Zeit
      ablaufen lassen (A 5 : 0 B) → „Niederlage“. Siegerteam A hat keine Spieler → **kein** bester Spieler, obwohl
      der Spieler selbst 5 Punkte hat (nur das Siegerteam ist Kandidat).
- [ ] Die angezeigten Werte entsprechen dem Stand beim Abpfiff: Ein Tod **nach** dem Abpfiff (Command Bar
      `Health = 0` in `Ended`) ändert die Tabelle nicht.
- [ ] **2 Clients** (Local Server, beide im selben Team per Command Bar): Spieler A lagert 3 ein, Spieler B 5 →
      B ist bester Spieler und wird bei **beiden** Clients hervorgehoben. Gleichstand-Test: beide lagern 4 ein,
      A hat 1 Tod, B 0 → B ist bester Spieler.
- [ ] Code-Lesung/Unit-Check: `pickBest` liefert bei Punktgleichstand und gleichen Toden den Spieler mit der kleineren
      UserId; Gewichte kommen ausschliesslich aus `Match.Stats.BestWeights`.
- [ ] Das Overlay verschwindet wie bisher beim nächsten `Countdown`; Respawn-Text ist während des Overlays unsichtbar.
- [ ] Device-Simulator quer (750×381) und hochkant (401×778) mit voller Belegung (`DebugFillRows = 4`): alles im Bild
      bzw. scrollbar, Titel und „Bester Spieler“ lesbar, keine abgeschnittenen Zahlen.
- [ ] Keine Errors/Warnings in der Console

## Balancing-/Layout-Startwerte
In `src/shared/Data/Match.luau`, `Stats.BestWeights`:
| Wert | Start | Quelle |
|---|---|---|
| Eingelagert | 1 | P (Recherche: bester Spieler = meiste Punkte aus Kristallen + Ausschaltungen, Siegerteam) |
| Herausgeschlagen (Hort) | 1 | P |
| K.O. | 2 (wirkt erst mit Kampf) | P |
| Eingesammelt, Tode, Kicks | 0 | P |
| Kandidaten bei Unentschieden | alle Spieler | P (U5) |

In `src/shared/Data/HudConfig.luau`, Abschnitt `Result`:
| Wert | Start | Quelle |
|---|---|---|
| `TableMaxWidth` | 720 virtuelle px (wie Punktetafel) | P |
| `BestRowStroke` | 3 virtuelle px | P |
| Anzeigedauer | unverändert `Match.EndScreenDuration` = 10 s | bestehend |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
