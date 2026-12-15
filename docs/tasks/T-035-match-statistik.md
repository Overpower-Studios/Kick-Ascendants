# T-035: Spieler-Statistik pro Match (Server)

- **Status:** geplant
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
- [ ] Nach Matchstart (Countdown → Running) stehen `StatDeposited`, `StatCollected`, `StatVaultReleased`, `StatDeaths`,
      `StatKnockouts`, `StatKicks` am Spieler, alle 0, auch in der Client-Ansicht.
- [ ] 5 Kristalle einsammeln → `StatCollected` = 5 (innerhalb von 0,5 s, Client-Ansicht).
- [ ] Diese 5 einlagern → `StatDeposited` = 5, `StatCollected` bleibt 5.
- [ ] In die Reichweite des gegnerischen Horts fliegen und sterben → `StatDeaths` = 1. Zweiter Tod → 2.
- [ ] `StatVaultReleased` über echten Weg: Kristalle in den eigenen Hort einlagern, per Command Bar das Team wechseln
      (`game.Players.<Name>.Team = game.Teams.<anderes Team>`), dann im Chat `/vaultdmg 120` (T-025) → zwei Kristalle
      fallen heraus, `StatVaultReleased` = 2. `/vaultdmg 30` zweimal → +1 (angefangener Schaden zählt erst beim
      herausgefallenen Kristall).
- [ ] Ausserhalb der Kampfphase (in `Ended` per Command Bar `Humanoid.Health = 0`) ändert sich `StatDeaths` nicht.
- [ ] Nach `Ended` bleiben alle Werte bis zum nächsten `Countdown` stehen und sind dann wieder 0.
- [ ] Code-Lesung: Kein Remote, über das ein Client Statistikwerte setzen kann; `add` prüft `statId` gegen
      `Match.Stats`.
- [ ] Keine Errors/Warnings in der Console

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

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
