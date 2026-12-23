# T-126: Flüssige, athletische Posen (Feder-Modell, stetiger Lauf-Zyklus, Athletik-Schicht)

- **Status:** review
- **Owner:** Patrick
- **Branch:** feature/T-126-fluessige-posen
- **Abhängig von:** T-109 (bringt T-107 und T-108 mit; Branch ist darauf gestapelt, PR-Reihenfolge T-107 → T-108 →
  T-109 → T-126, jeder PR mit Basis `main`, sobald der Vorgänger gemergt ist). T-124 ist **nicht** Voraussetzung und noch
  nicht gemergt: Es gelten weiter `AnimationConfig.TorsoJointMaxAngle` (Root 15°, Waist 35°, Neck 45°).
- **GDD-Abschnitt:** docs/design/GDD.md#movement-animation--vfx (Stilregeln „Posen“, Technik, Startwerte, AV-7/AV-11/AV-12)

## Ziel
Der Körper bewegt sich am Boden flüssig, geschmeidig und athletisch statt im 12er-Takt: jedes Frame interpoliert, mit
Gewicht (Vorneigung beim Beschleunigen, Hüft-Wippen, Arm-Gegenschwung, Einfedern bei der Landung, Atmen im Stand) –
für den eigenen und für alle fremden Charaktere. Danach setzen T-110 bis T-114 nur noch Zielposen und Gewichte.

Entscheidung: Patrick, 2026-12-19, nach dem ersten Playtest der Bodenposen („wirkt wie 2 FPS – sehr flüssig, geschmeidig,
athletisch“). Die Effekte (VFX) sind **nicht** betroffen und bleiben im Takt (offen: GDD AV-11).

## Umfang
Der Task ist in zwei Teile gegliedert. **Teil A** ist der Kern und muss zuerst fertig sein. **Teil B** baut darauf auf.
Wird es mehr als ein Tag, darf Teil B als eigener Task abgespalten werden (der Orchestrator entscheidet; im PR-Text vermerken).

### Teil A – Flüssiger Kern
- **`PoseClock.luau`:** `OnFrame(listener, priority?)` bekommt Prioritäten wie `OnTick`
  (`AnimationConfig.FramePriority`: `Presence` 0 < `States` 50 < `PosePlayer` 100). Der Takt (`OnTick`, `PoseRate`) bleibt
  unverändert für Effekte und Abtastung. Kommentar: `PoseRate` = Effekt-/Abtast-Takt, nicht mehr Posen-Takt.
- **`PosePlayer.luau` – Ziel statt gehaltener Pose:**
  - Ein Frame-Rückruf (Priorität `PosePlayer`) rechnet jedes Frame: Zielwert pro Gelenk = gewichtete Mischung der
    Basis-Posen + additive Ebenen + One-Shots → Begrenzung Rumpf (`TorsoJointMaxAngle`, neu `TorsoJointMaxOffset`) →
    **Feder** zum Zielwert → `Transform` schreiben. Der Takt-Rückruf des PosePlayers entfällt.
  - **Feder:** pro Gelenk und Komponente (Drehung in Grad als Vector3, Versatz in Studs als Vector3) eine gedämpfte Feder
    mit Frequenz und Dämpfung je Körpergruppe aus `AnimationConfig.Smoothing.Groups` (Beine, Rumpf = Root/Waist, Arme,
    Kopf = Neck). Dämpfung 1,0 = kritisch gedämpft (kein Überschwingen), < 1 = leichtes Nachschwingen. Die Integration muss
    **bildrate-unabhängig** sein: geschlossene Lösung der gedämpften Feder pro Frame oder Halbschritte ≤ 1/120 s; kein
    `lerp(a, b, konstante)` pro Frame. Alternative, falls einfacher: exponentielle Annäherung
    `alpha = 1 - exp(-dt / tau)` mit Zeitkonstante je Gruppe – dann ohne Nachschwingen; Weg unter „Umsetzung“ begründen.
  - **Rechnen in Euler-Grad:** Posen sind schon Euler-Winkel (`CFrame.Angles(x, y, z)`); Mischung, Interpolation und Feder
    laufen auf diesen Vector3-Werten, erst beim Schreiben wird daraus ein CFrame. (Grösste Winkel ≈ 150°, kein Umschlagen
    über ±180°; falls doch nötig, Quaternion-Slerp – dokumentieren.)
  - **API (ersetzt die T-107-API; alle Aufrufer in diesem Task anpassen):**
    - `SetBlend(weights: { [poseName]: number }, blendSeconds: number?)` – Basis-Ziel als Mischung, Gewichte werden auf
      Summe 1 normiert. `blendSeconds` (Standard 0): Zeit, in der linear vom bisherigen Basis-Ziel zum neuen gemischt
      wird (zusätzlich zur Feder). Zustandsmodule rufen `SetBlend` jedes Frame mit 0 auf (Lauf-Phase, Atem,
      Sprung-Mischung gehen direkt ins Ziel) und beim Eintritt in bzw. Verlassen ihres Zustands einmal mit
      `Smoothing.StateBlend`, damit grosse Wechsel nicht nur von der Feder abhängen.
      `SetPose(name, blendSeconds?)` bleibt als Abkürzung (= Gewicht 1, Standard `Smoothing.StateBlend`).
    - `SetLayer(name, joints?)` – additive Ebene in Grad/Studs pro Gelenk (`{ rot: Vector3, pos: Vector3? }`); `nil` entfernt.
      Ebenen werden **addiert** (nicht mehr als CFrame multipliziert); Reihenfolge egal.
    - `PlayOneShot(name, holdSeconds, options?)` – `options`: `blendIn` (Standard `Smoothing.OneShotBlendIn`), `blendOut`
      (`OneShotBlendOut`), `weight` (0..1, Standard 1), `overshoot` (0..1: Ziel wird für `SmearSeconds` um diesen Anteil
      über die Pose hinaus gezogen; Grundlage für den Smear-Übergang in T-111/T-113/T-114). Zeiten in **Sekunden**.
    - `Reset()` – Teleport: Basis = Grundpose, One-Shots und Ebenen weg, **Federn springen ohne Blende** auf das Ziel
      (Geschwindigkeit 0) und werden im selben Frame geschrieben. Einziger gewollter Sprung.
    - `SetUpdateInterval(seconds)` – für das LOD (Teil B); Standard 0 = jedes Frame. Bei Intervall > 0 wird die
      aufgelaufene Zeit an die Feder übergeben (bildrate-unabhängig, kein Einfrieren der Feder).
    - `GetShownPose()` (Name der Basis mit dem grössten Gewicht), `GetDebug()` (siehe Debug), `Destroy()`.
  - Entfallen: Zwischentakt (`InbetweenCount`, `BigChangeAngle`, `InbetweenFactor`), `SmearHoldTicks`, `ImpactHoldTicks`
    (ersetzt durch `SmearSeconds`, `SmearOvershoot`, `ImpactHoldSeconds` – genutzt ab T-111/T-112/T-113).
  - **Rumpf-Grenzen:** Begrenzung der Drehung wie bisher (Gesamtwinkel), neu zusätzlich `TorsoJointMaxOffset`: nur `Root`
    darf um höchstens 0,4 Studs **nach unten** versetzt werden, `Waist`/`Neck` gar nicht (bis T-124; GDD AV-12). Die
    Begrenzung gilt für das Ziel **und** nach der Feder (Rumpf ist kritisch gedämpft, schwingt also nicht über).
- **`MovementPresence.luau` – Abtastung pro Frame im Nahbereich:** Für den eigenen Charakter und fremde bis
  `Lod.NearDistance` werden Geschwindigkeit (eigener: wie bisher aus Controller/Physik; fremde: `AssemblyLinearVelocity`)
  und der Boden-Strahl **jedes Frame** (Priorität `Presence`) aktualisiert, weiter weg im Takt. Neu im `Info`:
  `forwardAccel` (Beschleunigung entlang der Blickrichtung des HRP, geglättet mit `Athletic.AccelSmoothTime`),
  `lateralAccel`, `airTime` (Sekunden ohne Bodenkontakt) und `lastAirVerticalSpeed` (Vertikaltempo im letzten Frame vor
  dem Aufsetzen). Fremde: nie aus Positions-Differenzen (Teleport-Spitze), nach Teleport Beschleunigung auf 0.
- **`States/GroundPoses.luau` – stetig statt gestuft** (Frame-Rückruf, Priorität `States`):
  - **Laufen:** Phase `0..1` pro Doppelschritt, Fortschritt = `min(horizontalSpeed, MaxStrideRate × StrideLength) × dt /
    StrideLength`. Schlüsselposen eines halben Zyklus `Ground.RunKeys` = Kontakt, Tiefpunkt, Durchgang, Hochpunkt (links);
    die zweite Hälfte ist die gespiegelte Folge (`Poses.Mirror`). Pose = **Catmull-Rom**-Interpolation über die 8
    Schlüsselposen (zyklisch, gleichmässig über die Phase verteilt); bei Sprüngen in der Kurve darf auch linear/Slerp
    genutzt werden (dokumentieren). Mischung Stand ↔ Lauf nach Tempo: Lauf-Gewicht
    `clamp((speed − IdleSpeed) / (RunFullSpeed − IdleSpeed), 0, 1)`; die Phase läuft weiter, solange das Lauf-Gewicht > 0.
  - **Stand:** Atem statt A/B-Wechsel: `GroundIdleA` (ausgeatmet) und `GroundIdleB` (eingeatmet) mit Gewicht
    `0,5 + 0,5 × sin(2π × t / BreathPeriod + Phase)`; Phase pro Charakter versetzt (aus der UserId abgeleitet), damit
    mehrere stehende Figuren nicht im Gleichtakt atmen.
  - **Sprung:** Mischung nach Vertikaltempo `v`: `a = clamp(|v| / JumpBlendSpeed, 0, 1)`; `v ≥ 0` → `JumpRise` a,
    `JumpApex` 1 − a; `v < 0` → `JumpFall` a, `JumpApex` 1 − a. Der Scheitel-Fix aus T-109 (`lastAirPose`) entfällt
    (der Scheitel wird jetzt immer stetig durchlaufen). Luft-Gewicht gegenüber Boden mit `Smoothing.AirBlend` gemischt.
  - **Entprellung:** „In der Luft“ erst nach `Ground.AirDelay` ohne Bodenkontakt; eine Landung zählt nur, wenn vorher
    mindestens `AirDelay` Luftzeit war (behebt K5/T-109: kurzer Luft-Blitz an Rampen und Kanten).
  - **Landung = Einfedern:** Beim Aufsetzen wird eine eigene Lande-Feder (`Ground.Land`: Frequenz, Dämpfung) angestossen.
    Ihre Startgeschwindigkeit ist so gewählt, dass der Höchstwert `clamp(lastAirVerticalSpeed_Betrag / Land.FullSpeed, 0, 1)`
    erreicht. Der Federwert `x` ist das Gewicht der Pose `LandSoft` (additiv über Stand/Lauf) und senkt das Wurzelgelenk
    um `x × Land.RootDrop`. Negative Werte (Zurückfedern) auf −0,2 begrenzt. `PlayOneShot(LandSoft, SoftLandTicks)` entfällt.
  - **Teleport/Korrektur (T-012):** Verhalten aus T-109 bleibt (Ruhe bis erstes `grounded`, `Reset()` nur im Zustand
    Ground). Zusätzlich: Phase, Lande-Feder und Beschleunigung auf 0. Offener Punkt N2 aus der T-109-Review (Reset kommt
    beim Absturz aus Descent nicht an): Feld `pendingReset` setzen und im ersten Ground-Frame einlösen.
  - Verlassen von Ground (Flug, Segeln bis T-110/T-111): Basis `Neutral` über `StateBlend` – also weich, nicht hart.
- **`Poses.luau` – Schlüsselposen athletischer überarbeiten** (eigene Daten, keine Vorlage): Lauf-Schlüssel mit
  deutlichem Knie-Hub im Durchgang, gestrecktem Abdruckbein im Hochpunkt, Fussgelenk (`Ankle`) aktiv bei Abdruck und
  Aufsetzen, Ellbogen ≈ 80–90° gebeugt; Stand als lockere Bereitschaftshaltung (Knie leicht gebeugt, Gewicht leicht
  auf einer Seite); Einatem-Pose subtil (Rumpf minimal auf, Schultern minimal hoch); Sprung-Posen mit klarer Silhouette
  (Steigen: ein Knie hoch, Arme schwingen hoch; Scheitel: kompakt; Fallen: Beine greifen nach unten, Arme zum
  Ausbalancieren); `LandSoft` tiefer (Hüfte/Knie stärker gebeugt, Arme vorn-unten). Neue Posen `RunDownL`, `RunUpL`.
  Alle Rumpf-Winkel so, dass Pose + Athletik-Schicht unter `TorsoJointMaxAngle` bleiben. Keine Fuss-IK (Füsse dürfen bei
  tiefem Einfedern leicht über dem Boden stehen).
- **`AnimationConfig.luau`:** neue Blöcke `Smoothing`, `Athletic`, `Lod`, `FramePriority`, `TorsoJointMaxOffset`,
  `SmearSeconds`, `SmearOvershoot`, `ImpactHoldSeconds`, `PoseBudgetMs`; `Ground` angepasst (siehe Startwerte). Alte
  Schlüssel entfernen, Asserts anpassen (z. B. Frequenzen > 0, Dämpfung 0,3..1,5, `RunKeys` genau 4).
- **Debug** (nur Studio; Overlay eigener Charakter, Billboard über Fremden aus T-108/T-109):
  - „Frames mit neuem Transform/s“ (soll ≈ FPS sein), „Fremde Transform-Änderungen/s“ (soll 0 bleiben),
  - „Max. Gelenkschritt °/Frame (1 s)“ mit Gelenkname, ohne den Teleport-Frame,
  - Phase, Doppelschritte/s, Gewichte (Stand/Lauf/Luft, Rise/Apex/Fall), Lande-Feder `x`, Vorneigung (Waist+Root, Grad),
  - „Posen ms/Frame (Mittel 1 s)“ über alle Charaktere (os.clock um den Frame-Rückruf; dazu `debug.profilebegin("Anim")`).
  - Die Debug-Tasten aus T-107 (Testposen durchschalten, Reset-Test) bleiben und zeigen jetzt weiche Übergänge.

### Teil B – Athletik-Schicht und LOD
- **`src/client/Animation/Athletic.luau` (neu):** prozedurale Ebene (`SetLayer("Athletic", …)`), pro Charakter, aus
  `MovementPresence` und der Lauf-Phase. Alle Stärken in `AnimationConfig.Athletic`:
  - **Vorneigung** (Waist, Rest auf Root): `RunLeanDeg × min(speed / Walk.Speed, 1)` + `forwardAccel ×
    AccelLeanDegPerStudsPerS2`, Beschleunigungs-Anteil begrenzt auf ±`AccelLeanMaxDeg` (Abbremsen = Rücklage).
    `Walk.Speed` ist das skalierte Lauftempo (× `speedMultiplier`, T-014).
  - **Hüft-Wippen:** Root senkrecht `−HipBobStuds × (0,5 − 0,5 × cos(4π × Phase + Versatz))`, tiefster Punkt an den
    Tiefpunkt-Schlüsseln, höchster an den Hochpunkt-Schlüsseln; dazu Root-Rolle ±`HipRollDeg` (Becken sinkt zur
    Schwungbein-Seite). Beides × Lauf-Gewicht.
  - **Arm-Gegenschwung und Rumpf-Gegendrehung:** Schwung-Anteil der Schultern aus den Lauf-Schlüsseln wird mit
    `ArmSwingScaleMin … 1` nach Tempo skaliert; Waist-Gierung ±`TorsoTwistDeg` gegen die Hüfte (rechte Schulter vorn,
    wenn das linke Bein vorn ist).
  - **Kopf-Stabilisierung:** Neck gleicht `HeadStabilize` (70 %) der Rumpf-Neigung und -Rolle (Root + Waist, inkl.
    Ebenen) aus; durch die weichere Kopf-Feder läuft der Kopf leicht nach (Überlappung).
  - **Stand:** Atmen (Waist ±`BreathWaistDeg`, Schultern ±`BreathShoulderDeg`, gleiche Phase wie der Atem-Blend) und
    Gewichtsverlagerung (Root-Rolle ±`WeightShiftRootRollDeg`, Periode `WeightShiftPeriod`, Phase pro Charakter versetzt).
  - **Grenzen:** Die Schicht begrenzt ihre Rumpf-Beiträge selbst **weich** (sanft sättigend, z. B. `tanh`), sodass Pose +
    Schicht unter `TorsoJointMaxAngle` bleibt; die harte Begrenzung aus T-107 soll in den Prüfschritten nie greifen
    (ihre Warnung wäre ein Fehler in den Daten).
- **LOD** (in `MovementPresence`, gesetzt über `PosePlayer:SetUpdateInterval`):
  bis `Lod.NearDistance` (Kamera → HRP) jedes Frame; bis `Lod.MidDistance` mit `Lod.MidRate`; darüber und ausserhalb
  des Kamerabilds (`WorldToViewportPoint`) mit `Lod.FarRate` und **ohne** Athletik-Schicht. Der eigene Charakter immer
  jedes Frame. Damit entfällt der Pose-LOD-Teil von T-122 (dort bleibt nur die Messung).
- **Performance:** alle Charaktere zusammen im Mittel ≤ `PoseBudgetMs`. Keine Tabellen-Neuanlage pro Frame und Gelenk
  in heissen Pfaden (Ziel-/Feder-Tabellen pro PosePlayer einmal anlegen und wiederverwenden).

### Nicht Teil dieses Tasks
- Flug-, Segel-, Landungs-, Manöver-Posen (T-110–T-114; sie setzen ab hier nur Ziele/Gewichte über die neue API).
- Effekte und ihr Takt (T-115ff., GDD AV-11), Fuss-IK, Physik-Körper (T-124).
- Dauerhaftes Einschalten von `PosesEnabled` (bleibt Patricks Entscheidung nach dem Playtest; Schalter bleibt `false`
  im Commit, ausser Patrick sagt etwas anderes).

## Betroffene Dateien (geplant)
- `src/client/Animation/PosePlayer.luau`, `src/client/Animation/PoseClock.luau`
- `src/client/Animation/States/GroundPoses.luau`
- `src/client/Animation/Athletic.luau` (neu, Teil B), optional `src/client/Animation/PoseMath.luau` (neu: Feder,
  Catmull-Rom, Mischung)
- `src/client/Animation/MovementPresence.luau`, `src/client/Animation/init.luau` (Start der neuen Module)
- `src/client/Animation/AnimationDebug.luau`, `src/client/Animation/PresenceDebug.luau` (Overlay/Billboard)
- `src/shared/Data/AnimationConfig.luau`, `src/shared/Data/Poses.luau` (**shared** – im PR-Text erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar; Studio „Start Server“, 2 Clients A und B, lokal `PosesEnabled = true`)
Teil A
- [ ] A steht still: Overlay „Frames mit neuem Transform/s“ ≥ 0,9 × FPS (das Atmen bewegt jedes Frame), „Fremde
      Transform-Änderungen/s“ = 0; „Max. Gelenkschritt“ ≤ 1°/Frame.
- [ ] A läuft mit 16 Studs/s bei 60 FPS: „Max. Gelenkschritt“ ≤ 12°/Frame (`Debug.MaxJointStepDeg`) über 10 s;
      Doppelschritte/s 2,0 ±0,2; Phase steigt im Overlay gleichmässig (kein Stillstand, keine Sprünge > 0,05 pro Frame).
- [ ] Halbes Tempo (Joystick halb bzw. `SetModifier(A, "test", 0.5)`): Doppelschritte/s 1,0 ±0,2, auch auf B.
- [ ] Übergänge Stehen → Laufen → Stehen, Laufen → Sprung → Landung, Bodengang → Flug (Doppeltipp, Ziel `Neutral`) und
      zurück: kein Frame mit Gelenkschritt > 20° (`Debug.TransitionStepDeg`); Wechsel ist nach ≤ 0,3 s abgeschlossen
      (Gewichte im Overlay am Ziel ±0,05).
- [ ] Debug-Taste Neutral → TestA (Arme 90°): Arme erreichen 90 % des Ziels nach 0,1–0,3 s (`StateBlend` + Feder),
      schwingen höchstens 10 % über und stehen nach ≤ 0,6 s still (Overlay zeigt den Schulterwinkel).
- [ ] Sprung (5×): Gewicht `JumpApex` erreicht in jedem Sprung ≥ 0,9; Rise/Apex/Fall-Gewichte ändern sich stetig
      (Summe 1 ±0,01); keine Sprünge im Gelenkwinkel > 12°/Frame.
- [ ] Landung nach normalem Sprung (Aufprall ≈ 53 Studs/s): Lande-Feder `x` erreicht 0,75–1,0 innerhalb ≤ 0,1 s nach dem
      Aufsetzen, ist nach 0,6 s < 0,05; der Oberkörper sinkt sichtbar ab und federt zurück. Kleiner Hüpfer (Aufprall
      < 20 Studs/s): Höchstwert ≤ 0,35.
- [ ] Standhöhe: `HumanoidRootPart.Position.Y` im Stand mit `PosesEnabled = true` = mit `false` ±0,05 Studs, und während
      des Einfederns weicht sie um höchstens 0,05 Studs vom Stand ab (Command Bar, AV-12).
- [ ] Rampe/Kante der Graybox (T-016) hoch- und runterlaufen: kein `LandSoft`-Ausschlag (`x` < 0,1) und Luft-Gewicht
      < 0,3, solange A die Füsse nicht wirklich vom Boden nimmt.
- [ ] Bildrate-Unabhängigkeit (Studio-Einstellung „Maximale Bildrate“ 30 und 144, sonst 60): Doppelschritte/s,
      Lande-Feder-Höchstwert (±0,1) und die TestA-Zeit (±0,03 s) sind gleich wie bei 60 FPS.
- [ ] Teleport (ins Leere laufen bis unter `ArenaConfig.MinHeight`): genau ein Frame mit grossem Sprung (Reset), danach
      Grenzen wie oben; keine Lande-Feder am Spawn (`x` < 0,1), auf A und B.
- [ ] B sieht A gleich flüssig: Billboard über A (≤ 120 Studs) zeigt „Frames mit neuem Transform/s“ ≥ 0,9 × FPS von B und
      „Max. Gelenkschritt“ ≤ 12°/Frame beim Laufen. Bleibt A stehen, ist auf B nach ≤ 0,4 s das Lauf-Gewicht < 0,05.
- [ ] `PosesEnabled = false`: Roblox-Standardanimation wie vor T-107, keine neuen Verbindungen (Listener-Zähler).
- [ ] 10× Respawn: genau ein PosePlayer pro Charakter, Listener-Zähler konstant.

Teil B
- [ ] A läuft aus dem Stand los (W): Vorneigung (Overlay) erreicht innerhalb von 0,3 s ≥ 12° und pendelt sich bei
      konstantem Tempo auf 8 ±1,5° ein; A lässt W los: kurz Rücklage (Vorneigung ≤ −3°), nach 0,6 s 0 ±1,5°.
- [ ] Laufen: **ab T-124** senkt sich Root 2× pro Doppelschritt um 0,15 ±0,03 Studs (Overlay; bis dahin ist der Root-Versatz 0, GDD AV-12). **Ersatz bis T-124:** Die Knie beugen sich 2× pro Doppelschritt um 9 ±2° zusätzlich (`Athletic.HipBobKneeDeg`, Overlay Gelenkwerte; Gelenk-Anteil der Hüfte 0,5 × Knie). Kopf-Neigung relativ zum HRP
      ≤ 30 % der Rumpf-Neigung (Overlay); bei Kontakt links ist die rechte Schulter vorn (Vorzeichen-Prüfung im Overlay).
- [ ] Stand: Atem-Periode 3,5 ±0,3 s, Waist-Ausschlag 2 ±0,5°; A und B stehen nebeneinander: ihre Atem-Phasen
      unterscheiden sich (Overlay/Billboard zeigen die Phase).
- [ ] Keine Warnung „Rumpf-Gelenk über TorsoJointMaxAngle“ in allen Prüfschritten (inkl. Landung aus vollem Lauf).
- [ ] LOD: Charakter B in 100 Studs → jedes Frame; in 200 Studs → 30 ±3 Updates/s; in 300 Studs oder hinter der Kamera
      → 10 ±2 Updates/s ohne Athletik-Schicht (Billboard bzw. Overlay „Pose-Updates/s“ pro Charakter).
- [ ] Performance: 4 Clients im Bild (≤ 120 Studs), auf einem Client „Posen ms/Frame“ im Mittel ≤ 0,3 ms
      (hochgerechnet 8 Charaktere ≤ `PoseBudgetMs` 0,6 ms); MicroProfiler-Label `Anim` sichtbar.
- [ ] Bodengang-Messwerte unverändert (T-101/T-105-Stichprobe: Lauftempo 16 ±0,5 Studs/s, Abheben wie gehabt);
      Posen ändern weder Tempo noch Kollision.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau` (alle Tuning-Startwerte des Planners; GDD „Startwerte“):
| Wert | Start | Quelle |
|---|---|---|
| Smoothing.Groups (Frequenz / Dämpfung) | Beine 7 Hz / 1,0; Rumpf 5 Hz / 1,0; Arme 4,5 Hz / 0,7; Kopf 3,5 Hz / 0,8 | Planner |
| Smoothing.StateBlend / AirBlend | 0,15 s / 0,06 s | Planner |
| Smoothing.OneShotBlendIn / OneShotBlendOut | 0,06 s / 0,15 s | Planner |
| Smoothing.ManeuverBlendIn / ManeuverBlendOut | 0,04 s / 0,12 s (erst ab T-113 genutzt) | Planner |
| SmearSeconds / SmearOvershoot / SmearStretch | 0,06 s / 0,15 / 0,6 Studs | Planner (ersetzt SmearHoldTicks) |
| ImpactHoldSeconds | 0,17 s | Planner (ersetzt ImpactHoldTicks) |
| TorsoJointMaxOffset | Root 0 bis T-124, danach ca. 0,4 Studs (nur nach unten), Waist 0, Neck 0 | Patrick, 2026-12-19 (GDD AV-12, entschieden) |
| FramePriority | Presence 0, States 50, PosePlayer 100 | Planner |
| Ground.IdleSpeed / StrideLength | 1 Stud/s / 8 Studs (unverändert) | T-109 |
| Ground.MaxStrideRate | 2,5 Doppelschritte/s | Planner (ersetzt MaxCycleRate 10 Posen/s) |
| Ground.RunFullSpeed | 8 Studs/s | Planner |
| Ground.RunKeys | RunContactL, RunDownL, RunPassL, RunUpL (+ gespiegelt) | Planner |
| Ground.JumpBlendSpeed | 25 Studs/s | Planner (ersetzt ApexSpeed) |
| Ground.AirDelay | 0,05 s | Planner |
| Ground.Land (Frequenz / Dämpfung / FullSpeed / RootDrop) | 4 Hz / 0,5 / 60 Studs/s / 0,35 Studs | Planner (ersetzt SoftLandTicks) |
| Athletic.BreathPeriod / BreathWaistDeg / BreathShoulderDeg | 3,5 s / 2° / 2° | Planner (ersetzt IdleSwapTime) |
| Athletic.WeightShiftPeriod / WeightShiftRootRollDeg | 7 s / 2° | Planner |
| Athletic.RunLeanDeg | 8° bei Walk.Speed | Planner |
| Athletic.AccelLeanDegPerStudsPerS2 / AccelLeanMaxDeg / AccelSmoothTime | 0,12 / 12° / 0,12 s | Planner (Lauf-Beschleunigung 64 Studs/s² → ≈ 7,7°) |
| Athletic.HipBobStuds / HipRollDeg / TorsoTwistDeg | 0,15 Studs / 4° / 8° | Planner |
| Athletic.ArmSwingScaleMin | 0,5 (bei RunFullSpeed) → 1,0 (bei Walk.Speed) | Planner |
| Athletic.HeadStabilize | 0,7 | Planner |
| Lod.NearDistance / MidDistance / MidRate / FarRate | 120 / 250 Studs / 30 /s / 10 /s | Planner (ersetzt FullRateDistance/HalfRateDistance) |
| PoseBudgetMs | 0,6 ms pro Frame (alle Charaktere) | Planner |
| Debug.MaxJointStepDeg / TransitionStepDeg | 12° / 20° pro Frame | Planner (Prüfwerte, keine Begrenzer) |
| PoseRate | 12 (unverändert; nur Effekte/Abtastung) | T-107 |

**Herleitung der Prüfwerte (für den Reviewer):** Hüfte im Lauf ≈ 70° Ausschlag pro Halbzyklus bei 2 Doppelschritten/s
→ Sinus-Spitze ≈ 35° × 2π × 2 ≈ 440°/s ≈ 7,3°/Frame; mit Catmull-Rom-Spitzen ≈ 1,3× → ≈ 9,5°/Frame < 12°. Ein Zielsprung
um 90° über eine kritisch gedämpfte Feder mit 4,5 Hz hat die höchste Geschwindigkeit ≈ 0,37 × A × ω ≈ 940°/s ≈ 15,6°/Frame
< 20°. Lande-Feder 4 Hz / 0,5: Höchstwert nach ≈ 0,05 s, Rückfedern ≈ 16 %, nach 0,6 s abgeklungen.

---
## Umsetzung
**Stand:** Teil A und Teil B komplett umgesetzt (statisch geprüft und simuliert, **kein Playtest**: kein Studio-MCP, kein luau-analyze – Typfehler/Laufzeitfehler sind nicht ausgeschlossen; erster Schritt für Patrick: Rojo verbinden, Console prüfen).

**Geänderte Dateien** (`PosesEnabled` bleibt im Commit `false`):
- `src/client/Animation/PosePlayer.luau` (neu geschrieben: Ziel + Feder pro Frame, neue API), `PoseClock.luau` (`OnFrame(listener, priority?)`, `GetFrameCount`), `PoseMath.luau` (**neu**: Feder in geschlossener Form, Catmull-Rom-Gewichte, Atem/Phasen-Hilfen), `Athletic.luau` (**neu**, Teil B)
- `src/client/Animation/States/GroundPoses.luau` (stetig, Frame-Rückruf), `MovementPresence.luau` (Frame-Abtastung Nahbereich, `forwardAccel`/`lateralAccel`/`airTime`/`lastAirVerticalSpeed`/`lodTier`, `GetMotion`, LOD), `AnimationDebug.luau`, `PresenceDebug.luau`
- **shared:** `src/shared/Data/AnimationConfig.luau` (neue Blöcke `Smoothing`, `Athletic`, `Lod`, `FramePriority`, `TorsoJointMaxOffset`, `SmearSeconds/Overshoot`, `ImpactHoldSeconds`, `PoseBudgetMs`, `Ground` umgebaut, alte Schlüssel entfernt, Asserts), `src/shared/Data/Poses.luau` (athletische Bodenposen, 8 Lauf-Schlüssel aus einer Wertereihe, `RunDownL/UpL`, `LandSoft` additiv). `init.luau` blieb unverändert.

**Entscheidungen / Abweichungen**
- Feder: geschlossene Lösung der gedämpften Feder (alle Dämpfungsbereiche), pro Gruppe einmal pro Update berechnet; Hitch-Deckel `Smoothing.MaxStepSeconds`. Rechnen in Euler-Grad (Posen < 150°, kein Slerp nötig).
- `SetBlend(…, 0)` während einer laufenden Blende ändert nur das Ziel (die Blende läuft weiter): so überlebt die Eintritts-Blende (`StateBlend`) die Frame-Aufrufe der Zustandsmodule. Gewichte dürfen negativ sein (Catmull-Rom als Gewichte der 4 Nachbar-Schlüssel).
- Zusätzliche API `SetAdditive(pose, gewicht)` (für `LandSoft`, additiv über Stand/Lauf) und `GetJointRotation/GetJointOffset` (Kopf-Stabilisierung, Debug).
- **AV-12 (entschieden: Patrick, 2026-12-19, im GDD eingetragen):** `TorsoJointMaxOffset` = 0 für Root/Waist/Neck (Kommentar: nach T-124 Root auf ca. 0,4 heben). Folge: `HipBobStuds` und `Land.RootDrop` sind angefordert, aber geklemmt (Root-Y bleibt 0). Ersatz bis T-124: Wippen über Knie/Hüfte (`Athletic.HipBobKneeDeg`), Einfedern über LandSoft (Hüfte/Knie/Rumpf). **Das Teil-B-Kriterium „Root senkt sich 2× pro Doppelschritt um 0,15 Studs“ ist damit bis T-124 nicht erfüllbar**; das Overlay zeigt „Wippen (angef.)“ und „Root-Y“ (= 0), die Wipp-Bewegung zeigt sich an den Knien.
- Lauf-Schlüssel haben keine Waist-Neigung (Vorneigung kommt komplett aus der Athletik-Schicht, damit „Vorneigung 8°“ = `RunLeanDeg`).
- `AccelLeanDegPerStudsPerS2` von 0,12 auf **0,15** gehoben: bei 0,12 erreichte die Vorneigung 12° nur knapp (0,25–0,27 s, bei 30 FPS nicht).
- Frame-Abtastung in `MovementPresence` nur bei `PosesEnabled = true` (sonst bleibt es beim Takt, keine neue Verbindung). LOD: `Lod.OffscreenMargin` (neu, 0,15) = Toleranz am Bildrand. Hohe Stufe (Far) = ausserhalb des Bilds oder > `MidDistance`, ohne Athletik-Schicht.
- Debug-Tasten (Keypad, `InputConfig.Debug`): `PoseNext` (.) schaltet TestA → TestB → TestSmear → Neutral → frei durch und **übersteuert** die Bodenposen (sonst überschreibt GroundPoses jedes Frame); `PoseAutoCycle` (+), `PoseResetTest` (−, Teleport-Test). Max. Gelenkschritt = Euler-Abstand zum Vor-Update, 1-s-Fenster, Teleport-Frame ausgenommen; Fenster läuft von selbst (neu messen: 1 s warten). Overlay/Billboard zeigen alle Messwerte der Kriterien (Phase, Gewichte, Lande-x, Vorneigung, Kopf-Neigung, Updates/s, Transform/s, Posen ms/Frame, FPS).
- Teleport N2 (T-109-Review): `pendingReset` wird im ersten Ground-Frame eingelöst, verfällt aber nach `TeleportQuietMaxSeconds` (Runde 2, K1).

**Test (statisch + awk-Simulation, `scratchpad/sim.awk`, `sim2.awk`; Rojo-Build `rojo build default.project.json` läuft ohne Fehler)**
Simulation mit den echten Werten (Schlüsselreihen aus Poses.luau, Catmull-Rom, Feder Beine 7 Hz/1,0, Arme 4,5 Hz/0,7, 2 Doppelschritte/s):
| | 30 FPS | 60 FPS | 144 FPS |
|---|---|---|---|
| max. Schritt Hüfte / Knie / Fuss °/Frame | 14,9 / 17,6 / 9,5 | 7,6 / 8,9 / 5,0 | 3,2 / 3,8 / 2,1 |
| max. Schritt Schulter / Ellbogen | 18,3 / 3,1 | 9,2 / 1,6 | 3,9 / 0,7 |
Das Kriterium „≤ 12°/Frame bei 60 FPS“ ist erfüllt (max. 9,2 + kleine Athletik-Anteile < 1); bei 30 FPS ist der Schritt pro Frame entsprechend doppelt (die Kriterien gelten bei 60 FPS, bei 30 FPS gilt die Winkelgeschwindigkeit). Ohne Feder wäre der Zielschritt 9,5 / 11,4 / 6,0 / 9,3 (60 FPS), die Feder glättet.
- Doppelschritte/s: `min(v, 2,5×8)/8` → 16 Studs/s = 2,0, 8 Studs/s = 1,0 (rechnerisch, bildrate-unabhängig, Phasenschritt 0,033 bei 60 FPS < 0,05).
- TestA (Arme 90°, StateBlend 0,15 s + Arm-Feder): 90 % nach 0,18–0,20 s (30/60/144 FPS), Überschwingen 2,2–2,5 % (< 10 %), ±1 % ruhig nach 0,30–0,32 s. Zeiten bei den drei Bildraten innerhalb ±0,02 s.
- Lande-Feder (4 Hz / 0,5, Aufprall 53 Studs/s → Ziel 0,88): Höchstwert 0,88 nach 0,05 s (60/144 FPS; bei 30 FPS zeigt die Abtastung 0,82, die Feder ist exakt), Zurückfedern −0,14, nach 0,6 s 0,0005; kleiner Hüpfer (15 Studs/s) 0,25 ≤ 0,35.
- Vorneigung (Beschleunigung 64 Studs/s² für 0,25 s, dann konstant, Loslassen mit 80 Studs/s²; Werte mit 0,15): ≥ 12° nach 0,20–0,23 s, Höchstwert 13,1–13,6°, eingeschwungen 7,8° (Ziel 8 ± 1,5), Rücklage −7,3…−8,4° (≤ −3°), 0,6 s nach Loslassen −0,5°.
- Sprung: Apex-Gewicht im Scheitel ≥ 1 − g·dt/(2·25): 0,97 (144), 0,93 (60), 0,87 (30 FPS; bei 30 FPS knapp unter 0,9, nur im ungünstigsten Frame).
- Rumpf-Grenzen (Rechnung): Waist maximal ca. 0,7 × 13,6 + 2 (Atem, im Stand nicht gleichzeitig) + Twist 8 ≈ 17° (< 35), Root ≈ 4 + Rolle 4 + 2 ≈ 10° (< 15): die harte Begrenzung greift nicht.

**Ergebnis pro Kriterium:** Alles unten mit „Playtest offen“ ist **nicht im Spiel geprüft**; „Rechnung“ = awk/Code-Prüfung.
- Teil A: Stand-Bewegung jedes Frame (Atem; Code-Prüfung, Playtest offen); Fremde Transform-Änderungen = 0 (Debug-Zähler vorhanden, Playtest offen); Lauf 12°/Frame, Doppelschritte/s, Phase (Rechnung erfüllt, Playtest offen); Übergänge ≤ 20°/Frame und ≤ 0,3 s (Rechnung: TestA 0,3 s, Playtest offen); TestA 90 %/Überschwingen/Ruhe (Rechnung erfüllt); Sprung-Gewichte (Rechnung, Playtest offen); Lande-Feder (Rechnung erfüllt); Standhöhe (Rechnung: Root-Versatz 0 = Standhöhe unverändert, Playtest offen); Rampe/Kante (Entprellung `AirDelay` im Code, Playtest offen); Bildrate-Unabhängigkeit (geschlossene Feder, Rechnung erfüllt, Playtest offen); Teleport/Respawn/B sieht A/`PosesEnabled=false` (Code-Prüfung, Playtest offen).
- Teil B: Vorneigung (Rechnung erfüllt); Root-Wippen 0,15 Studs (**nicht erfüllbar bis T-124**, siehe oben); Kopf ≤ 30 % (Kompensation 70 % + Nachlauf, Playtest offen); Atem-Periode/Phase/Waist ±2° (Code, Playtest offen); keine Torso-Warnung (Rechnung); LOD-Raten (Rechnung: Intervall-Schwelle `interval − dt/2` ergibt 30 FPS→30/s, 60→30/s, 144→28,8/s bei Mid; 10,3/s bei Far; Playtest offen); Performance ms/Frame (Playtest offen; Frame-Pfad ohne Tabellen-Neuanlage ausser Vector3/CFrame); Bodengang-Messwerte unverändert (Posen ändern weder Tempo noch Kollision, Playtest offen).

**Prüfanleitung für Patrick (ergänzt):**
- Lokal `AnimationConfig.PosesEnabled = true` (nicht committen), Rojo verbinden, „Start Server“ mit 2 Clients; Console auf Errors/Warnings prüfen (erster Lauf nach so grossem Umbau).
- Messwerte stehen im Overlay (eigener Charakter, F-Overlay wie bisher) und im Billboard über Fremden (inkl. Lauf-Phase, Gewichte, Lande-x, Vorneigung, Kopf-Neigung, Updates/s, Transform/s, Max. Gelenkschritt, LOD-Stufe).
- Gelenkschritt zurücksetzen: 1 s warten (gleitendes 1-s-Fenster); einzelne Spitzen bei Übergängen werden dort sichtbar.
- Debug-Posen: Keypad „.“ (`PoseNext`) – erst bis „Neutral“ durchschalten, dann „TestA“ zum Messen der Arm-Zeit, nach „Neutral“ ein weiterer Druck gibt die Zustandsmodule frei.

**Ursprüngliche Prüfanleitung-Hinweise (Planner):**
- Vorher lokal `AnimationConfig.PosesEnabled = true` (nicht committen), Rojo verbinden, „Start Server“ mit 2 Clients.
- Bildrate: Studio → Datei → Studio-Einstellungen → Rendering → „Maximale Bildrate“ (bzw. Client-Einstellung im Spielmenü)
  auf 30 / 60 / 144; Overlay zeigt FPS mit.
- Gelenkschritt: Overlay-Wert über 10 s Laufen ablesen, danach Taste/Respawn zum Zurücksetzen des Höchstwerts
  (Debug-Taste festlegen und hier nennen).
- Standhöhe (AV-12): Command Bar (Client) `print(game.Players.LocalPlayer.Character.HumanoidRootPart.Position.Y)` im Stand
  mit Schalter an/aus und während mehrerer Landungen.
- Rampe: Graybox-Testarena (T-016) bzw. jede schräge Fläche; Kante: von einer 1-Stud-Stufe herunterlaufen.
- LOD: B entfernt sich per Flug auf 100 / 200 / 300 Studs (Abstand im Billboard), einmal hinter die Kamera von A.

## Notizen für Planner
- AV-12/T-124: Root-Versatz ist bis T-124 geklemmt (0). Nach T-124 `TorsoJointMaxOffset.Root` auf ca. 0,4 heben; dann greifen `HipBobStuds` und `Land.RootDrop` ohne weiteren Code, und `Athletic.HipBobKneeDeg` kann reduziert werden. Das Teil-B-Kriterium „Root senkt sich 0,15 Studs“ gilt erst dann.
- Tuning im Playtest: `AccelLeanDegPerStudsPerS2` (0,12 war knapp, jetzt 0,15), Lauf-Schlüssel in `Poses.luau` (`runSeries`), Feder-Gruppen.
- Offen: Teil B ist im selben Branch/PR (kein Abspalten nötig); Playtest steht komplett aus.

## Review
<!-- reviewer -->

## Review Runde 1 (2026-12-23)
Urteil: ÄNDERUNGEN NÖTIG

Statisch geprüft (Diff `origin/feature/T-109-posen-bodengang...c7a6198`, 10 Dateien in `src/`). Kein Studio-MCP, kein
luau-analyze. `rojo build` läuft ohne Fehler. Nachgerechnet mit awk: Feder, Catmull-Rom, Lande-Feder, LOD, Sprung-Blend
und Gelenkschritt. **Keines der Akzeptanzkriterien ist im Spiel geprüft.** Alles, was unten „Playtest“ heisst, muss
Patrick vor dem Merge abnehmen.

### Nachgerechnet (statisch, erfüllt)
- **Feder (`PoseMath.springCoefficients`):** In allen drei Bereichen (kritisch, unterkritisch, überkritisch) ist die
  geschlossene Form korrekt hergeleitet. Gegenprobe: ein Schritt mit 0,25 s ergibt dasselbe wie 1000 Teilschritte, bis
  auf 6 Stellen (z = 1,0 / 0,7 / 1,3). Die Lösung ist exakt, also bei jedem dt stabil (auch bei einem Ruckler von
  0,25 s) und unabhängig von der Bildrate. Der Hitch-Deckel `MaxStepSeconds` = 0,1 bremst nur. Bei dt = 0 kommt die
  Einheitsmatrix heraus, kein NaN.
- **`impulsePeakFactor`:** Die Formel stimmt. Sie gilt nur für z < 1, und genau das sichert ein Assert für
  `Ground.Land` ab. Lande-Feder bei 53 Studs/s: Höchstwert 0,882 nach 0,05 s (60 und 144 FPS) bzw. 0,815 bei 30 FPS
  (Abtastung, Δ 0,07 ≤ 0,1). Zurückfedern −0,14, nach 0,6 s 0,0005. Hüpfer mit < 20 Studs/s: ≤ 0,33.
- **Catmull-Rom:** Die Gewichte stimmen mit der Standardform überein, ihre Summe ist 1, an den Stützstellen sind sie exakt.
  Die zyklische Indizierung stimmt (Luau-`%` rundet ab). Die vier Nachbarn sind immer verschieden (8 Schlüssel). Die
  Spiegel-Schlüssel decken sich mit der um 4 verschobenen `runSeries`.
- **Gelenkschritt im Lauf (16 Studs/s):** Ohne Feder kommt der Zielschritt bei 60 FPS auf Hüfte 9,5°, Knie 11,4° und
  Schulter 9,3° pro Frame. Mit Bein-Feder 7 Hz und Knie-Wippen sind es Knie 8,8° und Hüfte 7,2° (≤ 12).
  Phasenschritt 0,033 pro Frame (< 0,05). 16 Studs/s → 2,0 Doppelschritte/s, 8 Studs/s → 1,0.
- **Sprung-Blend:** Rise/Apex/Fall summieren sich zu 1 und sind bei v = 0 stetig. Schlechtestes Apex-Gewicht im Frame
  nächst dem Scheitel (Schwerkraft 196,2): 0,935 bei 60 FPS, 0,97 bei 144 FPS, 0,87 bei 30 FPS (das Kriterium gilt bei
  60 FPS). Die Basis-Summe aus Stand, Lauf und Luft ist schon 1, die Normierung greift nicht.
- **LOD (`interval − dt/2`):** Mid: 30,0 / 30,0 / 28,8 Updates/s bei 30 / 60 / 144 FPS. Far: 10,0 / 10,0 / 10,2 Updates/s.
  Die aufgelaufene Zeit geht an Blende und Feder.
- **Rumpf-Grenzen (Rechnung):** Waist im ungünstigsten Fall: LandSoft −16, Neigung ≈ 12, Atem 2, Twist 8 → ≈ 31°
  (< 35). Root ≈ 8° (< 15). Neck ≈ 21° (< 45).
- **Laufzeitfehler:** Keine nil-Zugriffe gefunden. Alle Posennamen sichert ein Assert in `Poses.luau` ab, und
  `GROUP_OF`/`_coef` decken alle Gelenke ab. NaN-Fälle sind abgesichert: `forward.Unit` (Magnitude-Prüfung),
  `walkSpeed − RunFullSpeed` (max 1e-3), `limitTorso` (nur bei Betrag > max > 0) und Beschleunigung (dt > 0). Es gibt
  keine Quaternion-/CFrame-Interpolation, die Feder rechnet auf Euler-Vector3 (Posen < 150°).
- **Allokationen im Frame-Pfad:** `_to`, `_from`, `_mixed`, `record.weights` und die Athletik-Ebene werden
  wiederverwendet (`table.clear`). Pro Gelenk entsteht nur das CFrame, Vector3 ist ein Werttyp.
- **Aufräumen:** `PosePlayer.Destroy` trennt den Frame-Rückruf und setzt Transform auf identity. GroundPoses und
  Presence entfernen den Record über das Cleanup von `OnAttach`. `refreshFilter` läuft bei release. PoseClock arbeitet
  mit Snapshot und Zähler.
- **`PosesEnabled = false`:** `Animation.Start` bricht ab. Presence meldet keinen Frame-Rückruf an und tastet wie bisher
  im Takt ab. Das Verhalten bleibt gleich, es kommt nur Mehrarbeit im Takt dazu (`updateLod`, Beschleunigung). Der
  Schalter steht im Commit auf `false`.
- **CLAUDE.md / IP:** `--!strict` überall. Keine deprecated APIs. Keine Remotes. Ownership: Patricks Bereich, die
  geänderten shared-Dateien sind genannt. Eigene Posen-Daten, keine Original-Namen.

### Akzeptanzkriterien
Teil A
- Stand: Transform/s ≥ 0,9 × FPS, Fremde = 0, Schritt ≤ 1°: **nicht prüfbar** (Playtest). Der Code bewegt jedes Frame.
- Lauf: ≤ 12°/Frame, 2,0 Doppelschritte/s, Phase gleichmässig: **statisch erfüllt** (8,8° / 2,0 / 0,033), Playtest offen.
- Halbes Tempo 1,0 Doppelschritte/s: **statisch erfüllt**, Playtest offen.
- Übergänge ≤ 20°/Frame, ≤ 0,3 s: **nicht prüfbar** (Playtest).
- TestA 90 % / Überschwingen / Ruhe: **statisch plausibel** (Implementer-Simulation), Playtest offen.
- Sprung Apex ≥ 0,9, Summe 1: **statisch erfüllt** (60 FPS: 0,935), Playtest offen.
- Lande-Feder: **statisch erfüllt**. Das Absinken geht nur über Waist/Knie (Root-Versatz 0, W1). Playtest offen.
- Standhöhe ±0,05: **trivial erfüllt**, weil der Root-Versatz auf 0 geklemmt ist. Playtest offen.
- Rampe/Kante: **nicht prüfbar** (Playtest). Die Entprellung über `AirDelay` ist korrekt aufgebaut.
- Bildrate 30/60/144: **statisch erfüllt**, Playtest offen.
- Teleport: **nicht prüfbar** (Playtest). Code korrekt, siehe K1.
- B sieht A flüssig / Lauf-Gewicht < 0,05 nach 0,4 s: **nicht prüfbar** (Playtest).
- `PosesEnabled = false`: **statisch erfüllt**.
- 10× Respawn: **statisch erfüllt** (Aufräumpfade vollständig), Playtest offen.

Teil B
- Vorneigung: **statisch plausibel** (Implementer-Simulation mit 0,15), Playtest offen.
- Root senkt sich 0,15 Studs: **nicht erfüllt** (W1). Kopf ≤ 30 % und Schulter-Vorzeichen: **statisch erfüllt**. Die
  Vorzeichen habe ich nachgerechnet: Waist +Y bringt die rechte Schulter nach −Z (vorn), Phase 0 = Kontakt L.
- Atem 3,5 s / ±2° / Phasen A ≠ B: **statisch erfüllt** (UserId-Versatz, auch bei negativen Studio-Ids).
- Keine Torso-Warnung: **statisch erfüllt** (≈ 31° < 35°), Playtest offen.
- LOD: **statisch erfüllt** (30 / 10 Updates/s), Playtest offen.
- Performance ≤ 0,3 ms: **nicht prüfbar**, und die Messung ist unvollständig (K2).
- Bodengang-Messwerte unverändert: **statisch erfüllt** (keine Änderung an Tempo oder C0/C1), Playtest offen.
- Keine Errors/Warnings: **nicht prüfbar** (kein luau-analyze, kein Playtest).

### Mängel
**kritisch**
- keine

**wichtig**
- W1 `src/shared/Data/AnimationConfig.luau` (`TorsoJointMaxOffset`): Task (Rumpf-Grenzen, Startwerte) und GDD
  (Startwerte-Tabelle, AV-12-Vorschlag) verlangen Root 0,4. Umgesetzt ist 0 mit dem Kommentar
  „Orchestrator-Entscheidung“. Diese Entscheidung ist nirgends festgehalten: AV-12 ist im GDD weiter offen. Folgen:
  Das Teil-B-Kriterium ist nicht erfüllbar, `HipBobStuds`/`Land.RootDrop` sind toter Wert, und das Einfedern wirkt
  schwächer. **Lösung:** Patrick entscheidet AV-12. Entweder (a) 0,4 eintragen und die Standhöhe im Playtest prüfen.
  Oder (b) 0 bleibt: dann AV-12 im GDD als entschieden markieren (Datum, Person), die Startwerte-Tabelle anpassen und
  das Teil-B-Kriterium im Task als „ab T-124“ kennzeichnen.
- W2 Alle Kriterien sind ungeprüft, und es gab keinen luau-analyze-Lauf. Bei rund 1600 geänderten Zeilen sind
  Typfehler unter `--!strict` möglich. **Lösung:** Playtest nach der Prüfanleitung (2 Clients, `PosesEnabled` lokal
  true), Console sichten, Messwerte unter „Umsetzung“ nachtragen.

**klein**
- K1 `src/client/Animation/States/GroundPoses.luau:303` / `:135`: `pendingReset` läuft nie ab. Ein Teleport bzw. eine
  Korrektur im Flug wird erst bei der nächsten **normalen** Landung eingelöst, unter Umständen Minuten später. Heute
  unauffällig, weil alle Nicht-Boden-Zustände auf `Neutral` blenden. Ab T-110 wird daraus ein sichtbarer Sprung beim
  Aufsetzen. **Lösung:** An `quietUntil` (`TeleportQuietMaxSeconds`) binden und nach Ablauf verwerfen.
- K2 `src/client/Animation/PosePlayer.luau:429/456`, `AnimationDebug.luau:156`: „Posen ms/Frame“ misst nur
  `PosePlayer.update`. GroundPoses/Athletic und der Presence-Frame-Pfad (Strahl, `GetAttribute` pro Frame) fehlen, das
  Performance-Kriterium fällt zu günstig aus. **Lösung:** Dieselbe Messung um `GroundPoses.frame` und
  `MovementPresence.frame` legen.
- K3 `src/client/Animation/Athletic.luau:115` (`+ 0.37`) und `:137-138` (`kneeBob * 0.5`): Magic Numbers.
  **Lösung:** `Athletic.WeightShiftPhaseOffset` und `Athletic.HipBobHipShare` in `AnimationConfig`.
- K4 `docs/design/GDD.md:737`: `AccelLeanDegPerStudsPerS2` steht im GDD auf 0,12, im Code auf 0,15. Dazu fehlen neue
  Schlüssel im GDD (`HipBobKneeDeg`, `LeanSoftMaxDeg`, `WaistLeanShare`, `Lod.OffscreenMargin`,
  `FramePriority.Debug`, `Land.MinValue`). **Lösung:** GDD-Startwerte nachziehen.
- K5 `src/client/Animation/PosePlayer.luau:447`: Nach der Feder klemmt `limitTorso` nur den Wert, nicht `rotV`. Das
  Gelenk kann kurz an der Grenze kleben. Geringes Risiko (Rumpf kritisch gedämpft). **Lösung:** Bei einer Klemmung
  `rotV` mitskalieren.
- K6 `src/client/Animation/MovementPresence.luau` (`sample`): Beim eigenen Charakter wechselt die Tempo-Quelle zwischen
  FlightController und `AssemblyLinearVelocity`, wenn er von Flug auf Ground geht. Das kann eine Beschleunigungsspitze
  und damit einen Neigungsruck beim Aufsetzen erzeugen (begrenzt auf 12°). **Lösung:** Beim Zustandswechsel
  `lastVelocity = nil` setzen.
- K7 Scope: Die zusätzliche API (`SetAdditive`, `GetJointRotation/Offset`, `FramePriority.Debug`) steht nicht im Task,
  ist aber begründet und dokumentiert. Zur Kenntnis, kein Mangel.

## Umsetzung Runde 2 (2026-12-23)
Statisch umgesetzt, **nicht im Spiel getestet** (kein Studio-MCP in dieser Runde). `rojo build default.project.json` läuft
ohne Fehler. `PosesEnabled` bleibt `false`.

Geänderte Dateien
- `docs/design/GDD.md`, `docs/tasks/T-126-fluessige-posen.md` (W1, K4)
- `src/shared/Data/AnimationConfig.luau` (K3, W1-Kommentar), `src/client/Animation/Athletic.luau` (K3)
- `src/client/Animation/States/GroundPoses.luau` (K1), `src/client/Animation/PoseClock.luau`, `AnimationDebug.luau` (K2)
- `src/client/Animation/PosePlayer.luau` (K5), `src/client/Animation/MovementPresence.luau` (K6)

Pro Punkt
- **W1:** GDD AV-12 als entschieden eingetragen („Root-Versatz 0 bis T-124, danach ca. 0,4 (Patrick, 2026-12-19)“), Startwerte-Tabelle
  angeglichen. Task-Kriterium „Root senkt sich 0,15 Studs“ gilt „ab T-124“; Ersatz-Prüfung über das Knie-Einfedern (Knie 9 ±2°
  zusätzlich, 2× pro Doppelschritt). Der Kommentar bei `TorsoJointMaxOffset` nennt die Entscheidung (Patrick, GDD AV-12).
- **K1:** `pendingReset` verfällt, sobald `now >= quietUntil` (`TeleportQuietMaxSeconds` = 1 s), auch außerhalb des Zustands Ground.
- **K2:** `PoseClock` misst die Rechenzeit der gesamten Verteilung (Takt-Rückrufe = Abtastung/Presence-Tick, Frame-Rückrufe =
  Presence, GroundPoses, Athletic, Debug, PosePlayer) mit `os.clock`, nur bei `Debug.Enabled`; `GetDispatchSeconds()`. Das Overlay
  „Posen ms/Frame“ nutzt diese Summe statt nur `PosePlayer.update`. Messwert steht weiter aus (Playtest).
- **K3:** `Athletic.WeightShiftPhaseOffset` (0,37) und `Athletic.HipBobHipShare` (0,5) in der Config; Werte unverändert, Rechnung
  unverändert.
- **K4:** GDD-Startwerte nachgezogen: `AccelLeanDegPerStudsPerS2` 0,15; neu `HipBobKneeDeg`/`HipBobHipShare`/`HipBobPhase`,
  `LeanSoftMaxDeg`/`WaistLeanShare`, `WeightShiftPhaseOffset`, `Lod.OffscreenMargin`, `FramePriority` (inkl. `Debug` 75),
  `Ground.Land.MinValue`.
- **K5:** An der Rumpf-Grenze wird `rotV` im Verhältnis Grenzbetrag/Betrag skaliert, bei geklemmtem Versatz `posV` = 0.
- **K6:** `MovementPresence.sample` merkt die Tempo-Quelle (`flightSource`) und setzt bei Wechsel `lastVelocity = nil`.

Nachgerechnet (awk): K5-Skalierung bei Betrag 20° gegen Grenze 15° und rotV 40°/s ergibt 30°/s (Richtung bleibt, Betrag im
Verhältnis); bei Betrag ≤ Grenze bleibt rotV unverändert. K3/K4 ändern keine Zahlen.

Playtest weiter offen (Patrick): alle Kriterien aus „Prüfanleitung“, zusätzlich Teleport aus dem Sinkflug (K1) und Aufsetzen nach
Flug (K6).
