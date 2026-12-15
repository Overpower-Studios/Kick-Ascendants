# T-032: Kristall-Modus an den Flug anpassen (Pickup-Grenze, Spawn-Plattform, Einlager-Taste)

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
