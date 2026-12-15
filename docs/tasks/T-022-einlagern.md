# T-022: Kristalle im Hort einlagern (Halte-Interaktion)

- **Status:** freigegeben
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

## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprueft: `git diff main...HEAD` (8 Dateien), Commit 92e2204. Playtest selbst im Studio (Rojo-Sync verifiziert:
DepositService, DepositPromptVisibility und `getTotalStored` in CrystalField im DataModel), 1 Spieler Team Rot,
Phase Running, Taste E per `user_keyboard_input` (keyDown/wait/keyUp), Zustand und Ereignis-Zeitpunkte per
`execute_luau` (Server) gesetzt bzw. mitprotokolliert.

### Akzeptanzkriterien
- **4 Kristalle, 1,5 s halten: erfuellt.** 8 Studs vor Vault_Rot, E 2,0 s gehalten: Carried 4 -> 0, Stored 0 -> 4,
  Health 0 -> 240, Team-Rot-CrystalScore 0 -> 4. Prompt clientseitig Enabled=true, HoldDuration 1.5,
  MaxActivationDistance 12, RequiresLineOfSight=false.
- **25 Kristalle: erfuellt.** E 1,6 s gehalten: Carried 25 -> 0, Stored 4 -> 29, Health 1740, Score 29.
- **Loslassen nach 1,0 s: erfuellt.** Carried 3 bleibt 3, Stored bleibt 29.
- **Ohne Kristalle kein Prompt: erfuellt.** Carried 0 -> beide Prompts lokal Enabled=false, kein Prompt-UI im PlayerGui.
- **Team B / gefaelschtes Triggered: erfuellt.** Als Rot am Vault_Blau: Prompt lokal Enabled=false. Exploit-Simulation
  (lokal Enabled=true, InputHoldBegin, 1,7 s, InputHoldEnd): Server bekommt HoldBegan, HoldEnded, Triggered, lagert
  aber nichts ein (Teamcheck). Zusaetzlich am eigenen Hort: lokal HoldDuration=0 + InputHoldBegin/End -> Server sieht nur
  `Triggered` ohne `PromptButtonHoldBegan`, nichts eingelagert (Hold-Begin-Pruefung greift).
- **Schaden waehrend Halten: erfuellt.** TakeDamage(10) 0,7 s nach serverseitigem HoldBegan, E 2,0 s gehalten: nichts
  eingelagert; danach erneut 1,8 s gehalten: Carried 3 -> 0, Stored 32. Race-Fall nachgestellt: TakeDamage(5)
  1,466 s nach HoldBegan, Triggered bei 1,483 s (17 ms spaeter): nichts eingelagert. HealthChanged ist im Projekt
  deferred (gemessen: Handler nicht synchron nach TakeDamage); Schaden vor Triggered im selben Frame wird in
  Warteschlangen-Reihenfolge vorher verarbeitet, `>=` deckt gleiche os.clock()-Werte ab.
- **Zone verlassen: erfuellt.** 0,6 s nach HoldBegan serverseitig auf 16 Studs versetzt: kein Triggered, nichts eingelagert.
  Zusaetzlich Tod waehrend Halten (Health=0): kein Triggered, nichts eingelagert.
- **Console: erfuellt (fuer T-022).** Einzige Meldung `ContentId rbxassetid://203785492 ... Asset type does not match`
  ist bekannt und vorbestehend (in T-015 bis T-021 dokumentiert), nicht aus diesem Task.
- Nicht pruefbar: Gamepad/Mobile, 2 echte Spieler (Team-B-Fall per Teamwechsel-Ersatz: Rot am Blau-Hort).

### Weitere Pruefpunkte
- **Erhaltungsregel (CrystalField.spawnAt):** korrekt. Feld + getragen + eingelagert <= CrystalsInCirculation.
  Kein zyklischer require: VaultService requiret nur Data.CrystalMode und MatchService, nicht CrystalField.
  Stored wird bei `Countdown` zurueckgesetzt (VaultService), spawnAll laeuft erst bei `Running`; MatchService
  durchlaeuft Countdown immer vor Running, daher kein unterfuelltes Feld im Folgematch.
- **NaN/inf-Schutz VaultService:** korrekt fuer add/removeCrystals (NaN, +inf, -inf -> no-op bzw. 0).
- **CLAUDE.md:** `--!strict` in beiden neuen Modulen, nur task.*, Services oben, keine deprecated APIs, kein neues Remote
  (CrystalFeedback zentral aus Remotes), Balancing-Werte in Data. Ownership: Modes/ und client/UI/ = Fabian;
  `src/shared/Data/CrystalMode.luau` (gemeinsam) und `src/client/init.client.luau` (Einstieg, nicht in der Ownership-Tabelle,
  Nachbarschaft zu Patricks Movement/Camera) im PR-Text erwaehnen.
- **Scope:** eingehalten (keine eigene Fortschritts-Optik, keine Sounds). `getTotalStored` + Erhaltungsregel-Aenderung sind
  nicht wortwoertlich im Umfang, aber direkte Folge von K-4 und klein; vertretbar.
- **IP:** keine Original-Namen oder -Inhalte.

### Maengel (nach Schwere: kritisch / wichtig / klein)
Kritisch: keine. Wichtig: keine.
- klein – `src/server/Modes/CrystalMode/DepositService.luau:105` – Abstand wird nur beim Triggered geprueft. Ein Exploiter
  kann waehrend des Haltens die Zone verlassen (Client-Engine bricht dann nicht ab) und zum Ende zurueckkehren. Wirkung
  gering (Ende im Radius, lebend, kein Schaden noetig). Vorschlag: bei HoldBegan den Abstand ebenfalls pruefen und
  einen Hold ausserhalb Radius+Toleranz verwerfen; optional Stichprobe per Heartbeat waehrend aktiver Holds.
- klein – `DepositService.luau:116-118` – `CarriedCrystals` wird vor `addCrystals` auf 0 gesetzt. Waere Carried je inf
  (nur serverseitig setzbar, daher theoretisch), wuerden Kristalle verschwinden, weil addCrystals inf verwirft.
  Vorschlag: `amount` vor dem Nullsetzen auf endlich/>=1 pruefen.
- klein – `DepositService.luau:51-57` – CharacterAdded-Verbindung je Spieler landet in `connections` und wird beim
  PlayerRemoving nicht entfernt (Tabelle waechst mit jedem Beitritt; die Verbindung selbst stirbt mit dem Player-Objekt).
  Vorschlag: pro Spieler speichern und in PlayerRemoving trennen, analog `characterConnections`.
- klein – `src/client/UI/DepositPromptVisibility.luau:31-39` – entfernte Horte bleiben in `prompts`, die
  Team-Attribut-Verbindung wird nie getrennt. Relevant erst, wenn Arenen zur Laufzeit neu gebaut werden.
  Vorschlag: `GetInstanceRemovedSignal(TAG_VAULT)` bzw. `vault.Destroying` -> Eintrag + Verbindung entfernen.
- klein – `DepositService.luau:91` – `DepositHoldTolerance = 0.3` erlaubt Exploitern 1,2 s statt 1,5 s Haltezeit (-20 %).
  Vertretbar als Ping-Puffer; ggf. auf 0.2 senken, nach Messung mit echter Latenz.
- klein – `DepositService.luau:128-129` – UI-Texte "Einlagern"/"Hort" hartkodiert (bereits als Planner-Notiz fuer T-028 vermerkt).
- Hinweis (kein Mangel): Bricht der Server wegen Schaden ab, sieht der Spieler den Prompt trotzdem voll durchlaufen,
  ohne Rueckmeldung. Laut Task kein Bestandteil (Standard-Prompt reicht); ggf. Feedback-Art "DepositFailed" in T-028.

### Konfliktrisiko mit offenen PRs (nur vermerkt)
- **#11 (T-023, CrystalField/CrystalDrops): hoch.** PR-Branch basiert vor dem T-019-Merge (CrystalField.luau erscheint dort
  als neue Datei) und aendert dieselben Stellen: Kopfkommentar CrystalField (Zeilen 4-6), Funktionsbereich um spawnAt,
  `CrystalMode/init.luau` (require- und start-Zeile direkt neben `DepositService`), `Data/CrystalMode.luau` (gleicher Block).
  Inhaltlich vertraeglich: T-023 muss Carried vor spawnAt senken, die neue Regel zaehlt Stored zusaetzlich mit.
  Beim Aufloesen die Zeile `+ VaultService.getTotalStored()` in spawnAt und beide Starts in init.luau behalten.
- **#12 (T-024, VaultDefense): gering.** Nur `init.server.luau`, das T-022 nicht aendert. Schaden der Hort-Abwehr trifft nur
  Gegner und bricht deren Halten am fremden Hort ab (ohnehin unzulaessig).
- **#13 (T-031, Regeneration aus): keins.** Keine gemeinsamen Dateien; Heilung loest die Schadenserkennung nicht aus.
