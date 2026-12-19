# T-020: Trage-Slowdown (langsamer mit Kristallen)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-020-trage-slowdown
- **Abhängig von:** T-014 (Tempo-Modifikator, `SpeedModifiers`), T-015, T-019
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus, docs/design/GDD.md#abgleich-flug--kristall-modus-2026-12-14

## Ziel
Wer Kristalle trägt, bewegt sich spürbar langsamer – linear pro getragenem Kristall, ohne Tragelimit,
aber nie langsamer als die Mindestgeschwindigkeit (GDD K-5, entschieden).

Umgeschnitten 2026-12-15 (Entscheidung Fabian, GDD „Abgleich Flug ↔ Kristall-Modus“): Der Abzug läuft
**nur serverseitig** über den Tempo-Modifikator aus T-014. Der frühere client-seitige Teil
(`src/client/Movement/SpeedModifiers.luau`, `CrystalCarryModifier`) und die Übergangslösung über
`Humanoid.WalkSpeed` **entfallen**.

## Umfang
- Server: Bei **jeder** Änderung des Player-Attributs `CarriedCrystals` (Einsammeln, Einlagern, Tod/Drop, Absturz,
  Rundenende, Beitritt) wird aufgerufen:
  `SpeedModifiers.SetModifier(player, "CrystalCarry", CrystalMode.getSpeedMultiplier(n))`
  – `n` = aktueller Wert von `CarriedCrystals` (nicht-Zahl → 0), Formel nur aus `CrystalMode.getSpeedMultiplier`
  (T-015), keine eigene Formel.
- Umsetzung als kleines Server-Modul, das für alle (auch später beitretende) Spieler
  `GetAttributeChangedSignal("CarriedCrystals")` beobachtet; beim Start einmal mit dem aktuellen Wert setzen.
  Verbindungen bei `PlayerRemoving` trennen (die Einträge in `SpeedModifiers` räumt T-014 selbst auf).
- Das Modul liest nur das Attribut; es ändert nichts an Fabians Kristall-Code in `src/server/Modes/`.
- Client und Server-Prüfung brauchen keine Änderung: Der Client wendet `FlightSpeedMultiplier` in allen Zuständen an,
  `FlightValidator` berücksichtigt ihn (beides T-014).
- **Nicht** Teil dieses Tasks: jeder client-seitige Code, `Humanoid.WalkSpeed`, Änderungen an `SpeedModifiers`
  selbst, Flugsteuerung, visuelle Effekte.

## Betroffene Dateien (geplant)
- `src/server/Movement/CrystalCarrySpeed.luau` (neu)
- `src/server/init.server.luau` (gemeinsam genutzt: nur eine Zeile `CrystalCarrySpeed.start()`; im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar)
Messung mit dem Debug-Overlay (Tempo, Multiplikator) bzw. per 100-Studs-Strecke; Kristall-Menge per Server-Command-Bar
`player:SetAttribute("CarriedCrystals", n)` oder echt eingesammelt.
- [ ] Ohne Kristalle: Attribut `FlightSpeedMultiplier` = 1; Grundtempo im Flug 60 ±2, Laufen 16 ±0,5 Studs/s.
- [ ] Mit 5 Kristallen: Multiplikator 0,85 innerhalb von 0,2 s; Grundtempo im Flug 51 ±1, Laufen 13,6 ±0,5 Studs/s.
- [ ] Mit 10 Kristallen: Multiplikator 0,7; Grundtempo im Flug 42 ±1 Studs/s.
- [ ] Mit 17 und mit 30 Kristallen: jeweils Multiplikator 0,5 (Untergrenze); Flug 30 ±2 Studs/s, der Spieler bleibt nie stehen.
- [ ] Echt: In der aktiven Arena (Crosswind) eine Reihe aus 6 Kristallen (Hochbahn oder Tiefbahn) durchfliegen → Multiplikator 0,82 (= 1 − 6 × 0,03).
- [ ] Nach Einlagern (Hort, Taste halten) oder Tod (`Health = 0`) ist `CarriedCrystals` = 0 und der Multiplikator
      innerhalb von 0,2 s wieder 1; nach dem Respawn und Abheben fliegt man mit 60 ±2.
- [ ] Mehrfaches Ändern von `CarriedCrystals` wirkt nicht kumulativ: 0 → 10 → 0 → 10 ergibt beide Male 0,7.
- [ ] Zusätzliche Quelle per Command Bar `SetModifier(player, "test", 0.8)` plus 5 Kristalle → Multiplikator 0,68
      (beide Quellen wirken zusammen, `CrystalCarry` überschreibt die andere nicht).
- [ ] Ändert man `MinSpeedMultiplier` in `CrystalMode.luau` lokal auf 0.6, ist der Multiplikator bei 30 Kristallen 0,6.
- [ ] Ein später beitretender Spieler (2. Studio-Client) bekommt den Abzug ebenfalls (5 Kristalle → 0,85).
- [ ] Mit 20 Kristallen 1 Minute fliegen inkl. Schub, Haken, Sturzflug: keine Korrektur durch `FlightValidator`, kein Warn-Log.
- [ ] Setzt der Client das Attribut `CarriedCrystals` lokal (Client-Command-Bar), ändert sich am Server nichts
      (`FlightSpeedMultiplier` bleibt).
- [ ] Im PR gibt es keine Änderung unter `src/client/` und kein Setzen von `Humanoid.WalkSpeed`.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015, unverändert):
| Wert | Start | Quelle |
|---|---|---|
| SlowdownPerCrystal | 0.03 | entschieden: linear ohne Limit (GDD K-5); Wert Vorschlag |
| MinSpeedMultiplier | 0.5 | entschieden: Untergrenze (GDD K-5); Wert Vorschlag |

---
## Umsetzung
Geänderte Dateien:
- `src/server/Movement/CrystalCarrySpeed.luau` (neu): beobachtet `CarriedCrystals` pro Spieler, ruft
  `SpeedModifiers.SetModifier(player, "CrystalCarry", CrystalMode.getSpeedMultiplier(n))` (nicht-Zahl → 0);
  Verbindungen werden bei `PlayerRemoving` getrennt.
- `src/server/init.server.luau` (gemeinsam): eine Zeile `require(script.Movement.CrystalCarrySpeed).start()`.
- Task: Kriterium „Testarena“ → aktive Arena (Crosswind; Reihen mit 6 Kristallen: Hochbahn, Tiefbahn).

Werte-Check (statisch gegen `CrystalMode.luau`): `SlowdownPerCrystal` 0,03, `MinSpeedMultiplier` 0,5 – unverändert,
Kriterien stimmen: 5 → 0,85; 10 → 0,7; 17 → 0,49 → 0,5; 30 → 0,5; 6 → 0,82; 5 + 0,8 → 0,68; Flug 60 × m = 51 / 42 / 30,
Laufen 16 × 0,85 = 13,6. Untergrenze CrystalMode 0,5 liegt über der Klemme `SpeedModifier.MinMultiplier` 0,3 (FlightConfig):
allein greift die Klemme nie, nur bei Kombination mit weiteren Quellen. Fabians Code setzt `CarriedCrystals` in
`src/server/Modes/CrystalMode/` (CrystalField, CrystalDrops, DepositService, CrystalOutcome); dort keine Änderung.

Getestet: **nur statisch** (kein Studio-MCP, kein Playtest). `rojo build` läuft fehlerfrei. Kein Akzeptanzkriterium
im Playtest geprüft – alle Kriterien offen.

Prüfanleitung für Reviewer/Playtest (Rojo verbunden, Debug-Overlay an):
1. Server-Command-Bar: `game.Players:GetPlayers()[1]:SetAttribute("CarriedCrystals", 5)` → `FlightSpeedMultiplier` 0,85 binnen 0,2 s;
   10 → 0,7; 17 und 30 → 0,5; 0 → 1. Reihenfolge 0 → 10 → 0 → 10 prüft Nicht-Kumulation.
2. Zweite Quelle: `require(game.ServerScriptService.Movement.SpeedModifiers).SetModifier(player, "test", 0.8)` plus 5 Kristalle → 0,68.
3. Echt: Hochbahn (6 Kristalle) durchfliegen → 0,82; Einlagern oder `Health = 0` → wieder 1.
4. `MinSpeedMultiplier` lokal auf 0.6 → bei 30 Kristallen 0,6.
5. Zweiter Studio-Client beitreten, Attribut 5 → 0,85. Client setzt `CarriedCrystals` lokal → Server-Multiplikator unverändert.
6. Mit 20 Kristallen 1 Minute fliegen: keine `FlightValidator`-Warnung. Console ohne Errors/Warnings.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->

## Review (2026-12-17)
Urteil: FREIGEGEBEN

Grundlage: `git diff origin/feature/T-014-tempo-modifikator...HEAD` (3 Dateien), statisch gegen Task, CLAUDE.md, `SpeedModifiers`,
`FlightValidator`, `FlightConfig`, `CrystalMode` (shared) und alle Schreibstellen von `CarriedCrystals` in `src/server/Modes/`.
**Kein Playtest** (kein Studio-MCP in dieser Runde); `rojo build` fehlerfrei. Die Playtest-Kriterien sind daher „nicht prüfbar“,
statisch aber durchgerechnet; vor dem Merge bzw. im Cross-Review einmal nach der Prüfanleitung (Abschnitt Umsetzung) abspielen.

### Akzeptanzkriterien
- Ohne Kristalle 1 / 60 / 16: nicht prüfbar (Playtest) – statisch ok: `apply` setzt bei 0 oder fehlendem Attribut 1 explizit.
- 5 → 0,85 binnen 0,2 s / 51 / 13,6: nicht prüfbar – statisch ok: `1 − 5 × 0,03`, Setzen synchron im Changed-Handler, Replikation wie T-014.
- 10 → 0,7 / 42: nicht prüfbar – statisch ok.
- 17 und 30 → 0,5 / 30: nicht prüfbar – statisch ok (`math.max(MinSpeedMultiplier, …)`, Klemme 0,3 greift allein nie).
- Echt Reihe aus 6 (Crosswind Hoch-/Tiefbahn) → 0,82: nicht prüfbar – statisch ok; Crosswind ist aktiv, beide Reihen `Count = 6`.
  Die Umformulierung „Testarena“ → „aktive Arena (Crosswind)“ ist eine sachliche Korrektur, keine Aufweichung.
- Einlagern / Tod → 0 und 1, Respawn 60: nicht prüfbar – statisch ok: DepositService:121 und CrystalDrops:115 setzen
  `CarriedCrystals` = 0 per `SetAttribute` → Changed-Signal → 1. Multiplikator hängt am Player, überlebt Respawn korrekt.
- Nicht kumulativ 0 → 10 → 0 → 10: statisch erfüllt – `SetModifier` ersetzt die Quelle `CrystalCarry`, kein Aufaddieren.
- Zweite Quelle 0,8 + 5 Kristalle → 0,68: statisch erfüllt – eigene sourceId, `compute` multipliziert.
- `MinSpeedMultiplier` 0,6 → 0,6: statisch erfüllt – keine eigene Formel, nur `CrystalMode.getSpeedMultiplier`.
- Später beitretender Spieler: statisch erfüllt – `PlayerAdded` + Schleife über `GetPlayers()`, doppelt durch `connections[player]` geschützt.
- 20 Kristalle 1 min inkl. Schub/Haken/Sturz ohne Validator-Verstoß: nicht prüfbar – statisch nachgerechnet:
  Dauerzustand Client-Klemme 150 × 0,5 = 75 Studs/s, Validator-Grenze max(150 × 0,5, SinkSpeed) × 1,25 = 93,75 (25 % Luft).
  Übergang beim Einsammeln einer Reihe: jede Aufnahme senkt um 0,03 (Klemme −4,5 Studs/s, Abbau mit ClampDecay 300 in 0,015 s);
  `limitMultiplierFor` hält den Wert **vor** der ersten Senkung und startet die TransitionTime (1,5 s) bei jeder weiteren Senkung neu,
  die Grenze sinkt also erst 1,5 s nach dem letzten Kristall. Schlimmster Fall Sammelaufnahme 0 → 20 auf einmal (Drop-Haufen):
  Klemme 150 → 75 in 0,25 s + Ping, deutlich unter 1,5 s; währenddessen Grenze 187,5. Kein Überschuss-Aufbau zu erwarten.
- Client setzt Attribut lokal → Server unverändert: statisch erfüllt – Client-Attributänderungen replizieren nicht, Server liest nur eigenes Attribut.
- Keine Änderung unter `src/client/`, kein `Humanoid.WalkSpeed`: erfüllt (Diff geprüft).
- Keine Errors/Warnings: nicht prüfbar – statisch keine Warn-Pfade im Normalbetrieb (Werte immer > 0, endliche Zahlen).

### Regeln / Sicherheit / Robustheit
- Ownership: nur `src/server/Movement/` (Patrick) + eine Zeile in `src/server/init.server.luau` (im Task vorgesehen, im PR erwähnen).
  Nichts in `src/server/Modes/`, `src/server/Match/`, `src/client/`. Scope exakt wie Task.
- `--!strict`, Services per `GetService`, keine deprecated APIs, keine Magic Numbers (Attribut-/Quellname als Konstanten, Werte aus Data).
- Keine neuen Remotes; Client hat keinen Einfluss (Attribut nur serverseitig gelesen).
- Alle Wege, auf denen Fabians Code `CarriedCrystals` ändert, laufen über `player:SetAttribute` am Player: CrystalField (Init bei
  PlayerAdded/Start :284/:287, Aufnahme :244, Rundenende/Clear :168), CrystalDrops (Tod/Absturz :115), DepositService (:121);
  CrystalOutcome liest nur. Alle lösen das Changed-Signal aus → abgedeckt. Attribut erst nach PlayerAdded gesetzt: Signal greift;
  Attribut nie gesetzt: `apply` setzt beim Tracken 1.
- Reihenfolge: `SpeedModifiers.start()` vor `CrystalCarrySpeed.start()` – `removing` ist gesetzt, bevor andere PlayerRemoving-Handler
  laufen; ein `SetAttribute(…, 0)` beim Verlassen erzeugt höchstens einen abgewiesenen `SetModifier` (kein Leak, keine Warnung).
  Auch bei umgekehrter Reihenfolge sicher (`player.Parent`/`removing`-Prüfung in SetModifier).
- `start()` zweimal: durch `started` geschützt; `track` doppelt: durch `connections[player]` geschützt.
- IP: keine Original-Namen oder -Inhalte.

### Mängel (nach Schwere: kritisch / wichtig / klein)
- kritisch: keine.
- wichtig: keine.
- klein: `src/server/Movement/CrystalCarrySpeed.luau:24` – `track` prüft nicht `player.Parent == Players`. Kommt ein (verzögertes)
  `PlayerAdded` erst nach `PlayerRemoving` an, bleibt ein Tabelleneintrag mit Player-Referenz zurück (die Verbindung selbst stirbt mit
  dem zerstörten Player). Sehr seltener Randfall, kein Funktionsfehler. Vorschlag: am Anfang von `track`
  `if player.Parent ~= Players then return end`.
- klein: `src/server/Movement/CrystalCarrySpeed.luau:20` – ein NaN-Attribut (nur serverseitig möglich, Fabians Code setzt nie NaN) würde
  über `getSpeedMultiplier` zu einem abgewiesenen `SetModifier` mit Warnung führen. Optional `value == value` mitprüfen; kein Muss.
- Hinweis: Akzeptanzkriterien sind nicht im Playtest bestätigt (weder vom Implementer noch hier). Vor dem Merge einmal nach der
  Prüfanleitung abspielen, insbesondere „20 Kristalle 1 min ohne Validator-Warnung“.
