# T-032: Kristall-Modus an den Flug anpassen (Pickup-Grenze, Spawn-Plattform, Einlager-Taste)

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-032-kristallmodus-abgleich-flug
- **Abhängig von:** T-016, T-019, T-022 (alle gemerged); `Momentum.AbsoluteMaxSpeed` in `FlightConfig` (T-106, vorhanden).
  **Nicht** abhängig von T-012 – der Teil, der T-012 braucht, ist T-033.
- **GDD-Abschnitt:** docs/design/GDD.md#abgleich-flug--kristall-modus-2026-12-14 (F33, F34, Kristall-Pickup bei hohem Tempo)

## Ziel
Der Kristall-Modus passt zum neuen Flug: Kristalle werden auch beim Höchsttempo (150 Studs/s) zuverlässig
eingesammelt, vier Spieler haben auf der Spawn-Plattform Platz, und Einlagern liegt auf einer Taste, die nicht mit
dem Kampf kollidiert – mit einem Hinweis, vorher abzubremsen.

## Umfang
**(a) Pickup-Grenze aus dem absoluten Höchsttempo** (`src/server/Modes/CrystalMode/CrystalField.luau`, `checkPickups`)
- Die plausible Segmentlänge rechnet heute mit `FlightConfig.Dash.Speed` (140 × 1,25 × 0,1 s + 10 ≈ 27,5 Studs bei
  10 Hz). Umstellen auf `FlightConfig.Momentum.AbsoluteMaxSpeed * FlightConfig.Validation.SpeedToleranceFactor * dt
  + FlightConfig.Validation.ExtraDistancePerInterval` (≈ 28,75 Studs bei 10 Hz) – derselbe Wert, den der Server-Validator
  (T-012) als Höchsttempo nutzt. Keine fest codierte Zahl.
- Den Tempo-Multiplikator (`FlightSpeedMultiplier`, T-014) **nicht** einrechnen (GDD „Abgleich“: höhere Grenze =
  kein verpasster Pickup).
- Kommentar über `checkPickups` anpassen (Höchsttempo statt „Schub/Haken“). `require` von `FlightConfig` an den Kopf
  zu den anderen `require`s verschieben (steht heute zwischen den Konstanten).

**(d) Spawn-Plattform 20 × 20** (GDD F33, `src/shared/Data/Arenas/TestArena.luau`)
- `SpawnMarkerSize` von `Vector3.new(10, 1, 10)` auf `Vector3.new(20, 1, 20)`. Sonst nichts an der Arena.

**(e) Einlager-Taste G / Steuerkreuz oben + Hinweis** (GDD F34)
- `src/shared/Data/InputConfig.luau`: neue Felder `Keyboard.Interact = Enum.KeyCode.G` und
  `Gamepad.Interact = Enum.KeyCode.DPadUp` (Typen `KeyboardBindings`/`GamepadBindings` ergänzen, Kommentar
  „Halte-Interaktion (Modus, z. B. Einlagern), GDD F34“). Die Datei gehört gemeinsam (Patricks Flugtasten liegen dort)
  → im PR erwähnen.
- `src/server/Modes/CrystalMode/DepositService.luau`, `registerVault`: `prompt.KeyboardKeyCode` und
  `prompt.GamepadKeyCode` aus `InputConfig` setzen. Touch bleibt Standard (Prompt antippen und halten).
- Hinweis im Prompt: `ActionText` bleibt „Einlagern“, `ObjectText` wird „Hort – zum Einlagern abbremsen“ (Texte als
  benannte Konstanten oben im Modul, nicht inline).
- Einlagerzone bleibt `DepositZoneRadius = 12` (nach erstem Playtest mit Bodengang/Schwung neu bewerten – nicht hier).

- **Nicht** Teil dieses Tasks: Segment-Reset bei `ServerTeleport.Teleported` und Kristall-Drop beim Absturz
  (beides T-033, braucht T-012); Änderung des Einlagerzonen-Radius; Tutorial/Onboarding-Texte;
  freie Tastenbelegung (F4).

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalField.luau`
- `src/server/Modes/CrystalMode/DepositService.luau`
- `src/shared/Data/Arenas/TestArena.luau` (shared, im PR erwähnen)
- `src/shared/Data/InputConfig.luau` (shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar)
Durchflug-Tests wie in T-019 (Review Runde 2): Client-Skript setzt das HRP pro Heartbeat geradlinig durch einen
Kristall, der Server sieht nur die replizierte Position; frischer Zyklus mit 50 Kristallen.

**(a) Pickup**
- [ ] 150 Studs/s mittig durch je einen Kristall: 6/6 eingesammelt.
- [ ] 150 Studs/s mit 2,5 Studs seitlichem Versatz: 6/6 eingesammelt.
- [ ] Gegenprobe 150 Studs/s mit 5 Studs Versatz (ausserhalb des Radius 4): 3/3 bleiben liegen.
- [ ] Wiederholung 110 und 140 Studs/s mittig: weiterhin je 6/6 (keine Verschlechterung gegenüber T-019).
- [ ] Teleport-Erkennung bleibt: Sprung über einen Kristall um 60 Studs in einem Frame, danach 0,6 s Stillstand →
      3/3 bleiben liegen.
- [ ] Im Code kommt `Dash.Speed` in `CrystalField.luau` nicht mehr vor; die Grenze ändert sich mit, wenn man
      `Momentum.AbsoluteMaxSpeed` lokal auf 200 setzt (Debug-Print oder Breakpoint zeigt ≈ 35 Studs bei 10 Hz).

**(d) Spawn-Plattform**
- [ ] Nach dem Build sind `Spawn_Rot` und `Spawn_Blau` im Explorer 20 × 1 × 20 Studs; Arena-Validierung
      (`ArenaBuilder`) läuft ohne Assert.
- [ ] Studio-Test mit 4 Spielern (lokaler Server, `TeamSize` 4): Nach Spawn bzw. Countdown stehen nach 3 s alle 4
      auf der eigenen Plattform im Bodengang, keiner ist heruntergefallen oder segelt.
- [ ] Wer auf der Plattform steht (auch an der dem Hort nächsten Kante), sieht den Einlager-Prompt **nicht**
      (Abstand zum Hort > 12 Studs) – Plattform und Hort überlappen nicht.

**(e) Einlagern**
- [ ] Am eigenen Hort mit ≥ 1 Kristall zeigt der Prompt die Taste G und den Text „Hort – zum Einlagern abbremsen“ /
      „Einlagern“.
- [ ] G 1,5 s halten → Kristalle eingelagert (wie T-022). E drücken/halten → **nichts** passiert.
- [ ] Mit Controller (oder Studio-Gamepad-Emulation): Prompt zeigt Steuerkreuz oben; Steuerkreuz oben 1,5 s halten →
      eingelagert. Controller-X löst nichts aus. Falls kein Gamepad verfügbar: `GamepadKeyCode` des Prompts im
      Explorer = `DPadUp`.
- [ ] Touch (Studio-Geräteemulation): Prompt antippen und halten lagert weiterhin ein.
- [ ] Alle übrigen Kriterien aus T-022 gelten weiter (Abbruch bei Schaden, nur eigenes Team, nur mit Kristallen).
- [ ] G, Steuerkreuz oben lösen keine Flugaktion aus (Fliegen mit gedrücktem G: kein Tempo-/Zustandswechsel).

- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Arenas/TestArena.luau` / `src/shared/Data/InputConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| TestArena.SpawnMarkerSize | (20, 1, 20) | entschieden, GDD F33 (Fabian, 2026-12-15) |
| InputConfig.Keyboard.Interact | G | entschieden, GDD F34 |
| InputConfig.Gamepad.Interact | DPadUp (Steuerkreuz oben) | entschieden, GDD F34 |
| CrystalMode.DepositZoneRadius | 12 (unverändert) | (V), nach erstem Playtest neu bewerten (F34) |

---
## Umsetzung
Geänderte Dateien:
- `src/server/Modes/CrystalMode/CrystalField.luau`: `checkPickups` nutzt `FlightConfig.Momentum.AbsoluteMaxSpeed * Validation.SpeedToleranceFactor` (statt `Dash.Speed`), Kommentar angepasst, `require(FlightConfig)` zu den anderen `require`s verschoben.
- `src/server/Modes/CrystalMode/DepositService.luau`: Prompt-Tasten aus `InputConfig`, Texte als Konstanten (`PROMPT_ACTION_TEXT`, `PROMPT_OBJECT_TEXT` = „Hort – zum Einlagern abbremsen“).
- `src/shared/Data/InputConfig.luau` (**shared, im PR erwähnen**): `Keyboard.Interact = G`, `Gamepad.Interact = DPadUp`, Typen ergänzt.
- `src/shared/Data/Arenas/TestArena.luau` (**shared, im PR erwähnen**): `SpawnMarkerSize` 20 × 1 × 20.

Testvorgehen: Rojo (Port 34872) neu gestartet und im Studio-Plugin verbunden, Playtest mit 1 Spieler, Match per `MatchService.start()` aus `execute_luau`. Durchflug-Tests wie T-019 Runde 2 (Client-Skript setzt das HRP pro Heartbeat geradlinig, Server sieht nur die replizierte Position). Tasten per `user_keyboard_input`.

Hinweis zum Testaufbau: `MatchService.start()` aus `execute_luau` (eigener require-Cache) legte doppelte Teams an (je 2 × Rot/Blau); die Hort-Abwehr traf dadurch den eigenen Spieler. Das ist ein Test-Artefakt, im normalen Spiel gibt es das nicht. Für den Einlager-Test habe ich die doppelten Teams gelöscht.

### Ergebnis pro Kriterium
**(a) Pickup**
- [x] 150 Studs/s mittig: 6/6.
- [x] 150 Studs/s, 2,5 Studs Versatz: 6/6.
- [x] Gegenprobe 150 Studs/s, 5 Studs Versatz: 3/3 liegen geblieben.
- [x] 140 Studs/s mittig: 6/6 (zweimal gemessen). 110 Studs/s mittig: im frischen Zyklus 6/6, zusätzlich 8/8 in einem Zusatzlauf. Im allerersten Lauf kam 4/6, vermutlich weil der Zyklus mitten im Test neu startete (Kristalle zurückgesetzt, die Messung lief über mehrere Zyklen); im Wiederholungslauf trat es nicht mehr auf.
- [x] Teleport-Erkennung: Sprung 60 Studs in einem Frame + 0,6 s Stillstand: 3/3 liegen geblieben.
- [~] `Dash.Speed` kommt in `CrystalField.luau` nicht mehr vor (per grep geprüft). Den Wert mit `AbsoluteMaxSpeed = 200` live zu prüfen war nicht möglich (FlightConfig ist eingefroren); rechnerisch 200 × 1,25 × 0,1 + 10 = 35 Studs, bei 150: 28,75. Per Code-Lesung nachgewiesen, nicht per Debug-Print.

**(d) Spawn-Plattform**
- [x] `Spawn_Rot` und `Spawn_Blau` sind 20 × 1 × 20 (Server-Instanzen im Playtest); der ArenaBuilder lief ohne Assert/Error.
- [ ] 4-Spieler-Test: nicht prüfbar (Single-Player-Studio). Rechnerisch: Plattform 20 × 20 = 400 Studs² für 4 Spieler.
- [x] Plattform und Hort überlappen nicht: Abstand Hort-Mitte zur nächsten Plattformkante 16,1 Studs (> `DepositZoneRadius` 12), also kein Prompt auf der Plattform (geometrisch gerechnet, nicht per Sicht-Test).

**(e) Einlagern**
- [x] Prompt-UI am Hort mit Kristallen zeigt `G`, „Einlagern“ und „Hort – zum Einlagern abbremsen“ (aus `PlayerGui.ProximityPrompts` gelesen).
- [x] G 2,2 s halten: Server bekam `began/ended/triggered`, 5 getragene Kristalle -> Stored 5, Carried 0. E 2,2 s halten: keine Prompt-Events, nichts eingelagert.
- [~] Gamepad: nur über Prompt-Property geprüft: `GamepadKeyCode = DPadUp` (kein Controller-Test; Controller-X ist nicht belegt, im Code kommt nur `Interact` vor).
- [~] Touch: `ClickablePrompt = true` (Standard), nicht mit Geräteemulation getestet.
- [~] Übrige T-022-Kriterien: nicht neu geprüft; der Server-Code von `onTriggered` ist unverändert. (Dass Schaden während des Haltens abbricht, wurde zufällig bestätigt: unter dem Test-Artefakt mit doppelten Teams wurde nicht eingelagert.)
- [x] G löst keine Flugaktion aus: im Code ist G/DPadUp nirgends ausser im Prompt belegt (grep).
- [x] Console: keine Errors/Warnings durch den Task (nur bekannte ContentId-/PlayerModule-Meldungen und Debug-Overlay-Ausgaben).

## Notizen für Planner
- Optional: Doppelte Teams bei mehrfachem `MatchService.start()` (z. B. nach `stop`/`start`) – im Spiel vermutlich nicht erreichbar, aber `start()` ist nicht idempotent bezüglich `Teams`.
## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff main...HEAD` (Commit d4bfc73, 4 Code-Dateien + Task-Datei), Sync Rojo → Studio bestätigt
(Quelltexte in Studio enthalten die neuen Zeilen), eigener Playtest (1 Spieler, Match lief regulär über den
Match-Zyklus, kein `MatchService.start()` per execute_luau, daher keine doppelten Teams).

### Akzeptanzkriterien
**(a) Pickup** – Durchflug-Skript auf dem Client (HRP pro Heartbeat geradlinig, 0,6 s Stillstand vor/nach, Pfade so
gewählt, dass kein anderer Kristall näher als 5,5 Studs am Segment liegt), frischer Zyklus mit 50 Kristallen:
- 150 Studs/s mittig: **erfüllt** (6/6).
- 150 Studs/s, 2,5 Studs Versatz: **erfüllt** (6/6).
- Gegenprobe 150 Studs/s, 5 Studs Versatz: **erfüllt** (0/3 eingesammelt, 3/3 liegen).
- 140 und 110 Studs/s mittig: **erfüllt** (je 6/6). Die 4/6-Abweichung aus dem implementer-Lauf trat nicht auf.
- Teleport 60 Studs in einem Frame + 0,6 s Stillstand: **erfüllt** (3/3 liegen).
- `Dash.Speed` nicht mehr in `CrystalField.luau`: **erfüllt** (grep). Grenze bei `AbsoluteMaxSpeed = 200`: **nicht live
  prüfbar** (FlightConfig ist `table.freeze`d, execute_luau hat eigenen require-Cache). Per Code-Lesung eindeutig:
  `maxSpeed = AbsoluteMaxSpeed * SpeedToleranceFactor`, `plausible = maxSpeed * dt + ExtraDistancePerInterval`
  → 200 × 1,25 × 0,1 + 10 = 35 Studs. Begründung ausreichend, akzeptiert.

**(d) Spawn-Plattform**
- `Spawn_Rot`/`Spawn_Blau` 20 × 1 × 20, kein Assert: **erfüllt** (Server-Instanzen gelesen, keine Errors).
- 4-Spieler-Test: **nicht prüfbar** (Studio-MCP kann keinen lokalen Server mit 4 Clients starten). Begründung
  ausreichend; vor dem Merge bitte einmal manuell mit Test → Clients and Servers (4) gegenprüfen.
- Kein Prompt auf der Plattform: **erfüllt**, diesmal auch im Spiel geprüft: Spieler mit 1 Kristall auf der
  hortnächsten Plattformecke (-159,5 / 103,5 / 9,5), Kamera auf den Hort gerichtet → Abstand 17,2 Studs,
  `PromptShown` feuert nicht. Hort-Box (10×8×10 bei Offset −18/0/24) überlappt die Plattform nicht.

**(e) Einlagern**
- Prompt zeigt G / „Einlagern“ / „Hort – zum Einlagern abbremsen“: **erfüllt** (`PromptShown` gefeuert,
  PlayerGui.ProximityPrompts: ButtonText=G, ActionText, ObjectText wie gefordert).
- G 2,2 s halten → eingelagert (Carried 24 → 0, Stored 0 → 24); E 2,2 s halten → nichts: **erfüllt**.
- Gamepad: **erfüllt** (über user_keyboard_input simuliert): `ButtonX` 2,2 s → nichts; `DPadUp` 2,2 s → Carried 1 → 0,
  Stored 24 → 25. `GamepadKeyCode = DPadUp` auf beiden Hort-Prompts. Prompt-Icon für Controller nicht visuell geprüft.
- Touch: **nicht prüfbar** ohne Geräteemulation; `ClickablePrompt = true` (Standard) und der Touch-Pfad wurde nicht
  geändert. Risiko gering, akzeptiert.
- Übrige T-022-Kriterien: **nicht erneut vollständig geprüft**; `onTriggered`/Hold-Logik unverändert (Diff), nur
  Prompt-Properties geändert. Prompt bleibt ohne Kristalle deaktiviert (gesehen: Carried 0 → `Enabled=false`).
- G löst keine Flugaktion aus: **erfüllt**, live geprüft: Segeln in 400 Studs Höhe, W gehalten, dann W+G 2,5 s,
  dann W: Tempo konstant 23,3, Zustand durchgehend Segeln/Descent. grep: G/DPadUp sonst nirgends belegt.
- Console: **erfüllt** – nur vorbestehende Warnungen (ContentId 203785492, PlayerModule-Infinite-Yield), keine neuen
  Errors/Warnings.

### Regeln / Sicherheit / Robustheit
- Ownership: Änderungen in `src/server/Modes/` (Fabian) und `src/shared/Data/` (gemeinsam) – im PR-Text die beiden
  shared-Dateien nennen (TestArena, InputConfig), wie im Task verlangt.
- `--!strict` vorhanden, keine deprecated APIs, keine neuen Magic Numbers (Texte als Konstanten, Tasten in
  InputConfig, Grenze aus FlightConfig). Keine neuen Remotes, keine neuen Connections.
- Sicherheit: Die höhere Pickup-Grenze (28,75 statt 27,5 Studs/Intervall) vergrößert die Segment-Toleranz minimal;
  Teleport-Erkennung greift weiter (live bestätigt). Server-Prüfungen beim Einlagern unverändert.
- Scope: genau der Task-Umfang, nichts Zusätzliches. IP: keine Original-Namen/-Inhalte.

### Mängel (nach Schwere: kritisch / wichtig / klein)
- kritisch: keine.
- wichtig: keine.
- klein: `src/server/Modes/CrystalMode/CrystalField.luau:207` – Kommentarzeile 138 Zeichen lang; auf zwei Zeilen
  umbrechen („... nicht eingerechnet.“ / „Track entfaellt ...“). Kein Blocker.
- klein (Hinweis, kein Code-Mangel): Im Playtest zeigte der Prompt sich nicht, solange die Kamera zwischen Spieler und
  Hort stand (Hort hinter der Kamera, Engine zeigt dann keinen Prompt). Beim Heranfliegen mit Blick zum Hort
  unkritisch; beim ersten Bodengang-Playtest beobachten, ob die Flugkamera in Hortnähe so steht (F34-Neubewertung).
- Offen vor Merge (manuell durch Menschen): 4-Spieler-Test auf der Plattform, Touch-Halten per Geräteemulation.
