# T-022: Kristalle im Hort einlagern (Halte-Interaktion)

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-022-einlagern
- **Abhängig von:** T-019, T-021
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Ein Träger kann in der Einlagerzone eines eigenen Horts per Halten einer Taste alle getragenen
Kristalle einlagern; Schaden oder Verlassen der Zone bricht den Vorgang ab.

## Umfang
- Je Hort ein `ProximityPrompt` (funktioniert auf PC, Gamepad und Mobile):
  `HoldDuration = DepositHoldTime`, `MaxActivationDistance = DepositZoneRadius`, `RequiresLineOfSight = false`.
- Prompt nur sichtbar für Spieler des Hort-Teams mit `CarriedCrystals > 0`
  (clientseitige Sichtbarkeit, z. B. `Enabled` lokal steuern oder Prompt-Style per Client-Script).
  Der Hort ist immer einlagerbar (keinen Inaktiv-Zustand, GDD K-6).
- Server prüft beim `Triggered` erneut: richtiges Team, Abstand ≤ `DepositZoneRadius` (+ Toleranz 2 Studs),
  `CarriedCrystals > 0`, Spieler lebt → `VaultService.addCrystals` (erhöht Hort-HP um 60 pro Kristall), `CarriedCrystals = 0`,
  `CrystalFeedback` (Deposit) an Spieler.
- Abbruch bei Schaden: Server merkt sich den Zeitpunkt des letzten HP-Verlusts; liegt er innerhalb der
  laufenden Haltezeit (`PromptButtonHoldBegan` → `Triggered`), wird nicht eingelagert.
- **Nicht** Teil dieses Tasks: eigene Fortschritts-Optik (Standard-Prompt reicht im Prototyp), Sounds.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/DepositService.luau` (neu)
- `src/client/UI/DepositPromptVisibility.luau` (neu, nur Sichtbarkeit)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Spieler aus Team A mit 4 Kristallen steht neben eigenem Hort → Prompt erscheint; 1,5 s halten → `CarriedCrystals = 0`, Hort `Stored` +4, Hort `Health` +240, Team-A-`CrystalScore` +4.
- [ ] Spieler mit 25 Kristallen (kein Limit) lagert alle 25 auf einmal ein.
- [ ] Loslassen nach 1,0 s → nichts wird eingelagert.
- [ ] Spieler ohne Kristalle sieht keinen Prompt.
- [ ] Spieler aus Team B sieht am Hort von Team A keinen Prompt; ein gefälschtes `Triggered` (Prompt per Exploit-Simulation lokal aktiviert) lagert nichts ein.
- [ ] Spieler nimmt während des Haltens Schaden (`Humanoid:TakeDamage(10)` per Server Command Bar) → nichts wird eingelagert, erneutes Halten danach funktioniert.
- [ ] Verlässt der Spieler während des Haltens die Zone (> 12 Studs), bricht der Vorgang ab.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| DepositHoldTime | 1.5 s | Vorschlag Recherche |
| DepositZoneRadius | 12 Studs | Vorschlag Planner |
| DepositDistanceTolerance | 2 Studs | Vorschlag Planner (neu ergänzen) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
