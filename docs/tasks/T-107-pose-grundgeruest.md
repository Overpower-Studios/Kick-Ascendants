# T-107: Pose-Grundgerüst (prozedurale Posen, Takt-Uhr, Posen-Daten)

- **Status:** freigegeben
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
  - die gehaltenen Werte jeden Frame auf `Transform` am Gelenk (Motor6D oder AnimationConstraint) schreibt (nach dem Animator-Schritt, z. B. in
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
- [ ] Zwischen zwei Takten ändert sich `Transform` am Gelenk (Motor6D oder AnimationConstraint) der Gelenke nicht (Testhilfe: Overlay zeigt „Frames mit neuem Transform/s“ = Pose-Updates/s ±1 und „Fremde Transform-Änderungen/s“ = 0; letzteres liest `Transform` vor dem Schreiben und vergleicht mit dem zuletzt geschriebenen Wert).
- [ ] Die Position des Charakters bewegt sich beim Fliegen weiter flüssig (HumanoidRootPart-CFrame ändert sich in jedem Frame); nur die Gliedmassen springen.
- [ ] Mit `InbetweenCount = 1`: Wechsel Neutral → TestA (90° > `BigChangeAngle` 60) zeigt genau einen Zwischentakt; Wechsel Neutral → TestB (max. 50° < `BigChangeAngle`) keinen.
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

**Runde 2 (Review-Mängel W1-W4, K1-K4):** statisch behoben, weiterhin NICHT im Playtest geprüft (kein Studio-MCP, `rojo build` fehlerfrei). Siehe Abschnitt „Runde 2“ unten.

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
  und werden als `Transform` am Gelenk (Motor6D oder AnimationConstraint) geschrieben.
- `Animation/init.luau`: zerstört das `Animate`-Skript des eigenen Charakters, stoppt laufende Tracks und stoppt jeden neu
  startenden Track sofort (`Animator.AnimationPlayed`). R6: einmalige Warnung, keine Posen.
- `PoseClock`: **eine** `RunService.PreSimulation`-Verbindung (nur aktiv, solange Hörer da sind). Pro Frame zuerst Takt-Rückrufe
  (max. einer; bei `PoseRate` 12 alle ~83 ms), danach Frame-Rückrufe. PreSimulation läuft nach dem Animator-Schritt.
- `PosePlayer`: im Takt wird die gehaltene Pose neu berechnet (Pose + Ebenen, ggf. Zwischentakt); jeden Frame wird der
  gehaltene Wert auf `Transform` am Gelenk (Motor6D oder AnimationConstraint) geschrieben. Wechsel sind harte Schnitte; Zwischentakt (halbe Strecke) nur bei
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

> **Vorab (Orchestrator, 2026-12-17):** `AnimationConfig.PosesEnabled` ist auf `main` **false**, damit die Roblox-Standardanimation bleibt, bis T-108/T-109 echte Posen und Replikation liefern. Für diesen Playtest lokal in `src/shared/Data/AnimationConfig.luau` auf `true` setzen (nicht committen). T-109 schaltet ihn dauerhaft ein.

1. Playtest starten, Rojo-Sync prüfen. Console: keine Errors/Warnings. Im Overlay stehen die Zeilen „Pose: Neutral | Pose-Updates/s | …“ und „PosePlayer aktiv: 1 …“.
2. Standardanimation weg: im Explorer `Workspace > <Spieler> > Humanoid > Animator`: kein `Animate`-Skript im Charakter; in der Command Bar (Client) `print(#game.Players.LocalPlayer.Character.Humanoid.Animator:GetPlayingAnimationTracks())` → 0. W am Boden gedrückt: Beine schwingen nicht im Standard-Laufzyklus.
3. Numpad `.` mehrfach: Neutral → TestA (Arme waagrecht) → TestB (Rumpf vorgeneigt, Bein vorn) → TestSmear (rechter Arm waagrecht und länger) → Neutral. Jede Pose wechselt hart innerhalb eines Takts (≤ 0,09 s). **Vorzeichen der Achsen sind nur berechnet, nicht gesehen:** falls ein Arm/Bein in die falsche Richtung geht, in `Poses.luau` das Vorzeichen umdrehen und notieren.
4. Numpad `+` (Auto-Wechsel an): Overlay „Pose-Updates/s“ = 12 ±1 und „Frames mit neuem Transform/s“ = 12 ±1. Dann `AnimationConfig.PoseRate = 6` lokal (nicht committen): 6 ±1 beide Werte. Wieder auf 12 zurück, Numpad `+` aus.
5. Flug (Doppeltipp Leertaste, W): Charakter-Position gleitet flüssig, nur Gliedmassen springen (bei Auto-Wechsel sichtbar). Boost/Messwerte (Numpad 4, W): 60 ±2 Studs/s wie in T-002/T-104.
6. Zwischentakt: `InbetweenCount = 1` lokal setzen (nicht committen). Numpad `.` bis TestA: Neutral → TestA (90° > 60°) zeigt genau ein Zwischenbild (Arme halb, ~83 ms); Neutral → TestB (max. 50° < 60°) kein Zwischenbild; TestSmear → Neutral und One-Shot-Rückkehr (Schritt 7) immer hart. Danach wieder auf 0.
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
- Flugwerte unverändert: ungeprüft (Schritt 5); der Code berührt nur `Transform` am Gelenk (Motor6D oder AnimationConstraint), nicht Physik/Controller
- Reset im One-Shot: ungeprüft (Schritt 7)
- 10× Respawn: ungeprüft (Schritt 8)
- Console: ungeprüft; `rojo build` fehlerfrei

### Runde 2 (Antwort auf Review Runde 1)
- **W1:** Kriterium und Prüfanleitung Schritt 6 an die Daten angepasst (Neutral → TestA mit Zwischentakt, Neutral → TestB ohne); der `BigChangeAngle = 100`-Umweg ist gestrichen.
- **W2:** `PosePlayer._write` liest vor dem Schreiben `joint.Transform` und vergleicht mit dem zuletzt geschriebenen Wert; Zähler `foreignFrames` (Overlay „Fremde Transform-Änderungen/s“, soll 0 sein) neben „Frames mit neuem Transform/s“.
- **W3 – Physik-Entscheidung:** Der Orchestrator wollte den Weg „Rumpf-/Kopf-/Gliedmassen-Teile `Massless` + eigene Kollisionsgruppe, nur der HumanoidRootPart kollidiert“ geprüft haben. Ergebnis: **in T-107 nicht umgesetzt**, weil ohne Studio nicht verifizierbar und riskant: (1) *(korrigiert nach Review Runde 2, W6)* `Massless` ist **nicht** das Problem: Es ändert zwar `AssemblyMass`, aber `GroundMovement` setzt `MaxForce = AssemblyMass × Walk.MaxForce` (Kraft pro Masse, die Beschleunigung bleibt gleich) und `ApplyImpulse` in `FlightController`/`GroundMovement` setzt Geschwindigkeiten direkt; Knockback gibt es noch nicht. Die T-002/T-104-Werte ändern sich dadurch voraussichtlich nicht (eine Stichprobe W 60 ±2 reicht). Die tragfähigen Gründe sind (2) und (3) sowie: ohne Studio nicht prüfbar. (2) Bei R15 steuert der Humanoid `CanCollide` von Torso/Head selbst, also nur über eine Kollisionsgruppe lösbar; diese müsste der Server registrieren (`PhysicsService:RegisterCollisionGroup`) und beim `CharacterAdded` (und für Accessories/Tools per `DescendantAdded`) setzen, sonst weicht Server- und Client-Physik ab. (3) Der HRP (2×2×1) allein trägt Bodenkontakt, Wände und Gegner-Kollision; Kopf/Arme verlieren Kollision (Kick-Treffer per Overlap/Raycast bleiben möglich, `Touched` zwischen nicht kollidierenden Gruppen feuert aber nicht). Geprüft ohne Befund: `Descent`/`FlightCamera` filtern per `Exclude` auf den Charakter, Kristall-Pickup ist serverseitig distanzbasiert auf der HRP-Position (kein `Touched`), Arena-Kollision wirkt über den HRP. **Umgesetzt stattdessen (Fallback):** `AnimationConfig.TorsoJointMaxAngle` (`Root` 15°, `Waist` 35°, `Neck` 45°); `compose()` begrenzt die Drehung dieser Gelenke, einmalige Warnung beim Begrenzen. TestB (Waist 30°) bleibt unberührt. Die Rumpf-Limits sind eine **Übergangslösung nur für T-107**. **Vorgabe für T-110/T-111:** Posen mit grösseren Rumpf-Winkeln (Gleitflug-Neigung, Sturzflug, flache Flughaltung bis ~90° am Wurzelgelenk) erst nach T-124 „Physik-Körper unabhängig von Posen“ (Massless + Kollisionsgruppe, Server-Registrierung unter `src/server/Movement/`, Flugwerte stichprobenartig neu messen); siehe „Notizen für Planner“. Kommentar in `PosePlayer.luau` korrigiert.
- **W4:** Rückkehr aus One-Shot ist jetzt ein harter Schnitt im selben Takt (`_oneShotEnded` entfernt).
- **K1:** Timeouts in `AnimationConfig` (`RigWaitTimeout`, `AnimateWaitTimeout`, `AnimatorWaitTimeout`), Zwischentakt-Anteil `InbetweenFactor` (0.5).
- **K2:** require-Kreis aufgelöst: `Animation.Start()` übergibt `GetLocalPlayer`/`GetRigConnectionCount` als Funktionen an `AnimationDebug.Start(...)`.
- **K3:** `Reset()`-Verhalten (verbindlich für T-108 ff.): setzt Grundpose auf `Neutral`, bricht One-Shot und Zwischentakt ab, **leert alle Ebenen**, schreibt sofort. Zustands-/Neigungslogik muss danach Pose und Ebenen neu setzen (z. B. im nächsten Takt).
- **K4:** Feste Takt-Reihenfolge: `PoseClock.OnTick(listener, priority?)`, aufsteigend nach `AnimationConfig.TickPriority` (`Default` 0, `PosePlayer` 100), bei gleicher Priorität Anmelde-Reihenfolge. Zustandslogik, die im Takt eine Pose setzt, läuft so vor dem PosePlayer-Takt desselben Takts.

### Nachbesserung Cross-Review #70 (2026-12-19)
Mangel von Fabian: R15-Figuren haben nach dem Avatar Joint Upgrade (Pflicht ab 18.02.2027) `AnimationConstraint` statt
`Motor6D` (Playtest: 15 AnimationConstraint, 0 Motor6D) - `PosePlayer.new` hätte "Gelenk fehlt" gewarnt und nie gestartet.
- `PosePlayer.luau`: Gelenktyp `Motor6D | AnimationConstraint`; gesucht wird per `Poses.JointNames` unter den Nachkommen
  (erstes Gelenk je Name gewinnt; `…BallSocket`-BallSocketConstraints haben andere Namen/Klasse und werden ignoriert).
  `Transform` wird weiter in PreSimulation geschrieben, C0/C1/Attachments nie.
- `Animation/init.luau`: Reihenfolge geändert. Erst `PosePlayer.new`; liefert es nil (Gelenke fehlen, Warnung einmalig
  aus PosePlayer), bleibt die Standardanimation (`Animate` und Tracks unberührt). Erst danach werden `Animate`
  entfernt und Tracks gestoppt. Dabei überlappen ein paar Frames lang Animator und PosePlayer; der Zähler
  „Fremde Transform-Änderungen/s“ kann direkt nach dem Start kurz > 0 zeigen (nach dem Start ablesen, nicht im Respawn-Frame).
- Texte "Motor6D" in Task, GDD (Technik, Replikation) und Kommentaren (PosePlayer, Poses) auf „Gelenk (Motor6D oder
  AnimationConstraint)“ angepasst. T-124 um Nachmess-Hinweis ergänzt.
- **Achsen/Bezugsrahmen (nicht geprüft, Unsicherheit für den Playtest):** Nach Doku wirkt `AnimationConstraint.Transform`
  wie `Motor6D.Transform` relativ zu den Gelenk-Rahmen (`Part0 * Attachment0.CFrame * Transform * Attachment1.CFrame^-1`,
  bei Motor6D C0/C1). Das Joint-Upgrade übernimmt C0/C1 als Attachment-CFrames, daher sollten die Vorzeichen der
  Testposen (Schulter z, Hüfte x, Taille x) gleich bleiben. Das ist eine Annahme aus der Doku, **ohne Studio nicht
  verifiziert**. Playtest: TestA/TestB/TestSmear ansehen; bei falschen Vorzeichen/Achsen die Kommentar-Achsenliste und
  die Daten in `Poses.luau` anpassen.
- **Offene Physik-Frage (Playtest):** `AnimationConstraint` ist (anders als Motor6D) ein Constraint mit `MaxForce`/
  `MaxTorque`/`IsKinematic`. Folgt ein Glied dem `Transform` nur kraftbegrenzt oder verzögert, wäre die Pose weicher
  als erwartet. Im Playtest prüfen: sitzt die Pose innerhalb eines Frames?
- Hauptschalter `PosesEnabled` bleibt `false`. Kein Studio-MCP, nur statisch geprüft (`rojo build`).

## Notizen für Planner
- **Ownership:** `src/client/Animation/` (und später `src/client/Vfx/`) fehlt noch in der Ownership-Liste in CLAUDE.md (macht ein Mensch).
- **shared-Änderungen für den PR-Text:** neu `AnimationConfig.luau`, `Poses.luau`; geändert `InputConfig.luau` (3 Debug-Tasten: Numpad `.`, `+`, `-`).
- **Zwischentakt bei TestA:** Neutral → TestA hat 90° Unterschied, liegt also über `BigChangeAngle` 60. Das Kriterium „Neutral → TestA ohne Zwischentakt“ gilt nur, wenn TestA unter dem Schwellwert liegt; entweder Schwelle beim Test anheben (Schritt 6) oder Kriterium im Task auf „Unterschied < BigChangeAngle“ mit passender Testpose anpassen.
- **Kein Analyzer:** `luau-analyze`/`selene` nicht installiert, `--!strict`-Typfehler wurden nicht maschinell geprüft; beim ersten Studio-Lauf auf Script-Analysis-Warnungen achten.
- **Achsenvorzeichen** der Testposen (Schulter z, Hüfte x, Taille x) sind aus der R15-Gelenkgeometrie berechnet, nicht gesehen (Prüfschritt 3).
- T-108 muss `PosePlayer` für fremde Charaktere nutzen können: `PosePlayer.new(character)` ist dafür bereits unabhängig vom lokalen Spieler.
- **Verbindlich (Planner, nach Review Runde 2 / W5):** Vor T-110 und T-111 kommt **T-124 „Physik-Körper unabhängig von
  Posen“** (`docs/tasks/T-124-physik-koerper-unabhaengig.md`). T-110 (Vorneigung 35°/70°, Seitenneigung 35°) und T-111
  (`Dive` 40°) sind mit den Rumpf-Limits aus T-107 (`Root` 15°) nicht erfüllbar und haben T-124 jetzt als Abhängigkeit.
  Die Limits nur anzuheben ist für die gewünschte flache Superhelden-Flughaltung (Rumpf ~90° nach vorn) **keine
  Option**, weil Torso und Kopf dann weit aus dem HumanoidRootPart ragen und Kollision/Schwerpunkt verändern. Die
  Limits in `AnimationConfig.TorsoJointMaxAngle` sind eine Übergangslösung für T-107 und werden in T-124 aufgehoben.
  GDD-Satz „Wurzelgelenk … ändert die Physik nicht“ ist korrigiert.
- **Bekannte Kleinigkeiten (kein Code-Änderungsbedarf in T-107):**
  - K6: `clampRotation` begrenzt nur die Drehung; ein `pos`-Versatz an `Root`/`Waist`/`Neck` (Pose oder Ebene) ist
    unbegrenzt und würde Torso/Kopf verschieben. Bis T-124: keine Posen/Ebenen mit `pos` an Rumpf-Gelenken anlegen.
    Mit T-124 (Rumpf kollidiert nicht mehr mit der Welt) entfällt das Problem weitgehend.
  - K7: `PoseClock.luau` nutzt `listener: any`; `(number) -> ()` würde für Takt- und Frame-Hörer reichen. Optional, bei
    nächster Berührung der Datei mitnehmen.

## Review
### Review Runde 1 (2026-12-17)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff origin/plan/animation-vfx...HEAD`, alle 9 Dateien, gegen Task, GDD „Movement-Animation & VFX“ und
CLAUDE.md. **Nur statisch** (kein Studio-MCP verfügbar); `rojo build` fehlerfrei, kein Luau-Analyzer installiert.
Kein Remote, kein Servercode: Sicherheit nicht betroffen. Keine Original-Namen oder -Inhalte (IP ok). Scope ok
(Auto-Wechsel und Zähler sind Testhilfen für Kriterien; dass `FlightDebugOverlay.luau` über `AddExtraProvider` statt
mit zwei Zeilen angebunden wird, ist eine sinnvolle Abweichung).

#### Akzeptanzkriterien
- Standardanimation aus: **nicht prüfbar** (kein Playtest). Code plausibel: `Animate` wird lokal zerstört, laufende
  Tracks gestoppt, `AnimationPlayed` stoppt jeden neuen Track; pro Respawn neu, nur am eigenen Charakter.
- Debug-Taste Neutral → TestA → TestB → TestSmear → Neutral, ≤ 1 Takt: **nicht prüfbar**; Code plausibel
  (SetPose wirkt im nächsten Takt). Achtung: bei `InbetweenCount = 1` dauern grosse Wechsel 2 Takte (gewollt).
- Pose-Updates/s 12 ±1 / 6 ±1: **nicht prüfbar**; Akkumulator-Logik korrekt (Rest wird übertragen, Hitch verwirft).
- Transform zwischen Takten konstant: **nicht prüfbar, Testhilfe untauglich** (siehe Mangel W2).
- HRP flüssig, nur Gliedmassen springen: **nicht prüfbar**; Code schreibt nur `Transform` am Gelenk (Motor6D oder AnimationConstraint), `Root` bleibt Identität.
- Zwischentakt Neutral → TestB ja / Neutral → TestA nein: **nicht erfüllbar wie formuliert** – siehe W1.
- Flugwerte unverändert, keine Kollisionsänderung: **nicht prüfbar**; Tempo sehr wahrscheinlich unverändert,
  Kollision wird bei Waist/Root-Posen aber verändert (siehe W3).
- Reset im One-Shot: **nicht prüfbar**; Code korrekt (Reset leert One-Shot/Pending, schreibt sofort Neutral).
- 10× Respawn ohne Wachstum: **nicht prüfbar**; Code korrekt (1 Rig-Verbindung, 2 Takt-Hörer pro Player, Generationszähler).
- Console ohne Errors/Warnings: **nicht prüfbar**.

#### Antworten auf die Prüffragen
- **Transform-Zeitpunkt:** `PreSimulation` läuft nach dem Animations-Schritt und vor der Physik – richtig, und es wird
  jeden Frame geschrieben. Da keine Tracks laufen, überschreibt der Animator ohnehin nichts.
- **Animate aus nach Respawn:** ja, `CharacterAdded` → `setupCharacter` pro Charakter. Fremd-Charaktere werden nicht
  angefasst (nur `LocalPlayer`). Nebenwirkung: andere Clients sehen den eigenen Charakter bis T-108 starr in der
  Grundstellung (gestoppte Tracks replizieren, `Transform` nicht) – erwartet, aber in Multiplayer-Tests sichtbar.
- **Movement/Humanoid/Gamepad/Touch:** keine Berührung von Humanoid-Zuständen, `PlatformStand`, Constraints oder
  Eingaben; Debug-Tasten nur Tastatur und nur in Studio.
- **Leaks:** keine gefunden. `PoseClock` hält genau eine `PreSimulation`-Verbindung (trennt bei 0 Hörern),
  `Destroy()` meldet beide Hörer ab, Rig-Verbindung wird bei `CharacterRemoving`/`CharacterAdded` getrennt.
- **Achsen-Vorzeichen:** nachgerechnet, plausibel für Standard-R15 (C0/C1 ohne Drehung): Schulter z +90 → rechter
  Arm nach +X (aussen), z −90 → linker Arm nach −X; Hüfte x +50 → Bein nach −Z (vorn); Taille x −30 → Rumpf vor.
  Smear-Versatz +X an der rechten Schulter = nach aussen. Bei Avataren mit gedrehtem C0 nicht garantiert (AV-2).
- **Debug-Tasten:** Numpad `.`, `+`, `-` kollidieren mit nichts (Numpad 0–9 sind T-002/T-004/T-106; sonst keine
  Keypad-Belegung im Repo).

#### Mängel
**wichtig**
- W1 `src/shared/Data/Poses.luau:41-51` + Task-Kriterium „Zwischentakt“ + Prüfanleitung Schritt 6 – Kriterium ist
  mit den Daten **vertauscht**: Neutral → TestA = 90° (> 60, **mit** Zwischentakt), Neutral → TestB = max. 50°
  (LeftHip, < 60, **ohne** Zwischentakt). Die Prüfanleitung Schritt 6 behauptet für TestB „genau ein Zwischenbild“ –
  falsch. Vorschlag: Kriterium im Task korrigieren auf „Mit `InbetweenCount = 1`: Neutral → TestA (90°) zeigt genau
  einen Zwischentakt; Neutral → TestB (max. 50° < `BigChangeAngle`) keinen.“ Posen nicht ändern (TestA/TestB bleiben
  wie im Task beschrieben), Prüfanleitung Schritt 6 entsprechend umschreiben, den `BigChangeAngle = 100`-Umweg streichen.
- W2 `src/client/Animation/PosePlayer.luau:209-223` – Zähler „Frames mit neuem Transform/s“ vergleicht den eigenen
  gehaltenen Wert mit dem zuletzt **selbst** geschriebenen; er kann nie anschlagen, wenn ein anderer (Animator,
  anderes Skript) `Transform` zwischen den Takten verändert. Damit prüft er das Kriterium nicht. Vorschlag: zu Beginn
  von `_write` pro Gelenk `joint.Transform` **lesen** und mit `_lastWritten` vergleichen (fremde Änderung) und
  zusätzlich zählen, wenn `_held` sich ändert; im Overlay beide Werte zeigen (fremde Änderungen/s soll 0 sein).
- W3 `src/client/Animation/PosePlayer.luau:8` (Kommentar „keine Physik, kein Tempo, keine Kollision“) – sachlich
  falsch: `Transform` an `Waist`/`Root` verschiebt `UpperTorso`, `LowerTorso`, `Head`, die bei R15 kollidieren
  und Masse haben; Schwerpunkt und Kollisionsform der Baugruppe ändern sich (bei TestB 30° Taille spürbar, bei
  späteren 90°-Sturzflug-Posen am Wurzelgelenk deutlich: Kopf/Torso ragen dann aus der HRP-Kapsel, `LinearVelocity`
  greift ausserhalb des Schwerpunkts an, `AlignOrientation` muss Drehmoment ausgleichen). Widerspricht GDD-Ziel 4
  und GDD-Technik („Wurzelgelenk … ändert die Physik nicht“). Vorschlag: Kommentar korrigieren und als Planner-Notiz
  festhalten; für T-110/T-111 entscheiden, ob Rumpf-Gelenke beim Posen `Massless` + `CanCollide`/`CanQuery`
  per Kollisionsgruppe neutralisiert werden (nur HRP kollidiert) oder Rumpf-Winkel begrenzt werden. Für T-107
  reicht: Kommentar + Notiz + im Playtest Stichprobe Flug mit TestB (W 60 ±2, kein Wackeln).
- W4 `src/client/Animation/PosePlayer.luau:178-192` – Rückkehr aus One-Shot bekommt entgegen Doku/GDD („danach
  sofort die Zielpose“) einen Zwischentakt: Im End-Takt ist die lokale `oneShot` noch gesetzt, darum bleibt
  `hardCut = false`; erst einen Takt später wird `_oneShotEnded` ausgewertet. Mit `InbetweenCount = 1` folgt auf
  TestSmear also ein Halb-Bild. Vorschlag: im Zweig `oneShot.ticksLeft <= 0` direkt `hardCut = true` setzen und
  `_oneShotEnded` ganz entfernen.

**klein**
- K1 `src/client/Animation/init.luau:41,53,54,59,70` – Timeouts `10`/`3` sind Magic Numbers → `AnimationConfig`
  (z. B. `RigWaitTimeout`, `AnimateWaitTimeout`). `PosePlayer.luau:117` `0.5` (halbe Strecke) als benannte Konstante.
- K2 `src/client/Animation/AnimationDebug.luau:35,121` ↔ `init.luau:105` – gegenseitiges `require` (in Funktionen,
  läuft zur Laufzeit), erzeugt in Script Analysis wahrscheinlich „Cyclic module dependency“. Vorschlag: `Start()`
  übergibt `GetLocalPlayer`/`GetRigConnectionCount` als Funktionen an `AnimationDebug.Start(...)`.
- K3 `src/client/Animation/PosePlayer.luau:248-260` – `Reset()` setzt die Grundpose auf `Neutral` und löscht alle
  Ebenen. Für T-108 ff. dokumentieren, dass Zustands-/Neigungslogik Pose und Ebenen danach neu setzen muss
  (oder `Reset()` behält `_pose` und leert nur One-Shot/Pending/Ebenen – Entscheidung im Task notieren).
- K4 `src/client/Animation/PoseClock.luau:30,34` – Reihenfolge der Hörer beim Iterieren eines Tabellen-Schlüssels
  ist nicht garantiert (Auto-Wechsel vor/nach PosePlayer-Takt wechselt nach Respawn). Für T-107 unkritisch; für
  T-109 ff. (Zustand setzt Pose im selben Takt) eine feste Reihenfolge (Array) oder Prioritäten vorsehen.
- K5 Task-Datei, „Notizen für Planner“ – AV-8 (Ownership `src/client/Animation/`) weiterhin offen; im PR-Text die
  shared-Änderungen (`AnimationConfig`, `Poses`, `InputConfig`) nennen.

**Für die Freigabe zusätzlich nötig:** ein Playtest durch einen Menschen nach der (korrigierten) Prüfanleitung; ohne
ihn ist kein Kriterium belegt.

### Review Runde 2 (2026-12-17)
Urteil: **ÄNDERUNGEN NÖTIG** (Code ok; zwei Dokumentations-Mängel zur Physik-Entscheidung, Playtest weiterhin offen)

Geprüft: `git diff e455d18..HEAD` (Runde-2-Änderungen) und `git diff origin/plan/animation-vfx...HEAD` (9 Dateien) auf
neue Fehler. **Nur statisch** (kein Studio-MCP); `rojo build` fehlerfrei, kein Analyzer. Kein Remote, kein Servercode,
keine deprecated APIs (`task.spawn`), keine Original-Namen. Scope unverändert ok.

#### Runde-1-Mängel
- **W1 behoben:** Kriterium und Schritt 6 stimmen mit den Daten (TestA 90° mit, TestB 50° ohne Zwischentakt), Umweg gestrichen.
- **W2 behoben:** `_write` liest `joint.Transform` vor dem Schreiben gegen `_lastWritten`; Overlay zeigt „Fremde
  Transform-Änderungen/s“. Logik korrekt (erster Frame ohne `last` zählt nicht, `Reset()` hält `_lastWritten` aktuell).
- **W3 per Fallback gelöst, Code korrekt, Begründung teilweise falsch** (siehe W5/W6).
  Anwendung der Limits geprüft: `clampRotation` begrenzt den **Gesamtwinkel** (Axis-Angle), nicht pro Achse – für die
  physikalische Auslenkung von Torso/Kopf ist das die richtige Grösse (Neigung + Seitenneigung addieren sich vektoriell).
  Begrenzt wird in `compose()` **nach** dem Aufmultiplizieren der Ebenen, also gilt das Limit für Pose × Ebenen.
  One-Shot (über `compose`), `Reset()` (über `compose`) und Startwert sind erfasst; der Zwischentakt interpoliert
  zwischen zwei bereits begrenzten Werten und bleibt damit innerhalb des Limits (Kugel um Identität mit Radius < 90° ist
  konvex). Position (`pos`) wird nicht begrenzt (siehe K6). TestB (Waist 30°) bleibt unter 35°, löst also keine Warnung aus.
- **W4 behoben:** `hardCut = true` für jeden Takt mit One-Shot inkl. End-Takt; `_oneShotEnded` entfernt. Rückkehr ist harter Schnitt.
- **K1 behoben** (Timeouts, `InbetweenFactor` in `AnimationConfig`). **K2 behoben** (Getter-Übergabe, kein require-Kreis).
  **K3 behoben** (Reset-Verhalten im Task verbindlich). **K5** weiterhin offen (macht ein Mensch / PR-Text).
- **K4 behoben, Snapshot korrekt:** Generalisierte Iteration hält die Tabelle vom Schleifenbeginn fest; `refreshSnapshots()`
  ersetzt nur die Variable. Abmelden im Rückruf → `active = false`, noch nicht iterierte Einträge werden übersprungen;
  Anmelden im Rückruf → neuer Eintrag erst ab dem nächsten Takt (Frame-Hörer schon im selben Frame, weil `frameSnapshot`
  nach der Takt-Schleife gelesen wird – unkritisch, schreibt die Startpose). Wiederanmelden derselben Funktion erzeugt
  einen neuen Eintrag. `release()` beim letzten Abmelden trennt die Verbindung mitten im `step` – harmlos.
  Reset-Testhilfe (Priorität `Default` 0) läuft vor dem PosePlayer-Takt (100): `Reset()` und Neutral im selben Takt, korrekt.

#### Akzeptanzkriterien
Alle **nicht prüfbar** (kein Playtest). Code-Pfade für jedes Kriterium plausibel (siehe Runde 1 und oben).
Hinweis für den Playtest zu „Fremde Transform-Änderungen/s = 0“: Falls der Wert ≈ Framerate ist, obwohl die Gliedmassen
sichtbar ruhig stehen, setzt vermutlich der Animator `Transform` jeden Frame zurück (vor PreSimulation, ohne sichtbare
Folge); dann ist das Kriterium visuell erfüllt und der Zähler nur bedingt aussagekräftig – im Task notieren.

#### Mängel
**wichtig**
- W5 Task-Datei „Runde 2 / W3“ + „Notizen für Planner“ – **Folge-Konflikt nicht klar festgehalten.** Die Limits
  (`Root` 15°) machen geplante, bereits freigegebene Kriterien unerfüllbar: T-110 verlangt Wurzel-Vorneigung 35°/70° und
  Seitenneigung bis 35° (`docs/tasks/T-110-posen-flug.md:44-49,62-63`), T-111 `Dive` 40 ±5° zur Waagrechten. Die
  gewünschte flache Superhelden-Flughaltung (~80–90° am Wurzelgelenk) geht mit dem Fallback gar nicht. Der Task sagt
  nur „eigener Task … **oder** die Limits bewusst anheben“ und steht im Umsetzungsteil, nicht als Planner-Notiz; T-110/
  T-111 haben keine Abhängigkeit darauf, und GDD „Technik“ (`docs/design/GDD.md:558-559`, „Wurzelgelenk – rein optisch,
  ändert die Physik nicht“) ist weiterhin falsch. Folge ohne Korrektur: T-110 wird umgesetzt und begrenzt still auf 15°
  (nur eine einmalige Warnung). Vorschlag: In „Notizen für Planner“ verbindlich eintragen: „Vor T-110/T-111 ist ein
  eigener Task ‚Physik-Körper unabhängig von Posen‘ nötig (Patrick will flache Flughaltung; Limit-Anheben ist dafür
  keine Option). T-110/T-111 bekommen ihn als Abhängigkeit; GDD-Technik-Satz korrigieren.“ Das Anpassen von T-110/T-111
  und GDD macht der Planner.
- W6 Task-Datei „Runde 2 / W3“, Punkt (1) – **Begründung sachlich falsch:** `GroundMovement` setzt
  `MaxForce = AssemblyMass × Walk.MaxForce` (`src/client/Movement/GroundMovement.luau:117,224,329`), also Kraft **pro Masse**
  – die Beschleunigung bleibt bei kleinerer `AssemblyMass` gleich. `ApplyImpulse` (`FlightController.luau:830`,
  `GroundMovement.luau:378`) setzt Geschwindigkeiten direkt, nicht massenabhängig; Knockback gibt es im Code noch nicht.
  `Massless` würde die T-002/T-104-Werte also voraussichtlich **nicht** verändern. Die tragfähigen Gründe sind (2)
  Kollisionsgruppe muss serverseitig registriert und für Accessories gesetzt werden und (3) nur die HRP-Kapsel trägt dann
  Boden/Wand/Gegner-Kollision – plus „ohne Studio nicht verifizierbar“. Vorschlag: Punkt (1) korrigieren, damit der
  Folge-Task nicht von einer unnötigen Neu-Messung ausgeht (Stichprobe W 60 ±2 reicht dort). Der Fallback selbst ist für
  T-107 in Ordnung, da keine Testpose die Limits erreicht.

**klein**
- K6 `src/client/Animation/PosePlayer.luau:86-94` – `clampRotation` begrenzt nur die Drehung; ein `pos`-Versatz an
  `Root`/`Waist`/`Neck` (z. B. Smear oder Ebene) verschiebt Torso/Kopf ungebremst. Vorschlag: Kommentar „Versatz an
  Rumpf-Gelenken nicht erlaubt bzw. nicht begrenzt“ in `Poses.luau`/`AnimationConfig` oder Assert in `Poses.luau` (kein
  `pos` an Rumpf-Gelenken).
- K7 `src/client/Animation/PoseClock.luau:15` – `listener: any` umgeht `--!strict`; ok für zwei Signaturen, aber
  Union `((number) -> ())` reicht für beide (Takt-Zähler bzw. dt sind beide `number`). Optional.

**Für die Freigabe nötig:** W5 und W6 (nur Task-Text, kein Code), danach Playtest durch einen Menschen nach der
Prüfanleitung (inkl. Stichprobe Flug mit TestB: W 60 ±2, kein Wackeln).

### Review Runde 3 (2026-12-17)
Urteil: **FREIGEGEBEN** (Doku-Mängel behoben, Code unverändert; Vorbehalt: Playtest durch einen Menschen vor dem Merge)

Geprüft: `git diff 0e427f7..HEAD` (5 Dateien, nur Doku). `git diff 0e427f7..HEAD -- src` ist **leer** – der Code ist
derselbe wie in Runde 2 (dort ohne Code-Mängel ausser K6/K7). Kein Studio-MCP verfügbar, also wieder **nur statisch**.

#### Runde-2-Mängel
- **W5 behoben:** „Notizen für Planner“ hält den Folge-Konflikt verbindlich fest (T-110 35°/70°/35°, T-111 `Dive` 40°
  mit `Root` 15° nicht erfüllbar; Limits nur anzuheben ist für die flache Flughaltung ausdrücklich keine Option).
  T-110 und T-111 haben T-124 als Abhängigkeit, der neue Task T-124 existiert, der GDD-Satz in „Technik“ ist korrigiert
  (Rumpf-Gelenke bewegen kollidierende, massebehaftete Teile; Übergangslösung bis T-124 genannt), Task-Liste im GDD auf
  T-107–T-124 erweitert.
- **W6 behoben:** Punkt (1) ist korrigiert und stimmt mit dem Code (`GroundMovement.luau:117,224,329` Kraft pro Masse,
  `ApplyImpulse` setzt Geschwindigkeit). Ergänzend geprüft: Im Flug nutzen `LinearVelocity`/`AlignOrientation` feste,
  „nie begrenzende“ Grenzen (`FlightConfig.Physics.LinearMaxForce` 1e6, `AlignMaxTorque` 1e5) – auch dort ändert eine
  kleinere `AssemblyMass` die Beschleunigung nicht. Stichprobe statt Neu-Messung ist also richtig.
- **K6/K7** stehen als Notiz unter „Bekannte Kleinigkeiten“, mit klarer Regel für K6 bis T-124 (kein `pos` an
  Rumpf-Gelenken). Ausreichend.

#### Akzeptanzkriterien
Unverändert **nicht prüfbar** durch den Reviewer (kein Studio-MCP); Code-Pfade plausibel (Runde 1/2). Die Freigabe gilt
für Code und Doku. **Vor dem Merge** muss ein Mensch die Prüfanleitung abarbeiten (inkl. Stichprobe Flug mit TestB:
W 60 ±2, kein Wackeln; Hinweis zum Zähler „Fremde Transform-Änderungen/s“ aus Runde 2) und das Ergebnis im PR-Text nennen.

#### Mängel
Keine neuen. T-124 ist technisch tragfähig; Hinweise für die Umsetzung stehen in
`docs/tasks/T-124-physik-koerper-unabhaengig.md` unter „Review“ (kein Blocker für T-107).

### Review Nachbesserung #70 (2026-12-19)
Urteil: **FREIGEGEBEN** (alle drei Muss-Punkte aus Fabians Cross-Review behoben; Vorbehalt wie Runde 3: Playtest mit
`PosesEnabled = true` durch einen Menschen vor dem Merge, Ergebnis in den PR-Text)

Geprüft: `git diff a02ec4b..HEAD` (bd567b7 Hauptschalter, bb5144c, aa06895), 7 Dateien, gegen Fabians Review auf PR #70
und CLAUDE.md. **Nur statisch** (kein Studio-MCP, kein Webzugriff auf die AnimationConstraint-Doku, kein Luau-Analyzer);
`rojo build` fehlerfrei. Kein Remote, kein Servercode, keine Original-Inhalte, Scope ok (Hauptschalter hat der
Orchestrator verlangt, Fabian hat ihn als in Ordnung bewertet).

#### Muss-Punkte aus #70
- **1. Gelenktyp:** behoben. `type Joint = Motor6D | AnimationConstraint` (`PosePlayer.luau:29`), `_joints` und die
  lokale Tabelle in `new` nutzen ihn. `_write` greift nur auf `Transform` zu, das beide Klassen haben – die Union ist
  dafür ausreichend. Die Zuweisung `joints[name] = descendant` setzt voraus, dass Luau die Refinement-Kombination
  `IsA("Motor6D") or IsA("AnimationConstraint")` zur Union verengt; das sollte der Analyzer können, ist aber nicht
  maschinell geprüft (beim ersten Studio-Lauf Script Analysis ansehen).
- **Suche (Nachkommen, erstes je Name):** Treffer nur bei Klasse Motor6D/AnimationConstraint **und** Name aus
  `Poses.JointNames`. `…BallSocket` (BallSocketConstraint, anderer Name) wird nicht erwischt. Standard-Accessories hängen
  per `AccessoryWeld`/RigidConstraint, Tools per `RightGrip` (Weld) – beides falsche Klasse und falscher Name. Ein
  Fehlgriff bräuchte ein Accessory/Tool mit eigenem Motor6D/AnimationConstraint namens z. B. `RightShoulder`; das ist
  bei Standard-Inhalten nicht der Fall, aber bei UGC/eigenen Tools nicht ausgeschlossen (siehe K8). Beim Spawn ist
  normalerweise kein Tool ausgerüstet.
- **2. Reihenfolge:** behoben. `PosePlayer.new` vor dem Entfernen von `Animate`; bei `nil` Rückkehr ohne `Animate`,
  Tracks oder `AnimationPlayed`-Verbindung anzufassen → Standardanimation bleibt, keine starre Figur. Generations-Prüfung
  direkt nach `new` (dort ohne Yield eigentlich unnötig, schadet nicht) und nach dem `Animate`-Warten; wird dazwischen
  respawnt, räumt `destroyCurrent` den neuen PosePlayer ab, weil `current` schon gesetzt ist. Überlappung Animator/PosePlayer
  für wenige Frames ist dokumentiert (Zähler „Fremde Transform-Änderungen/s“ kurz > 0).
- **3. Texte:** behoben in Task, GDD (Technik, Replikation), `PosePlayer.luau`, `Poses.luau`. T-124 hat den
  Nachmess-Abschnitt (Massless, Schwerpunkt, Kollision, BallSocket `Enabled`, `IsKinematic`/`MaxForce`) – deckt Fabians
  „Bitte prüfen“ ab.

#### Akzeptanzkriterien
Weiter **nicht prüfbar** durch den Reviewer (kein Playtest). Fabians Hinweis gilt: Der Gelenk-Fehler wäre im ersten
Playtest mit `PosesEnabled = true` sofort aufgefallen; vor dem Merge also die Prüfanleitung mit Schalter lokal `true`
abarbeiten. Zusätzlich im Playtest ansehen (stehen bereits als offene Punkte unter „Nachbesserung“): Achsen-Vorzeichen
mit AnimationConstraint-Rahmen, ob Glieder der Pose ohne Verzögerung folgen (`IsKinematic`/`MaxTorque`).

#### Mängel
**kritisch / wichtig:** keine.

**klein** (kein Blocker)
- K8 `src/client/Animation/PosePlayer.luau:143-150` – „Erstes je Name“ über alle Nachkommen hängt von der
  Kindreihenfolge ab und nimmt auch deaktivierte Gelenke. Robuster: nur Gelenke, deren `Parent` ein direkter Körperteil
  des Charakters ist (`descendant.Parent and descendant.Parent.Parent == character`), und `Enabled == true`. Mitnehmen,
  wenn T-108 die Datei ohnehin anfasst (fremde Charaktere mit beliebigen Accessories).
- K9 `src/client/Animation/PosePlayer.luau:_write` – Wird ein gefundenes Gelenk nach `new` ersetzt (z. B. falls das
  Joint-Upgrade erst nach dem Spawn Motor6D→AnimationConstraint tauscht), schreibt der Player ins Leere und `Animate` ist
  schon weg → starre Figur ohne Fallback. Im Playtest prüfen (Explorer: sind die Gelenke beim Spawn schon
  AnimationConstraints?); falls ja, kein Handlungsbedarf.
- K10 `src/client/Animation/init.luau:83-94` – nach `WaitForChild("Animator", …)` fehlt eine Generations-Prüfung;
  bei Respawn während dieses Wartens landet eine Verbindung zum alten Animator in `rigConnections` des neuen
  Charakters (wird beim nächsten Respawn getrennt, kein dauerhaftes Leck). Vorbestehend, Animator ist praktisch immer
  sofort da. Optional `if generation ~= myGeneration then return end` vor dem Verbinden.
- K11 `docs/tasks/T-107-pose-grundgeruest.md:57,136,212` – die Textersetzung hat auch die Umsetzungs-Liste und den
  historischen Review-Text von Runde 1 (Zeile 212) geändert; Zeile 57 liest sich doppelt („`Transform` am Gelenk (…)
  der Gelenke“). Kosmetik.
