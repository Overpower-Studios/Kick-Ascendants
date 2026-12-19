# T-124: Physik-Körper unabhängig von Posen (Massless + eigene Kollisionsgruppe)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-124-physik-koerper
- **Abhängig von:** T-107 (Pose-Grundgerüst, `AnimationConfig.TorsoJointMaxAngle`, Debug-Posenwechsel).
  **Blockiert:** T-110 und T-111 (brauchen Vorneigung 35°/70°, Seitenneigung 35°, `Dive` 40° und die flache Flughaltung).
  Merge-Nähe: `src/server/init.server.luau` wird von Fabian mitgenutzt (nur eine eigene Zeile, wie `MovementFxService`).
- **GDD-Abschnitt:** docs/design/GDD.md#technik

## Ziel
Der Spieler kann in einer flachen Superhelden-Haltung fliegen (Rumpf ~90° nach vorn, Antrieb aus den Füssen nach
hinten), ohne dass die Pose Bodenkontakt, Kollision oder Flugwerte verändert. Danach dürfen alle Posen-Tasks den
Rumpf frei neigen; die Rumpf-Limits aus T-107 fallen weg.

## Hintergrund (kurz)
Bei R15 haben `UpperTorso`, `LowerTorso` und `Head` Masse und kollidieren mit der Welt (der Humanoid setzt ihr
`CanCollide` selbst). Neigt eine Pose das Wurzelgelenk, ragen Torso und Kopf aus dem HumanoidRootPart: Kollisionsform
und Schwerpunkt ändern sich, der Charakter kann an Kanten hängen bleiben, mit dem Kopf in Decken stossen oder um den
Angriffspunkt von `LinearVelocity`/`AlignOrientation` herum wackeln. T-107 hat das mit Rumpf-Limits (`Root` 15°)
überbrückt; das reicht für die geplanten Flug-Posen nicht. `Massless` selbst ändert die Beschleunigung **nicht**
(`GroundMovement` rechnet `MaxForce = AssemblyMass × Walk.MaxForce`, Impulse setzen Geschwindigkeiten direkt) – darum
genügt beim Nachmessen eine Stichprobe.

## Umfang
- **Kollisionsgruppe (Server, `src/server/Movement/CharacterPhysicsService.luau`, neu):**
  - Registriert beim Serverstart eine Gruppe (Name aus Config, z. B. `CharacterBody`) über `PhysicsService`.
    Die Gruppe kollidiert mit **keiner** anderen Gruppe (auch nicht mit `Default` und nicht mit sich selbst).
  - Bei `CharacterAdded` (jeder Spieler, auch nach Respawn) setzt sie für **alle `BasePart`s des Charakters ausser dem
    HumanoidRootPart** `CollisionGroup = CharacterBody` und `Massless = true`; für später hinzukommende Teile
    (Accessories, Tools, Fabians Trage-Anzeige o. Ä.) per `DescendantAdded`. Verbindungen werden beim
    `CharacterRemoving`/Spieler-Verlassen getrennt.
  - Der HumanoidRootPart bleibt in `Default`, `Massless = false`, `CanCollide = true`. Er trägt damit allein die
    Welt-Kollision (Boden, Wände, Decken, Arena-Grenzen, andere Spieler) und die Masse der Baugruppe.
  - Start über eine Zeile in `src/server/init.server.luau`.
- **HumanoidRootPart-Grösse:** Startentscheidung **unverändert lassen** (2 × 2 × 1 Studs). Begründung: Der R15-Humanoid
  misst `HipHeight` von der Unterkante des HRP; eine grössere HRP verschiebt Standhöhe, Abheb-/Landewerte (T-101/T-105)
  und die Bodenabstands-Messung in `Descent.GetGroundDistance` (nutzt `root.Size.Y`). Folge: Der Kopf ragt ~1,5 Studs
  über die HRP-Oberkante und kann in sehr niedrige Decken/Überhänge ragen. Wird das im Playtest störend (Kriterium
  „Kopffreiheit“), ist die Rückfall-Lösung **nicht** eine grössere HRP, sondern eine unsichtbare, `Massless`
  Kollisionsbox, die fest am HRP (nicht am Torso) verschweisst ist und sich darum mit Posen nicht dreht – als
  Entscheidung im Task notieren (GDD AV-10).
- **Rumpf-Limits aufheben:** `AnimationConfig.TorsoJointMaxAngle` auf `Root` 180°, `Waist` 90°, `Neck` 90° anheben
  (oder die Begrenzung samt Warnung entfernen, Entscheidung des implementers, dokumentieren). Kommentare in
  `AnimationConfig.luau` und `PosePlayer.luau` auf T-124 verweisen.
- **Testpose:** in `Poses.luau` eine Debug-Pose `TestFlat` (Wurzelgelenk 90° nach vorn, Beine gestreckt nach hinten,
  ein Arm nach vorn) und in den Debug-Posenwechsel aus T-107 aufnehmen (Neutral → TestA → TestB → TestSmear →
  TestFlat → Neutral).
- **Hinweis fürs Kampf-Feature (nur dokumentieren, nicht bauen):** Kick-Treffer dürfen nicht auf `Touched` zwischen
  Körperteilen beruhen (Körperteile kollidieren mit nichts, `Touched` zwischen nicht kollidierenden Gruppen feuert
  nicht). Treffer werden über eine eigene Hitbox (Overlap-Abfrage/Raycast mit eigenen `OverlapParams`, z. B. am Fuss
  oder vor dem HRP) erkannt; diese Abfrage muss Teile der Gruppe `CharacterBody` treffen können (eigene
  Abfrage-Gruppe oder `CollisionGroup`-Einstellung der Params). Steht als Leitplanke im GDD unter „Offene
  Entscheidungen > Kampf“ (vom Planner eingetragen).
- **Nicht** Teil dieses Tasks: Flug-Posen selbst (T-110/T-111), Kampf-Hitbox (Kampf-Feature), Änderungen an
  Flugphysik-Werten, Ändern von Fabians Pickup/Hort-Code.

## Betroffene Dateien (geplant)
- `src/server/Movement/CharacterPhysicsService.luau` (neu)
- `src/server/init.server.luau` (eine Zeile)
- `src/shared/Data/FlightConfig.luau` oder neue `src/shared/Data/PhysicsConfig.luau` (Gruppenname; shared – im PR erwähnen)
- `src/shared/Data/AnimationConfig.luau`, `src/shared/Data/Poses.luau` (shared – im PR erwähnen)
- `src/client/Animation/PosePlayer.luau`, `src/client/Animation/AnimationDebug.luau` (Kommentar, Testpose im Wechsel)

## Akzeptanzkriterien (im Playtest prüfbar)
Alle Prüfungen mit Debug-Pose `TestFlat` (Wurzelgelenk 90°), sofern nicht anders angegeben.
- [ ] Nach Spawn und nach 5× Respawn: alle `BasePart`s des Charakters ausser HRP haben `CollisionGroup = CharacterBody`
      und `Massless = true`; HRP ist `Default`, `Massless = false`, `CanCollide = true` (Server- und Client-Explorer).
      Ein nachträglich angehängtes Accessory/Teil (Command Bar) bekommt die Gruppe innerhalb von 1 Frame.
- [ ] `PhysicsService:CollisionGroupsAreCollidable("CharacterBody", "Default")` und `("CharacterBody", "CharacterBody")`
      liefern `false` (Server- und Client-Command-Bar).
- [ ] **Flache Flughaltung:** Im Flug mit W und `TestFlat` liegt der Rumpf sichtbar waagrecht (Rumpf-Achse 90 ±5° zur
      Senkrechten, im Overlay der gemessene Wurzelgelenk-Winkel); keine Begrenzungs-Warnung in der Console.
- [ ] **Flugwerte (Stichprobe, mit `TestFlat`):** W 60 ±2 Studs/s in ≤ 0,4 s; Loslassen < 1 Stud/s in ≤ 0,7 s;
      Leertaste 45 ±2 steigend (T-002/T-104); Sprung-Zähler aus T-104 bleibt 0; kein sichtbares Wackeln/Pendeln der
      Körperachse beim Anfliegen und Stoppen.
- [ ] **Bodenkontakt (Pose `TestFlat` und `Neutral`):** Stehen auf der Spawn-Plattform ohne Einsinken/Schweben
      (Abstand Fusssohle–Boden wie bei `Neutral`, ±0,2 Studs); W am Boden 16 ±1 Studs/s (T-105); Sprung-Scheitel
      7,2 ±1 Studs (T-101).
- [ ] **Kanten:** Mit `TestFlat` 10× über eine Plattformkante laufen und 5× eine Treppe/Rampe hinauf und hinunter:
      kein Hängenbleiben, kein Abheben an der Kante (wie T-105).
- [ ] **Landung:** Landung aus vollem Sturzflug mit `TestFlat` erfüllt die T-105-Werte (kein Zurückprallen > 1 Stud,
      waagrechtes Tempo im ersten Frame am Boden ≥ 72 Studs/s).
- [ ] **Arena-Kollision:** Mit `TestFlat` 5 s mit W gegen eine Wand und gegen die Arena-Grenze (T-011) fliegen: Charakter
      bleibt draussen bzw. wird zurückgedrückt wie mit `Neutral`; Kopf/Arme dürfen optisch höchstens bis zur
      HRP-Vorderkante + Körperlänge in die Wand ragen, der Charakter durchquert die Wand nie.
- [ ] **Kopffreiheit:** Unter einem Überhang mit 5 Studs lichter Höhe in `Neutral` laufen: Charakter passt durch, kein
      Steckenbleiben. Ragen Kopf/Torso dabei sichtbar in die Decke, im Task notieren (Entscheidung AV-10).
- [ ] **Kamera:** Kamera-Raycasts (`FlightCamera`) verhalten sich wie vor dem Task: Kamera hinter einer Wand rückt wie
      bisher heran; die eigenen Körperteile lösen nie ein Heranrücken aus.
- [ ] **Fabians Modus:** Kristall aufsammeln (Radius `CrystalData.PickupRadius` um den HRP) und am Hort abgeben
      funktionieren mit `TestFlat` und `Neutral` gleich (je 3 Versuche).
- [ ] **Zwei Clients:** Zwei Spieler fliegen mit `TestFlat` frontal ineinander: sie prallen über die HRPs ab, kein
      Verhaken, kein Durchfliegen.
- [ ] `AnimationConfig.TorsoJointMaxAngle` ist aufgehoben bzw. angehoben; `TestFlat` wird nicht begrenzt.
- [ ] Keine Errors/Warnings in der Console (Server und Client)

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau` und der gewählten Physik-Config:
| Wert | Start | Quelle |
|---|---|---|
| Kollisionsgruppe Körper | `CharacterBody` | Planner |
| TorsoJointMaxAngle | `Root` 180°, `Waist` 90°, `Neck` 90° (oder Begrenzung entfernt) | Planner (ersetzt T-107: 15° / 35° / 45°) |
| HRP-Grösse | unverändert 2 × 2 × 1 Studs | Planner (siehe Umfang) |
| TestFlat | Wurzelgelenk 90° vor, Hüften 0°, ein Arm 180° nach vorn | Planner (nur Debug) |

## Prüfanleitung (Skizze für den implementer)
1. Studio, Rojo verbunden, Playtest mit 1 Client. Server-Explorer: `Workspace > <Spieler>` – Gruppen/Massless prüfen
   (Kriterium 1); Command Bar: `CollisionGroupsAreCollidable` (Kriterium 2). 5× Respawn, erneut prüfen.
2. Debug-Taste bis `TestFlat`, abheben, W halten: Haltung waagrecht, Overlay-Winkel, Console ohne Begrenzungs-Warnung.
3. Mess-Overlay (T-002/T-104, Numpad 4): W, Loslassen, Leertaste messen; Sprung-Zähler beobachten.
4. Landen, `TestFlat` lassen: Standhöhe gegen `Neutral` vergleichen (Command Bar: `HRP.Position.Y` beider Posen),
   laufen, springen, Plattformkante, Treppe/Rampe.
5. Auf ≥ 200 Studs steigen, Sturzflug (T-103) bis zur Landung, Werte aus T-105 ablesen.
6. Gegen Wand und Arena-Grenze fliegen; unter einem Graybox-Überhang (5 Studs) durchlaufen.
7. Kamera an einer Wand drehen (heranrücken wie vorher).
8. Kristall-Modus starten (Fabians Testablauf): 3× aufsammeln und abgeben, je mit `TestFlat` und `Neutral`.
9. 2 Clients (Studio „Clients and Servers“): frontal ineinander fliegen.
10. Console Server und Client auf Errors/Warnings prüfen.

### Nachmessen mit AnimationConstraint-Gelenken (aus Cross-Review T-107 #70, 2026-12-19)
R15-Figuren haben nach dem Avatar Joint Upgrade `AnimationConstraint` (plus `…BallSocket`-BallSocketConstraints) statt
`Motor6D`. Die Annahmen in diesem Task (Massless, Schwerpunkt, Kollision) stammen aus der Motor6D-Zeit und sind im
Playtest mit den neuen Gelenken **nachzumessen**:
- `Massless` auf Körperteilen und Schwerpunkt der Baugruppe (`AssemblyCenterOfMass`, `AssemblyMass`): `Neutral` vs. `TestFlat`.
- Kollision an Kanten/Wänden erneut ansehen (Teile hängen jetzt über Constraints am HRP).
- BallSocketConstraints: prüfen, ob sie im Lebend-Zustand `Enabled` sind und `LimitsEnabled`/`UpperAngle` setzen. Wären sie
  aktiv, könnten sie zusammen mit den AnimationConstraints Glieder gegeneinander einschränken oder (Massless-Teile ohne
  Gegenmasse) schwingen lassen. Erwartung (aus der Doku, nicht verifiziert): im Lebend-Zustand deaktiviert, erst beim
  Tod/Ragdoll aktiv. Messen: `Enabled`, `LimitsEnabled`, Verhalten beim Wechsel auf `TestFlat`, Verhalten beim Tod.
- `AnimationConstraint.IsKinematic`/`MaxForce`/`MaxTorque`: folgen Glieder der Pose ohne Verzögerung?


---
## Umsetzung
**Stand: umgesetzt, NICHT im Studio getestet** (kein Studio-MCP in diesem Lauf). Alle Akzeptanzkriterien sind offen und
muessen im Playtest durch einen Menschen geprueft werden. Geprueft: `rojo build` laeuft fehlerfrei; sonst nichts (kein
Luau-Analyzer verfuegbar).

### Geaenderte Dateien
- `src/server/Movement/CharacterPhysicsService.luau` (neu): registriert `CharacterBody` (kollidiert mit keiner Gruppe, auch nicht
  mit sich selbst und `Default`); pro Charakter synchron (kein `WaitForChild`): `DescendantAdded` zuerst verbinden, dann
  `GetDescendants()` durchlaufen; Nicht-HRP-Teile `CollisionGroup = CharacterBody`, `Massless = true`; HRP ausdruecklich
  `CollisionGroup = Default`, `Massless = false`, `CanCollide = true`. Bereits vorhandene Spieler/Charaktere werden bei `start()`
  mitbehandelt; Verbindungen werden bei `CharacterRemoving`/Entfernen/Tod getrennt.
- `src/shared/Data/PhysicsConfig.luau` (neu, shared): `Enabled`, `BodyGroup`, `DefaultGroup`, `RestoreGroupOnDeath`.
- `src/server/init.server.luau` (**Shared-Datei, Fabian nutzt sie mit**): eine Zeile `require(script.Movement.CharacterPhysicsService).start()`
  direkt nach `MovementFxService.start()`, also vor `RespawnService.start()`. Im PR erwaehnen.
- `src/shared/Data/AnimationConfig.luau` (shared): `TorsoJointMaxAngle` = Root 180 / Waist 90 / Neck 90; neu
  `TorsoJointMaxAngleCoupled` = 15 / 35 / 45 (alte T-107-Werte, gelten bei `PhysicsConfig.Enabled = false`).
- `src/shared/Data/Poses.luau` (shared): Debug-Pose `TestFlat` (Root x -90, linke Schulter x 180). Vorzeichen/Armrichtung im
  Playtest pruefen; bei falscher Richtung nur die Zahl in `Poses.luau` drehen.
- `src/client/Animation/PosePlayer.luau`: waehlt Limits nach `PhysicsConfig.Enabled`; Kommentare auf T-124.
- `src/client/Animation/AnimationDebug.luau`: Wechsel Neutral -> TestA -> TestB -> TestSmear -> TestFlat -> Neutral.

### Entscheidungen
1. **Eigener Schalter `PhysicsConfig.Enabled` (Standard `false`), nicht an `PosesEnabled` gekoppelt.** Begruendung: Die Aenderung
   wirkt serverseitig auf jeden Spieler und auch ohne Posen (Massenaenderung, Tod-Optik, Kollisionen) -- sie soll darum
   unabhaengig pruefbar sein (`Neutral`-Kriterien). Eine Kopplung an `PosesEnabled` wuerde "Physik ohne Posen" nicht testbar
   machen. Mit `false` bleibt main exakt wie vorher spielbar. Beide Schalter muessen fuer den Playtest auf `true`; das
   Einschalten im Repo erst nach bestandenem Playtest (Reviewer/Planner, spaetestens T-110). Die Rumpf-Limits haengen am
   selben Schalter, sonst koennte `TestFlat` bei ausgeschalteter Physik den kollidierenden Rumpf drehen.
2. **Tod:** Beim `Died` gehen die Koerperteile zurueck in `Default` (`PhysicsConfig.RestoreGroupOnDeath = true`), damit sie nach
   `BreakJointsOnDeath` nicht durch den Boden fallen. `BreakJointsOnDeath` selbst bleibt unveraendert. Eine Todes-Optik
   (Ragdoll o. ae.) gehoert in einen eigenen Task.
3. **HRP-Groesse unveraendert** (2x2x1). Rueckfall bei stoerender Kopffreiheit/Wand-Durchragen (AV-10, Decke **und** Wand bei
   flacher Haltung, Kopf liegt mit `TestFlat` ~2-3 Studs vor dem HRP): unsichtbare, `Massless` Kollisionsbox fest am HRP,
   nicht eine grossere HRP und nicht das Mitdrehen des HRP (Flugphysik, nicht Teil von T-124). Entscheidung erst nach Playtest.
4. **Rumpf-Limits:** angehoben statt entfernt (Sicherheitsnetz bleibt, Warnung nur bei > 180/90/90).
5. **Fabians Code geprueft (nicht geaendert):** `src/server/Match`, `src/server/Modes`, `RespawnService`. Keine Annahmen ueber
   Koerperteil-Kollision: kein `Touched`, keine Abfragen auf Koerperteile; `CrystalDrops` nutzt nur eine `Include`-Liste der Arena;
   `RespawnService` liest nur HRP-Position bzw. `GetPivot()` und `Humanoid.Died`; `MatchService` iteriert nur Spawns. Aufsammeln
   per HRP-Radius bleibt gleich.
6. **Graybox-Treppe fehlt:** nicht in Fabians `ArenaBuilder` gebaut. Fuer das Kriterium "Treppe/Rampe" im Testaufbau per
   Command Bar anlegen (Schritt 7 unten). Gleiches fuer den 5-Studs-Ueberhang.
7. **Massless-Folge:** Die Baugruppe wiegt nur noch ~HRP-Masse; Spieler-gegen-Spieler-Verhaeltnis bleibt gleich. Fuehlt sich das
   Abprallen anders an, hier notieren.
8. **Nicht abgedeckt:** vom Client lokal angehaengte Teile (Effekte T-108/T-112 ff.) -- diese muessen selbst `CanCollide = false`,
   `CanQuery = false`, `CanTouch = false`, `Massless = true` setzen. Spaeter registrierte Gruppen sind standardmaessig mit `CharacterBody` kollidierbar (der Dienst setzt
   nur beim Start bekannte Gruppen). Heute gibt es nur `Default`; bei neuen Gruppen die Kollidierbarkeit setzen.
9. **Kampf-Hinweis** (nur Doku): Kick-Hitbox ueber Overlap/Raycast mit eigenen `OverlapParams`; Teile in `CharacterBody` muessen
   getroffen werden koennen (Params-`CollisionGroup` beachten); nie `Touched` zwischen Koerperteilen.

### Prüfanleitung (nummeriert, fuer den Menschen)
0. Vorbereitung: in `src/shared/Data/PhysicsConfig.luau` `Enabled = true` und in `AnimationConfig.luau` `PosesEnabled = true`
   setzen (nur lokal, nicht committen). Rojo verbinden.
1. Playtest mit 1 Client. Server-Explorer: `Workspace > <Spieler>`: alle Teile ausser HRP `CollisionGroup = CharacterBody`,
   `Massless = true`; HRP `Default`, `Massless = false`, `CanCollide = true`. Client-Explorer gegenpruefen. 5x Respawn, erneut.
2. Command Bar (Server und Client): `game.PhysicsService:CollisionGroupsAreCollidable("CharacterBody","Default")` und
   `("CharacterBody","CharacterBody")` ergeben `false`. Server: ein Teil per `Instance.new("Part", workspace.<Spieler>)`
   anhaengen, Gruppe pruefen.
3. Debug-Taste (PoseNext) bis `TestFlat`: abheben, W halten: Rumpf waagrecht (Overlay-Winkel 90 +-5), keine Begrenzungs-Warnung.
   Zeigt der Arm/Rumpf in die falsche Richtung, Vorzeichen in `Poses.luau` drehen.
4. Mess-Overlay (Numpad 4): W (60 +-2 in <= 0,4 s), Loslassen (< 1 Stud/s in <= 0,7 s), Leertaste 45 +-2; Sprung-Zaehler bleibt 0;
   kein Wackeln.
5. Landen: Standhoehe `HRP.Position.Y` in `Neutral` und `TestFlat` vergleichen (+-0,2); Laufen 16 +-1, Sprung-Scheitel 7,2 +-1.
6. Aus >= 200 Studs Sturzflug bis zur Landung (T-105: kein Prellen > 1 Stud, horizontal >= 72 im ersten Frame).
7. Testaufbau per Command Bar (Server, nicht in `ArenaBuilder`): Treppe (6 Stufen, je 1 Stud hoch/2 tief), Rampe und
   Ueberhang mit 5 Studs lichter Hoehe als anchored Parts. 10x Plattformkante, 5x Treppe/Rampe hoch/runter mit `TestFlat`;
   unter dem Ueberhang in `Neutral` laufen; Kopf/Torso-Durchragen notieren (AV-10).
8. 5 s mit W gegen Wand und gegen Arena-Grenze fliegen (TestFlat): Charakter durchquert nie; Durchragen von Kopf/Armen notieren.
9. Kamera an einer Wand drehen: Heranruecken wie vorher, eigene Teile loesen es nie aus.
10. Kristall-Modus (Fabians Testablauf): je 3x aufsammeln und abgeben mit `TestFlat` und `Neutral`.
11. 2 Clients (Studio "Clients and Servers"): frontal mit `TestFlat` ineinander fliegen: abprallen ueber HRPs, kein Verhaken.
12. Tod: Humanoid auf 0 Health setzen (Command Bar); Koerperteile liegen am Boden (nicht durchgefallen), keine Errors; Respawn ok.
13. Console Server und Client auf Errors/Warnings pruefen. Danach beide Schalter wieder auf `false`.
14. Zusatzcheck Schalter aus: mit `PhysicsConfig.Enabled = false` ist alles wie vor T-124 (Teile in `Default`, nicht massless).

### Ergebnis pro Kriterium
Alle Kriterien: **nicht geprueft** (kein Studio). Zusaetzlich offen: Kriterium "Tod" (ergaenzt, siehe Review-Hinweise): Verhalten
der Koerperteile wie in Entscheidung 2, keine Errors.

## Notizen für Planner
- Akzeptanzkriterium "Tod" ist ergaenzt (Entscheidung 2); bitte in die Kriterienliste uebernehmen.
- `PhysicsConfig.Enabled` und `PosesEnabled` muessen nach bestandenem Playtest eingeschaltet werden (T-109/T-110 koordinieren).
- `src/server/init.server.luau` (eine Zeile) im PR-Text fuer Fabian erwaehnen.


## Review
<!-- reviewer -->

### Hinweise aus Review T-107 Runde 3 (2026-12-17, vor der Umsetzung)
Der Ansatz (Körperteile `Massless` + Gruppe ohne Kollision, nur HRP kollidiert) ist tragfähig. Für die Umsetzung:
- **Bodenerkennung/HipHeight/Treppen:** Unkritisch. Der Humanoid misst Boden und Stufen per Abfrage vom HRP aus
  (HipHeight), die Beine kollidieren bei R15 schon heute nicht. Die Abfrage richtet sich nach der Gruppe des HRP
  (`Default`), bleibt also gleich. `Descent`/`FlightCamera` filtern den eigenen Charakter per `Exclude` – unberührt.
  Für das Kriterium „Treppe/Rampe“ muss es eine geben: Graybox-Treppe in der Testarena oder nur im Playtest per
  Command Bar anlegen (nicht in Fabians `ArenaBuilder`).
- **HRP `CanCollide` ausdrücklich setzen**, nicht annehmen („bleibt“). Ob das R15-Standard-Rig den HRP kollidieren
  lässt, ist im Playtest zu prüfen (Kriterium 1 deckt es ab); der Dienst sollte `CanCollide = true`,
  `CollisionGroup = "Default"`, `Massless = false` am HRP selbst setzen.
- **Keine Wartezeit im `CharacterAdded`-Handler:** Gruppe/Massless synchron setzen (HRP über `humanoid.RootPart` bzw.
  `FindFirstChild`, kein `WaitForChild` vorher), damit die Werte schon mit der ersten Replikation des Charakters beim
  Client ankommen. `DescendantAdded` **vor** dem Durchlauf über `GetDescendants()` verbinden (sonst Lücke für Teile,
  die dazwischen kommen, z. B. Accessories beim Avatar-Laden). Teile, die `ApplyDescription` austauscht, kommen über
  `DescendantAdded` neu an – abgedeckt. Beim Start auch bereits vorhandene Spieler/Charaktere behandeln
  (`Players:GetPlayers()`), und `start()` in `init.server.luau` **vor** `RespawnService.start()` aufrufen (wie
  `MovementFxService`), weil `RespawnService` die Charaktere lädt.
- **Replikation/Network Ownership:** `CollisionGroup` (String-Eigenschaft) und `Massless` setzt der Server, sie
  replizieren zum besitzenden Client, auch wenn der Client die Physik simuliert. Registrierte Gruppen und ihre
  Kollidierbarkeit replizieren ebenfalls. Kein `SetNetworkOwner` nötig. **Nicht** abgedeckt: Teile, die ein Client
  **lokal** in den eigenen Charakter hängt (z. B. Effekt-Teile aus T-108/T-112 ff.) – die sieht der Server nicht und
  sie lägen in `Default`. Leitplanke für die Effekt-Tasks: lokale Teile am Charakter immer `CanCollide = false`,
  `CanQuery = false`, `CanTouch = false`, `Massless = true` (oder nur Attachments/Beams/Partikel).
  Kriterium „innerhalb von 1 Frame“ gilt nur serverseitig (beim Client kommt es mit Netzverzögerung an).
- **Massless auf Accessories/Handles:** unproblematisch (Handles kollidieren ohnehin meist nicht). `Massless` wirkt nur
  bei Teilen, die nicht Wurzel der Baugruppe sind – der HRP bleibt Wurzel. Die Baugruppe wiegt danach nur noch so viel
  wie der HRP (~2,8 statt ~10+). Folge für **Spieler-gegen-Spieler-Stösse** (Kriterium „Zwei Clients“) und späteren
  Knockback: Massenverhältnis zwischen Spielern bleibt gleich (alle gleich leicht), feste Kräfte (Flug-Constraints)
  sind ohnehin nie begrenzend. Im Task notieren, falls sich das Abprallen anders anfühlt.
- **Tod:** `BreakJointsOnDeath` ist Standard (nicht im Code geändert). Nach dem Tod zerfallen die Körperteile; da sie
  mit nichts kollidieren, **fallen sie durch den Boden** (nur der HRP bleibt liegen). Optisch auffällig, aber kein
  Fehler. Entweder bewusst akzeptieren und im Task notieren, oder beim `Died` die Gruppe der Teile zurück auf
  `Default` setzen (Entscheidung des implementers; Todes-Optik gehört eher zu einem eigenen Task). Kriterium ergänzen:
  „Tod: Verhalten der Körperteile wie dokumentiert, keine Errors“.
- **Frontales Durchragen in der flachen Haltung:** Mit `TestFlat` liegt der Kopf ~2–3 Studs vor dem HRP. Beim Flug
  gegen eine Wand ragen Kopf/Schultern sichtbar in die Wand (Kriterium „Arena-Kollision“ lässt das zu). AV-10 nennt
  nur die Decke; die Wand-Seite gehört dazu. Rückfall-Lösung ist dieselbe (unsichtbare Box fest am HRP, oder
  Flug-Ausrichtung des HRP mitdrehen – das wäre ein Eingriff in die Flugphysik und ist ausdrücklich nicht Teil von T-124).
- **Abfragen anderer Systeme:** Raycasts/Overlaps mit Standard-Params (Gruppe `Default`) treffen die Körperteile anderer
  Spieler nicht mehr (`RespectCanCollide` ohnehin nicht). Heute betrifft das nur `FlightCamera` (Kamera rückt bei
  fremden Spielern nicht mehr heran – eher gewünscht). Fabians Code nutzt kein `Touched` und keine Abfrage auf
  Körperteile (geprüft: `CrystalDrops` nur mit `Include`-Liste der Arena). Die Kampf-Leitplanke im GDD ist korrekt.
- **Sitze:** Ein `Seat` schweisst den HRP an (`SeatWeld`), Körperteile haben keinen Einfluss – unkritisch; in der Arena
  gibt es derzeit keine Sitze.

## Review (2026-12-17, Runde 1)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff origin/feature/T-107-pose-grundgeruest...HEAD` (8 Dateien), `rojo build` fehlerfrei. Kein Studio-MCP
in diesem Lauf: alle Playtest-Kriterien sind **nicht prüfbar** und müssen vor dem Einschalten von `PhysicsConfig.Enabled`
durch einen Menschen nach der Prüfanleitung (Schritte 0–14) abgenommen werden. Code-Qualität insgesamt gut; ein
wichtiger Mangel (später registrierte Gruppen), sonst Kleinigkeiten.

### Akzeptanzkriterien
- Gruppe/Massless nach Spawn/Respawn, Nachzügler in 1 Frame: **nicht prüfbar** (statisch plausibel: synchron im
  `CharacterAdded`, `DescendantAdded` vor `GetDescendants()`, HRP ausdrücklich `Default`/`Massless=false`/`CanCollide=true`,
  vorhandene Spieler werden mitbehandelt, Start vor `RespawnService.start()`). Ob der Humanoid `CanCollide` am HRP
  überschreibt, zeigt erst der Playtest.
- `CollisionGroupsAreCollidable(...)` = false: **nicht prüfbar**, statisch erfüllt (Schleife über
  `GetRegisteredCollisionGroups()` enthält `Default` und `CharacterBody` selbst; Gruppen replizieren zum Client).
- Flache Flughaltung / keine Begrenzungs-Warnung: **nicht prüfbar**. Statisch: `Root -90° um X` kippt die Oberseite des
  Rumpfs nach vorn (Gesicht nach unten), Limit 180° greift nie (`ToAxisAngle` ≤ π). Vorzeichen im Playtest bestätigen.
- Flugwerte, Bodenkontakt, Kanten, Landung, Arena-Kollision, Kopffreiheit, Zwei Clients: **nicht prüfbar**. Statisch:
  `GroundMovement` skaliert `MaxForce` mit `AssemblyMass` (Masse sinkt proportional), Flug-Constraints haben feste hohe
  Kräfte; geringeres Trägheitsmoment des HRP-Assemblies kann `AlignOrientation` straffer machen – im Kriterium „kein Wackeln“ prüfen.
- Kamera: **nicht prüfbar**, statisch unberührt (`FlightCamera` Exclude-Filter auf eigenen Charakter).
- Fabians Modus: **nicht prüfbar**, statisch unberührt (Aufsammeln per HRP-Radius, `CrystalDrops` Include-Liste, kein `Touched`).
- `TorsoJointMaxAngle` angehoben, `TestFlat` nicht begrenzt: **erfüllt** (bei `PhysicsConfig.Enabled = true`;
  bei `false` gelten die T-107-Werte als `TorsoJointMaxAngleCoupled` – sinnvoll, dokumentiert).
- Keine Errors/Warnings: **nicht prüfbar** (siehe klein #4: mit `Enabled = false` warnt `TestFlat` beim Durchschalten).
- Tod (ergänztes Kriterium): **nicht prüfbar**, Verhalten wie Entscheidung 2 dokumentiert.

Weitere Prüfpunkte:
- **APIs:** `RegisterCollisionGroup`, `IsCollisionGroupRegistered`, `GetRegisteredCollisionGroups`,
  `CollisionGroupSetCollidable`, `BasePart.CollisionGroup` (String) – alle aktuell, kein `SetPartCollisionGroup`/
  `CreateCollisionGroup`. `--!strict` in beiden neuen Modulen, Services oben, keine Magic Numbers.
- **Schalter aus:** `start()` kehrt vor jeder Wirkung zurück (keine Gruppe, keine Verbindungen); Client nutzt die alten
  Limits. Keine Wirkung – erfüllt.
- **Network Ownership:** `CollisionGroup`/`Massless` sind replizierte Eigenschaften; der besitzende Client simuliert mit den
  replizierten Werten, kein `SetNetworkOwner` nötig. Wirkung beim Client mit Netzverzögerung (wie in den Hinweisen).
- **Unberührt:** `FlightValidator`, `ArenaBounds`, `Descent.GetGroundDistance` (Exclude aller Charaktere,
  `RespectCanCollide`), `FlightCamera` – keine Änderung, keine Abhängigkeit von Körperteil-Kollision.
- **Ownership:** `src/server/Movement/` (Patrick) neu; `src/server/init.server.luau` eine Zeile, `src/shared/Data/*` –
  im PR-Text für Fabian erwähnen. Keine Remotes. Keine IP-Probleme. Scope: `RestoreGroupOnDeath` und
  `TorsoJointMaxAngleCoupled` sind kleine, begründete Ergänzungen, kein Mangel.
- **Leaks:** Charakter-Verbindungen werden bei `CharacterRemoving`, Entfernen und Tod getrennt; siehe klein #3 für die
  Spieler-Verbindungen.

### Mängel
**kritisch:** keine.

**wichtig**
1. `src/server/Movement/CharacterPhysicsService.luau:110-113` – Isolation nur gegen die beim Start registrierten Gruppen.
   Eine später registrierte Gruppe (z. B. Fabian in `ArenaBuilder`/Modus-Code, der in `init.server.luau` **nach** diesem
   Dienst startet) kollidiert standardmässig mit `CharacterBody` – dann kollidieren Torso/Kopf/Arme wieder mit dieser
   Geometrie, genau der Fehler, den T-124 beseitigt. Der Hinweis steht nur in der Task-Datei (Entscheidung 8), die Fabian
   nicht liest. Lösung: (a) die Schleife in eine lokale Funktion `isolateBodyGroup()` ziehen und sie zusätzlich am Anfang
   von `setupCharacter` aufrufen (≤ 32 Gruppen, billig) – deckt jede Gruppe ab, die vor dem nächsten Spawn registriert
   wird, also auch alles aus `ArenaBuilder`/`MatchService`-Start; und (b) einen Satz in `PhysicsConfig.luau` beim
   `BodyGroup` und in GDD „Technik“: „Wer eine Kollisionsgruppe registriert, setzt sie mit `CharacterBody` auf nicht
   kollidierbar (`CollisionGroupSetCollidable(neu, "CharacterBody", false)`)“. Optional öffentliche Funktion
   `CharacterPhysicsService.isolateGroup(name)` statt (b).

**klein**
2. `CharacterPhysicsService.luau:74-78` – beim Tod nur `CollisionGroup` zurückgesetzt, `Massless` bleibt `true`. Nach
   `BreakJointsOnDeath` ist jedes Teil Wurzel seiner eigenen Baugruppe, `Massless` wirkt dann nicht – heute folgenlos.
   Wird später `BreakJointsOnDeath = false` (Ragdoll-Task), hängt ein masseloser Körper am HRP. Vorschlag: im selben
   Durchlauf `Massless = false` setzen (Konsistenz, „zurück wie vor T-124“).
3. `CharacterPhysicsService.luau:92-99` – `CharacterAdded`/`CharacterRemoving`-Verbindungen am `Player` werden nie
   getrennt (kein `PlayerRemoving`). Hält das Player-Objekt am Leben, falls es nicht zerstört wird. Vorschlag: Verbindungen
   pro Spieler merken und in `Players.PlayerRemoving` trennen (Muster wie `MovementFxService`).
4. `src/client/Animation/AnimationDebug.luau:21` + `PosePlayer.luau:114` – mit `PhysicsConfig.Enabled = false` (Repo-Standard)
   und `PosesEnabled = true` erzeugt `TestFlat` beim Durchschalten die Begrenzungs-Warnung. Nur Debug, erwartbar; in der
   Prüfanleitung erwähnen oder `TestFlat` nur bei `PhysicsConfig.Enabled` in `CYCLE` aufnehmen.
5. `CharacterPhysicsService.luau:54-58` – Teile, die den Charakter wieder verlassen (Tool abgelegt → Backpack/Workspace,
   entferntes Accessory), behalten `CharacterBody` + `Massless` und fallen in der Welt durch den Boden. Heute keine Tools im
   Spiel. Vorschlag: `DescendantRemoving` setzt Gruppe `Default` und `Massless = false` zurück, oder als Leitplanke für einen
   späteren Tool-/Drop-Task notieren.
6. `CharacterPhysicsService.luau:66` – fehlt der Humanoid beim `CharacterAdded` (eigene Rigs), wird kein Tod-Handler
   verbunden, ohne Meldung. Vorschlag: `warn` einmalig, oder über `ChildAdded` nachziehen.

Für die Freigabe genügt die Behebung von #1; #2–#6 dürfen nach Ermessen mit erledigt oder als Notiz übernommen werden.
Vor dem Einschalten von `PhysicsConfig.Enabled` im Repo: menschlicher Playtest aller Kriterien.

### Umsetzung Runde 2 (Review-Punkte 1-6)
1. `isolateBodyGroup()` beim Start und in jedem `setupCharacter`; neu `CharacterPhysicsService.isolateGroup(name)`; Hinweis in `PhysicsConfig.luau` und GDD (Technik).
2. Tod setzt auch `Massless = false` (`restorePart`). 3. Player-Verbindungen werden bei `PlayerRemoving` getrennt.
4. `PosePlayer`: Begrenzungs-Warnung nur bei `PhysicsConfig.Enabled`. 5. `DescendantRemoving` setzt Teile auf Default/`Massless=false`.
6. Fehlender Humanoid: einmalige Warnung. Geprueft nur statisch (`rojo build`), kein Studio.

## Review (2026-12-19, Runde 2)
Urteil: FREIGEGEBEN (statisch; Playtest aller Kriterien vor dem Einschalten von `PhysicsConfig.Enabled` bleibt Pflicht)

Geprüft: `git diff b760655..HEAD` (Server, `PhysicsConfig`, GDD, Task) und Gesamtdiff
`git diff origin/feature/T-107-pose-grundgeruest...HEAD` (9 Dateien). `rojo build` fehlerfrei. Kein Studio-MCP.

### Akzeptanzkriterien
Unverändert gegenüber Runde 1: alle Playtest-Kriterien **nicht prüfbar** (statisch plausibel), `TorsoJointMaxAngle`
angehoben **erfüllt**. Mit `Enabled = false` (Repo-Standard) bleibt das Spiel wie vor T-124 (`start()` kehrt sofort zurück,
Client nutzt `TorsoJointMaxAngleCoupled`, keine Begrenzungs-Warnung mehr).

### Punkte aus Runde 1
1. **behoben.** `isolateBodyGroup()` beim Start und am Anfang jedes `setupCharacter` (idempotent, ≤ 32 Gruppen, billig);
   öffentliche `isolateGroup(name)`; Hinweis in `PhysicsConfig.luau` und GDD „Technik“ (für Fabian). Lücke nur für Gruppen,
   die nach dem Spawn mitten im Leben registriert werden – dafür ist `isolateGroup` da.
2. **behoben.** `restorePart` setzt `Default` und `Massless = false`.
3. **behoben.** Player-Verbindungen in `PlayerRemoving` getrennt; zusätzliches `cleanup(player.Character)` ist idempotent,
   doppelter Aufruf mit `CharacterRemoving`/`AncestryChanged` unschädlich (nil-Prüfung).
4. **behoben** (Variante: Warnung nur bei `PhysicsConfig.Enabled`, Kappung bei `false` bleibt still und gewollt).
5. **behoben.** `DescendantRemoving` setzt verlassende Teile zurück. Tod/Destroy geprüft: Beim Tod trennt `cleanup` zuerst
   alle Verbindungen, `BreakJointsOnDeath` entfernt nur Gelenke (keine `BasePart`s); beim Respawn trennt `CharacterRemoving`
   vorher. Feuert es bei einem direkten `Destroy()` doch noch, setzt es nur Werte an Teilen, die gleich zerstört werden –
   harmlos. Umhängen innerhalb des Charakters: falls Removing+Added feuern, gewinnt Added (richtige Endwerte).
6. **behoben.** Einmalige Warnung ohne Humanoid.

Gesamtdiff ohne neue Fehler: `--!strict`, Services oben, keine Magic Numbers, keine Remotes, keine deprecated APIs,
Ownership eingehalten (`init.server.luau` eine Zeile und `src/shared/Data/*` im PR-Text für Fabian erwähnen), kein IP-Bezug.

### Mängel
**kritisch:** keine. **wichtig:** keine.

**klein** (nicht freigabe-relevant)
- `CharacterPhysicsService.luau:52` – `isolateGroup` mit unregistriertem Namen (Tippfehler, Aufruf vor dem Registrieren) ist
  ein stiller No-op. Vorschlag: `warn` im `else`-Zweig. Abgemildert durch `isolateBodyGroup()` beim nächsten Spawn.
- Task-Abschnitt „Nachmessen mit AnimationConstraint-Gelenken“ passt zur Umsetzung (Dienst fasst nur `BasePart`s an,
  BallSocket-/AnimationConstraints bleiben unberührt). Ergänzen: `Massless` wirkt nur, wenn das Teil **nicht** Wurzel
  seiner Baugruppe ist. Sind die AnimationConstraints `IsKinematic = false`, ist jedes Glied eine eigene Baugruppe,
  `Massless` dort wirkungslos und die Entkopplung beruht allein auf der Kollisionsgruppe – an `AssemblyMass` des HRP
  (erwartet ~HRP-Masse) sofort erkennbar. Beim Tod mit aktiven BallSockets prüfen, ob die auf `Default` zurückgesetzten
  Glieder untereinander/mit dem HRP zittern (Schritt 12).
