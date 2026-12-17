# T-107: Pose-Grundgerüst (prozedurale Posen, Takt-Uhr, Posen-Daten)

- **Status:** review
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
**Stand:** statisch umgesetzt, NICHT im Playtest geprüft (kein Studio-MCP; `rojo build` läuft fehlerfrei, kein Luau-Analyzer
verfügbar). Alle Akzeptanzkriterien sind **ungeprüft** und müssen von einem Menschen/Reviewer nach der Anleitung unten
geprüft werden.

**Geänderte Dateien**
- neu `src/client/Animation/init.luau` (Rig vorbereiten, ein PosePlayer pro Charakter, `Start()`, `GetLocalPlayer()`)
- neu `src/client/Animation/PoseClock.luau` (Takt-Uhr, `OnTick`, `OnFrame`, `GetTickCount`, `GetListenerCount`)
- neu `src/client/Animation/PosePlayer.luau` (Posen-Objekt)
- neu `src/client/Animation/AnimationDebug.luau` (Debug-Tasten, Overlay-Zeilen)
- neu `src/shared/Data/AnimationConfig.luau`, `src/shared/Data/Poses.luau` (**shared**)
- geändert `src/shared/Data/InputConfig.luau` (**shared**): `Debug.PoseNext` (Numpad .), `PoseAutoCycle` (Numpad +), `PoseResetTest` (Numpad -)
- geändert `src/client/init.client.luau`: eine Zeile `require(script.Animation).Start()`
- `FlightDebugOverlay.luau` bewusst **nicht** geändert: die Anzeige hängt über das vorhandene `AddExtraProvider` an
  (vermeidet Konflikt mit T-014/PR #66).

**Wie es funktioniert (Weg ohne Upload)**
- Keine AnimationIds, keine Uploads: Posen sind Daten (`Poses.luau`: Gelenk → `rot` in Grad als `CFrame.Angles(x,y,z)`, `pos` in Studs)
  und werden als `Motor6D.Transform` geschrieben.
- `Animation/init.luau`: zerstört das `Animate`-Skript des eigenen Charakters, stoppt laufende Tracks und stoppt jeden neu
  startenden Track sofort (`Animator.AnimationPlayed`). R6: einmalige Warnung, keine Posen.
- `PoseClock`: **eine** `RunService.PreSimulation`-Verbindung (nur aktiv, solange Hörer da sind). Pro Frame zuerst Takt-Rückrufe
  (max. einer; bei `PoseRate` 12 alle ~83 ms), danach Frame-Rückrufe. PreSimulation läuft nach dem Animator-Schritt.
- `PosePlayer`: im Takt wird die gehaltene Pose neu berechnet (Pose + Ebenen, ggf. Zwischentakt); jeden Frame wird der
  gehaltene Wert auf `Motor6D.Transform` geschrieben. Wechsel sind harte Schnitte; Zwischentakt (halbe Strecke) nur bei
  `InbetweenCount >= 1` und Drehunterschied > `BigChangeAngle`, nie bei One-Shots oder beim Zurückkehren aus einem One-Shot.
- API: `SetPose(name)` (wirkt im nächsten Takt), `PlayOneShot(name, ticks)`, `SetLayer(name, {Gelenk = CFrame}?)`
  (Ebene wird als `pose * ebene` multipliziert; `nil` entfernt), `Reset()` (schreibt **sofort** Neutral, bricht One-Shot,
  Zwischentakt und Ebenen ab), `GetShownPose()`, `Destroy()` (Verbindungen lösen, Transforms zurück auf Identität).
  Zugriff für Folge-Tasks: `require(script.Parent.Animation).GetLocalPlayer()` (kann nil sein).
- Respawn: `CharacterAdded`/`CharacterRemoving` zerstören das alte Objekt (Generationszähler gegen Race Conditions).
- `Transform` wird nicht repliziert: andere Spieler sehen die Posen erst mit T-108.

**Was ein Mensch später hochladen müsste:** nichts für diesen Task. Erst wenn jemand die Posen als echte Roblox-Animationen
(AnimationId) statt Code-Posen will, müssten KeyframeSequences hochgeladen werden – das ist nicht geplant und nicht nötig.

**Prüfanleitung (Studio, Rojo verbunden, Playtest mit Numpad; Overlay ist in Studio an)**
1. Playtest starten, Rojo-Sync prüfen. Console: keine Errors/Warnings. Im Overlay stehen die Zeilen „Pose: Neutral | Pose-Updates/s | …“ und „PosePlayer aktiv: 1 …“.
2. Standardanimation weg: im Explorer `Workspace > <Spieler> > Humanoid > Animator`: kein `Animate`-Skript im Charakter; in der Command Bar (Client) `print(#game.Players.LocalPlayer.Character.Humanoid.Animator:GetPlayingAnimationTracks())` → 0. W am Boden gedrückt: Beine schwingen nicht im Standard-Laufzyklus.
3. Numpad `.` mehrfach: Neutral → TestA (Arme waagrecht) → TestB (Rumpf vorgeneigt, Bein vorn) → TestSmear (rechter Arm waagrecht und länger) → Neutral. Jede Pose wechselt hart innerhalb eines Takts (≤ 0,09 s). **Vorzeichen der Achsen sind nur berechnet, nicht gesehen:** falls ein Arm/Bein in die falsche Richtung geht, in `Poses.luau` das Vorzeichen umdrehen und notieren.
4. Numpad `+` (Auto-Wechsel an): Overlay „Pose-Updates/s“ = 12 ±1 und „Frames mit neuem Transform/s“ = 12 ±1. Dann `AnimationConfig.PoseRate = 6` lokal (nicht committen): 6 ±1 beide Werte. Wieder auf 12 zurück, Numpad `+` aus.
5. Flug (Doppeltipp Leertaste, W): Charakter-Position gleitet flüssig, nur Gliedmassen springen (bei Auto-Wechsel sichtbar). Boost/Messwerte (Numpad 4, W): 60 ±2 Studs/s wie in T-002/T-104.
6. Zwischentakt: `InbetweenCount = 1` lokal setzen, Numpad `.` bis TestB (Neutral → TestB: genau ein Zwischenbild mit halber Neigung, ~83 ms), TestB → TestSmear/Neutral prüfen; Neutral → TestA (Unterschied 90° > 60° → hat Zwischentakt! Zum Test ohne Zwischentakt `BigChangeAngle = 100` lokal setzen, dann Neutral → TestA ohne Zwischentakt). Wieder zurücksetzen, nicht committen.
7. Reset-Test: Numpad `-`: TestSmear erscheint und ist nach ≤ 2 Takten (ResetTestDelayTicks 1 + ≤ 1 Takt) hart Neutral, kein Zwischenbild, TestSmear kommt nicht wieder (6 Takte würden sonst sichtbar sein).
8. Respawn: 10× zurücksetzen (Charakter `Humanoid.Health = 0` oder Reset-Button). Overlay: „PosePlayer aktiv: 1“, „Takt-Rückrufe“ und „Rig-Verbindungen“ bleiben konstant (kein Wachstum), Pose-Updates/s weiter 12 ±1 (Auto-Wechsel an).
9. Console am Ende auf Errors/Warnings prüfen.

**Ergebnis pro Kriterium (alle ungeprüft, siehe oben)**
- Standardanimation weg: ungeprüft (Schritt 2)
- Debug-Taste/Posenwechsel ≤ 1 Takt: ungeprüft (Schritt 3)
- Pose-Updates/s 12 ±1 / 6 ±1: ungeprüft (Schritt 4)
- Transform zwischen Takten konstant: ungeprüft (Schritt 4, Zähler „Frames mit neuem Transform/s“; gezählt wird der Wechsel des geschriebenen Werts gegenüber dem Vorframe)
- Position flüssig: ungeprüft (Schritt 5)
- Zwischentakt: ungeprüft (Schritt 6)
- Flugwerte unverändert: ungeprüft (Schritt 5); der Code berührt nur `Motor6D.Transform`, nicht Physik/Controller
- Reset im One-Shot: ungeprüft (Schritt 7)
- 10× Respawn: ungeprüft (Schritt 8)
- Console: ungeprüft; `rojo build` fehlerfrei

## Notizen für Planner
- **Ownership:** `src/client/Animation/` (und später `src/client/Vfx/`) fehlt noch in der Ownership-Liste in CLAUDE.md (macht ein Mensch).
- **shared-Änderungen für den PR-Text:** neu `AnimationConfig.luau`, `Poses.luau`; geändert `InputConfig.luau` (3 Debug-Tasten: Numpad `.`, `+`, `-`).
- **Zwischentakt bei TestA:** Neutral → TestA hat 90° Unterschied, liegt also über `BigChangeAngle` 60. Das Kriterium „Neutral → TestA ohne Zwischentakt“ gilt nur, wenn TestA unter dem Schwellwert liegt; entweder Schwelle beim Test anheben (Schritt 6) oder Kriterium im Task auf „Unterschied < BigChangeAngle“ mit passender Testpose anpassen.
- **Kein Analyzer:** `luau-analyze`/`selene` nicht installiert, `--!strict`-Typfehler wurden nicht maschinell geprüft; beim ersten Studio-Lauf auf Script-Analysis-Warnungen achten.
- **Achsenvorzeichen** der Testposen (Schulter z, Hüfte x, Taille x) sind aus der R15-Gelenkgeometrie berechnet, nicht gesehen (Prüfschritt 3).
- T-108 muss `PosePlayer` für fremde Charaktere nutzen können: `PosePlayer.new(character)` ist dafür bereits unabhängig vom lokalen Spieler.

## Review
<!-- reviewer -->
