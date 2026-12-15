# T-101: Bodengang und Abheben (Zustände + Doppeltipp)

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
