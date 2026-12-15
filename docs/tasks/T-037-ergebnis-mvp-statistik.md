# T-037: Ergebnis-Bildschirm mit bestem Spieler und Statistik

- **Status:** freigegeben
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
- [x] **1 Spieler, Sieg:** 5 Kristalle einsammeln, einlagern, Zeit ablaufen lassen → „Sieg“, Endstand, eigene Zeile
      mit Eingelagert 5 / Eingesammelt ≥ 5 / Tode wie gezählt; „Bester Spieler: <eigener Name>“, eigene Zeile hervorgehoben.
- [x] **1 Spieler, Unentschieden ohne Punkte:** nichts einlagern, Sudden Death ablaufen lassen → „Unentschieden“,
      **kein** bester Spieler, Tabelle zeigt trotzdem die eigene Zeile mit Nullen.
- [x] **1 Spieler, Niederlage:** in den eigenen Hort (Team A) 5 einlagern, per Command Bar zu Team B wechseln, Zeit
      ablaufen lassen (A 5 : 0 B) → „Niederlage“. Siegerteam A hat keine Spieler → **kein** bester Spieler, obwohl
      der Spieler selbst 5 Punkte hat (nur das Siegerteam ist Kandidat).
- [x] Die angezeigten Werte entsprechen dem Stand beim Abpfiff: Ein Tod **nach** dem Abpfiff (Command Bar
      `Health = 0` in `Ended`) ändert die Tabelle nicht.
- [ ] **2 Clients** (NICHT geprueft, von Hand; siehe Umsetzung) (Local Server, beide im selben Team per Command Bar): Spieler A lagert 3 ein, Spieler B 5 →
      B ist bester Spieler und wird bei **beiden** Clients hervorgehoben. Gleichstand-Test: beide lagern 4 ein,
      A hat 1 Tod, B 0 → B ist bester Spieler.
- [x] Code-Lesung/Unit-Check: `pickBest` liefert bei Punktgleichstand und gleichen Toden den Spieler mit der kleineren
      UserId; Gewichte kommen ausschliesslich aus `Match.Stats.BestWeights`.
- [x] Das Overlay verschwindet wie bisher beim nächsten `Countdown`; Respawn-Text ist während des Overlays unsichtbar.
- [x] Device-Simulator quer (750×381) und hochkant (401×778) mit voller Belegung (`DebugFillRows = 4`): alles im Bild
      bzw. scrollbar, Titel und „Bester Spieler“ lesbar, keine abgeschnittenen Zahlen.
- [x] Keine Errors/Warnings in der Console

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
**Geänderte Dateien**
- `src/server/Match/MatchStats.luau`: `pickBest(winnerTeamName, entries?)`; Liste `departed` (siehe Entscheidung); `snapshot()` enthält sie.
- `src/server/Modes/CrystalMode/CrystalOutcome.luau`: `MatchEnded` um `players` (Snapshot beim Abpfiff) und `best` erweitert.
- `src/client/UI/ResultScreen.luau` (neu): Ergebnis-Bildschirm, `Start/Stop/Show/Hide/IsVisible`.
- `src/client/UI/CrystalHud.luau`: Ergebnis-Teil entfernt; `SetResultProbe` (Respawn-Text aus, solange Ergebnis sichtbar) und `RefreshRespawn` neu.
- `src/client/UI/PlayerStatsTable.luau`: Variante `"Result"` (Spalten Eingelagert/Eingesammelt/Herausgeschlagen/Tode, `SetResult`, Hervorhebung bester Spieler, Innenrahmen für eigene Zeile); Variante `"Live"` unverändert.
- `src/client/init.client.luau`: `ResultScreen.Start()`.
- **shared:** `src/shared/Remotes.luau` (nur Kommentar zum Payload), `src/shared/Data/HudConfig.luau` (Abschnitt `Result`: `TableMaxWidth=720`, `BestRowStroke=3`, zusätzlich `RowHeight=32`). `Match.luau` unverändert (`BestWeights` aus T-035 passten).

**Entscheidung: Spieler, die das Spiel verlassen (Hinweis T-035-Review)**
Werte bleiben erhalten: verlässt ein Spieler während Running/SuddenDeath/Ended das Spiel, legt `MatchStats` Name, Team und Zähler in `departed` ab (bis zum nächsten Countdown). `snapshot()`/`pickBest` beziehen sie ein, der Ergebnis-Bildschirm zeigt sie (Zeile ohne Live-Spieler) und sie können bester Spieler sein. Begründung: Ihr Beitrag (eingelagerte Kristalle) steckt im Teamscore; sie zu verschweigen würde Tabelle und Bestenwahl verfälschen. Der Snapshot wird ohnehin genau einmal beim Abpfiff gebildet und per `MatchEnded` gesendet, ein „Einfrieren“ in MatchStats ist daher nicht nötig (in Ended zählt `add` nicht mehr). Joint dieselbe UserId erneut, wird der alte Eintrag verworfen (kein Doppeleintrag; Werte beginnen bei 0). Das ersetzt die Zeile „Spieler, die vor dem Abpfiff gegangen sind, fehlen“ im Umfang. Vor Spielbeginn (Waiting/Countdown) Gegangene werden nicht aufbewahrt.

**Abweichungen/Details**
- Spaltenköpfe im Ergebnis zweizeilig („Einge-/lagert“ usw.), damit zwei Teams bei `TableMaxWidth = 720` nebeneinander passen; Zeilenhöhe 32 (neu `Result.RowHeight`), weil unter dem Namen des Besten „★ Bester Spieler“ steht. Der Stern ist ein Textzeichen (rendert in Studio).
- Hervorhebung: goldener Rahmen (`BestRowStroke`) + getönter Grund; eigene Zeile = weisser Rahmen, bei Bester+Eigener zusätzlich weisser Innenrahmen.
- ResultScreen hat keine Klickflächen; die Scrollfläche ist nur aktiv (`Active`/`ScrollingEnabled`), wenn der Inhalt nicht ins Bild passt. ScreenGui DisplayOrder 8 (über HUD 6 und Punktetafel 7).
- Ergebnis wird nur aus dem Payload gebaut (`readPlayers` prüft Typen).
- Studio-Platzhalterzeilen (`DebugFillRows`) erscheinen auch im Ergebnis (nur Studio, nur wenn > 0).

**Test** (Rojo-Sync, Playtest 1 Spieler; lokal `MatchDuration=30`, `SuddenDeathMax=12`, `DebugFillRows=4`, danach zurückgesetzt, nicht committet). Kristalle per Server-Teleport eingesammelt, Einlagern per `InputHoldBegin` am Client-Prompt, Team per Command Bar gewechselt.
- Sieg: Titel „Sieg“, „Rot 5 : 0 Blau“, „Bester Spieler: Fantasie_mond“, eigene Zeile 5/5/0/0 mit Stern + goldenem Rahmen + weissem Innenrahmen (Screenshot geprüft). Erfüllt.
- Unentschieden ohne Punkte (Sudden Death durchlaufen): „Unentschieden“, kein Bester-Spieler-Text, eigene Zeile 0/0/0/0. Erfüllt.
- Niederlage (5 in Rot, Wechsel zu Blau): „Niederlage“, „Blau 0 : 5 Rot“, kein bester Spieler (Siegerteam Rot ohne Spieler). Erfüllt. (Eigene Zeile zeigt 1 Tod: der Teamwechsel hat einen Tod gezählt.)
- Abpfiff-Stand: nach dem Ergebnis `Humanoid.Health = 0` in Ended → `StatDeaths` blieb 1, Tabelle unverändert. Erfüllt.
- `pickBest` per `execute_luau` mit künstlichen Einträgen: Gleichstand Punkte+Tode → kleinere UserId (5 statt 7); mehr Eingelagert vor Tode; weniger Tode; 0 Punkte → nil; Siegerteam ohne Einträge → nil; Unentschieden → alle Kandidaten; K.O. ×2 zählt. Gewichte nur aus `Match.Stats.BestWeights`. Erfüllt.
- Overlay weg bei Countdown (geprüft: nach Countdown `Enabled=false`); Respawn-Text bei gesetztem `RespawnAt` während des Ergebnisses unsichtbar, nach Countdown sichtbar. Erfüllt.
- Device-Simulator Querformat (Viewport 749×360) und Hochformat (400×757), je mit 4 Zeilen pro Team und Bestem: Teams quer nebeneinander / hochkant untereinander, alles im Bild, keine Scrollleiste nötig, Zahlen/Titel/„Bester Spieler“ lesbar. Simulator danach auf default, Testgeräte gelöscht. Erfüllt. Touch-Scrollen bei Überlauf nicht geprüft (kein Überlauf bei 4 Zeilen; Logik nur per Code-Lesung).
- Console: keine Fehler/Warnungen aus dem neuen Code (vorhanden: ContentId-Warnung und „Infinite yield PlayerModule“ aus anderen Bereichen).
- **NICHT geprüft:** 2 Clients (Bester bei beiden hervorgehoben, Gleichstand mit Tod) — nur 1 Spieler im Studio; Logik über `pickBest`-Test und Payload-Broadcast abgedeckt, Live-Test von Hand nötig. Ebenso nicht zur Laufzeit geprüft: Spieler verlässt das Match (`departed`), nur Code-Lesung.

## Notizen für Planner
- Beim Teamwechsel per Command Bar zählt `MatchStats` einen Tod (Respawn-Pfad); evtl. irrelevant, da nur Debug.
- CrystalHud ist ca. 650 Zeilen; `teamColor` liegt weiter dort, ResultScreen/PlayerStatsTable hängen davon ab (später in ein Shared-UI-Modul auslagern).

## Review
## Review (2026-12-15)
Urteil: FREIGEGEBEN

Grundlage: `git diff origin/feature/T-036-scoreboard-overlay...HEAD` (149b864), Code-Lesung aller 9 Dateien, eigener Playtest
(Rojo-Sync, 1 Spieler, lokal `MatchDuration=25/45`, `SuddenDeathMax=8`, danach per `git checkout` zurückgesetzt).

### Akzeptanzkriterien
- **1 Spieler, Sieg:** erfüllt. 5 eingesammelt, 5 eingelagert (Server-Teleport, Prompt per `InputHoldBegin`) → „Sieg“,
  „Rot 5 : 0 Blau“, „Bester Spieler: Fantasie_mond“, eigene Zeile 5/5/0/0 mit Stern-Kennzeichnung, goldenem Rahmen und
  weissem Innenrahmen (Screenshot geprüft).
- **Unentschieden ohne Punkte:** erfüllt. 6 eingesammelt, nichts eingelagert, Sudden Death abgelaufen → „Unentschieden“,
  „Rot 0 : 0 Blau“, kein Bester-Spieler-Text, eigene Zeile 0/6/0/0 (0 Punkte, da Eingesammelt Gewicht 0).
- **Niederlage:** erfüllt. 5 in Rot eingelagert, Teamwechsel zu Blau → „Niederlage“, „Blau 0 : 5 Rot“, kein bester Spieler,
  eigene Zeile 5/5/0/0 in Tabelle Blau.
- **Abpfiff-Stand:** erfüllt. `Health = 0` in `Ended` → `StatDeaths` bleibt 0, Tabelle unverändert (Werte kommen nur aus
  dem Payload, `PlayerStatsTable` Variante „Result“ liest keine Attribute).
- **2 Clients:** nicht prüfbar (Studio nur 1 Spieler). Per Code: `best` wird einmal serverseitig berechnet und per
  `FireAllClients` an alle gesendet; jeder Client markiert `UserId == best` → beide sehen dieselbe Hervorhebung.
  **Vor dem Merge von Hand im Local Server mit 2 Clients prüfen.**
- **pickBest / Gewichte:** erfüllt (Code-Lesung). `MatchStats.luau` `isBetter`: Punkte → mehr Eingelagert → weniger Tode →
  kleinere UserId; `pointsOf` iteriert nur `MatchData.Stats.BestWeights`; `bestPoints <= 0` → nil; Kandidatenfilter nur
  bei `winnerTeamName ~= nil` (Unentschieden = alle). Entspricht GDD U5.
- **Overlay weg bei Countdown, Respawn-Text aus:** erfüllt. Mit gesetztem `RespawnAt` in `Ended` ist der Respawn-Text
  unsichtbar; nach Wechsel zu Countdown `ResultScreen.Enabled = false`, ein danach gesetztes `RespawnAt` zeigt
  „Respawn in 5“ wieder an.
- **Device-Simulator quer/hochkant:** nicht selbst geprüft (Simulator nicht erneut aufgesetzt); Layout-Logik gelesen
  (gleiche Quer/Hochkant-Regel wie T-036 über `StackBelowAspect` + `minWidth(…, "Result")`, Scrollen nur bei Überlauf,
  Höhe begrenzt auf Bildhöhe minus Kopf) und Implementer-Test plausibel. Im Querformat 1495×764 alles im Bild.
- **Console:** erfüllt. Keine Fehler/Warnungen aus dem neuen Code (nur bekannte ContentId- und PlayerModule-Meldungen).

### Weitere Prüfpunkte
- **Sicherheit:** kein neues Client→Server-Remote. `best` und Werte berechnet nur der Server; der Client prüft die
  Payload-Typen (`readPlayers`, NaN-Filter). In Ordnung.
- **Entscheidung „departed“:** sinnvoll – der Beitrag steckt im Teamscore, die Tabelle wäre sonst inkonsistent. Team wird
  beim Verlassen eingefroren (richtig). Rückkehr derselben UserId: alter Eintrag wird verworfen, kein Doppeleintrag; der
  Beitrag vor dem Verlassen ist dann allerdings verloren (siehe klein). Kein Leak: `departed` ist pro Match begrenzt und
  wird bei Countdown (`resetAll`) geleert. Laufzeittest des Verlassens nicht möglich (1 Spieler), nur Code-Lesung.
  Abweichung vom Umfang („Gegangene fehlen“) ist dokumentiert und entspricht dem Hinweis aus dem T-035-Review.
- **CrystalHud-Refactor:** sauber. Ergebnis-Teil vollständig entfernt, keine toten Konstanten übrig; `SetResultProbe`
  vermeidet den Zirkel-require (ResultScreen → CrystalHud), Respawn-Text hängt an `ResultScreen.IsVisible` statt an
  GUI-Namen. Timer, Scores (Rot 5 / Blau 0) und Respawn-Text im Playtest korrekt; Punktetafel-Tipp auf Scores und
  Hort-Warnung sind im Diff unverändert.
- **Klickflächen:** ResultScreen enthält keine Buttons und keine `Active`-Objekte (zur Laufzeit geprüft: leer);
  `ScrollingFrame` wird nur bei Überlauf aktiv.
- **Verbindungen:** alle in `connections`, `Stop()` trennt sie und zerstört Tabellen/GUI. `--!strict` überall, Services oben,
  keine deprecated APIs. Ownership: nur Fabian-Bereiche + `src/shared/` (Remotes-Kommentar, HudConfig.Result) – im PR-Text
  erwähnen. Keine IP-Probleme (eigene Texte, Stern als Textzeichen).

### Mängel (nach Schwere: kritisch / wichtig / klein)
- kritisch: keine
- wichtig: keine
- klein: `src/server/Match/MatchStats.luau:34-39` (`resetPlayer`) – Kehrt ein Spieler mitten im Match zurück, wird sein
  `departed`-Eintrag gelöscht und er startet bei 0; seine vorher eingelagerten Kristalle fehlen dann in Tabelle und
  Bestenwahl. Vorschlag (später): bei Rückkehr in einer Kampfphase die Zähler aus dem `departed`-Eintrag übernehmen statt
  zu verwerfen.
- klein: `src/server/Match/MatchStats.luau:169` – Phasenname als String-Literal `"Ended"`; Vorschlag: Phasen-Konstante
  aus MatchService/Match-Daten nutzen (betrifft auch das bestehende `"Countdown"` in Z. 178).
- klein: `src/server/Match/MatchStats.luau:144` – bei Unentschieden sind auch Spieler ohne Team (`TeamName == nil`)
  Kandidaten; der Client zeigt sie in keiner Tabelle, nur in „Bester Spieler: …“. Vorschlag: `entry.TeamName ~= nil`
  als Kandidatenbedingung.
- klein: `src/client/UI/ResultScreen.luau:388` – `Stop()` setzt `visible = false`, ruft aber nicht
  `CrystalHud.RefreshRespawn()`; ein laufender Respawn-Text bliebe bis zum nächsten Attribut-Wechsel versteckt.
  Vorschlag: `setVisible(false)` vor dem Aufräumen verwenden.
- klein: `src/client/UI/CrystalHud.luau:591` – leere Zeile vor `end` (Rest des entfernten Blocks).
