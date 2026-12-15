# T-025: Hort-Schaden setzt Kristalle frei (Server-API)

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-025-hort-schaden-freigabe
- **Abhängig von:** T-021, T-023
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-6, entschieden)

## Ziel
Ein Hort kann Schaden nehmen. Seine HP sind an den Bestand gekoppelt (Kristalle × 60); je 60 Schaden
fällt genau ein eingelagerter Kristall als einsammelbarer Kristall neben dem Hort heraus.

## Umfang
- `VaultService.applyDamage(vault, amount, attacker: Player?)` (Server-API, wird später vom Kick-Kampf aufgerufen – T-026):
  - Kein Schaden von Spielern des Hort-Teams.
  - Leerer Hort (`Stored = 0`, also 0 HP) nimmt keinen Schaden; Aufruf wird ignoriert (kein Alert).
  - `PendingDamage += amount`; solange `PendingDamage ≥ VaultHealthPerCrystal` und `Stored > 0`:
    1 Kristall aus `Stored` entfernen, als Drop (Mechanik aus T-023, `DropLifetime`) neben dem Hort spawnen,
    `PendingDamage -= VaultHealthPerCrystal`. Wird `Stored` dabei 0, verfällt der Restschaden (`PendingDamage = 0`).
  - `Health` wird nur über `CrystalMode.getVaultHealth(Stored, PendingDamage)` abgeleitet.
  - Angefangener Schaden (< 60) bleibt bestehen; es gibt **keine Regeneration**.
  - Einlagern (T-022) setzt `PendingDamage` nicht zurück.
  - `VaultAlert` an alle Spieler des Hort-Teams (gedrosselt: höchstens 1× pro `VaultAlertCooldown` pro Hort).
- Debug-Zugang nur in Studio (`RunService:IsStudio()`): Server-Funktion oder Chat-Befehl `/vaultdmg <n>` auf
  den gegnerischen Hort – damit testbar, bevor es Kicks gibt.
- **Gestrichen (GDD K-6 entschieden):** fixer HP-Pool, „0 HP → 20 s inaktiv“, Regeneration.
- **Nicht** Teil dieses Tasks: Kick-Treffer auf Horte (T-026), Treffer-Optik am Modell.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/VaultService.luau`
- `src/server/Modes/CrystalMode/DebugCommands.luau` (neu, nur Studio)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Hort mit 8 Kristallen (`Health = 480`) erhält 130 Schaden → `Stored = 6`, `Health = 350`, 2 Kristalle liegen neben dem Hort, Teamscore sinkt um 2.
- [ ] Weitere 50 Schaden (Rest 10 + 50 = 60) → `Stored = 5`, `Health = 300` (angefangener Schaden wurde mitgezählt).
- [ ] Hort mit 2 Kristallen erhält 500 Schaden → beide Kristalle fallen heraus, `Stored = 0`, `Health = 0`, kein Fehler.
- [ ] Leerer Hort erhält Schaden → keine Änderung, kein `VaultAlert`.
- [ ] Nach 10 s ohne Schaden ist `Health` unverändert (keine Regeneration).
- [ ] Einlagern von 3 Kristallen in einen Hort mit `Stored = 5`, `PendingDamage = 20` → `Health = 460`.
- [ ] `applyDamage` mit einem Spieler des eigenen Teams als Angreifer ändert nichts.
- [ ] Alle Spieler des Hort-Teams erhalten `VaultAlert` (sichtbar per Client-Print), höchstens 1× pro 3 s.
- [ ] Der Debug-Befehl funktioniert nur in Studio, nicht auf einem veröffentlichten Server (Code-Prüfung durch Reviewer).
- [ ] Kristall-Erhaltung (50) bleibt gewahrt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| VaultHealthPerCrystal | 60 | entschieden (GDD K-6) |
| VaultAlertCooldown | 3 s | Vorschlag Planner (neu ergänzen) |

---
## Umsetzung
**Geänderte Dateien:** `src/server/Modes/CrystalMode/VaultService.luau` (applyDamage, VaultAlert-Drosselung), `src/server/Modes/CrystalMode/DebugCommands.luau` (neu, Studio-only `/vaultdmg <n>`), `src/server/init.server.luau` (DebugCommands.start), `src/shared/Data/CrystalMode.luau` (VaultAlertCooldown = 3). Remote `VaultAlert` existierte bereits. `CrystalDrops.spawnDrops` wiederverwendet (lazy require in applyDamage wegen Zyklus VaultService -> CrystalDrops -> CrystalField -> VaultService). Drop-Ort: ueber dem Hort (Hort-Oberkante + halber Streuradius), damit sie nicht im Modell liegen.

**Test:** Playtest in Studio mit temporaerem Server-/Client-Testskript (nicht committet), Aufrufe von applyDamage mit Angreifer Rot gegen Hort Blau; Werte aus der Console:
- [x] 8 Kristalle + 130 Schaden -> Stored 6, Pending 10, Health 350, 2 Drops im Feld, CrystalScore 8 -> 6.
- [x] +50 -> Stored 5, Health 300 (Feld 3 Drops).
- [x] 2 Kristalle + 500 -> Stored 0, Health 0, 2 Drops, kein Fehler.
- [x] Leerer Hort + Schaden -> unveraendert.
- [x] 10 s ohne Schaden -> Health unveraendert.
- [x] Stored 5, Pending 20, +3 eingelagert -> Health 460.
- [x] Schaden von Teammitglied (Rot auf Rot) -> unveraendert (Stored 4, Pending 0).
- [x] VaultAlert: Hort-Schaden bei t=0, 1, 3,5 s -> Client erhielt Alerts bei 0 und 3,5 s (der bei 1 s gedrosselt).
- [x] Debug-Befehl: Code-Pruefung (`RunService:IsStudio()` in start()). Den Chat-Befehl selbst konnte ich nicht ausloesen (kein Chat-Input per MCP); getestet wurde applyDamage direkt.
- [x] Erhaltung: totalStored + Feld <= 50 in allen Schritten (spawnAt-Regel). Console ohne neue Errors/Warnings (nur bestehende ContentId-/PlayerModule-Meldungen).
- Nicht geprueft: Verhalten im SuddenDeath (siehe Notizen).

## Notizen für Planner
- applyDamage senkt den Teamscore (Stored) und feuert VaultService.ScoreChanged. Im SuddenDeath beendet CrystalOutcome das Match sofort, sobald ein Team vorne liegt: Hort-Schaden kann also bei Gleichstand dem Angreifer den Sieg bringen (oder ihn per Drop-Verlust). Technisch konsistent, aber GDD sagt dazu nichts. Entscheidung noetig, ob gewollt.
- Hort-Schaden wird nur in Kampfphasen (MatchService.isFightPhase) angenommen; aus T-027 uebernommen, im Task nicht erwaehnt.
- Ein Debug-Chatbefehl nutzt Player.Chatted; unter TextChatService nicht in diesem Playtest verifiziert.

## Review
<!-- reviewer -->
