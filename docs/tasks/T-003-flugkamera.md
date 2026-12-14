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

## Notizen für Planner
- Shift-Lock: Roblox zeigt ggf. weiterhin den Shift-Lock-Schalter (Einstellung / `StarterPlayer.EnableMouseLock`). Vorschlag: im Rojo-Projekt `EnableMouseLock = false` setzen (default.project.json, ausserhalb dieses Tasks).
- `CollisionPadding` fehlte in CameraConfig und wurde ergänzt (shared). Config-Namen weichen von der Task-Tabelle ab (MaxPitchDegrees, ShoulderOffsetRight/Up).
- Maus-Kamera: Bei Chat/Textfeld wird der Zeiger freigegeben; spätere UI (Menüs, Fabian) müsste einen Mechanismus zum Freigeben des Zeigers bekommen (z. B. `FlightCamera.SetMouseFree`), falls Roblox-Menü/Textfeld nicht reichen.
- Beim Tod fällt die Kamera auf Custom zurück; eine Todes-/Respawn-Kamera ist nicht Teil von T-003.

## Review
<!-- reviewer -->
