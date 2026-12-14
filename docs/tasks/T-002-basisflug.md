# T-002: Gleitflug mit Tastatur (kamerarelativ, Schweben)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-002-basisflug
- **Abhängig von:** T-001
- **GDD-Abschnitt:** docs/design/GDD.md#flug

## Ziel
Der Spieler fliegt nach dem Spawn frei in alle Richtungen: W/A/S/D relativ zur Kamera, Leertaste/Strg zum
Steigen/Sinken. Ohne Eingabe schwebt er auf der Stelle. Grundlage für alle weiteren Flug-Tasks.

## Umfang
- Client-Modul `FlightController`: erzeugt beim Spawn `Attachment`, `LinearVelocity` und `AlignOrientation`
  am HumanoidRootPart; räumt beim Tod/Respawn alles auf (keine verwaisten Verbindungen/Instanzen).
- Schwerkraft wirkt nicht (Humanoid darf nicht laufen/fallen; Weg dazu wählt der implementer, z. B. passender
  Humanoid-Zustand – unter „Umsetzung“ begründen).
- Bewegungsrichtung aus `workspace.CurrentCamera` (Standardkamera reicht; eigene Kamera kommt in T-003).
  Vorwärts folgt der Kamera-Neigung, wenn `FlightConfig.Move.FollowCameraPitch = true` (GDD F5).
- Beschleunigen auf Grundtempo in `Move.AccelTime`, Abbremsen ohne Eingabe in `Move.IdleDecelTime`.
- Charakter dreht sich via `AlignOrientation` zur Flugrichtung, im Stand zur horizontalen Kamerarichtung.
- Eingaben über `ContextActionService` bzw. `UserInputService` mit Tasten aus `InputConfig` – als kleines
  Eingabe-Modul `FlightInput`, das einen Bewegungsvektor + Aktionen liefert. T-008/T-009/T-010 hängen
  Controller und Touch an genau dieses Modul an.
- Öffentliche Schnittstelle für Folge-Tasks: Methode zum Setzen eines Tempo-Overrides für eine Dauer
  (genutzt von Schub, Haken, Bremse) – Form legt der implementer fest, unter „Umsetzung“ dokumentieren.
- Debug-Overlay (nur wenn `FlightConfig.Debug.ShowOverlay`): aktuelles Tempo in Studs/s, Höhe, Zustand.
  Dient zum Messen der Akzeptanzkriterien aller Flug-Tasks.
- Client-Einstieg in `src/client/init.client.luau` startet das Movement-Modul.
- **Nicht** Teil dieses Tasks: eigene Kamera, Schub, Bremse, Kehre, Haken, Controller, Touch, Arena-Grenzen, Server-Prüfung.

## Betroffene Dateien (geplant)
- `src/client/Movement/FlightController.luau` (neu)
- `src/client/Movement/FlightInput.luau` (neu)
- `src/client/Movement/FlightDebugOverlay.luau` (neu)
- `src/client/init.client.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Nach dem Spawn fällt der Spieler nicht; ohne Eingabe bleibt die Höhe 10 s lang auf ±1 Stud konstant.
- [ ] W gedrückt: Overlay zeigt nach ≤ 0,4 s das Grundtempo 60 ±2 Studs/s.
- [ ] W loslassen: Tempo fällt in ≤ 0,7 s auf < 1 Stud/s.
- [ ] Kamera 45° nach oben gerichtet + W: Höhe steigt (Spieler fliegt schräg nach oben). Mit `FollowCameraPitch = false` bleibt die Höhe dabei konstant.
- [ ] Leertaste: Spieler steigt mit 45 ±2 Studs/s; Linke Strg: sinkt mit 45 ±2 Studs/s.
- [ ] A/D bewegen seitlich relativ zur Kamera, S rückwärts – in jeder Kamerarichtung korrekt.
- [ ] Der Charakter zeigt innerhalb von ~0,3 s in Flugrichtung; im Stand in horizontale Kamerarichtung, kein Zittern.
- [ ] Nach Tod (z. B. `Humanoid.Health = 0` per Command Bar) und Respawn funktioniert Fliegen wieder; im Explorer gibt es pro HumanoidRootPart genau eine `LinearVelocity` und eine `AlignOrientation`.
- [ ] Werte im Code kommen ausschliesslich aus `FlightConfig`/`InputConfig` (Reviewer prüft: keine Zahlenliterale für Tempo/Zeiten).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Move.BaseSpeed | 60 Studs/s | Recherche-Vorschlag (Tuning) |
| Move.VerticalSpeed | 45 Studs/s | Planner (Tuning) |
| Move.AccelTime | 0,35 s | Planner (Tuning) |
| Move.IdleDecelTime | 0,6 s | Planner (Tuning) |
| Move.FollowCameraPitch | true | Planner (Tuning, GDD F5) |
| Physics.AlignResponsiveness | 25 | Planner (Tuning) |

---
## Umsetzung
**Geänderte Dateien:** `src/client/Movement/FlightController.luau`, `FlightInput.luau`, `FlightDebugOverlay.luau` (neu), `src/client/init.client.luau`.

**Entscheidungen**
- Schwerkraft: `Humanoid.PlatformStand = true` + `AutoRotate = false`. Kein Laufen/Springen/Aufrichten; die Gravitation wird vom `LinearVelocity` (MaxForce = `Physics.LinearMaxForce`, Soll 0 im Schweben) kompensiert. Rig bleibt intakt.
- Beschleunigung: Vektor-Rampe auf die Zielgeschwindigkeit, Rate `BaseSpeed/AccelTime` bei Eingabe, `BaseSpeed/DecelTime` ohne Eingabe (linear, 60 Studs/s -> 0 in 0,6 s).
- Ausrichtung: `AlignOrientation` (OneAttachment) auf horizontale Flugrichtung, im Stand auf horizontale Kamerarichtung; Charakter bleibt aufrecht (kein Pitch-Kippen).
- Cleanup: bei `Humanoid.Died`, `CharacterRemoving`, Entfernen aus Workspace und vor jedem neuen `setup` werden Verbindungen getrennt und Attachment/LinearVelocity/AlignOrientation/Overlay zerstört.
- Config-Name: Task nennt `Move.IdleDecelTime`, die Config heisst `Move.DecelTime` -> diese wird verwendet.
- Eingabe: `FlightInput.GetMove()` liefert `Vector3(rechts, hoch, vor)`; `FlightInput.IsActionDown(action)` für Folge-Tasks; ignoriert Eingabe bei fokussiertem Textfeld. Nur Tastatur.
- **Schnittstelle Tempo-Override:** `FlightController.SetSpeedOverride(speed, duration, direction?) -> boolean` (Tempo sofort ohne Rampe, Richtung default = aktuelle Blickrichtung, danach normale Rampe), `ClearSpeedOverride()`, `GetSpeed()`.

**Test**
- `rojo build default.project.json` erfolgreich.
- **Studio-MCP war NICHT verfügbar, es wurde KEIN Playtest ausgeführt.** Kein Luau-Linter installiert. Alle Akzeptanzkriterien sind UNVERIFIZIERT.

**Manuelle Prüfanleitung (Rojo verbunden, Play in Studio; Overlay oben links zeigt Tempo/Höhe/Zustand)**
- [ ] Kein Fallen: 10 s ohne Eingabe, Höhe im Overlay notieren; Abweichung <= 1 Stud (in ausreichender Höhe über der Baseplate).
- [ ] W halten: Tempo im Overlay <= 0,4 s auf 60 +-2.
- [ ] W loslassen: Tempo < 1 Stud/s nach <= 0,7 s (Zeitlupe/Video).
- [ ] Kamera ~45° nach oben + W: Höhe steigt. Dann `FollowCameraPitch = false` in `FlightConfig` setzen: Höhe konstant.
- [ ] Leertaste halten: 45 +-2 steigend; Linke Strg: 45 +-2 sinkend.
- [ ] A/D/S in mehreren Kamerarichtungen (90°/180° gedreht): seitlich bzw. rückwärts relativ zur Kamera.
- [ ] Charakter dreht in <= ~0,3 s in Flugrichtung; im Stand zur Kamerarichtung; kein Zittern.
- [ ] Command Bar: `game.Players.LocalPlayer.Character.Humanoid.Health = 0`; nach Respawn fliegen; unter dem neuen HumanoidRootPart genau je 1 `FlightLinearVelocity`, `FlightAlignOrientation`, `FlightAttachment`.
- [ ] Keine Zahlenliterale für Tempo/Zeiten (Code-Review; nur benannte Epsilon-/UI-Konstanten).
- [ ] Output ohne Errors/Warnings.

## Notizen für Planner
- Task-Text nennt `Move.IdleDecelTime`, Config heisst `Move.DecelTime` (Task-Text anpassen).
- Overlay zeigt gemessene `AssemblyLinearVelocity` (Physik-Ist); Kollisionen mit Baseplate verfälschen Messungen, in der Höhe testen.
- Standard-Roblox-Kamera/-Steuerskript bleibt aktiv (T-003 ersetzt Kamera).

## Review
<!-- reviewer -->
## Review (2026-12-14)
Urteil: FREIGEGEBEN – unter Vorbehalt: **kein Kriterium mit Spielverhalten wurde per Playtest geprüft.** Auch in
der Reviewer-Session gab es kein Studio-MCP (und keinen luau-analyze/luau-lsp/selene). Geprüft wurde statisch:
Code gelesen, Logik nachgerechnet, `rojo build` (7.7.1) läuft fehlerfrei. Statisch gibt es keinen Mangel, der
eine Änderung vor dem Merge verlangt. **Vor dem Merge muss ein Mensch die Kriterien 1–8 und 10 in Studio
kurz bestätigen** (Anleitung unten, mit der korrigierten Prüfanleitung).

### Akzeptanzkriterien
- [~] 1 Kein Fallen, Höhe 10 s ±1 – **nicht im Playtest geprüft.** Statisch: `PlatformStand = true` +
  `AutoRotate = false` (FlightController.luau:152-153). Die Soll-Geschwindigkeit 0 mit `MaxForce` 1e6 hebt die
  Schwerkraft eines Standard-Rigs (Grössenordnung 10³) deutlich auf. Ein Absinken im Promillebereich ist bei
  einem Velocity-Constraint möglich, sollte aber unter 0,1 Stud/s und damit im Rahmen liegen.
- [~] 2 W → 60 ±2 in ≤ 0,4 s – **nicht geprüft.** Statisch: Rate `BaseSpeed/AccelTime` = 171,4 Studs/s²
  → 0 auf 60 in 0,35 s (Zeile 114-123). Das Ziel hat bei W allein die Länge 60 (forward ist Einheitsvektor).
- [~] 3 W loslassen → < 1 in ≤ 0,7 s – **nicht geprüft.** Statisch: Rate `BaseSpeed/DecelTime` = 100 Studs/s²
  → 0,6 s linear. Config-Name `DecelTime` statt `IdleDecelTime` ist korrekt begründet.
- [~] 4 Kamera 45° hoch + W steigt; mit `FollowCameraPitch = false` Höhe konstant – **nicht geprüft.** Statisch
  korrekt: forward = `LookVector` bzw. `horizontal(LookVector)` (Zeile 68-72), right immer horizontal.
- [~] 5 Space/LeftCtrl ±45 – **nicht geprüft.** Statisch: `move.Y * VerticalSpeed`, Rampe 0,26 s.
- [~] 6 A/D/S kamerarelativ – **nicht geprüft.** Statisch: `right = horizontal(RightVector)`, S = −forward. Stimmt in jeder Gierrichtung.
- [~] 7 Ausrichtung ~0,3 s, kein Zittern – **nicht geprüft** (hängt von der Physik ab, Responsiveness 25). Statisch:
  Die Ziel-CFrame wird nur bei Richtung ≠ 0 gesetzt, im Stand die horizontale Kamerarichtung. Es gibt keinen
  Vorzeichenwechsel, der Zittern auslösen würde.
- [~] 8 Tod/Respawn, je genau 1 Constraint – **nicht geprüft.** Statisch: `cleanup()` bei `Died`,
  `CharacterRemoving`, `AncestryChanged` und am Anfang von `setup`. Zerstört Verbindungen, Attachment,
  LinearVelocity, AlignOrientation und Overlay. Ein seltenes Rennen ist unten als Mangel 2 vermerkt.
- [x] 9 Keine Zahlenliterale für Tempo/Zeiten – erfüllt. Alle Tempo-, Zeit-, Kraft- und Responsiveness-Werte
  kommen aus `FlightConfig`, die Tasten aus `InputConfig`. Im Controller stehen nur benannte Epsilon-Konstanten.
  Im Overlay sind die Masse benannte Konstanten (siehe klein 7).
- [~] 10 Keine Errors/Warnings – **nicht geprüft** (keine Console, keine Script Analysis). Statisch: alle 4 Dateien
  `--!strict`, nur `task.*`, Services via `game:GetService`, keine deprecated Aufrufe. Mögliche
  Strict-Meldungen siehe klein 6.

Weitere Prüfpunkte:
- Architektur: `LinearVelocity` (World, Vector) + `AlignOrientation` (OneAttachment) am HumanoidRootPart,
  clientseitig. Entspricht CLAUDE.md.
- Ownership: nur `src/client/Movement/` (Patrick, Task-Owner) und der Client-Einstieg laut Task. `src/shared` ist unverändert.
- Sicherheit: keine Remotes, keine Server-Änderung. Die Server-Plausibilität kommt mit T-012 (Scope eingehalten).
- Scope: `GetSpeed`, `ClearSpeedOverride` und `IsActionDown` für alle Aktionen sind kleine, vom Task verlangte
  bzw. direkt dazugehörige Schnittstellen. Kein Mehrbau.
- IP: keine Original-Namen oder -Inhalte.
- Standard-ControlScript: WASD/Space rufen weiter `Humanoid:Move`/`Jump` auf. Unter `PlatformStand` bleibt das
  wirkungslos. Im Playtest zusätzlich prüfen: `Humanoid:GetState()` = `PlatformStanding`, auch während Space gehalten wird.

### Mängel
**kritisch:** keine.

**wichtig:** keine (im Code). Die Prüfanleitung hat aber Lücken, die beim Merge-Playtest stören (Punkt 1).

**klein:**
1. docs/tasks/T-002-basisflug.md, „Manuelle Prüfanleitung“ – unzureichend für die Zeit-Kriterien 2/3/7.
   Das Overlay zeigt nur das momentane Tempo, keine Zeit. „Zeitlupe/Video“ ist kein reproduzierbares Verfahren.
   Ausserdem fehlt der Hinweis: Mit `FollowCameraPitch = true` schaut die Standardkamera schräg von oben auf den
   Charakter, also fliegt W immer leicht abwärts (am Boden in die Baseplate). Vorher mit Space ~50 Studs steigen
   und die Kamera per Rechtsklick waagerecht ziehen. Für Kriterium 8 muss die Command Bar im **Client**-Kontext
   laufen (oder Esc → Reset Character nutzen). Der Explorer muss in der Client-Ansicht geprüft werden.
   Lösung: Mess-Snippet unten in die Anleitung übernehmen.
2. src/client/Movement/FlightController.luau:141-144 – `cleanup()` läuft vor dem möglichen Yield in
   `WaitForChild`. Wenn zwei `setup`-Aufrufe für denselben Charakter sich überlappen (Start-Rennen zwischen
   `task.spawn(setup, player.Character)` Zeile 244 und `CharacterAdded` bei deferred Signals), entstehen zwei
   Constraint-Sätze. Ausserdem bleibt eine Heartbeat-Verbindung verwaist: doppelte Rampe und ein dauerhaftes
   Leck. Das ist unwahrscheinlich, weil `WaitForChild` bei vorhandenen Teilen nicht yieldet.
   Lösung: `cleanup()` nach den `WaitForChild`-Aufrufen ausführen, oder einen Generationszähler führen und nach
   dem Yield abbrechen, wenn `character ~= player.Character`.
3. src/client/Movement/FlightController.luau:219 – Der Default für die Override-Richtung ist `current.facing`
   (nur horizontal). Laut GDD geht Schub „in aktuelle Flugrichtung“. Bei schrägem Flug mit
   `FollowCameraPitch` würde der Default die Neigung verlieren.
   Lösung: Default = `currentVelocity.Unit`, wenn das Tempo > Epsilon ist, sonst `camera.LookVector`. Oder T-004
   übergibt die Richtung immer explizit (dann im Kommentar so festhalten).
4. src/client/Movement/FlightController.luau:214-221 – `speed`/`duration` werden nicht geprüft
   (negativ/NaN → seltsames Verhalten). Es ist eine interne API, daher nur klein.
   Lösung: `assert(duration >= 0 and speed == speed)` o. ä.
5. src/client/Movement/FlightController.luau:81 – Diagonal mit Höhe (W+Space) ergibt √(60²+45²) = 75 Studs/s,
   mit Kamera-Neigung noch mehr Vertikalanteil. Das GDD regelt nur „reine“ Hoch/Runter-Eingabe, also kein
   Verstoss. Es ist aber relevant für das Max-Tempo in T-012.
   Lösung: in den Notizen für den Planner festhalten oder bewusst begrenzen.
6. Nicht prüfbar ohne Script Analysis: `InputConfig.Keyboard[action]` (FlightInput.luau:46, Index mit
   Singleton-Union) und `task.spawn(setup, player.Character)` (FlightController.luau:244, Property-Refinement
   `Model?`) könnten im alten Typprüfer Strict-Warnungen erzeugen. Im Merge-Playtest Script Analysis ansehen.
   Falls nötig: `local character = player.Character; if character then … end` bzw. eine explizite
   Lookup-Tabelle.
7. src/client/Movement/FlightDebugOverlay.luau:37-39 – Die Literale `0.5` und `Color3.new(0, 0, 0)`/`(1, 1, 1)`
   sind reine UI-Kosmetik, aber nicht benannt wie die übrigen Masse (Zeile 9-11).
   Lösung: als `BACKGROUND_TRANSPARENCY`, `BACKGROUND_COLOR`, `TEXT_COLOR` daneben definieren. `Enum.Font` ist
   Legacy (`FontFace` ist der Nachfolger), aber nicht deprecated.
8. Hinweis für Tester/Planner (kein Code-Mangel): LeftCtrl als Sinken-Taste kann in Studio zusammen mit
   Tasten Studio-Shortcuts auslösen (Ctrl+S, Ctrl+D). LeftShift (Schub, T-004) ist standardmässig die
   Shift-Lock-Taste der Roblox-Kamera. Bei T-003/T-004 bzw. GDD F4 berücksichtigen.

### Für den Menschen vor dem Merge
Rojo verbunden, Play. Command Bar auf **Client** stellen, dann einfügen. Das Snippet loggt nach jedem
Drücken/Loslassen einer Flugtaste 1 s lang Zeit, Tempo und Höhe in die Output-Konsole und trennt sich nach 60 s:
```
local UIS=game:GetService("UserInputService") local RS=game:GetService("RunService") local r=game.Players.LocalPlayer.Character.HumanoidRootPart local t0 local keys={[Enum.KeyCode.W]=true,[Enum.KeyCode.Space]=true,[Enum.KeyCode.LeftControl]=true} local function mark(i) if keys[i.KeyCode] then t0=os.clock() print("--- "..i.KeyCode.Name) end end local a=UIS.InputBegan:Connect(mark) local b=UIS.InputEnded:Connect(mark) local h=RS.Heartbeat:Connect(function() if t0 and os.clock()-t0<1 then print(string.format("t=%.3f v=%.1f vy=%.1f y=%.1f",os.clock()-t0,r.AssemblyLinearVelocity.Magnitude,r.AssemblyLinearVelocity.Y,r.Position.Y)) end end) task.delay(60,function() a:Disconnect() b:Disconnect() h:Disconnect() end)
```
Ablauf:
1. Space ~1 s halten (Kriterium 5: vy ≈ +45), dann loslassen und 10 s warten (Kriterium 1: y bleibt ±1).
2. Kamera waagerecht ziehen, dann W halten (Kriterium 2: v ≥ 58 bei t ≤ 0,4), W loslassen (Kriterium 3: v < 1 bei t ≤ 0,7).
3. LeftCtrl halten (vy ≈ −45).
4. Kriterium 4: `FollowCameraPitch = false` nur lokal setzen, prüfen und **nicht committen**.
5. Kriterium 8: Esc → Reset Character. Danach im Client-Explorer unter HumanoidRootPart je genau 1
   `FlightAttachment`/`FlightLinearVelocity`/`FlightAlignOrientation` sehen.
6. Script Analysis für die 4 Dateien ansehen und die Console prüfen (Kriterium 10).
