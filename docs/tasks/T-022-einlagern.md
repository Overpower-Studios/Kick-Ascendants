# T-022: Kristalle im Hort einlagern (Halte-Interaktion)

- **Status:** review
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
- [x] Spieler aus Team A mit 4 Kristallen steht neben eigenem Hort → Prompt erscheint; 1,5 s halten → `CarriedCrystals = 0`, Hort `Stored` +4, Hort `Health` +240, Team-A-`CrystalScore` +4.
- [x] Spieler mit 25 Kristallen (kein Limit) lagert alle 25 auf einmal ein.
- [x] Loslassen nach 1,0 s → nichts wird eingelagert.
- [x] Spieler ohne Kristalle sieht keinen Prompt.
- [x] Spieler aus Team B sieht am Hort von Team A keinen Prompt; ein gefälschtes `Triggered` (Prompt per Exploit-Simulation lokal aktiviert) lagert nichts ein.
- [x] Spieler nimmt während des Haltens Schaden (`Humanoid:TakeDamage(10)` per Server Command Bar) → nichts wird eingelagert, erneutes Halten danach funktioniert.
- [x] Verlässt der Spieler während des Haltens die Zone (> 12 Studs), bricht der Vorgang ab.
- [x] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| DepositHoldTime | 1.5 s | Vorschlag Recherche |
| DepositZoneRadius | 12 Studs | Vorschlag Planner |
| DepositDistanceTolerance | 2 Studs | Vorschlag Planner (neu ergänzen) |

---
## Umsetzung
**Geänderte Dateien:** `src/server/Modes/CrystalMode/DepositService.luau` (neu), `src/client/UI/DepositPromptVisibility.luau` (neu), `src/client/init.client.luau` (Start, 3 Zeilen), `src/server/Modes/CrystalMode/init.luau` (DepositService.start), `src/server/Modes/CrystalMode/VaultService.luau` (NaN/inf-Schutz in add/removeCrystals, neu `getTotalStored`), `src/server/Modes/CrystalMode/CrystalField.luau` (Erhaltungsregel zählt Eingelagertes mit), `src/shared/Data/CrystalMode.luau` (neu: `DepositDistanceTolerance`, `DepositHoldTolerance`; shared, im PR erwähnen).

**Server prüft bei Triggered:** Hold wurde serverseitig begonnen (HoldBegan) und dauerte >= DepositHoldTime minus Toleranz, Match läuft, Team, Abstand <= Radius+Toleranz, lebend, kein HP-Verlust seit HoldBegan, Carried >= 1.

**Playtest (Studio, 1 Spieler Team Rot, E per user_keyboard_input, Zustand per execute_luau gesetzt):** 4 Kristalle, 2,2 s gehalten: Carried 0, Stored 4, Health 240, CrystalScore 4. 25 Kristalle: alle 25 eingelagert (Stored 29). 1,0 s gehalten: nichts. TakeDamage(10) während Halten: nichts, danach erneutes Halten: eingelagert. Teleport auf 30 Studs während Halten: nichts. Carried 0: Prompt clientseitig Enabled=false. Team-Blau-Hort als Rot: Prompt Enabled=false; per Exploit-Simulation lokal Enabled=true + InputHoldBegin/End: nichts eingelagert (derselbe Weg am eigenen Hort lagert ein, Pfad erreicht den Server). Console: keine Errors/Warnings.

**Nicht geprüft:** Gamepad/Mobile; Prompt-Abbruch durch Schaden exakt vor/nach Triggered-Rennen (nur ein Durchlauf); 2 Spieler; Erhaltungsregel mit Drops (T-023 nicht auf main).
Hinweis: Rojo-Server war gestoppt und wurde von mir neu gestartet./

## Notizen für Planner
- Erhaltungsregel in `CrystalField.spawnAt` zählt jetzt `VaultService.getTotalStored()` mit (T-023/T-024 sollten erst Carried/Stored senken, dann spawnAt).
- Prompt-Optik (Standard-Prompt, Text "Einlagern"/"Hort" hartkodiert) ggf. mit T-028 lokalisieren/gestalten.

## Review
<!-- reviewer -->
