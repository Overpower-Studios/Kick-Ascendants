# T-101: Bodengang und Abheben (Zustände + Doppeltipp)

- **Status:** in-arbeit
- **Owner:** Patrick
- **Branch:** feature/T-101-bodengang-abheben
- **Abhängig von:** T-002 (gemerged), T-003 (PR #4 – erst nach dessen Merge beginnen, gleiche Dateien `init.client.luau`/Kamera), T-104 (Schwung-Kern)
- **GDD-Abschnitt:** docs/design/GDD.md#bewegungszustände

## Ziel
Der Spieler startet am Boden, läuft und springt normal und hebt per Doppeltipp der Leertaste mit einem kleinen
Sprung in den Flug ab. Ein weiterer Doppeltipp im Flug bringt ihn zurück in den Bodengang (in diesem Task noch
ohne Segelabstieg – er fällt einfach; der Segelabstieg kommt in T-102).

## Umfang
- Neues Client-Modul `MovementState`: hält den Zustand (`"Ground" | "Flight" | "Descent"`; `Descent` wird
  erst in T-102 benutzt), setzt das lokale LocalPlayer-Attribut `FlightConfig.Attributes.MovementState`
  (Wert = Code-ID) und bietet ein Änderungs-Signal für andere Module (Form legt der implementer fest,
  unter „Umsetzung“ dokumentieren). Dient T-004/T-006/T-007/T-010/T-011/T-102 als einzige Zustandsquelle.
- `FlightController` umbauen: Die Constraints werden beim Spawn einmal angelegt, aber nur im Zustand `Flight`
  aktiviert (`Enabled`); `PlatformStand`/`AutoRotate` werden je Zustand umgeschaltet. Im `Ground` läuft keine Flug-Rampe.
- **Bodengang:** Roblox-Standard-Steuerung (PlayerModule-Controls) wird deaktiviert; Laufen läuft über unser
  `FlightInput.GetMove()` → horizontale, kamerarelative Richtung → `Humanoid:Move`. `Humanoid.WalkSpeed` und
  `JumpHeight` (mit `UseJumpPower = false`) aus `FlightConfig.Walk`. Einzeltipp Leertaste = Sprung.
  Grund: Controller (T-008) und Touch (T-009) hängen sich so an dieselbe Eingabe wie Tastatur.
  **Vorläufig ohne Trägheit** – das schwungbasierte Laufen (GDD „Schwung bleibt erhalten“) ersetzt `Humanoid:Move`
  in T-105. Deshalb hier nur die einfachste Lösung, keine eigene Trägheits-Logik bauen.
- **Doppeltipp-Erkennung** in `FlightInput`: zwei Drücke der `Ascend`-Taste mit Abstand ≤ `InputConfig.DoubleTapWindow`
  → Ereignis „ToggleFlight“. Nach einem erkannten Doppeltipp zählt der nächste Druck wieder als erster Tipp
  (dreifaches Tippen schaltet nur einmal). Keine Erkennung, solange ein Textfeld/Chat fokussiert ist.
  Einzeltipp-Funktion (Sprung bzw. Steigen) wird **nicht** verzögert (Annahme GDD F9).
  Die Erkennung hängt an der **Aktion** `Ascend`, nicht an der Taste: Controller-A (T-008) und der Touch-
  Sprungbutton (T-010) melden nur „Ascend gedrückt“ und bekommen den Doppeltipp damit automatisch (GDD F13, entschieden).
- **Abheben** (Ground → Flight) mit Schwung: `currentVelocity` startet bei der **waagrechten Ist-Geschwindigkeit**
  des Charakters (Lauf-Schwung bleibt). Dazu kommt ein als Impuls markierter Aufwärtsanteil
  `Takeoff.HopHeight / Takeoff.HopDuration` für `Takeoff.HopDuration`; danach läuft alles über die normale
  Flug-Rampe weiter (Schweben bzw. Eingabe). Der Aufwärtsanteil darf den waagrechten nicht überschreiben –
  `SetSpeedOverride` in der heutigen Form (ganzer Vektor) passt dafür nur, wenn die Richtung den waagrechten Anteil
  enthält; Weg wählt der implementer mit den Mitteln aus T-104, unter „Umsetzung“ dokumentieren.
- **Flight → Ground (vorläufig):** Doppeltipp im Flug → Zustand Ground, Constraints aus, Spieler fällt mit
  normaler Schwerkraft und läuft nach der Landung. T-102 ersetzt das in grosser Höhe durch den Segelabstieg,
  T-105 ergänzt den waagrechten Schwung am Boden.
- Spawn-Zustand aus `FlightConfig.States.StartState` (entschieden, GDD F14: `"Ground"`).
- Debug-Overlay zeigt den Zustand (Code-ID).
- Neue Config-Werte (shared, im PR erwähnen): `FlightConfig.Walk`, `FlightConfig.Takeoff`, `FlightConfig.States.StartState`,
  `FlightConfig.Attributes.MovementState`, `InputConfig.DoubleTapWindow`.
- **Nicht** Teil dieses Tasks: Segelabstieg und Auffangen (T-102), Doppeltipp auf Controller/Touch (T-008/T-010),
  Verhalten von Schub/Haken/Kehre/Bremse je Zustand (jeweils in T-004/T-006/T-007), Animationen.
- Hinweis: Auf Touch-Geräten gibt es nach diesem Task bis T-009 keine Laufsteuerung (Standard-Controls sind aus) – bekannt und akzeptiert.

## Betroffene Dateien (geplant)
- `src/client/Movement/MovementState.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightInput.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/client/init.client.luau` (falls Startreihenfolge angepasst werden muss)
- `src/shared/Data/FlightConfig.luau`, `src/shared/Data/InputConfig.luau` (shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar; Testplatz: Baseplate)
- [ ] Nach dem Spawn steht der Spieler auf dem Boden; Overlay und Attribut `MovementState` zeigen `Ground`.
- [ ] Mit Fabians Match/Respawn (T-017/T-018, gemerged): Der Spieler erscheint auf der 10×10-Spawn-Plattform seines Teams (≈ 100 Studs hoch), steht dort im Zustand `Ground` (fällt nicht durch, rutscht nicht), auch nach Tod + Respawn und nach dem Zyklusstart (`Countdown`). Doppeltipp hebt von der Plattform ab.
- [ ] W am Boden: horizontales Tempo 16 ±1 Studs/s, Richtung = horizontale Kamerarichtung; Kamera steil nach oben + W hebt den Spieler **nicht** an.
- [ ] Einzeltipp Leertaste am Boden: normaler Sprung, Scheitelhöhe 7,2 ±1 Studs über Startposition, danach Landung, Zustand bleibt `Ground`.
- [ ] Doppeltipp Leertaste (Abstand < 0,3 s): spätestens 0,1 s nach dem zweiten Tipp ist der Zustand `Flight`; der Charakter steigt in ≤ 0,35 s um 6 ±1,5 Studs über die Höhe beim zweiten Tipp und schwebt danach (Höhe 5 s lang ±1 Stud konstant).
- [ ] Abheben aus vollem Lauf (W gehalten, 16 Studs/s): im ersten Frame im `Flight` ist das waagrechte Tempo ≥ 14 Studs/s (kein Stopp), danach steigt es stetig auf das Flug-Tempo; Sprung-Zähler (T-104) bleibt 0 (der Abheb-Sprung ist als Impuls markiert).
- [ ] Zwei Tipps mit 0,5 s Abstand: kein Flug (Zustand bleibt `Ground`).
- [ ] Drei schnelle Tipps (< 0,3 s Abstand): genau ein Zustandswechsel.
- [ ] Im Flug gelten die Messwerte aus T-002 weiter (Stichprobe: W 60 ±2 Studs/s, Leertaste halten 45 ±2 Studs/s steigend).
- [ ] Doppeltipp im Flug: Zustand `Ground`, Spieler fällt mit Schwerkraft, landet und kann sofort laufen.
- [ ] Im `Ground` sind `FlightLinearVelocity` und `FlightAlignOrientation` deaktiviert (`Enabled = false`) und `Humanoid.PlatformStand = false`; im `Flight` aktiviert und `PlatformStand = true`. Pro HumanoidRootPart existiert je genau eine Instanz, auch nach 10 Wechseln.
- [ ] Leertaste im Chat-Eingabefeld (mehrfach schnell) löst weder Sprung noch Zustandswechsel aus.
- [ ] Respawn: Zustand = `States.StartState`. Mit `StartState = "Flight"` (lokal testen, nicht committen) spawnt der Spieler schwebend.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte (alle Tuning)
| Wert | Start | Quelle |
|---|---|---|
| FlightConfig.Walk.Speed | 16 Studs/s | Planner (Roblox-Standard als Start) |
| FlightConfig.Walk.JumpHeight | 7,2 Studs | Planner (Roblox-Standard als Start; muss < `Descent.MinHeight` bleiben, siehe T-102) |
| FlightConfig.Takeoff.HopHeight | 6 Studs | Planner |
| FlightConfig.Takeoff.HopDuration | 0,25 s | Planner |
| FlightConfig.States.StartState | "Ground" | entschieden (GDD F14) |
| FlightConfig.Attributes.MovementState | "MovementState" | Attribut-Name |
| InputConfig.DoubleTapWindow | 0,3 s | Planner |

---
## Umsetzung
**Stand: umgesetzt, NICHT im Playtest geprüft.** Es gab kein Studio-MCP und keinen Studio-Zugriff. Verifiziert ist nur:
`rojo build default.project.json` läuft fehlerfrei. Keine Script Analysis (Luau-Typecheck) gelaufen. Alle Kriterien unten
sind **ungeprüft** und brauchen den manuellen Playtest nach der Prüfanleitung.

### Geänderte Dateien
- `src/client/Movement/MovementState.luau` (neu)
- `src/client/Movement/FlightController.luau` – Constraints beim Spawn einmal angelegt, aber deaktiviert; neue Funktionen
  `SetActive`, `OnSession`; Ground-Zweig in `step` (keine Rampe, nur Overlay); Provider bekommt `(dt, inputTarget, inputMaxRate)`;
  `SetSpeedOverride/BlendFromCurrent/ApplyImpulse/DebugInjectUnflaggedJump` geben im Ground `false` zurück;
  Nutzungsvertrag-Kommentar an `BlendFromCurrent` (T-104 Review S1)
- `src/client/Movement/FlightInput.luau` – Doppeltipp-Erkennung (`NotifyActionPressed`, `OnToggleFlight`, `Start`)
- `src/client/Movement/FlightDebugOverlay.luau` – Zeile „Bewegung: <Code-ID>“
- `src/client/Movement/FlightDebugTools.luau` – automatische Abheb-Aufzeichnung (Output) bei Ground → Flight
- `src/client/init.client.luau` – `MovementState.Start()` vor `FlightController.Start()`
- **shared (im PR-Text erwähnen):** `src/shared/Data/FlightConfig.luau` (`Walk`, `Takeoff`, `States.StartState`,
  `Attributes.MovementState`, `Debug.TakeoffMeasureSeconds`), `src/shared/Data/InputConfig.luau` (`DoubleTapWindow`)
- Fabians Code (`src/server/*`, `Remotes.luau`) nicht verändert, nur gelesen (Spawn per `PivotTo` auf die Plattform).

### Lösungen
**Zustandsquelle / Signal-Form:** `MovementState.Get()`, `Is(state)`, `OnChanged(callback(neu, alt)) -> disconnect`
(synchrone Rückrufe im Frame des Wechsels, kein BindableEvent), lokales Attribut `LocalPlayer:GetAttribute("MovementState")`.
`RequestToggle()` ist die Doppeltipp-Wirkung (nur Zustands-Module rufen es).

**Provider-Slot (für T-102/T-105):** `MovementState` ist der einzige Aufrufer von `FlightController.SetTargetProvider` und
installiert einen Dispatcher. Zustands-Module registrieren sich mit `MovementState.RegisterStateProvider("Descent", provider)`;
pro Zustand ein Provider, der Dispatcher wählt nach aktuellem Zustand (Ground: nil). Provider-Signatur jetzt
`(dt, inputTarget, inputMaxRate) -> TargetSpec?`, damit ein Provider die Eingabe ergänzen kann.
Zustandswechsel: `FlightController.SetActive(active, label, initialVelocity?)` (Ground = false). Für T-102 (Flight → Descent):
`SetActive(true, "Descent")` ohne `initialVelocity` behält `currentVelocity`; danach `BlendFromCurrent(d)` im selben Frame.
`FlightController.OnSession(cb)` meldet Respawn/Tod (`active=false` bei Ende).

**Abheben ohne Überschreiben des Waagrechten:** `SetSpeedOverride` passt nicht (ersetzt den ganzen Vektor, hält konstant).
Stattdessen: `SetActive(true, "Flight", Vector3(Ist.X, 0, Ist.Z) + Y * HopHeight/HopDuration)` startet `currentVelocity`
als Impuls (Sprung-Zähler bleibt 0). Der Dispatcher addiert im Flight-Provider (`hopSpec`) `+Y * Hop-Tempo` auf das Eingabe-Ziel;
die Horizontale rampt normal vom Lauftempo auf das Flugziel. Der Anstieg endet, sobald bisherige Höhe + Auslauf
(Rampe vom Hop-Tempo auf das Eingabe-Ziel, aus Vektorabstand/Rate berechnet) `HopHeight` erreichen, spätestens nach
`HopDuration`. Grund: Ohne diese Rechnung treibt die Auslauf-Rampe den Sprung auf 7,7–8,9 Studs. `HopDuration` ist damit
Obergrenze und Tempo-Basis (Hop-Tempo = HopHeight/HopDuration), nicht die tatsächliche Dauer (rechnerisch ca. 0,12–0,17 s).
Erwartete Gesamtdauer bis Scheitel ca. 0,33–0,36 s (rechnerisch, ungemessen; Kriterium „in ≤ 0,35 s“ ist knapp).

**Bodengang:** `PlayerModule:GetControls():Disable()`; `RenderStep` (nach der Kamera) → `Humanoid:Move(kamerarelative horizontale
Richtung)`; `Humanoid.Jump = Ascend gedrückt` (Einzeltipp/Halten = Sprung, kein Textfeld-Fokus). WalkSpeed/JumpHeight
(`UseJumpPower = false`) werden bei Session-Start gesetzt. Keine Trägheit (T-105).

**Flight → Ground:** Constraints aus, `PlatformStand = false`, `AutoRotate = true`, Soll-Geschwindigkeit wird als
`AssemblyLinearVelocity` übergeben (Schwung bleibt, danach normale Physik/Schwerkraft).

**Doppeltipp:** an der Aktion `Ascend` (`FlightInput.NotifyActionPressed("Ascend")`; Tastatur ist verdrahtet, T-008/T-010 rufen
dieselbe Funktion). Abstand ≤ `DoubleTapWindow`; nach Erkennung zählt der nächste Druck wieder als erster Tipp; bei
fokussiertem Textfeld wird die Erkennung zurückgesetzt. Einzeltipp-Funktion wird nicht verzögert.

### Prüfanleitung (manuell, Studio)
Vorbereitung: Rojo laufen lassen, Dev-Place verbunden, **Play neu starten** (Config-Änderungen wirken erst dann), Reiter
**Test**, Command Bar im **Client**-Kontext. Das Overlay (oben links) zeigt Tempo, Höhe, `Bewegung: <Code-ID>`, Sprünge.
Output-Fenster offen lassen. Wert des Attributs: `print(game.Players.LocalPlayer:GetAttribute("MovementState"))` (Client-Kontext).
Bei jedem Abheben (Ground → Flight) schreibt das Debug-Tool automatisch `[Messung Abheben]` (6 s, Zeile alle 0,1 s mit
Höhe relativ zum Wechsel, waagrechtem Soll/Ist, vertikalem Soll/Ist, am Ende Auswertung). t=0 ist der Zustandswechsel.
Debug-Tasten (Numpad, nur im Flug wirksam): Num1 Override, Num2 unmarkierter Sprung, Num3 Blend, Num4 Messung, P Zähler zurücksetzen.

1. **Spawn Ground:** Play. Overlay `Bewegung: Ground`, Attribut `Ground`, Charakter steht. Kamerablick steil nach oben, kurz warten: bleibt stehen.
2. **Spawn-Plattform (Fabian, T-017/T-018):** Mit Team-Spawn spielen: Spieler steht auf der Plattform (Overlay Höhe ≈ 100), `Ground`, rutscht/fällt nicht durch.
   Tod provozieren (Command Bar Client: `game.Players.LocalPlayer.Character.Humanoid.Health = 0`), nach Respawn gleiche Prüfung. Zyklusstart/Countdown abwarten bzw. auslösen, dann erneut prüfen. Doppeltipp auf der Plattform hebt ab.
3. **Laufen:** W halten, Overlay-Tempo 16 ±1 (auf ebener Fläche). Richtung = Kamerarichtung. Kamera steil nach oben + W: Höhe im Overlay steigt nicht.
4. **Einzeltipp:** Auf der Baseplate Höhe im Overlay merken, Leertaste einmal tippen, höchsten Overlay-Wert ablesen (oder Screenshot-Serie): Anstieg 7,2 ±1. Landung, `Ground`.
5. **Doppeltipp:** Leertaste zweimal schnell (< 0,3 s). Overlay sofort `Flight` (Wechsel läuft synchron im Eingabe-Ereignis, Tipp → Zustand ≈ 0 s). Aus dem `[Messung Abheben]`-Log: Höhe bei t ≤ 0,35 = 6 ±1,5; danach Schweben; „Schwebe-Schwankung (t ≥ 1 s)“ ≤ 2 Studs (Kriterium: Höhe 5 s lang ±1 Stud konstant, also Spanne ≤ 2) – die Aufzeichnung läuft 6 s.
6. **Abheben aus vollem Lauf:** Auf der Baseplate W halten, nach 1 s Leertaste doppelt tippen, W weiter halten. Log: „waagr. Soll im ersten Frame“ ≥ 14; Soll steigt danach stetig auf 60. Overlay `Sprünge` bleibt 0 (vorher P drücken).
7. **0,5 s Abstand:** zwei Tipps langsam (ca. 0,5 s): Zustand bleibt `Ground` (zwei Sprünge).
8. **Dreifach:** drei schnelle Tipps: genau ein Wechsel (`Flight`; Output zeigt genau eine `[Messung Abheben]`-Zeile; vierter/fünfter Tipp separat testen: Tipp 1+2 = Wechsel, Tipp 3 = erster Tipp).
9. **Flug-Messwerte:** im Flug W halten: Overlay-Tempo 60 ±2. Leertaste halten: 45 ±2 steigend.
10. **Flight → Ground:** im Flug Leertaste doppelt tippen: Overlay `Ground`, Charakter fällt, landet, W läuft sofort.
11. **Instanzen/Flags:** Command Bar (Client): `local r = game.Players.LocalPlayer.Character.HumanoidRootPart; print(r.FlightLinearVelocity.Enabled, r.FlightAlignOrientation.Enabled, game.Players.LocalPlayer.Character.Humanoid.PlatformStand)`
    → am Boden `false false false`, im Flug `true true true`. Zehnmal wechseln, danach `local n=0 for _,c in r:GetChildren() do if c.Name=="FlightLinearVelocity" or c.Name=="FlightAlignOrientation" then n+=1 end end print(n)` → 2.
12. **Chat:** `/`-Taste öffnet Chat, dort Leertaste mehrfach schnell tippen (Text im Feld): weder Sprung noch Wechsel.
13. **StartState:** In `src/shared/Data/FlightConfig.luau` lokal `StartState = "Flight"` setzen (nicht committen), Play neu starten: Spieler spawnt schwebend, Overlay `Flight`. Zurück auf `"Ground"`, Respawn zeigt `Ground`.
14. **Console:** Während 1–13 keine Errors/Warnings (insbesondere keine `MovementState:`/`FlightInput:`/`FlightController:`-Warnungen).

### Ergebnis pro Kriterium
Alle 14 Kriterien: **nicht im Playtest geprüft** (kein Studio-Zugriff). Statisch nachgerechnet: Abheb-Höhe (siehe oben, Randfall
„≤ 0,35 s“ knapp), Sprung-Zähler (Start und Hop-Tempo als Impuls, Auslauf-Rampe 100–171 Studs/s² < 600).

### Risiken / Hinweise für den Prüfer
- Das Verhalten von `PlayerModule:GetControls():Disable()` über Respawn und die Reihenfolge `RenderStep`/Kamera sind nur gelesen, nicht geprüft.
- Wenn ein Gui-Element Leertaste als `gameProcessed` schluckt, wird der Doppeltipp dort nicht erkannt (gewollt bei Chat).
- Touch: bis T-009 keine Laufsteuerung (bekannt).

## Notizen für Planner
# T-003: Flugkamera (Schulterkamera, Maussteuerung)

- **Status:** in-arbeit
- **Owner:** Patrick
- **Branch:** feature/T-003-flugkamera
- **Abhängig von:** T-002
- **GDD-Abschnitt:** docs/design/GDD.md#kamera

## Ziel
Der Spieler sieht über die Schulter in Flugrichtung und dreht die Kamera direkt mit der Maus, ohne
Rechtsklick halten zu müssen. Weil die Flugrichtung kamerarelativ ist, lenkt die Maus damit den Flug.

## Umfang
- Client-Modul `FlightCamera` (`CameraType = Scriptable`), Aktualisierung per `RunService:BindToRenderStep`
  mit Priorität `Enum.RenderPriority.Camera`.
- Yaw/Pitch-Zustand im Modul; Pitch auf ±`CameraConfig.PitchLimit` begrenzt.
- Maus: `MouseBehavior = LockCenter` im Flug, Mauszeiger ausgeblendet; Drehung = Mausdelta × `MouseSensitivity`.
- Position: HumanoidRootPart + Schulter-Versatz, Abstand `Distance`; Raycast vom Charakter zur Kamera,
  bei Hindernis Kamera davor setzen (`CollisionPadding`), Charakter vom Raycast ausgeschlossen.
- Schnittstelle für Folge-Tasks: Drehung um einen Winkel hinzufügen (für Kehre, T-006) und Eingabe-Deltas
  von Stick/Touch einspeisen (T-008/T-009). Form legt der implementer fest, unter „Umsetzung“ dokumentieren.
- Escape/Menü öffnen gibt den Mauszeiger frei; zurück im Spiel wieder gesperrt.
- **Nicht** Teil dieses Tasks: FOV-Effekte (T-013), Zielerfassung/Lock-on (Kampf-Feature), Controller/Touch-Eingabe.

## Betroffene Dateien (geplant)
- `src/client/Camera/FlightCamera.luau` (neu)
- `src/client/Movement/FlightController.luau` (Richtung aus der neuen Kamera lesen, falls nötig)
- `src/client/init.client.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Mausbewegung dreht die Kamera ohne gedrückte Taste; Mauszeiger ist im Flug unsichtbar und zentriert.
- [ ] 360° Drehung um die Hochachse ist ohne Absetzen möglich; Neigung stoppt bei ±80° (kein Überschlag).
- [ ] Kamera-Abstand zum Charakter beträgt im freien Raum 14 ±0,5 Studs, Charakter ist rechts-unterhalb der Bildmitte sichtbar.
- [ ] Fliegt der Spieler mit dem Rücken an eine Wand, schiebt sich die Kamera vor die Wand (sie zeigt nie das Innere einer Wand).
- [ ] W fliegt immer in Richtung Bildmitte (Fadenkreuz-Richtung) – geprüft in 4 verschiedenen Blickrichtungen.
- [ ] Escape öffnet das Roblox-Menü mit sichtbarem Mauszeiger; nach Schliessen ist der Zeiger wieder gesperrt.
- [ ] Nach Respawn funktioniert die Kamera sofort wieder, keine doppelten RenderStep-Bindungen (Name der Bindung eindeutig, beim Aufräumen gelöst).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CameraConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Distance | 14 Studs | Planner (Tuning) |
| ShoulderOffset | (2, 2, 0) | Planner (Tuning) |
| PitchLimit | 80° | Planner (Tuning) |
| MouseSensitivity | 0,3 °/Pixel | Planner (Tuning) |
| CollisionPadding | 0,5 Studs | Planner (Tuning) |

---

## Umsetzung
**Wichtig: NICHT im Playtest geprüft.** Kein Studio-MCP verfügbar. Geprüft wurde nur `rojo build default.project.json` (erfolgreich, keine Syntax-/Projektfehler auf Rojo-Ebene). Alle Kriterien unten sind **ungeprüft** und brauchen die manuelle Prüfung durch einen Menschen.

### Geänderte Dateien
- `src/client/Camera/FlightCamera.luau` (neu): Modul mit `Start()` und `AddRotation(yawDeg, pitchDeg)`.
- `src/client/init.client.luau`: startet `FlightCamera.Start()` vor `FlightController.Start()`.
- `src/shared/Data/CameraConfig.luau` (shared, im PR erwähnen): neue Werte `CollisionPadding = 0.5` (Kugelradius) und `MinDistance = 1.5`; Kommentare zu ShoulderOffset präzisiert.
- `default.project.json` (projektweit, **nicht** Fabians/Patricks Bereich, im PR erwähnen): `StarterPlayer.EnableMouseLockOption = false`, damit der Roblox-Shift-Lock-Schalter und die Standard-Shift-Bindung nicht mehr existieren und Shift für Schub frei ist. (Die Property heißt in Rojo `EnableMouseLockOption`; `rojo build` ist ok.)
- `src/client/Movement/FlightController.luau`: **nicht geändert.** Er liest `workspace.CurrentCamera.CFrame` in Heartbeat; die Kamera setzt den CFrame im Render-Schritt, also immer aktuell. Der LookVector ist die Fadenkreuz-Richtung; W fliegt **parallel** dazu (der Schulter-Versatz bleibt bestehen, der Charakter bleibt an derselben Bildschirmposition).

### Design
- Namen der Config-Werte weichen vom Task ab (so in T-001 umgesetzt): `MaxPitchDegrees` (statt PitchLimit), `ShoulderOffsetRight`/`ShoulderOffsetUp` (statt ShoulderOffset).
- Position: `Wurzel + R(pitch,yaw) * (-ShoulderOffsetRight, ShoulderOffsetUp, Distance)`. Kamera links-oberhalb, Charakter erscheint rechts-unterhalb der Bildmitte. Tatsächlicher Abstand sqrt(2²+2²+14²) = 14,28 Studs (innerhalb 14 ±0,5).
- Kollision (Review W1): `workspace:Spherecast` Wurzel → Wunschposition mit Radius `CollisionPadding`, Charakter ausgeschlossen, `RespectCanCollide = true`; Kamera auf den Kugelmittelpunkt der Trefferposition, mindestens `MinDistance` vom Charakter (K3, Kamera nie im eigenen Körper). CanCollide=false-Teile blockieren nicht. Ungeprüft: Verhalten, wenn die Kugel schon im Startpunkt ein Teil berührt (Ergebnis dann Distanz 0 -> MinDistance).
- Maus: jedes Frame `LockCenter` + `MouseIconEnabled=false`. Zeiger frei und keine Drehung bei offenem Roblox-Menü (`GuiService.MenuIsOpen`), fokussiertem Textfeld (`GetFocusedTextBox`) oder fokussierter TextChatService-Eingabe (`ChatInputBarConfiguration.IsFocused`, K7; **ungeprüftes Risiko**, ob das den Chat sicher erkennt). Nach dem Sperren werden Mausdeltas verworfen, bis `MouseBehavior == LockCenter` plus `MOUSE_SETTLE_FRAMES` (2) Frames (K6).
- Shift-Lock: Standardkamera durch `Scriptable` ersetzt, zusätzlich `EnableMouseLockOption = false` (K1).
- Render-Priorität `Enum.RenderPriority.Camera.Value + 1` als Konstante `RENDER_PRIORITY` (K2), läuft nach dem Standard-CameraModule.
- Lebenszyklus: Eine Sitzung pro Charakter. Nach den `WaitForChild` wird geprüft, ob `player.Character == character` noch gilt (sonst Abbruch), dann `cleanup()` direkt vor dem Anlegen (K4). `cleanup` löst die Bindung `KickAscendantsFlightCamera`, trennt Verbindungen, gibt die Maus frei und setzt CameraType auf Custom. Pro Frame wird `Scriptable` erzwungen.
- Schnittstelle: `FlightCamera.AddRotation(yawDegrees, pitchDegrees): boolean` (Yaw + = rechts, Pitch + = hoch, geklemmt auf ±MaxPitchDegrees) – für Kehre (T-006) und Stick/Touch (T-008/T-009: Aufrufer rechnet Stick × GamepadTurnSpeed × dt bzw. Pixel × TouchSensitivity in Grad um). `GetLookVector()` entfernt (K9).

### Manuelle Prüfanleitung
Vorbereitung: `rojo serve`, Plugin in Studio verbinden, **Play (F5) neu starten** nach jeder Config- oder Codeänderung (Module werden beim Start gecacht). Für Command-Bar-Prints den Client-Kontext wählen: im Studio-Reiter **Test** den Button „Current: Server/Client“ auf **Client** stellen (während des Playtests), sonst sieht man den Server-Zustand. Zum Testen im Edit-Modus Testgeometrie bauen (anchored, CanCollide an): eine große Wand, eine Wand mit freier Kante (Ecke), eine Decke, evtl. flache Wand.

1. **Maus dreht ohne Taste / Zeiger unsichtbar und zentriert:** Play, Maus bewegen ohne Taste. Erwartung: Ansicht dreht sofort; Zeiger nicht sichtbar. Maus rechts = Blick rechts, Maus hoch = Blick nach oben.
2. **360° und Pitch ±80°:** Maus mehrfach in eine Richtung wischen, volle Umdrehungen ohne Absetzen. Maus nach oben/unten ziehen: Blick stoppt bei ca. 80°, kein Überschlag. Optional Client-Command-Bar: `print(math.deg(math.asin(workspace.CurrentCamera.CFrame.LookVector.Y)))` ≈ ±80 am Anschlag.
3. **Abstand 14 ±0,5 und Charakter rechts-unterhalb:** im freien Raum (Höhe >20, weit von Wänden), Client-Command-Bar: `print((workspace.CurrentCamera.CFrame.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude)`. Erwartung ≈ 14,28. Sichtprüfung: Charakter rechts und unterhalb der Bildmitte.
4. **Wand und Hindernisse:** (a) Mit dem Rücken zu einer Wand fliegen, bis die Kamera hineinragen würde: Kamera schiebt sich davor, nie Wandinneres sichtbar. (b) Wand im flachen Winkel (Kamera schräg zur Wand drehen, entlang der Wand fliegen): kein Wandinneres in den Bildecken. (c) An einer Kante/Ecke vorbeifliegen: kein Hineinragen, kein starkes Zittern. (d) Unter einer Decke fliegen und steil nach oben schauen: Kamera bleibt unter der Decke. (e) Nahe am Boden (wenige Studs) steil nach oben schauen: Kamera zeigt nie das Innere der Baseplate. (f) Bei sehr nahem Hindernis ist die Kamera mindestens 1,5 Studs vom Charakter entfernt (Distanz-Print aus Schritt 3).
5. **W = Fadenkreuz-Richtung:** In 4 Blickrichtungen (z. B. Norden, Osten, hoch, runter) W halten. Erwartung: Der Charakter fliegt **parallel** zur Blickrichtung (Richtung der Bildmitte); er bleibt dabei an derselben Bildschirmposition (rechts-unterhalb), kein Abdriften nach unten/seitlich, kein Verschieben auf dem Bildschirm.
6. **Escape und Shift-Lock:** Esc: Roblox-Menü offen, Zeiger sichtbar und frei, Kamera dreht nicht. Menü schließen: Zeiger wieder gesperrt, Kamera dreht ohne Sprung/Ruck (beim Schließen auf einen Ruck achten, K6). Shift-Lock: In den Roblox-Einstellungen (Esc → Settings) darf kein „Shift Lock Switch“ mehr angeboten sein bzw. LeftShift darf keine Kameraänderung auslösen.
7. **Chat-Fokus:** „/“ drücken (oder auf das Chatfeld klicken): Zeiger wird frei, Kamera dreht nicht; nach Enter/Esc wieder gesperrt. Falls nicht: als Fehler melden (K7-Risiko).
8. **Respawn:** Charakter resetten (Esc → Reset Character), mehrfach. Erwartung: Kamera funktioniert sofort wieder; die Drehgeschwindigkeit pro Mausbewegung bleibt gleich (doppelte Bindungen würden die Drehung verdoppeln); beim Tod kurz Standardkamera (CameraType Custom) ist erwartet.
9. **Console:** Output-Fenster während aller Schritte beobachten; keine Errors/Warnings erwartet.

### Ergebnis pro Kriterium
Alle Kriterien: **nicht geprüft** (kein Studio-Zugriff, auch nach der Überarbeitung nicht). Nur `rojo build` ist ok.

## Notizen für Planner
- `CollisionPadding` und `MinDistance` fehlten in CameraConfig und wurden ergänzt (shared). Config-Namen weichen von der Task-Tabelle ab (MaxPitchDegrees, ShoulderOffsetRight/Up).
- `default.project.json` wurde angefasst (`EnableMouseLockOption = false`), projektweit; im PR erwähnen.
- Spätere UI (Menüs, Fabian) braucht evtl. einen Mechanismus zum Freigeben des Zeigers (z. B. `FlightCamera.SetMouseFree`), falls Roblox-Menü/Textfeld/Chat nicht reichen.
- Beim Tod fällt die Kamera auf Custom zurück; eine Todes-/Respawn-Kamera ist nicht Teil von T-003.
- Das gleiche setup-Überlappungsrisiko (K4) gibt es im FlightController (Folge-Task).

## Review
<!-- reviewer -->

## Review (2026-12-14)
Urteil: ÄNDERUNGEN NÖTIG

**Kein Playtest möglich:** Dem Reviewer stand kein Studio-MCP zur Verfügung. Geprüft wurde statisch
(Diff `main...HEAD`, Mathematik von Hand nachgerechnet, Integration mit `FlightController`/`FlightInput`)
und `rojo build default.project.json` (erfolgreich). Kein Kriterium ist im Spiel bestätigt, auch nicht vom
implementer. Vor der Freigabe muss ein Mensch die Prüfanleitung durchspielen (nach den Korrekturen unten).

### Akzeptanzkriterien
- **Maus dreht ohne Taste, Zeiger unsichtbar/zentriert** – nicht prüfbar (statisch plausibel). `LockCenter` +
  `MouseIconEnabled=false` jedes Frame (FlightCamera.luau:50-51, 73). Vorzeichen nachgerechnet:
  `fromEulerAnglesYXZ(p, y, 0)` → LookVector = (-sin y·cos p, sin p, -cos y·cos p); Maus rechts (ΔX>0) →
  yaw sinkt → Blick nach rechts; Maus hoch (ΔY<0) → pitch steigt → Blick nach oben. Korrekt.
  Startwert `atan2(-look.X, -look.Z)` ist die exakte Umkehrung (Zeile 140).
- **360° Yaw, Pitch stoppt bei ±80°** – nicht prüfbar (statisch korrekt). Yaw ungeklemmt, Pitch auf
  ±MaxPitchDegrees geklemmt (Zeile 42). Yaw/Pitch getrennt gespeichert, Pitch < 90° → kein Gimbal-Problem,
  kein Überschlag. `asin(LookVector.Y)` liefert genau den Pitch, der Command-Bar-Test in Schritt 2 stimmt.
- **Abstand 14 ±0,5, Charakter rechts-unterhalb** – nicht prüfbar (statisch korrekt). Offset (-2, 2, 14) im
  Kamera-Raum → |offset| = 14,28; Charakter liegt im Kamera-Raum bei (+2, -2, -14) = rechts-unterhalb.
- **Kamera vor der Wand, nie Wandinneres** – nicht prüfbar, **statisch nur teilweise erfüllt**: einzelner
  dünner Strahl + Padding entlang des Strahls; bei flachem Winkel zur Wand und an Kanten kann die
  Near-Plane/Frustum-Ecke in die Wand ragen (siehe Mangel W1).
- **W fliegt in Fadenkreuz-Richtung (4 Richtungen)** – nicht prüfbar (statisch erfüllt). Kamera-CFrame wird
  im Render-Schritt gesetzt, `FlightController.step` liest ihn in Heartbeat desselben Frames
  (PreRender → … → PostSimulation). LookVector = Fadenkreuz-Richtung, Offset ist parallel zum Blick.
  Achtung: Flug ist **parallel** zum Fadenkreuz-Strahl (2 Studs rechts, 2 unten versetzt), nicht auf den
  Bildmittelpunkt zu – die Prüfanleitung erwartet Letzteres (Mangel W2).
- **Escape → Menü mit Zeiger, danach wieder gesperrt** – nicht prüfbar (statisch plausibel), `GuiService.MenuIsOpen`
  (Zeile 68), erstes Delta nach Rückkehr wird verworfen (Zeilen 74-80).
- **Respawn sofort, keine doppelte Bindung** – nicht prüfbar (statisch weitgehend erfüllt). Eindeutiger Name,
  `cleanup` bei Died/AncestryChanged/CharacterRemoving und am Anfang von `setup`, Scriptable wird pro Frame
  erzwungen. Restrisiko bei überlappenden `setup`-Aufrufen (Mangel K4).
- **Keine Errors/Warnings** – nicht prüfbar. Build ok; kein luau-lsp/selene im Repo, Typprüfung nicht gelaufen.

### Regeln (CLAUDE.md)
- `--!strict`, `task.*`, keine deprecated APIs, Services oben: erfüllt (ReplicatedStorage inline per
  `GetService` im `require`, gleiches Muster wie FlightController – ok).
- Keine Magic Numbers: erfüllt (alle Tuning-Werte in `CameraConfig`, nur numerisches Epsilon lokal).
- Ownership: `src/client/Camera/` (Patrick) ok; `src/shared/Data/CameraConfig.luau` ist gemeinsam →
  **muss im PR-Text erwähnt werden** (konnte nicht geprüft werden, `gh` nicht verfügbar).
- Sicherheit: keine Remotes, kein Server-Code → nicht betroffen.
- Scope: `GetLookVector()` ist nicht verlangt und ungenutzt (klein, toleriert). Chat-Freigabe ist sinnvoll.
- IP: keine Original-Namen/-Inhalte gefunden.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**Kritisch:** keine.

**Wichtig**
- W1 – src/client/Camera/FlightCamera.luau:94-98 – Kollision nur per einzelnem `Raycast`, Padding wird entlang
  des Strahls abgezogen. Bei flachem Winkel zur Wand ist der senkrechte Abstand nur 0,5·sin(Winkel) Studs; die
  Near-Plane-Ecken (FOV 70°, 16:9 ≈ ±0,13 Studs bei 0,1 Studs Abstand) ragen dann in die Wand, ebenso an
  Kanten, an denen der Mittelstrahl knapp vorbeigeht. Damit ist „zeigt nie das Innere einer Wand“ nicht
  gesichert. **Vorschlag:** `workspace:Spherecast(origin, CameraConfig.CollisionPadding, toCamera, params)`
  verwenden und die Kamera auf `result.Distance` (Kugelmittelpunkt) setzen; oder zusätzlich die vier
  Near-Plane-Ecken casten (wie das Standard-Popper-Modul).
- W2 – docs/tasks/T-003-flugkamera.md, Prüfanleitung Schritt 5 – Erwartung „fliegt auf den Punkt der Bildmitte
  zu“ ist mit dem gewählten parallelen Schulter-Versatz falsch; der Charakter bleibt rechts-unterhalb auf dem
  Bildschirm und fliegt parallel zum Fadenkreuz-Strahl. Ein Tester würde das Kriterium fälschlich als
  verfehlt werten. **Vorschlag:** Erwartung umformulieren („Charakter bleibt beim Halten von W an derselben
  Bildschirmposition, kein Abdriften nach unten/seitlich“) oder den Flug auf einen Zielpunkt entlang des
  Fadenkreuz-Strahls ausrichten (dann FlightController betroffen).
- W3 – Prozess – Kein einziges Kriterium wurde im Playtest geprüft. **Vorschlag:** nach Behebung von W1/W2
  Prüfanleitung durch einen Menschen durchspielen lassen und das Ergebnis pro Kriterium in „Umsetzung“ eintragen.

**Klein**
- K1 – docs/tasks/T-003-flugkamera.md (Design, Shift-Lock; Prüfanleitung Schritt 6) – Aussage „LeftShift löst
  keine Kameraaktion aus“ ist nicht gesichert: Der `MouseLockController` des Standard-PlayerModule bleibt aktiv
  (`StarterPlayer.EnableMouseLock` = true) und bindet LeftShift/RightShift, sobald der Spieler in den Roblox-
  Einstellungen „Shift Lock Switch“ aktiviert. Folge: Nach dem Tod (CameraType Custom) kann die Standardkamera im
  Shift-Lock-Zustand sein, und Shift (= Schub laut GDD) wird per CAS gesunken. **Vorschlag:** in
  `default.project.json` `StarterPlayer.EnableMouseLock = false` setzen (eigener kleiner Task oder hier mit
  Zustimmung des Planners) und Schritt 6 um „mit aktiviertem Shift-Lock-Schalter in den Einstellungen“ ergänzen.
- K2 – src/client/Camera/FlightCamera.luau:148 – Bindung auf exakt `RenderPriority.Camera.Value`, dieselbe
  Priorität wie das Standard-`CameraModule`; Reihenfolge bei gleicher Priorität ist undefiniert. Heute harmlos,
  weil das CameraModule bei Scriptable keinen Controller hat, aber im Frame des Umschaltens (Respawn) kann es den
  CFrame noch nach uns schreiben. **Vorschlag:** `Enum.RenderPriority.Camera.Value + 1` (als benannte Konstante).
- K3 – src/client/Camera/FlightCamera.luau:96-97 – `clearance` kann 0 werden → Kamera im HumanoidRootPart,
  Spieler sieht den eigenen Körper von innen. **Vorschlag:** Mindestabstand aus Config oder lokale Teile per
  `LocalTransparencyModifier` ausblenden, wenn die Kamera näher als ein Schwellwert ist.
- K4 – src/client/Camera/FlightCamera.luau:121-148 – `setup` ruft `cleanup` vor den yieldenden `WaitForChild`
  auf; zwei sich überlappende `setup` (CharacterAdded während der Initial-`task.spawn` noch wartet) können
  beide binden und `active` überschreiben, ohne die Verbindungen des ersten zu trennen. **Vorschlag:** nach
  den `WaitForChild` zusätzlich `if player.Character ~= character then return end` prüfen und `cleanup()`
  direkt vor dem Anlegen von `active` erneut aufrufen. (Gleiches Muster in FlightController, dort ggf. Folge-Task.)
- K5 – src/client/Camera/FlightCamera.luau:86 vs. src/shared/Data/CameraConfig.luau:21 – Config-Kommentar sagt
  „Schulter-Versatz nach rechts“, der Code setzt die Kamera um diesen Wert nach **links**. **Vorschlag:**
  Kommentar präzisieren („Charakter erscheint um diesen Wert rechts der Bildmitte; Kamera sitzt links“).
- K6 – src/client/Camera/FlightCamera.luau:74-80 – Das erste Delta wird im Frame des Sperrens verworfen; der
  Zeigersprung zur Mitte kann aber erst im Folgeframe in `GetMouseDelta` auftauchen (nicht prüfbar).
  **Vorschlag:** im Playtest auf Ruck nach Menü-Schliessen achten; falls ja, zwei Frames verwerfen.
- K7 – src/client/Camera/FlightCamera.luau:68 – Ob `GetFocusedTextBox()` die CoreGui-Chat-Eingabe
  (TextChatService) liefert, ist nicht gesichert. **Vorschlag:** in die Prüfanleitung aufnehmen („/“ drücken:
  Zeiger frei, Kamera dreht nicht“); falls nicht, `UserInputService.TextBoxFocused/FocusReleased` verwenden.
- K8 – docs/tasks/T-003-flugkamera.md, Prüfanleitung – Client/Server-Umschalter liegt im Studio-Reiter
  „Test“ (Button „Current: Server/Client“), nicht „unten im Output-Fenster“; Begründung in Schritt 7 („Mausdelta
  aufteilen“) ist widersprüchlich (doppelte Bindung würde die Drehung verdoppeln). Fehlende Prüfungen: Wand im
  flachen Winkel/Kante, Decke, Blick steil nach oben nahe am Boden, Chat-Fokus (K7), Shift-Lock-Einstellung (K1).
- K9 – src/client/Camera/FlightCamera.luau:174-180 – `GetLookVector()` nicht verlangt und ungenutzt
  (Scope). **Vorschlag:** entfernen oder als Teil der Schnittstelle im Task begründen.
- Abheb-Höhe: `HopDuration` ist nur Obergrenze/Tempo-Basis, der Anstieg endet rechnerisch früher (siehe Umsetzung). Falls der Planner „Dauer 0,25 s“ wörtlich wollte, Wert/Definition anpassen.
- T-102: Descent-Provider über `MovementState.RegisterStateProvider("Descent", ...)` registrieren; Toggle im Zustand `Descent` ist in `RequestToggle` noch nicht behandelt (no-op).
- T-105: Ground-Laufen ersetzt `groundStep` (Humanoid:Move) in MovementState; Zustand `Ground` hat keinen FlightController-Provider-Zweig (Dispatcher gibt nil), dafür bräuchte T-105 `SetActive(true, "Ground")`-ähnliche Steuerung oder eigenen Pfad.
- Gamepad-A/Touch-Sprung: nur `FlightInput.NotifyActionPressed("Ascend")` aufrufen (T-008/T-010).

## Review
<!-- reviewer -->

## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

**Kein Playtest möglich:** Dem Reviewer stand kein Studio-MCP zur Verfügung. Geprüft wurde statisch
(Diff `origin/feature/T-104-schwung-kern...origin/feature/T-101-bodengang-abheben`, Abheb-Rechnung Frame für Frame
von Hand nachgerechnet, Abgleich mit GDD „Bewegungszustände“, F9/F13/F14, „Doppeltipp-Kollision“, „Abgleich Flug ↔
Kristall-Modus“ und Fabians `MatchService`/`RespawnService`) sowie `rojo build default.project.json` (erfolgreich).
Kein Luau-Typecheck verfügbar (kein luau-analyze/luau-lsp/selene installiert). Kein Kriterium ist im Spiel bestätigt.

### Akzeptanzkriterien
- **Spawn Ground, Overlay + Attribut** – nicht prüfbar (statisch erfüllt). Constraints `Enabled=false` beim Anlegen,
  `onSession(true)` → `applyStartState` → `setState("Ground")` setzt das Attribut; Overlay-Zweig für Ground vorhanden.
- **Spawn-Plattform (Fabian), Tod + Respawn, Countdown, Abheben von der Plattform** – nicht prüfbar, statisch
  weitgehend erfüllt: Humanoid steht normal (PlatformStand aus), Server-`PivotTo` unproblematisch, Respawn setzt
  `StartState`. Einschränkung: Wer beim Countdown **fliegt**, wird nur versetzt und bleibt `Flight` (K1).
- **W am Boden 16 ±1, kamerarelativ, steil nach oben hebt nicht an** – nicht prüfbar (statisch erfüllt):
  `horizontal(LookVector/RightVector)`, Länge ≤ 1, `WalkSpeed = 16`, `Humanoid:Move(dir, false)`.
- **Einzeltipp-Sprung 7,2 ±1, bleibt Ground** – nicht prüfbar (statisch erfüllt bei Standard-Gravitation):
  `UseJumpPower=false`, `JumpHeight=7.2`, `Humanoid.Jump = IsActionDown("Ascend")` (mit Textfeld-Sperre).
- **Doppeltipp → Flight ≤ 0,1 s; +6 ±1,5 in ≤ 0,35 s; danach schweben** – Wechsel synchron im `InputBegan`: erfüllt.
  Höhe: **voraussichtlich nicht erfüllt** bei normalem Tippen (W1). Nur bei extrem kurzem zweiten Tipp (≤ 1 Frame
  gehalten) ergibt die Rechnung ≈ 6,1 Studs bei t ≈ 0,37 s (bei t = 0,35 s ≈ 6,0 – innerhalb der Toleranz, also
  nicht „knapp“). Hält der Spieler den zweiten Tipp ~0,1 s (übliche Tippdauer), ergeben sich ≈ 11–12 Studs.
- **Abheben aus vollem Lauf: erster Frame ≥ 14, stetig auf Flug-Tempo, Sprung-Zähler 0** – nicht prüfbar (statisch
  erfüllt): Start `(Ist.X, 0, Ist.Z) + Y·24` als Impuls; Rampenraten 100/171 Studs/s² < 600. Höhe auch hier von W1 betroffen.
- **Zwei Tipps mit 0,5 s: kein Flug** – nicht prüfbar (statisch erfüllt, Fenster 0,3 s, `<=`).
- **Drei schnelle Tipps: genau ein Wechsel** – nicht prüfbar (statisch erfüllt: `lastAscendTap = nil` nach Erkennung).
- **Flug-Messwerte T-002 (60 / 45)** – nicht prüfbar (statisch unverändert; Provider gibt außerhalb des Hops nil zurück).
- **Doppeltipp im Flug → Ground, fällt, läuft nach Landung** – nicht prüfbar (statisch erfüllt: Constraints aus,
  PlatformStand aus, Soll-Geschwindigkeit als `AssemblyLinearVelocity`).
- **Enabled/PlatformStand je Zustand, je genau eine Instanz nach 10 Wechseln** – nicht prüfbar (statisch erfüllt;
  Instanzen nur in `setup`, `SetActive` schaltet nur um).
- **Leertaste im Chat: kein Sprung, kein Wechsel** – nicht prüfbar (statisch erfüllt: `gameProcessed` +
  `GetFocusedTextBox()` in `NotifyActionPressed` und `isDown`; Restrisiko wie T-003 K7, ob die TextChatService-
  Eingabe als fokussierte TextBox gilt).
- **Respawn = StartState; StartState "Flight" spawnt schwebend** – nicht prüfbar (statisch erfüllt).
- **Keine Errors/Warnings** – nicht prüfbar; `rojo build` ok, Typecheck nicht gelaufen (siehe W2, K7).

### Regeln (CLAUDE.md) / Schnittstellen
- `--!strict`, `task.*`, Services oben, keine deprecated APIs: erfüllt. Verbindungen: alle Modul-Ebene einmalig
  (`started`-Guard), Session-Rückrufe über `FlightController`-Cleanup; keine Leaks gefunden.
- Ownership: nur `src/client/Movement/` (Patrick) und `src/shared/Data/*` (gemeinsam, **im PR-Text erwähnen**).
  `src/server/*`, `Remotes.luau`, `src/client/UI` unverändert. Kein Konflikt mit Fabians Code; Kamera (T-003)
  läuft auf Camera+1, Bodengang auf Camera+2 – Reihenfolge korrekt.
- T-104-Verträge: Provider-Signatur erweitert (`dt, inputTarget, inputMaxRate`), einziger Aufrufer ist der
  Dispatcher – dokumentiert, keine Regression gefunden. `SetSpeedOverride/BlendFromCurrent/ApplyImpulse` geben im
  Ground `false` zurück (Debug-Tasten drucken `false` – erwartet). Sprung-Zähler-Semantik bleibt erhalten.
- Sicherheit: keine Remotes, kein Server-Code betroffen. Hinweis für T-012: `WalkSpeed`/`JumpHeight` werden nur
  clientseitig gesetzt; die Server-Plausibilität muss die Werte aus `FlightConfig.Walk` lesen.
- IP: keine Original-Namen oder -Inhalte gefunden.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**Kritisch:** keine.

**Wichtig**
- W1 – src/client/Movement/MovementState.luau:81-100 (`hopSpec`) – Der **gehaltene zweite Tipp** zählt im Flug sofort
  als „Steigen“ (`inputTarget.Y = 45`). Dann ist `overBase = velocity.Y - inputTarget.Y` negativ, `risen` wächst
  nicht, das Ziel ist `45 + 24 = 69` und `currentVelocity.Y` rampt mit 171 Studs/s² hoch. Nachgerechnet (60 FPS,
  Tipp 0,1 s gehalten): Anstieg während des Haltens ≈ 3,3 Studs (nie in `risen` gezählt), beim Loslassen
  `v.Y ≈ 41` → Hop endet sofort, Auslauf `41²/(2·100) ≈ 8,4` Studs → **gesamt ≈ 11–12 Studs, Scheitel bei
  ≈ 0,5 s**, Höhe bei 0,35 s ≈ 10. Kriterium „6 ±1,5 in ≤ 0,35 s“ und „Abheben aus vollem Lauf“ (Höhe) damit
  bei normalem Tippen verfehlt. Das widerspricht auch dem Geist von GDD „Doppeltipp-Kollision“ Punkt 2
  („der noch gehaltene zweite Tipp des Doppeltipps zählt nicht“).
  **Vorschlag:** Während des Hops die vertikale Eingabe ignorieren (Ziel = `Vector3.new(inputTarget.X, 0,
  inputTarget.Z) + Y·hopSpeed`, Auslauf gegen `inputTarget` mit Y = 0 rechnen) und die Ascend-Taste erst nach dem
  ersten Loslassen seit dem Abheben wieder als Steigen werten (z. B. Flag in MovementState, das der Provider nach
  dem Hop noch so lange hält, bis `IsActionDown("Ascend")` false war). Alternativ `risen` aus der tatsächlichen
  Höhe (`root.Position.Y - y0`) statt aus integrierter Soll-Geschwindigkeit bestimmen. In der Prüfanleitung
  Schritt 5/6 ausdrücklich „normal tippen (nicht extrem kurz)“ verlangen.
- W2 – src/shared/Data/FlightConfig.luau:66-67 – Feld `MovementState: string` steht **doppelt** im Typ
  `AttributesConfig` (Copy-Paste). Je nach Luau-Version Typfehler/Lint-Warnung in Script Analysis; in jedem Fall
  falsch in einer gemeinsamen Datei. **Vorschlag:** eine Zeile löschen.
- W3 – docs/tasks/T-101-bodengang-abheben.md:172-368 – Die Task-Datei ist beschädigt: Unter „## Notizen für Planner“
  wurde der komplette Inhalt von `T-003-flugkamera.md` (inkl. dessen Review) eingefügt; die eigentlichen T-101-
  Notizen stehen danach mitten im T-003-Review (ab „Abheb-Höhe: …“), gefolgt von zwei „## Review“-Überschriften.
  **Vorschlag:** T-003-Block entfernen, die vier T-101-Notizen direkt unter „## Notizen für Planner“ stellen,
  nur einen „## Review“-Abschnitt behalten.
- W4 – src/client/Movement/MovementState.luau:136-146 + src/client/Movement/FlightInput.luau:104-105 – Die
  Doppeltipp-Erkennung hängt davon ab, dass `GetControls():Disable()` wirksam **bleibt**: Solange der Standard-
  Keyboard-Controller aktiv ist, ist Leertaste per ContextActionService gebunden, und `InputBegan` liefert dafür
  laut Roblox-Doku `gameProcessed = true` → der Doppeltipp würde still ignoriert. Der ControlModule aktiviert bei
  einem Wechsel des Eingabegeräts (`LastInputTypeChanged`, z. B. Gamepad berührt) einen Controller neu; das
  Verhalten über Respawn ist ungeprüft. Ein einziger Aufruf beim Start ist dafür zu fragil.
  **Vorschlag:** `Disable()` zusätzlich bei jedem Session-Start (`onSession(true)`) und bei
  `UserInputService.LastInputTypeChanged` erneut aufrufen; oder im Doppeltipp-Listener `gameProcessed` nicht
  auswerten und nur die vorhandene Textfeld-Prüfung nutzen. Prüfanleitung ergänzen: Doppeltipp nach Respawn und
  nach Wechsel Gamepad ↔ Tastatur.
- W5 – Prozess – Kein Kriterium im Playtest geprüft (weder implementer noch Reviewer). **Vorschlag:** nach W1–W4
  Prüfanleitung von einem Menschen durchspielen lassen und Ergebnis pro Kriterium eintragen.

**Klein**
- K1 – Zusammenspiel mit src/server/Match/RespawnService.luau:166-185 (nur gelesen) – Beim Countdown werden lebende
  Spieler nur per `PivotTo` versetzt; ein fliegender Spieler bleibt `Flight` (mit seinem Schwung) statt auf der
  Plattform im `Ground` zu stehen. Laut GDD „Abgleich“ setzt `ServerTeleport` (T-012) den Client-Schwung zurück.
  **Vorschlag:** Prüfanleitung Schritt 2 präzisieren („Countdown im Stand abwarten“) und in T-012 festhalten, dass
  der Teleport auch `MovementState` auf `StartState` setzt.
- K2 – src/client/Movement/FlightController.luau:199-202 – Wirft ein Zustands-Provider (ab T-102) einen Fehler,
  entfernt der Controller den **ganzen Dispatcher** dauerhaft (auch Hop und alle anderen Zustände, bis Neustart).
  **Vorschlag:** in `MovementState.dispatch` jeden Zustands-Provider selbst per `pcall` aufrufen und nur diesen
  austragen.
- K3 – src/client/Movement/FlightDebugTools.luau:156, 160, 181 – `0.35` und `1` (Auswertefenster) sind Magic
  Numbers. **Vorschlag:** benannte Konstanten (`TAKEOFF_RISE_WINDOW`, `HOVER_WINDOW_START`) oben im Modul.
- K4 – src/client/Movement/MovementState.luau:162-172 – Zwischen Tod und Respawn bleibt Zustand/Attribut auf dem
  letzten Wert (z. B. `Flight`); HUD/Combat lesen dann einen veralteten Zustand. Für T-101 unkritisch.
  **Vorschlag:** dokumentieren oder bei Session-Ende `StartState` setzen.
- K5 – Scope – `MovementState.RegisterStateProvider` ist ungenutzte Vorab-API für T-102; die Abheb-Aufzeichnung in
  `FlightDebugTools` stand nicht in den geplanten Dateien. Beides begründet und dokumentiert – toleriert.
- K6 – Prüfanleitung – Schritt 4 (Sprunghöhe 7,2) hat kein Messwerkzeug (Overlay-Maximum ablesen ist praktisch
  nicht machbar); Schritt 6 prüft „waagr. Soll“, das Kriterium meint das Tempo (Log zeigt auch Ist – beides
  angeben). **Vorschlag:** Aufzeichnung auch für Einzelsprünge (Humanoid-State Jumping) oder Scheitel-Ausgabe.
- K7 – src/shared/Data/FlightConfig.luau (`States.StartState`) – Literal in `table.freeze({...})` wird evtl. als
  `string` statt `"Ground" | "Flight"` inferiert → möglicher Strict-Typfehler bei `local state: State =
  FlightConfig.States.StartState` (MovementState.luau). Ungeprüft, da kein Typecheck verfügbar.
  **Vorschlag:** einmal Script Analysis in Studio laufen lassen; ggf. `"Ground" :: "Ground" | "Flight"`.
