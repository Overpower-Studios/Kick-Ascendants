# T-107: Pose-Grundgerüst (prozedurale Posen, Takt-Uhr, Posen-Daten)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-107-pose-grundgeruest
- **Abhängig von:** keine offenen Tasks – alles Nötige liegt auf main (T-002, T-101–T-106, T-008–T-011, T-013).
  Kann sofort starten. Merge-Nähe: `FlightDebugOverlay.luau` wird auch von T-014 (PR #66, offen; Overlay-Zeile für
  den Multiplikator) geändert – eigene Zeilen getrennt anfügen; `init.client.luau` wird von Fabian mitgenutzt
  (nur eine eigene Zeile, wie T-013).
- **GDD-Abschnitt:** docs/design/GDD.md#movement-animation--vfx

## Ziel
Der Charakter wird nicht mehr von den Roblox-Standardanimationen bewegt, sondern von unseren eigenen, im Code
definierten Posen, die im gedrosselten Takt (Start 12 Posen/s) hart wechseln. Danach kann jeder Folge-Task Posen nur
noch als Daten hinzufügen.

## Umfang
- **Rig vorbereiten:** Beim Spawn den Standard-`Animate`-Skript des eigenen Charakters deaktivieren bzw. entfernen
  und laufende Tracks stoppen. R15 wird vorausgesetzt (GDD AV-1); bei R6 eine einmalige Warnung und keine Posen
  (kein Fehler).
- **`src/client/Animation/PoseClock.luau`:** eine Takt-Uhr mit `AnimationConfig.PoseRate`, Signal „Tick“ und
  Takt-Zähler. Wird später auch von `src/client/Vfx/` genutzt.
- **`src/client/Animation/PosePlayer.luau`:** pro Charakter ein Objekt, das
  - eine Zielpose (Name aus `Poses`) annimmt,
  - **nur im Takt** neu berechnet: Pose + optionale Ebenen (z. B. Neigung des Wurzelgelenks, Versatz für Smear) →
    Ziel-`Transform` pro Gelenk,
  - die gehaltenen Werte jeden Frame auf `Motor6D.Transform` schreibt (nach dem Animator-Schritt, z. B. in
    `PreSimulation`; Weg unter „Umsetzung“ dokumentieren),
  - harte Schnitte macht; bei Gelenk-Unterschied > `BigChangeAngle` und `InbetweenCount = 1` genau einen Takt mit
    der halben Strecke,
  - API für Folge-Tasks: `SetPose(name)`, `PlayOneShot(name, ticks)` (z. B. Smear/Impact, danach zurück),
    `SetLayer(name, cframePerJoint)`, `Reset()`, `Destroy()`. Form legt der implementer fest, dokumentieren.
- **`src/shared/Data/Poses.luau` (neu, shared):** Posen als Tabellen `Gelenkname → { rot = Vector3 (Grad), pos =
  Vector3? (Studs) }`, R15-Gelenknamen. In diesem Task nur: `Neutral` (alles 0), `TestA` (Arme waagrecht),
  `TestB` (ein Bein vorn, Rumpf 30° vorgeneigt), `TestSmear` (Arm um `SmearStretch` gestreckt).
- **`src/shared/Data/AnimationConfig.luau` (neu, shared):** `PoseRate`, `InbetweenCount`, `BigChangeAngle`,
  `SmearHoldTicks`, `SmearStretch`, `ImpactHoldTicks`, `Debug`-Abschnitt.
- **Debug (nur Studio):** Taste (in `InputConfig.Debug`, nicht mit Spiel-/Kampftasten kollidierend) schaltet die
  Testposen durch; Debug-Overlay zeigt aktuelle Pose und „Pose-Updates/s“ (gemessene Neuberechnungen pro Sekunde).
- Respawn: altes PosePlayer-Objekt aufräumen, neues anlegen, keine verwaisten Verbindungen.
- `PosePlayer` bietet ein `Reset()` (laufende One-Shots abbrechen, sofort ohne Zwischenpose auf die Grundpose), das
  T-108 ff. bei Server-Teleport/Korrektur (T-012) aufrufen.
- **Nicht** Teil dieses Tasks: Posen für Zustände (T-109–T-114), andere Spieler (T-108), Effekte.

## Betroffene Dateien (geplant)
- `src/client/Animation/PoseClock.luau` (neu)
- `src/client/Animation/PosePlayer.luau` (neu)
- `src/client/Animation/init.luau` oder Einstieg über `src/client/init.client.luau`
- `src/client/Movement/FlightDebugOverlay.luau` (zwei Zeilen)
- `src/shared/Data/AnimationConfig.luau`, `src/shared/Data/Poses.luau` (neu, shared – im PR erwähnen)
- `src/shared/Data/InputConfig.luau` (Debug-Taste, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Nach dem Spawn läuft keine Roblox-Standardanimation (W gedrückt: Beine bewegen sich nicht im Standard-Laufzyklus; `Animator:GetPlayingAnimationTracks()` ist leer).
- [ ] Debug-Taste schaltet Neutral → TestA → TestB → TestSmear → Neutral; jede Pose ist sichtbar unterschiedlich und wechselt innerhalb von 1 Takt (≤ 0,09 s) vollständig.
- [ ] Overlay „Pose-Updates/s“ zeigt bei `PoseRate = 12` einen Wert 12 ±1; mit `PoseRate = 6` (lokal, nicht committen) 6 ±1.
- [ ] Zwischen zwei Takten ändert sich `Motor6D.Transform` der Gelenke nicht (Testhilfe: Debug-Ausgabe zählt Frames mit geändertem Transform pro Sekunde = Pose-Updates/s ±1).
- [ ] Die Position des Charakters bewegt sich beim Fliegen weiter flüssig (HumanoidRootPart-CFrame ändert sich in jedem Frame); nur die Gliedmassen springen.
- [ ] Mit `InbetweenCount = 1`: Wechsel Neutral → TestB zeigt genau einen Zwischentakt; Wechsel Neutral → TestA (Unterschied < `BigChangeAngle`) keinen.
- [ ] Flugsteuerung und Messwerte aus T-002/T-104 unverändert (Stichprobe: W 60 ±2 Studs/s); Posen ändern weder Tempo noch Kollision.
- [ ] Debug-Testhilfe ruft während `TestSmear` (als One-Shot) `Reset()` auf: spätestens im nächsten Takt (≤ 0,09 s) `Neutral`, kein Zwischentakt, der One-Shot setzt danach nicht wieder ein.
- [ ] 10× Respawn: genau ein aktives PosePlayer-Objekt, Pose-Updates/s weiter 12 ±1, keine wachsende Anzahl Verbindungen (Debug-Zähler).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| PoseRate | 12 Posen/s | Planner (GDD Stilregeln) |
| InbetweenCount | 0 | Planner |
| BigChangeAngle | 60° | Planner |
| SmearHoldTicks | 1 | Planner |
| SmearStretch | 0,6 Studs | Planner |
| ImpactHoldTicks | 2 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
