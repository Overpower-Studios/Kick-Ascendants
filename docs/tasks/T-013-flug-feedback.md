# T-013: Flug-Feedback – FOV beim Schub und Platzhalter-Effekte

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-013-flug-feedback
- **Abhängig von:** T-003, T-004, T-007
- **GDD-Abschnitt:** docs/design/GDD.md#kamera

## Ziel
Schub und Haken sind sofort spür- und sichtbar: Die Kamera weitet sich beim Schub, und Platzhalter-Effekte
zeigen Tempo und Ausweichen an – auch für andere Spieler sichtbar.

## Umfang
- FOV: `CameraConfig.BaseFov` → `BoostFov` beim Start eines Schubs, zurück nach Ende; Übergang `FovTransitionTime`.
  Gilt für jeden Schub, also auch Schub am Boden und im Segelabstieg (T-004).
  Ausgelöst über das LocalPlayer-Attribut `IsBoosting` (keine direkte Kopplung an `Boost.luau`).
- Geschwindigkeitslinien: Platzhalter-`ParticleEmitter`/`Trail` am Charakter mit Roblox-Standardtextur,
  aktiv während Schub. Austauschbar gegen das Asset aus Brief A-001, ohne Code-Änderung (Referenz an einer Stelle).
- Haken: kurzer Platzhalter-Effekt (z. B. Trail-Stoss) während `IsDashing`.
- Effekte am Charakter sind auch für andere Spieler sichtbar (Effekt-Instanzen am eigenen Charakter, die
  durch Client-Ownership repliziert werden, oder anderer begründeter Weg – unter „Umsetzung“ dokumentieren).
- Alle Effekt-Parameter (Rate, Lebensdauer, Farben) als benannte Werte in `CameraConfig` bzw. neuem Abschnitt
  `FlightConfig.Effects`.
- **Nicht** Teil dieses Tasks: Sounds, finale VFX-Assets, Konter-Haken-Blitz (Kampf-Feature).

## Betroffene Dateien (geplant)
- `src/client/Camera/FlightCamera.luau`
- `src/client/Movement/FlightEffects.luau` (neu)
- `src/shared/Data/FlightConfig.luau` (Abschnitt `Effects` – shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Schub: `workspace.CurrentCamera.FieldOfView` erreicht 80 ±1 in ≤ 0,2 s und ist ≤ 0,2 s nach Schub-Ende wieder 70 ±1.
- [ ] Mehrere Schübe direkt hintereinander: FOV springt nicht ruckartig (kein Wert ausserhalb 70–80).
- [ ] Während des Schubs sind Geschwindigkeitslinien sichtbar, ausserhalb nicht – geprüft im Flug und im Bodengang.
- [ ] Haken zeigt einen sichtbaren Effekt von ≤ 0,3 s.
- [ ] Im 2-Spieler-Test (Studio „Start Server“ mit 2 Clients) sieht Spieler B die Schub- und Haken-Effekte von Spieler A.
- [ ] FPS sinkt im Studio-Test beim Schub nicht um mehr als 5 % gegenüber normalem Flug (MicroProfiler oder Stats-Overlay).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| CameraConfig.BaseFov | 70 | Planner (Tuning) |
| CameraConfig.BoostFov | 80 | Recherche-Vorschlag „leichter FOV-Anstieg“ (Tuning) |
| CameraConfig.FovTransitionTime | 0,15 s | Planner (Tuning) |
| FlightConfig.Effects.* | vom implementer festgelegt, unter „Umsetzung“ dokumentiert | Tuning |

---
## Umsetzung

**Status-Hinweis:** Statisch geprueft, `rojo build` ok. **Kein Playtest** (Auftrag: kein Studio-MCP). Alle Akzeptanzkriterien sind daher
UNGEPRUEFT; die Pruefanleitung unten ist fuer Patrick/Reviewer.

### Geaenderte Dateien
- `src/client/Camera/FlightCamera.luau` – FOV (kleine Aenderung: `updateFov`, Modulvariable `currentFov` (bewusst nicht in `Session`, wegen Merge-Naehe), Reset in `cleanup`); Kollision/Mausfreigabe unberuehrt.
- `src/client/Movement/FlightEffects.luau` (neu) – Effekte fuer alle Charaktere, Meldung des eigenen Zustands.
- `src/client/init.client.luau` – eine Zeile `require(script.Movement.FlightEffects).Start()` zwischen `Dash.Start()` und `TouchButtons.Start()` (kein Top-Level-Require, wegen Merge-Naehe zu Fabians Aenderungen).
- `src/server/Movement/MovementFxService.luau` (neu) – nimmt Meldungen an, setzt Attribute am Character.
- `src/server/init.server.luau` – genau eine Zeile (`require(script.Movement.MovementFxService).start()` direkt nach dem Remotes-Require, bewusst nicht am Dateiende, wo Fabian anhaengt).
- `src/shared/Remotes.luau` – neues Remote `MovementFxState` (shared).
- `src/shared/Data/FlightConfig.luau` – Abschnitt `Effects`, Attribute `FxBoosting`/`FxDashAt` (shared).
- `src/shared/Data/CameraConfig.luau` – nur ein Assert fuer die FOV-Werte (shared).

### Replikationsweg (Begruendung)
Client-erzeugte Instanzen und Attribute (auch am eigenen Charakter/Player) replizieren nie zu Server oder anderen Clients; die im Task
vorgesehene Variante "Effekt-Instanzen am eigenen Charakter durch Client-Ownership repliziert" funktioniert deshalb nicht. Stattdessen:
1. Eigener Client meldet Wechsel per `Remotes.MovementFxState:FireServer(kind, active)` (`"Boost"` an/aus, `"Dash"` nur Start).
2. `MovementFxService` prueft minimal: `kind` String und `active` boolean, Spieler hat lebenden Charakter (nur der eigene, `player.Character`),
   Rate-Limit (Token-Bucket 6 Meldungen Burst, 4/s Nachfuellung), nur bekannte Arten.
3. Server setzt am Character `FxBoosting` (bool) bzw. `FxDashAt` (Serverzeit, vom Server gestempelt, nicht vom Client). Als Schutz vor
   verlorenem "Aus" setzt der Server `FxBoosting` nach `Effects.Net.BoostMaxSeconds` (2 s) selbst zurueck.
4. Jeder Client rendert fuer fremde Charaktere lokal (ParticleEmitter/Trail am HumanoidRootPart) anhand der Attribute. Der eigene Charakter
   reagiert sofort auf die LocalPlayer-Attribute `IsBoosting`/`IsDashing` ohne Serverrunde; FOV ebenso (nur lokal, kein Remote).
Rein kosmetisch: das Remote hat keinen Einfluss auf Tempo, Schaden oder Punkte (Tempo-Validierung bleibt unberuehrt).
Aufraeumen: pro Spieler/Charakter eigene Verbindungen und Instanzen, bei `CharacterRemoving`, Respawn (`attach` ruft `detach`) und
`PlayerRemoving` getrennt/zerstoert; laufende Haken-Timer per `task.cancel`; Server-Buckets bei `PlayerRemoving` entfernt.

### Einklinken der VFX-Tasks (T-107ff)
- Effekt-Referenzen und Parameter ausschliesslich in `FlightConfig.Effects` (`Assets.BoostParticleTexture`, `Assets.DashTrailTexture`; Textur tauschen = eine Zeile).
- Zustandssignal: `FlightEffects.Observe(function(character, kind, active) ... end)` (liefert Abmelde-Funktion), `FlightEffects.IsActive(character, kind)`.
  Feuert fuer jeden Charakter, auch den eigenen, und beim Entfernen des Charakters mit `active = false`.
- Platzhalter-Texturen: nur Roblox-Standard (`rbxasset://textures/particles/smoke_main.dds`), Haken-Trail ohne Textur.

### Annahmen
- Der Haken-Effekt fremder Charaktere dauert `Dash.Duration` (0,2 s) ab `FxDashAt`-Aenderung, plus 0,08 s Trail-Nachleuchten = 0,28 s (Assert <= 0,3 s).
- Der Alt-Toggle aus T-003 (`freeMouse`) liegt auf `main`, auf diesem Branch-Stapel noch nicht; merge-tree gegen main ist konfliktfrei und die FOV-Logik ist davon unabhaengig (Review R1 Punkt 6).
- Die Boost-Linien sind Partikel mit `VelocityParallel` und Rauch-Standardtextur; Aussehen ist Platzhalter.
- Dash nur Start gemeldet: Wiederholte Haken innerhalb < 0,2 s gibt es wegen Cooldown 1 s nicht.

### Hinweise fuer den PR-Text (shared)
- `src/shared/Remotes.luau`: neues RemoteEvent `MovementFxState` (Client -> Server, kosmetisch).
- `src/shared/Data/FlightConfig.luau`: neuer Abschnitt `Effects` (+ Typen, Assert), neue Attribut-Namen `FxBoosting`, `FxDashAt`.
- `src/shared/Data/CameraConfig.luau`: Assert fuer FOV-Werte.
- `src/server/init.server.luau`: eine Zeile (Movement-Service, direkt nach dem Remotes-Require).

### Pruefanleitung (Rojo laeuft, Dev-Place verbunden)
Vorbereitung: Studio Test > "Start Server" mit 2 Spielern. In jedem Client Output und Stats (Shift+F3 / Strg+Shift+F3 MicroProfiler) offen.
Zum Messen im Client A (Command Bar oder Debug): `workspace.CurrentCamera.FieldOfView` per Run-Skript/Watch ausgeben, z. B. in Client A
`task.spawn(function() while true do print(os.clock(), workspace.CurrentCamera.FieldOfView) task.wait() end end)` (nur zum Test).
1. **FOV:** In A fliegen, Schub (Standardtaste). Erwartung: FieldOfView steigt von 70 auf 80 (+-1) innerhalb 0,15-0,2 s, bleibt 80 waehrend des Schubs (0,6 s), faellt nach Ende binnen 0,2 s auf 70 (+-1). Kein Wert < 70 oder > 80.
2. **Schub-Serie:** 3x Schub direkt hintereinander: Verlauf stetig (Schritte je Frame <= ca. 1,2 bei 60 FPS), nie ausserhalb 70-80.
3. **Linien:** Schub im Flug und im Bodengang (laufen + Schub) sowie im Segelabstieg: Linien/Partikel hinter dem Charakter nur waehrend des Schubs, danach weg (Selbstansicht ggf. Kamera drehen).
4. **Haken:** Haken im Flug: weisser Trail, sichtbar insgesamt <= 0,3 s. Auch am Boden.
5. **2 Spieler:** In Client B Spieler A beobachten; A macht Schub und Haken. Erwartung: B sieht Linien waehrend A's Schub und den Trail beim Haken (Verzoegerung = Ping, ca. < 0,1 s lokal). Im Explorer von B: `Workspace.<A>.HumanoidRootPart` hat `FlightBoostFx`, `FlightDashFx`; Attribut `FxBoosting` am Character wechselt true/false, `FxDashAt` aendert sich pro Haken.
6. **Respawn/Verlassen:** A respawnen (Reset) und B beobachtet; Server-Explorer: neuer Character ohne alte Fx-Attribute; in B keine Warnings, alte Effekt-Instanzen weg. A verlassen: keine Fehler in B.
7. **Haengen:** Schub waehrend Reset ausloesen, Attribut `FxBoosting` bleibt nie > 2 s `true`.
8. **FPS:** In A 10 s normal fliegen, FPS (Stats-Overlay, Shift+F3) notieren; dann 10 s mit wiederholtem Schub (Haken/Schub-Wechsel). Erwartung: Abweichung <= 5 %. Wiederholen mit B als Beobachter von A.
9. **Console:** In Server und beiden Clients keine Errors/Warnings (aus Fx).
10. **Regeln unveraendert:** Schubenergie/Kosten, Haken-Cooldown und Tempo wie vor T-013 (Fx ist rein kosmetisch).

### Ergebnis pro Kriterium
Alle sieben Akzeptanzkriterien: **nicht im Playtest geprueft** (kein Studio-MCP laut Auftrag). Statisch: `rojo build` fehlerfrei, Asserts in
`FlightConfig`/`CameraConfig` decken Dash-Effektdauer <= 0,3 s und FOV-Spanne ab; FOV-Logik begrenzt rechnerisch auf [BaseFov, BoostFov] mit
Rate 10/0,15 s = 66,7 Grad/s (80 in 0,15 s).

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->

## Review Runde 1 (2026-12-16)
Urteil: **FREIGEGEBEN** (mit Auflage: Playtest nach Prüfanleitung durch Patrick vor dem Merge, siehe unten)

Grundlage: `git diff 57f17be 2b947af`, statische Prüfung jeder geänderten Datei, `rojo build` fehlerfrei,
`git merge-tree --write-tree origin/main HEAD` (origin/main = 0f8dcad) **ohne Konflikte**. Kein Studio-MCP, also kein eigener Playtest.

### Akzeptanzkriterien
| # | Kriterium | Ergebnis | Begründung |
|---|---|---|---|
| 1 | FOV 80 ±1 in ≤ 0,2 s, nach Ende ≤ 0,2 s wieder 70 ±1 | nicht prüfbar (statisch plausibel) | `updateFov` linear mit 66,7 °/s, 79 nach 0,135 s, 71 nach Ende ebenso; läuft in jedem RenderStep der Kamera-Session (auch am Boden/Segelabstieg, Session besteht ab Spawn). |
| 2 | Schub-Ketten: kein Wert ausserhalb 70–80 | nicht prüfbar (statisch erfüllt) | `math.min/max` gegen Ziel, Ziel nur Base/Boost; Boost.Trigger verweigert Schub während Schub, daher sauberer Wechsel ab/auf. Grosses dt wird geklemmt. |
| 3 | Linien nur während Schub (Flug und Boden) | nicht prüfbar | Emitter `Enabled = entry.boosting`, lokal direkt aus `IsBoosting` (gilt für alle Zustände). |
| 4 | Haken-Effekt ≤ 0,3 s | nicht prüfbar (statisch erfüllt) | 0,2 s (IsDashing bzw. Timer) + 0,08 s Trail, per Assert gegen `MaxVisibleDashSeconds` abgesichert. |
| 5 | Spieler B sieht Effekte von A | nicht prüfbar (Weg korrekt) | Server-Attribute `FxBoosting`/`FxDashAt` am Character replizieren; Clients rendern lokal. Spätbeitritt: `readBoost()` nach dem Verbinden liest laufenden Schub. Auto-Reset 2 s greift per Generation, nur wenn Character noch existiert. |
| 6 | FPS-Einbusse ≤ 5 % | nicht prüfbar (statisch unkritisch) | 40/s × 0,35 s ≈ 14 Partikel je boostendem Charakter, bei 8 Spielern ≈ 112. Dazu ein Trail. Vernachlässigbar. |
| 7 | Keine Errors/Warnings | nicht prüfbar | Einziger `warn` bei fehlendem HumanoidRootPart (siehe M7). |

### Prüfung der Schwerpunkte
- **Remote `MovementFxState`:** Typen geprüft (`kind` string, `active` boolean), nur `player.Character` (fremde Charaktere nicht adressierbar), nil-Character/Humanoid und tote Charaktere abgefangen, Token-Bucket 6/4 pro Spieler, auch unbekannte Arten verbrauchen ein Token. Der Zeitstempel kommt vom Server. Höchstens 4 SetAttribute/s je Spieler. Buckets werden bei `PlayerRemoving` entfernt, die `task.delay`-Closures leben ≤ 2 s. Das Remote ist **rein kosmetisch**: Keine Datei liest `FxBoosting`/`FxDashAt` ausser FlightEffects. Kein Einfluss auf Tempo, Energie, Schaden oder Punkte. Der normale Betrieb liegt unter dem Limit: Energie begrenzt auf etwa 1,2 Boost-Meldungen/s plus 1 Haken/s, ein Burst aus 4 Schüben plus Haken passt in 6 + 4/s.
- **Replikation:** korrekt begründet (client-erzeugte Instanzen/Attribute replizieren nicht). Eigener Charakter ohne Serverrunde. Respawn: `attach` ruft `detach` auf, und der neue Character hat keine Alt-Attribute.
- **FOV:** `currentFov` wird in `cleanup` zurückgesetzt, `cleanup` läuft bei Died, CharacterRemoving, AncestryChanged und vor jedem setup. Auf main sind Alt-Toggle (`freeMouse`), MinDistance und Kollision unabhängig. Der Merge in FlightCamera ist sauber, die Logik überschneidet sich nicht.
- **Aufräumen:** Instanzen, Verbindungen und `dashThread` (`task.cancel`) werden pro Charakter getrennt. Spieler-Verbindungen fallen bei `PlayerRemoving` weg. Ein überlappendes `attach` während `WaitForChild` ist über `alive` und die Identitätsprüfung abgesichert. `Observe` liefert eine Abmeldung, und `detach` meldet aktive Zustände mit `false`.
- **Unverändert:** Movement-Module (Boost, Dash, FlightController, GroundMovement, BrakeAndTurn, Descent, FlightInput, TouchButtons/-Joystick) sind nicht angefasst. Damit bleiben A1, W2–W5, K1, T-103/T-105/T-004/T-006/T-007/T-011 und die Eingabe-Pfade T-008–T-010 unverändert. FlightCamera ändert nur das FOV.
- **Konventionen/IP:** `--!strict`, Services oben, keine deprecated APIs, Werte in `FlightConfig.Effects`/`CameraConfig`, Remote zentral. Ownership passt: `src/server/Movement`, `src/client/Movement` und `src/client/Camera` gehören Patrick, die shared-Änderungen sind für den PR-Text dokumentiert. Textur ist nur Roblox-Standard (`rbxasset://textures/particles/smoke_main.dds`). Es gibt keine Original-Namen. Der Scope passt, Sounds und finale VFX fehlen wie vorgesehen.

### Mängel
Kein kritischer und kein wichtiger Mangel.

1. **Kosmetisch** – `src/server/Movement/MovementFxService.luau:53`: Ein „Aus“ von einem gerade gestorbenen Charakter (`Health <= 0`) wird verworfen. Stirbt A mitten im Schub, sehen andere bis zu 2 s Partikel an der Leiche. Vorschlag: `active == false` auch bei totem Humanoid annehmen oder `FxBoosting` bei `Humanoid.Died` serverseitig auf false setzen.
2. **Kosmetisch** – `src/server/Movement/MovementFxService.luau:74`: Ein Exploiter kann bis zu 4 Haken-Effekte/s erzeugen (echt: 1/s wegen `Dash.Cooldown`) und durch erneutes „Boost an“ alle < 2 s Dauer-Schubpartikel zeigen. Das ist nur optische Irreführung, kein Gameplay-Einfluss. Vorschlag: serverseitig Mindestabstand `FlightConfig.Dash.Cooldown` (mit Ping-Toleranz) zwischen Dash-Meldungen. Optional `Boost an` nur annehmen, wenn seit dem letzten `an` mindestens `Boost.Duration` vergangen ist.
3. **Kosmetisch** – `src/client/Movement/FlightEffects.luau:46-48`: Observer laufen synchron. Ein Fehler in einem Folge-Task-Observer bricht `setState` ab, und damit entfällt `remote:FireServer` (Z. 265/275). Vorschlag: Observer per `task.spawn` aufrufen oder zuerst feuern und dann benachrichtigen.
4. **Kosmetisch** – `src/client/Movement/FlightEffects.luau:281`: `Observe` spielt den aktuellen Zustand nicht nach. Ein VFX-Modul, das sich während eines laufenden Schubs anmeldet, sieht diesen Schub erst beim nächsten Wechsel, und `IsActive` braucht einen bekannten Charakter. Für T-107ff reicht das, im Kommentar sollte es aber stehen. Alternativ beim Anmelden für aktive Einträge sofort `callback(..., true)` aufrufen.
5. **Kosmetisch** – `src/shared/Data/CameraConfig.luau:36-37`: Assert `BoostFov < 180`. Roblox klemmt `FieldOfView` auf 1–120. Vorschlag: `<= 120`.
6. **Kosmetisch** – `docs/tasks/T-013-flug-feedback.md:86`: Die Annahme „kein Alt-Toggle-Code“ stimmt nur für die Branch-Basis. Auf main existiert `freeMouse` (LeftAlt). Laut merge-tree ist die FOV-Logik davon unabhängig, die Annahme sollte trotzdem entsprechend korrigiert werden.
7. **Kosmetisch** – `src/client/Movement/FlightEffects.luau:180-185`: Bei aktivem StreamingEnabled kann der HumanoidRootPart eines fernen Charakters fehlen. Dann kommt nach 5 s ein `warn` (Kriterium 7), und die Effekte bleiben für diesen Charakter aus. Streamt der Root aus, verschwinden die lokal angehängten Instanzen und werden nicht neu erzeugt. Bei Arena-Radius 400 und Standard-Streamingradius ist das wenig wahrscheinlich. Vorschlag: im Dev-Place `StreamingEnabled` prüfen und notieren, später ggf. per `ChildAdded`/`Observe` neu anhängen.
8. **Kosmetisch** – `docs/tasks/T-013-flug-feedback.md:99`: Das Mess-Snippet `while true do print(...)` hat keine Abbruchbedingung und flutet die Ausgabe. Vorschlag: `for _ = 1, 120 do ... end`. In der Prüfanleitung fehlen außerdem (a) ein Spätbeitritt-Test (3. Client tritt bei, während A boostet: Partikel sofort sichtbar) und (b) ein Missbrauchstest aus der Client-Konsole: `game.ReplicatedStorage.Remotes.MovementFxState:FireServer(1, "x")` und schnelles Spammen. Erwartung: keine Fehler im Server, höchstens 4 Attributwechsel/s.

### Auflage vor dem Merge
Prüfanleitung Schritte 1–10 im Studio („Start Server“, 2 Clients) durchführen und das Ergebnis pro Kriterium in der Task-Datei nachtragen. Die Mängel 1–8 sind optional und können auch in einem Folge-Task behoben werden.
