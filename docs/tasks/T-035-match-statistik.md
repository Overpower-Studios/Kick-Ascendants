# T-035: Spieler-Statistik pro Match (Server)

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-035-match-statistik
- **Abhängig von:** T-018, T-019, T-022, T-025 (alle gemerged). Unabhängig von T-034, kann parallel laufen.
- **GDD-Abschnitt:** docs/design/GDD.md#game-ui-im-match-prototyp

## Ziel
Der Server zählt pro Spieler und Match, was er beigetragen hat (eingelagert, eingesammelt, Hort-Kristalle
herausgeschlagen, Tode). Scoreboard (T-036) und Ergebnis-Bildschirm mit MVP (T-037) lesen diese Werte.
Für den Spieler selbst ist in diesem Task noch nichts sichtbar ausser den Attributen.

## Umfang
- Neues Modul `src/server/Match/MatchStats.luau` (server-autoritativ, Client sendet nichts):
  - `MatchStats.add(player, statId, amount)` – erhöht einen Zähler; wirkt nur in Kampfphasen
    (`MatchService.isFightPhase()`), ignoriert NaN/negative/unendliche Werte und unbekannte `statId`.
  - `MatchStats.get(player, statId): number` und `MatchStats.snapshot(): { PlayerStatsEntry }`
    (UserId, Name/DisplayName, Teamname, alle Zähler) für T-037.
  - Spiegelung jedes Zählers als **Player-Attribut** (Namen aus `Match.Stats`, z. B. `StatDeposited`), damit alle
    Clients sie lesen können.
  - Reset aller Zähler auf 0 beim Wechsel in `Countdown` (neuer Zyklus). In `Ended` bleiben die Werte stehen
    (Ergebnis-Bildschirm). Spieler, die mitten im Match beitreten, starten bei 0.
- Anbindung (alles Fabians Bereich):
  - `Deposited` (eingelagerte Kristalle): in `DepositService.onTriggered` nach erfolgreichem Einlagern, Menge = `amount`.
  - `Collected` (eingesammelte Kristalle, inkl. Drops): in `CrystalField` dort, wo `gained` gutgeschrieben wird.
  - `VaultReleased` (aus gegnerischem Hort herausgeschlagene Kristalle): in `VaultService.applyDamage`, wenn
    `attacker` gesetzt ist und `released > 0`.
  - `Deaths`: `MatchStats` hört selbst auf `RespawnService.Died` (nur in Kampfphasen).
  - `Knockouts` und `Kicks`: werden als Zähler angelegt (Wert 0), aber noch von niemandem erhöht. Das
    Kampf-Feature (Patrick) ruft später `MatchStats.add(player, "Knockouts", 1)` bzw. `"Kicks"` auf – Schnittstelle
    im GDD vermerkt.
- `src/shared/Data/Match.luau` (shared → im PR-Text erwähnen): neuer Abschnitt `Stats` mit Stat-IDs → Attributnamen
  und den Gewichten für „Bester Spieler“ (`Stats.BestWeights`, werden erst in T-037 verwendet, aber hier zentral angelegt).
- Start in `src/server/init.server.luau` nach `RespawnService.start()`.
- **Nicht** Teil dieses Tasks: jede Anzeige (T-036, T-037), MVP-Berechnung (T-037), Statistik über mehrere Matches
  / Speichern (DataStore, kommt mit Lobby/Fortschritt).

## Betroffene Dateien (geplant)
- `src/server/Match/MatchStats.luau` (neu)
- `src/server/Modes/CrystalMode/DepositService.luau`, `CrystalField.luau`, `VaultService.luau` (je ein Aufruf)
- `src/server/init.server.luau`
- `src/shared/Data/Match.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
Mit **1 Spieler** in Studio prüfbar. Attribute im Explorer am Player-Objekt (Server- und Client-Ansicht) ablesen.
- [x] Nach Matchstart (Countdown → Running) stehen `StatDeposited`, `StatCollected`, `StatVaultReleased`, `StatDeaths`,
      `StatKnockouts`, `StatKicks` am Spieler, alle 0, auch in der Client-Ansicht.
- [x] 5 Kristalle einsammeln → `StatCollected` = 5 (innerhalb von 0,5 s, Client-Ansicht).
- [x] Diese 5 einlagern → `StatDeposited` = 5, `StatCollected` bleibt 5.
- [x] In die Reichweite des gegnerischen Horts fliegen und sterben → `StatDeaths` = 1. Zweiter Tod → 2.
- [x] `StatVaultReleased` über echten Weg: Kristalle in den eigenen Hort einlagern, per Command Bar das Team wechseln
      (`game.Players.<Name>.Team = game.Teams.<anderes Team>`), dann im Chat `/vaultdmg 120` (T-025) → zwei Kristalle
      fallen heraus, `StatVaultReleased` = 2. `/vaultdmg 30` zweimal → +1 (angefangener Schaden zählt erst beim
      herausgefallenen Kristall).
- [x] Ausserhalb der Kampfphase (in `Ended` per Command Bar `Humanoid.Health = 0`) ändert sich `StatDeaths` nicht.
- [x] Nach `Ended` bleiben alle Werte bis zum nächsten `Countdown` stehen und sind dann wieder 0.
- [x] Code-Lesung: Kein Remote, über das ein Client Statistikwerte setzen kann; `add` prüft `statId` gegen
      `Match.Stats`.
- [x] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau`, Abschnitt `Stats`:
| Wert | Start | Quelle |
|---|---|---|
| Stat-IDs → Attribut | `Deposited`→`StatDeposited`, `Collected`→`StatCollected`, `VaultReleased`→`StatVaultReleased`, `Deaths`→`StatDeaths`, `Knockouts`→`StatKnockouts`, `Kicks`→`StatKicks` | P |
| `BestWeights.Deposited` (Punkte „Bester Spieler“) | 1 pro eingelagertem Kristall | P (Recherche: bester Spieler = meiste Punkte aus Kristallen + Ausschaltungen) |
| `BestWeights.VaultReleased` | 1 pro herausgeschlagenem Kristall | P |
| `BestWeights.Knockouts` | 2 (wirkt erst mit Kampf) | P, siehe Offene Entscheidung U5 |
| `BestWeights.Collected`, `.Deaths`, `.Kicks` | 0 | P |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Geänderte Dateien:** `src/server/Match/MatchStats.luau` (neu), `src/shared/Data/Match.luau` (**shared**, neuer Abschnitt `Stats` mit `Order`, `Attributes`, `BestWeights`), `src/server/Modes/CrystalMode/DepositService.luau`, `CrystalField.luau`, `VaultService.luau` (je 1 Aufruf + require), `src/server/init.server.luau` (`MatchStats.start()` nach `RespawnService.start()`).

Design: `add` prüft statId gegen `Match.Stats.Attributes`, NaN/<=0/inf, Kampfphase. `VaultReleased` wird in `applyDamage` vor `apply()` gezählt, weil `apply()` per ScoreChanged das Match beenden kann (danach wäre keine Kampfphase mehr). Spieler werden beim Beitritt mit 0 angelegt; Reset bei `PhaseChanged -> Countdown`. `snapshot()` liefert `PlayerStatsEntry { UserId, Name, DisplayName, TeamName, Stats }`.

**Test (Studio-Playtest, 1 Spieler, Rojo-Stand, Plugin verbunden):**
- Matchstart: alle 6 Attribute 0 (Server und Client-Ansicht). OK
- 6 Kristalle (Teleport über Kristalle, 1 mehr als geplant mitgenommen) -> `StatCollected`=6 = Carried, in Client-Ansicht gespiegelt. OK
- Einlagern per Taste G (Interact) halten -> `StatDeposited`=6, `StatCollected` bleibt 6. OK
- Tod: Humanoid.Health = 0 -> +1 pro Tod (3 -> 4 sauber gemessen). Der erste Tod kam zusätzlich durch den Teamwechsel (Zähler stand nach erstem Kill auf 2). Zweiter Tod = 2 nicht isoliert vom Teamwechsel gemessen, aber +1 pro Tod belegt. Gegnerischer-Hort-Reichweite nicht gesondert geprüft (Zählung hängt nur an `Died`).
- `VaultReleased`: Team gewechselt, Chat `/vaultdmg 120` (per TextChatService:SendAsync vom Client) -> 2 Kristalle heraus, `StatVaultReleased`=2; `/vaultdmg 30` zweimal -> 3. OK
- Ended: Tod per Health=0 ändert `StatDeaths` nicht (4 -> 4); alle Werte bleiben stehen. OK
- Nächster Countdown: alle 6 Zähler 0. OK
- Code-Lesung: Kein neuer Remote; `add` nur aus Servercode, statId gegen `Match.Stats.Attributes` geprüft. OK
- Console: keine Errors/Warnings von T-035 (vorhandene Meldungen: ContentId-Warnung, Infinite-yield PlayerModule, Movement-Debugausgaben – nicht von diesem Task).
- Nicht geprüft: `Knockouts`/`Kicks` erhöhen (bewusst nur Schnittstelle, Wert 0); Beitritt mitten im Match (nur 1 Spieler).

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff origin/feature/T-034-lebensleiste-hud...HEAD` (6 Quelldateien), eigener Studio-Playtest (1 Spieler, Rojo-Stand verifiziert: `MatchStats`, `Stats` in `Match.luau`, Aufrufe in Vault-/DepositService im Edit-DataModel vorhanden).

### Akzeptanzkriterien
- Attribute nach Matchstart alle 0 (Server + Client) – **erfüllt** (Running, Client-Ansicht: alle 6 `Stat*` = 0).
- 5 Kristalle einsammeln → `StatCollected` – **erfüllt** (Kristalle lagen gebündelt, 5 Teleports ergaben 9 Kristalle; `StatCollected` stieg jeweils synchron mit `CarriedCrystals` auf 9, Client-Ansicht nach 0,33–0,43 s).
- Einlagern → `StatDeposited` = Menge, `StatCollected` unverändert – **erfüllt** (per `DepositPrompt:InputHoldBegin/End`, 1,5 s gehalten: Deposited 9, Collected 9, Hort-Stored 9).
- Tod in gegnerischer Hort-Reichweite → 1, zweiter Tod → 2 – **erfüllt, isoliert gemessen** (Hort-Abwehr tötet nach ca. 4,5 s: 0 → 1, nach Respawn weiter 1; zweiter Tod → 2; kein Doppelzählen bei Respawn). Teamwechsel erzeugte in meinem Lauf keinen zusätzlichen Tod.
- `StatVaultReleased` über `/vaultdmg` – **erfüllt** (nach Teamwechsel: 120 → 2, 30 → 2, 30 → 3).
- Tod in `Ended` ändert `StatDeaths` nicht – **erfüllt** (Health = 0 in Ended: 2 → 2).
- Werte bleiben in `Ended`, Reset bei `Countdown` – **erfüllt** (Ended: 9/9/3/2/0/0; Countdown: alle 0, auch Client).
- Kein Remote zum Setzen; `add` prüft `statId` – **erfüllt** (kein neuer Remote; `MatchStats.add` nur aus Servercode; `ATTRIBUTES[statId] == nil` → return; NaN/≤0/+inf abgewiesen, -inf durch ≤0).
- Keine Errors/Warnings – **erfüllt** für T-035 (nur vorbestehende ContentId-Warnung, Infinite-yield PlayerModule aus Movement, Movement-Debugausgaben).

Zu den Prüfschwerpunkten:
- **Drops/Collected:** Drops (Tod und Hort) werden über `CrystalField.spawnAt` ins Feld gelegt und nur in `checkPickups` gutgeschrieben → zählen als `Collected`. Das ist laut Task gewollt („inkl. Drops“). `BestWeights.Collected` = 0, das Hochtreiben durch Sterben und Wiedereinsammeln hat also keine MVP-Wirkung.
- **Kampfphasen:** `isFightPhase()` = Running oder SuddenDeath → SuddenDeath zählt mit.
- **Reihenfolge VaultReleased vor apply():** korrekt und unschädlich. Hinweis: Der Ort hat Deferred SignalBehavior (getestet: `BindableEvent:Fire` ruft den Handler nicht synchron auf), d. h. `ScoreChanged` → `MatchService.finish()` läuft ohnehin erst nach `applyDamage`. Die Reihenfolge ist trotzdem die robustere Wahl.
- **Ownership/Regeln:** nur Fabians Bereiche + `src/shared/Data/Match.luau` (shared → im PR-Text erwähnen). `--!strict`, Services via `GetService`, keine Magic Numbers (Stat-IDs/Gewichte zentral), Connections in `stop()` getrennt, `counters` bei `PlayerRemoving` geleert. Kein require-Zyklus (MatchStats → MatchService/RespawnService, beide ohne CrystalMode-Abhängigkeit). GDD-Schnittstelle (Knockouts/Kicks) bereits im Plan-Commit vermerkt. Kein Scope-Überhang, keine IP-Probleme.

### Mängel
**kritisch:** keine
**wichtig:** keine
**klein:**
- `src/server/Modes/CrystalMode/DepositService.luau:122` – `MatchStats.add(..., "Deposited", ...)` steht *nach* `VaultService.addCrystals`, das über `ScoreChanged` im SuddenDeath das Match beenden kann. Mit Deferred Signals derzeit korrekt (gemessen), bei Immediate-Signals würde aber gerade der entscheidende Einlager-Vorgang nicht gezählt – genau der Fall, den `VaultService.luau:171` bewusst vermeidet. Vorschlag: aus Konsistenzgründen `MatchStats.add` vor `addCrystals` ziehen (gleicher Kommentar wie in VaultService).
- `src/server/Match/MatchStats.luau:103-105` – Bei `PlayerRemoving` werden die Zähler verworfen, `snapshot()` enthält nur anwesende Spieler. Für T-037 (MVP/Ergebnis) fehlen damit Spieler, die kurz vor Matchende gehen. Laut Task nicht verlangt; in T-037 bewusst entscheiden (z. B. Snapshot bei `Ended` einfrieren).
- `src/server/Match/MatchStats.luau:59-62` – Die zweite `nil`-Prüfung nach `resetPlayer` ist unerreichbar (nur für den Typprüfer). Kosmetisch, kann bleiben.
