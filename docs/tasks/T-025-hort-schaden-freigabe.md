# T-025: Hort-Schaden setzt Kristalle frei (Server-API)

- **Status:** freigegeben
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

## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff c3606e2..645b6fd` (T-025-Anteil: VaultService.luau, DebugCommands.luau, init.server.luau,
Data/CrystalMode.luau) sowie die beteiligten Module CrystalDrops, CrystalField, CrystalOutcome, MatchService.
Playtest in Studio (Rojo synchron, 50 CrystalSpawn-Marker, 1 Spieler in Team Rot) mit einem nur zur Laufzeit
erzeugten Server-Hook (nicht im Repo, mit Play-Stop verworfen). Kristalle wurden nur über den echten Aufsammel-Pfad
(Kristall an den Spieler versetzt) und Einlagern (CarriedCrystals senken, dann `addCrystals`) bewegt, nie per Destroy.
`total` = Feld + getragen + Stored wurde nach **jedem** Schritt gemessen.

### Akzeptanzkriterien
- [x] 8 Kristalle (H 480) + 130 Schaden → S 6, P 10, H 350, 2 Drops, Score 8 → 6. total = 50.
- [x] +50 → S 5, P 0, H 300. total = 50.
- [x] 2 Kristalle + 500 → S 0, H 0, 2 Drops, kein Fehler. total = 50.
- [x] Leerer Hort + 100 → unverändert, kein VaultAlert (Client-Listener: kein Eintrag).
- [x] 10 s ohne Schaden → H unverändert (270 → 270).
- [x] S 5, P 20 (H 280) + 3 eingelagert → S 8, H 460. P bleibt 20.
- [x] Angreifer aus dem Hort-Team (Rot auf Rot, 100) → unverändert, kein Alert.
- [x] VaultAlert: Schaden bei t = 0 / 1 / 3,5 s → Client erhielt Alerts bei 0 und 3,5 s (1 s gedrosselt).
  Drosselung pro Hort (`lastAlert[teamName]`). Payload = neue Health.
- [x] Debug-Befehl nur in Studio: `DebugCommands.start()` kehrt bei `not RunService:IsStudio()` sofort zurück,
  ohne Connections. Zusätzlich getestet: `Player.Chatted` feuert unter `ChatVersion = TextChatService`
  (`RBXGeneral:SendAsync("/vaultdmg 60")` kam serverseitig an), und der Befehl wirkte im Playtest:
  Blau S 3 → 2, 1 Drop, total = 50.
- [x] Erhaltung: in allen Schritten in Running und SuddenDeath **genau 50** (nicht nur ≤ 50). Reihenfolge:
  erst `apply()` (Stored senken), dann `spawnDrops` → `spawnAt` lässt sich nicht von der Grenze sperren.
  In Ended ist das Feld leer (CrystalMode.clearAll), dort zählt nur Stored. Das ist so gewollt.
- [x] Console: keine neuen Errors/Warnings (nur die bekannten ContentId- und PlayerModule-Meldungen).

### Tatsächliches Verhalten im SuddenDeath (offene Design-Entscheidung, kein Mangel)
Gleichstand 3:3 → SuddenDeath. Rot verursacht 70 Schaden am Blau-Hort → Blau S 2, P 10, 1 Drop gespawnt
(total 50). Direkt danach beendet CrystalOutcome das Match (deferred ScoreChanged): Phase Ended, **Rot gewinnt
3:2**, das Feld wird geleert. Hort-Schaden entscheidet im SuddenDeath also das Match. Die Entscheidung liegt bei Fabian.
Hinweis: Weil `ScoreChanged` (BindableEvent, Deferred Signals) erst nach `applyDamage` ausgeliefert wird, ist
die erneute Prüfung `isFightPhase()` vor dem Drop in der Praxis immer true. Sie schadet aber nicht.

### Sicherheit
`applyDamage` ist reine Server-API ohne eigenes Remote. Sie verwirft NaN, ≤ 0 und inf sowie fremde oder
unregistrierte Horte und arbeitet nur in Kampfphasen. Die Validierung von Treffern aus dem Client gehört zu T-026.
Der Debug-Befehl ist auf Live-Servern nicht verbunden.

### Mängel
**kritisch:** keine.
**wichtig:** keine.
**klein:**
- `src/server/Modes/CrystalMode/VaultService.luau:175` – Das lazy `require(script.Parent.CrystalDrops)` funktioniert
  (das Modul ist dann schon im Cache, und es gibt keinen Aufruf während der Initialisierung). Es versteckt aber eine
  zyklische Abhängigkeit. Sauberer wäre eine Entkopplung: entweder ein Signal `VaultService.CrystalsReleased`
  (vault, n, position), auf das CrystalDrops in `start()` hört (Stored ist dann schon gesenkt, die Erhaltung bleibt
  gewahrt), oder CrystalField bekommt `getTotalStored` per Injektion (`CrystalField.setStoredProvider`) und
  verliert damit seine Abhängigkeit von VaultService. Das kann in T-026 oder einem Aufräum-Task passieren, es blockiert nicht.
- `VaultService.luau:176` – Mittelpunkt der Drops = Hort-Oberkante + DropScatterRadius/2 (3), Streuradius 6:
  Etwa 15 % der Drops landen im Volumen des Horts (bis zu 3 Studs unter der Oberkante). Im Playtest lag ein Drop
  bei y 106,4 bei einer Oberkante von 104. Bei PickupRadius 4 sind die tiefsten davon bis zum Ablauf (15 s) kaum
  erreichbar. Vorschlag: Offset = Oberkante + DropScatterRadius (Streuung nur nach oben), oder den Y-Anteil des
  Streu-Offsets auf ≥ 0 begrenzen.
- `VaultService.luau:180-190` – Der VaultAlert geht auch dann raus, wenn genau dieser Schaden das Match im
  SuddenDeath beendet. Das ist kosmetisch: Optional nur senden, wenn `isFightPhase()` noch gilt.
- `src/server/Modes/CrystalMode/DebugCommands.luau:21` – `game:GetService("Teams")` steht inline in der Funktion.
  Laut Konvention gehören Services an den Modulanfang.
- `DebugCommands.luau:3` – Der Kommentar sagt „ohne Angreifer-Zuordnung“, Zeile 25 übergibt aber `player` als
  attacker. Den Kommentar anpassen, denn das Verhalten (Angreifer = Chattender) ist sinnvoll.
- Scope: Die zusätzliche Sperre auf Kampfphasen (`isFightPhase`) steht nicht im Task, ist aber konsistent mit T-027
  und in den Notizen offengelegt. Kein Mangel.
- IP: keine Original-Namen oder -Inhalte gefunden.
