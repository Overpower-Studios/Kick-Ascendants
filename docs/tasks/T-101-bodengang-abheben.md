# T-101: Bodengang und Abheben (Zustände + Doppeltipp)

- **Status:** freigegeben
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
2. **Spawn-Plattform (Fabian, T-017/T-018):** Mit Team-Spawn spielen: Spieler steht auf der Plattform (Overlay Höhe ≈ 100), `Ground`, rutscht/fällt nicht durch. **Bekannt (bis T-012):** Beim Zyklusstart (`Countdown`) versetzt der Server den lebenden Spieler an den Spawn, ohne dass sich der Zustand ändert: Ist er dann im `Flight`, bleibt er dort (schwebend an der Plattform), im `Ground` steht er auf der Plattform. Das ist kein Fehler dieses Tasks.
   Tod provozieren (Command Bar Client: `game.Players.LocalPlayer.Character.Humanoid.Health = 0`), nach Respawn gleiche Prüfung. Zyklusstart/Countdown abwarten bzw. auslösen, dann erneut prüfen. Doppeltipp auf der Plattform hebt ab.
3. **Laufen:** W halten, Overlay-Tempo 16 ±1 (auf ebener Fläche). Richtung = Kamerarichtung. Kamera steil nach oben + W: Höhe im Overlay steigt nicht.
4. **Einzeltipp:** Leertaste einmal tippen. Das Debug-Tool schreibt `[Messung Sprung] max. Höhe über Start: x Studs` in den Output: 7,2 ±1. Landung, `Ground`.
5. **Doppeltipp:** Leertaste zweimal schnell (< 0,3 s). Overlay sofort `Flight` (Wechsel läuft synchron im Eingabe-Ereignis, Tipp → Zustand ≈ 0 s). Aus dem `[Messung Abheben]`-Log: Höhe bei t ≤ 0,35 = 6 ±1,5; danach Schweben; „Schwebe-Schwankung (t ≥ 1 s)“ ≤ 2 Studs (Kriterium: Höhe 5 s lang ±1 Stud konstant, also Spanne ≤ 2) – die Aufzeichnung läuft 6 s.
6. **Abheben aus vollem Lauf:** Auf der Baseplate W halten, nach 1 s Leertaste doppelt tippen, W weiter halten. Log `[Messung Abheben]`: „waagr. im ersten Frame Soll“ und **Ist** je ≥ 14 (Ist: auch in der ersten Zeile t=0,00); Soll steigt danach stetig auf 60. Overlay `Sprünge` bleibt 0 (vorher P drücken).
7. **0,5 s Abstand:** zwei Tipps langsam (ca. 0,5 s): Zustand bleibt `Ground` (zwei Sprünge).
8. **Dreifach:** drei schnelle Tipps: genau ein Wechsel (`Flight`; Output zeigt genau eine `[Messung Abheben]`-Zeile; vierter/fünfter Tipp separat testen: Tipp 1+2 = Wechsel, Tipp 3 = erster Tipp).
9. **Flug-Messwerte:** im Flug W halten: Overlay-Tempo 60 ±2. Leertaste halten: 45 ±2 steigend.
10. **Flight → Ground:** im Flug Leertaste doppelt tippen: Overlay `Ground`, Charakter fällt, landet, W läuft sofort.
11. **Instanzen/Flags:** Command Bar (Client): `local r = game.Players.LocalPlayer.Character.HumanoidRootPart; print(r.FlightLinearVelocity.Enabled, r.FlightAlignOrientation.Enabled, game.Players.LocalPlayer.Character.Humanoid.PlatformStand)`
    → am Boden `false false false`, im Flug `true true true`. Zehnmal wechseln, danach `local n=0 for _,c in r:GetChildren() do if c.Name=="FlightLinearVelocity" or c.Name=="FlightAlignOrientation" then n+=1 end end print(n)` → 2.
12. **Chat:** `/`-Taste öffnet Chat, dort Leertaste mehrfach schnell tippen (Text im Feld): weder Sprung noch Wechsel.
13. **StartState:** In `src/shared/Data/FlightConfig.luau` lokal `StartState = "Flight"` setzen (nicht committen), Play neu starten: Spieler spawnt schwebend, Overlay `Flight`. Zurück auf `"Ground"`, Respawn zeigt `Ground`.
14. **Console:** Während 1–13 keine Errors/Warnings (insbesondere keine `MovementState:`/`FlightInput:`/`FlightController:`-Warnungen).
15. **Gehaltener zweiter Tipp (Review W1):** Doppeltipp, den zweiten Tipp aber 0,05 s, 0,1 s und 0,2 s (bzw. dauerhaft) halten. Jedes Mal im `[Messung Abheben]`-Log: Höhe bei t ≤ 0,35 s = 6 ±1,5, Scheitel ≈ 6 (nicht 11–12). Solange die Taste gehalten wird, steigt der Spieler nicht; nach dem Loslassen und erneutem Halten steigt er mit 45.
16. **Doppeltipp nach Respawn und Geräte-Wechsel (Review W4):** Tod provozieren, nach Respawn sofort Doppeltipp: Abheben klappt. Dann mit dem Gamepad (beliebige Taste/Stick) eine Eingabe machen, zurück zur Tastatur, Doppeltipp: Abheben klappt, Leertaste springt am Boden nicht doppelt.
17. **Tod (K4):** Im Flug sterben: Zwischen Tod und Respawn zeigt das Attribut `MovementState` den Startzustand (`Ground`), nicht `Flight`.

### Ergebnis pro Kriterium
Alle 14 Kriterien: **nicht im Playtest geprüft** (kein Studio-Zugriff). Statisch nachgerechnet: Abheb-Höhe (siehe oben, Randfall
„≤ 0,35 s“ knapp), Sprung-Zähler (Start und Hop-Tempo als Impuls, Auslauf-Rampe 100–171 Studs/s² < 600).


### Review-Runde 1: Behebung
Weiterhin nicht im Playtest geprüft (kein Studio-MCP); `rojo build` fehlerfrei, kein Typecheck.
- **W1:** Der zweite Tipp wird nach dem Abheben (und nach der Landung) über `FlightInput.SuppressAscendUntilRelease()` ausgeblendet, bis die Taste einmal losgelassen wurde (GDD „Doppeltipp-Kollision“ 2/3). Damit ist die Eingabe-Y im Hop 0 und der Hop unabhängig von der Haltedauer. Rechnung (rampt `hopSpec`, Eingabe-Y = 0): gehalten 0,05 / 0,1 / 0,2 s → jeweils identisch: Hoehe ≈ 6 Studs, Scheitel nach ca. 0,33 s (Lauf, Rate 171) bzw. ca. 0,36 s (Schweben, Rate 100); vorher mit Eingabe-Y = +45 (Ziel 69) ≈ 11–12 Studs. Nach dem Hop gilt: bleibt die Taste gehalten, steigt der Spieler erst nach dem Loslassen und erneutem Drücken.
- **W2:** doppeltes `MovementState: string` im Typ entfernt.
- **W3:** Task-Datei repariert (fremder T-003-Text entfernt, ein Review-Abschnitt, Notizen behalten).
- **W4:** `PlayerModule:Disable()` bei jedem Session-Start und bei `LastInputTypeChanged`; Doppeltipp ignoriert `gameProcessed` und prüft stattdessen Textfeld, Chat-Eingabe und Roblox-Menü (`isTextInputActive`, wie FlightCamera).
- **K1:** Prüfschritt 2 präzisiert. **K2:** Provider einzeln per `pcall`, fehlerhafter wird nur für seinen Zustand entfernt. **K3:** `Debug.TakeoffHeightTime`, `TakeoffHoverFrom` (shared). **K4:** Zustand/Attribut wird bei Tod/Entfernen auf `StartState` gesetzt. **K6:** `[Messung Sprung]` im Debug-Tool (`Debug.JumpMinHeight`, shared); Schritt 6 auf Ist-Tempo. **K7:** `StartState` als `"Ground" | "Flight"` gecastet. K5 nicht bearbeitet (nur Hinweis).
- Neue Prüfschritte 15–17.

### Risiken / Hinweise für den Prüfer
- Das Verhalten von `PlayerModule:GetControls():Disable()` über Respawn und die Reihenfolge `RenderStep`/Kamera sind nur gelesen, nicht geprüft.
- Wenn ein Gui-Element Leertaste als `gameProcessed` schluckt, wird der Doppeltipp dort nicht erkannt (gewollt bei Chat).
- Touch: bis T-009 keine Laufsteuerung (bekannt).

## Notizen für Planner
- Abheb-Höhe: `HopDuration` ist nur Obergrenze/Tempo-Basis, der Anstieg endet rechnerisch früher (siehe Umsetzung). Falls der Planner „Dauer 0,25 s“ wörtlich wollte, Wert/Definition anpassen.
- T-102: Descent-Provider über `MovementState.RegisterStateProvider("Descent", ...)` registrieren; Toggle im Zustand `Descent` ist in `RequestToggle` noch nicht behandelt (no-op).
- T-105: Ground-Laufen ersetzt `groundStep` (Humanoid:Move) in MovementState; Zustand `Ground` hat keinen FlightController-Provider-Zweig (Dispatcher gibt nil), dafür bräuchte T-105 `SetActive(true, "Ground")`-ähnliche Steuerung oder eigenen Pfad.
- Gamepad-A/Touch-Sprung: nur `FlightInput.NotifyActionPressed("Ascend")` aufrufen (T-008/T-010).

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

### Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN (statisch). **Auflage vor dem Merge:** Ein Mensch spielt die Prüfanleitung Schritte 1–17 durch und
trägt das Ergebnis pro Kriterium ein. Kein Studio-MCP verfügbar, also wieder kein Playtest. Geprüft wurde statisch der Diff
`a21f25d..6b1e66c`. Die Abheb-Rechnung habe ich mit Eingabe-Y = 0 nachgerechnet: Beim Schweben liegt der Scheitel bei
≈ 6,1 Studs nach ≈ 0,37 s (bei 0,35 s ≈ 6,0), aus vollem Lauf bei ≈ 6,1 nach ≈ 0,33 s. Beides liegt im Kriterium, egal
wie lange der zweite Tipp gehalten wird.

**Behebung Runde 1:**
- W1 behoben: `SuppressAscendUntilRelease` setzt die vertikale Eingabe im Hop auf 0.
- W2 behoben.
- W3 behoben: Die Task-Datei ist sauber. Es gibt nur noch einen Review-Abschnitt, mein Text aus Runde 1 ist
  zeichengleich übernommen (per `diff` geprüft), die Planner-Notizen stehen an der richtigen Stelle.
- W4 behoben.
- K1–K4, K6 und K7 sind behoben. K5 bleibt bewusst offen und wird toleriert.

**Gezielte Prüfungen:**
- **Kann `SuppressAscendUntilRelease` Steigen oder Springen dauerhaft blockieren? Nein.** Das Flag wird nicht über ein
  Loslass-Ereignis gelöscht, das man verpassen könnte. Stattdessen fragt `isDown` den Tastenzustand bei jedem Aufruf ab.
  Abgefragt wird jeden Frame: im Flug über `FlightController.step` → `GetMove`, im Ground über `groundStep` →
  `IsActionDown`. Sobald die Taste in irgendeinem Frame oben ist, ist das Flag weg. Die Sonderfälle im Einzelnen:
  - Chat oder Menü offen: Das Flag bleibt, Eingaben sind dort ohnehin gesperrt. Es fällt im ersten Frame nach dem
    Schließen, wenn die Taste dann oben ist.
  - Tod: Es wird nicht abgefragt, das Flag bleibt bis zum Respawn. Dort reicht der erste Frame mit losgelassener Taste.
  - Fokusverlust des Fensters: `IsKeyDown` liefert danach false, das Flag fällt.

  Der Doppeltipp selbst hängt an `InputBegan` und ist vom Flag nicht betroffen. Die einzige Rest-Lücke ist, dass
  Loslassen und erneutes Drücken in denselben Frame fallen. Dann zählt der neue Druck erst nach dem nächsten Loslassen.
  Das ist praktisch irrelevant.
- **Doppelte Wirkung durch das Ignorieren von `gameProcessed`? Kein neues Problem.** Der Sprung lief schon vorher über
  `IsKeyDown` ohne `gameProcessed`. Neu ist nur, dass auch der Doppeltipp `gameProcessed` nicht mehr auswertet.
  Textfelder, Chat (`ChatInputBarConfiguration.IsFocused`) und das Roblox-Menü (`MenuIsOpen`) werden abgefangen.
  Leaderboard und Spielerliste nutzen die Leertaste nicht. Fabian hat auf diesem Branch keine Client-UI. Restfall siehe R2.

**Verbleibende Mängel:**
- Kritisch: keine.
- Wichtig: keine. Der fehlende Playtest steht als Auflage oben.
- Klein:
  - R1 – src/client/Movement/MovementState.luau:267-269 – `LastInputTypeChanged` feuert auch beim Wechsel zwischen
    Maus und Tastatur, also im normalen Spiel ständig. Jedes Mal läuft dann `disableDefaultControls`. Das ist
    harmlos, aber unnötig: `ControlModule:Disable()` ruft `Move(0)` auf, und `groundStep` überschreibt das im
    selben Frame. Außerdem ist die Reihenfolge gegenüber dem eigenen Handler des ControlModule nicht festgelegt.
    **Vorschlag:** nur bei Keyboard/Gamepad/Touch-Wechseln reagieren und `task.defer` statt `task.spawn` verwenden.
  - R2 – src/client/Movement/FlightInput.luau:128-134 – Bindet künftige UI die Leertaste per ContextActionService
    (z. B. Fabians Buttons, T-008-Menünavigation), wirkt der Doppeltipp trotzdem. **Vorschlag:** in den Notizen für
    Planner festhalten. UI, die die Leertaste braucht, muss über `isTextInputActive` (oder eine neue Sperre in
    `FlightInput`) die Flug-Eingabe sperren.
  - R3 – docs/tasks/T-101-bodengang-abheben.md, „Ergebnis pro Kriterium“ und „Risiken“ – Zwei Stellen sind
    veraltet: der Hinweis „≤ 0,35 s knapp“ und „Gui-Element schluckt Leertaste als gameProcessed“. Letzteres gilt
    nach W4 nicht mehr. **Vorschlag:** beim Eintragen der Playtest-Ergebnisse aktualisieren.
