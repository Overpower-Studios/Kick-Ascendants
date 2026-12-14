# T-003: Flugkamera (Schulterkamera, Maussteuerung)

- **Status:** review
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
- `src/client/Camera/FlightCamera.luau` (neu): Modul mit `Start()`, `AddRotation(yawDeg, pitchDeg)`, `GetLookVector()`.
- `src/client/init.client.luau`: startet `FlightCamera.Start()` vor `FlightController.Start()`.
- `src/shared/Data/CameraConfig.luau` (shared, im PR erwähnen): neuer Wert `CollisionPadding = 0.5` (fehlte im T-001-Config; Typ ergänzt).
- `src/client/Movement/FlightController.luau`: **nicht geändert.** Er liest `workspace.CurrentCamera.CFrame` in Heartbeat; die Kamera setzt den CFrame im Render-Schritt (Priorität Camera), also immer aktuell. LookVector = Fadenkreuz-Richtung, damit zeigt W exakt in Bildmitte. Das leichte Abwärts-Zeigen mit der Standardkamera entstand, weil diese die Kamera über/hinter den Charakter setzt und nach unten kippt; die eigene Kamera hat einen zum Blick parallelen Versatz.

### Design
- Namen der Config-Werte weichen vom Task ab (so in T-001 umgesetzt): `MaxPitchDegrees` (statt PitchLimit), `ShoulderOffsetRight`/`ShoulderOffsetUp` (statt ShoulderOffset).
- Position: `Wurzel + R(pitch,yaw) * (-ShoulderOffsetRight, ShoulderOffsetUp, Distance)`. Die Kamera sitzt links-oberhalb, der Charakter erscheint rechts-unterhalb der Bildmitte. Der tatsächliche Abstand ist daher sqrt(2²+2²+14²) = 14,28 Studs (innerhalb 14 ±0,5; Distance ist die Tiefenkomponente).
- Kollision: Raycast Wurzel → Wunschposition, Charakter ausgeschlossen, `RespectCanCollide = true`; bei Treffer Kamera auf Trefferabstand minus `CollisionPadding` (min. 0). Nicht kollidierende Teile (CanCollide=false) blockieren die Kamera nicht.
- Maus: jedes Frame `LockCenter` + `MouseIconEnabled=false`. Bei offenem Roblox-Menü (`GuiService.MenuIsOpen`) oder fokussiertem Textfeld (Chat) wird der Zeiger freigegeben und nicht gedreht; beim Zurückkehren wird das erste Mausdelta verworfen (kein Sprung).
- Shift-Lock: Die Standardkamera ist durch `Scriptable` ersetzt, wir setzen die Mausbindung selbst; LeftShift löst keine Kameraaktion aus. (Ein unveränderliches Roblox-Shift-Lock-Symbol in den Einstellungen kann existieren; siehe Notizen.)
- Lebenszyklus: Eine Sitzung pro Charakter. `setup` ruft zuerst `cleanup` auf; Bindung `KickAscendantsFlightCamera` wird in `cleanup` per `UnbindFromRenderStep` gelöst, Verbindungen getrennt, Maus freigegeben, CameraType zurück auf Custom. Pro Frame wird `Scriptable` erzwungen, falls das Standardskript beim Respawn zurücksetzt.
- Schnittstelle: `FlightCamera.AddRotation(yawDegrees, pitchDegrees): boolean` (Yaw + = rechts, Pitch + = hoch, geklemmt auf ±MaxPitchDegrees) – für Kehre (T-006) und Stick/Touch (T-008/T-009: Aufrufer rechnet Stick × GamepadTurnSpeed × dt bzw. Pixel × TouchSensitivity in Grad um). `GetLookVector(): Vector3?`.

### Manuelle Prüfanleitung
Vorbereitung: `rojo serve`, Plugin in Studio verbinden, **Play (F5) neu starten** nach jeder Config- oder Codeänderung (Module werden beim Start gecacht). Falls Werte per Command Bar geprüft werden: Während des Playtests in Studio die Command Bar im **Client-Kontext** nutzen (im Playtest unten im Output-Fenster/Studio „Client/Server“-Umschalter auf Client), sonst sieht man den Server-Zustand. Baseplate ist 512×512, zum Testen für Wandkriterium einen Part als Wand platzieren (im Edit-Modus, anchored, CanCollide an).

1. **Maus dreht ohne Taste / Zeiger unsichtbar und zentriert:** Play, Maus bewegen ohne Taste. Erwartung: Ansicht dreht sofort; Zeiger nicht sichtbar. Maus rechts = Blick rechts, Maus hoch = Blick nach oben.
2. **360° und Pitch ±80°:** Maus mehrfach in eine Richtung wischen, volle Umdrehungen ohne Absetzen. Maus nach oben/unten ziehen: Blick stoppt bei etwa senkrecht (80°), kein Überschlag. Optional Client-Command-Bar: `print(math.deg(math.asin(workspace.CurrentCamera.CFrame.LookVector.Y)))` ≈ ±80 am Anschlag.
3. **Abstand 14 ±0,5 und Charakter rechts-unterhalb:** im freien Raum (Höhe >20, weit von Wänden) Client-Command-Bar: `print((workspace.CurrentCamera.CFrame.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude)`. Erwartung ≈ 14,28. Sichtprüfung: Charakter rechts und unterhalb der Bildmitte.
4. **Wand:** Mit dem Rücken zu einer Wand fliegen (Kamera zeigt von der Wand weg bzw. Wand ist hinter dem Charakter), bis die Kamera hineinragen würde. Erwartung: Kamera schiebt sich vor die Wand, nie Wandinneres sichtbar. Distanz-Print wie oben wird kleiner.
5. **W = Bildmitte:** In 4 Blickrichtungen (z. B. Norden, Osten, hoch, runter) W halten. Erwartung: Der Charakter fliegt auf den Punkt der Bildmitte zu (Fadenkreuz-Richtung), kein Abdriften nach unten/seitlich.
6. **Escape:** Esc drücken: Roblox-Menü offen, Zeiger sichtbar und frei, Kamera dreht nicht. Menü schließen (Esc/Resume): Zeiger wieder gesperrt, Kamera dreht ohne Sprung. Zusatz: LeftShift drücken, es darf kein Shift-Lock-Verhalten auftreten.
7. **Respawn:** Charakter resetten (Esc → Reset Character). Erwartung: Kamera funktioniert sofort wieder. Doppelte Bindung prüfen: mehrfach resetten, Rotation darf nicht schneller werden (doppelte Updates würden die Mausdelta aufteilen/verändern; Empfindlichkeit bleibt gleich). Während des Todesframes ist kurz die Standardkamera aktiv (CameraType Custom).
8. **Console:** Output-Fenster während aller Schritte beobachten; keine Errors/Warnings erwartet.

### Ergebnis pro Kriterium
Alle 8 Kriterien: **nicht geprüft** (kein Studio-Zugriff). Nur Build ok.

## Notizen für Planner
- Shift-Lock: Roblox zeigt ggf. weiterhin den Shift-Lock-Schalter (Einstellung / `StarterPlayer.EnableMouseLock`). Vorschlag: im Rojo-Projekt `EnableMouseLock = false` setzen (default.project.json, ausserhalb dieses Tasks).
- `CollisionPadding` fehlte in CameraConfig und wurde ergänzt (shared). Config-Namen weichen von der Task-Tabelle ab (MaxPitchDegrees, ShoulderOffsetRight/Up).
- Maus-Kamera: Bei Chat/Textfeld wird der Zeiger freigegeben; spätere UI (Menüs, Fabian) müsste einen Mechanismus zum Freigeben des Zeigers bekommen (z. B. `FlightCamera.SetMouseFree`), falls Roblox-Menü/Textfeld nicht reichen.
- Beim Tod fällt die Kamera auf Custom zurück; eine Todes-/Respawn-Kamera ist nicht Teil von T-003.

## Review
<!-- reviewer -->
