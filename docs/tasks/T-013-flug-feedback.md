# T-013: Flug-Feedback – FOV beim Schub

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-013-flug-feedback
- **Abhängig von:** T-003, T-004
- **GDD-Abschnitt:** docs/design/GDD.md#kamera

> **Angepasst 2026-12-15 (Planung Animation & VFX):** Die Effekt-Teile dieses Tasks sind in eigene Tasks gewandert:
> Geschwindigkeitslinien → **T-118** (Bildschirm, eigener Spieler), Schub-/Haken-Effekte für alle Spieler inkl.
> Replikation → **T-117** (über die Signale aus T-108). T-013 enthält nur noch die Kamera (FOV). Die Abhängigkeit
> auf T-007 entfällt.

## Ziel
Der Schub ist sofort spürbar: Die Kamera weitet sich beim Schub kurz und zieht sich danach wieder zusammen.

## Umfang
- FOV: `CameraConfig.BaseFov` → `BoostFov` beim Start eines Schubs, zurück nach Ende; Übergang `FovTransitionTime`.
  Gilt für jeden Schub, also auch Schub am Boden und im Segelabstieg (T-004).
  Ausgelöst über das LocalPlayer-Attribut `IsBoosting` (keine direkte Kopplung an `Boost.luau`).
- Der FOV-Übergang bleibt **flüssig** (die Kamera folgt nicht dem Pose-Takt, GDD „Movement-Animation & VFX“).
- **Nicht** Teil dieses Tasks: Geschwindigkeitslinien (T-118), Schub-/Haken-Effekte (T-117), Sounds, finale
  VFX-Assets, Konter-Haken-Blitz (Kampf-Feature).

## Betroffene Dateien (geplant)
- `src/client/Camera/FlightCamera.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Schub: `workspace.CurrentCamera.FieldOfView` erreicht 80 ±1 in ≤ 0,2 s und ist ≤ 0,2 s nach Schub-Ende wieder 70 ±1.
- [ ] Mehrere Schübe direkt hintereinander: FOV springt nicht ruckartig (kein Wert ausserhalb 70–80).
- [ ] Schub im Bodengang und im Segelabstieg: gleiches FOV-Verhalten.
- [ ] Doppeltipp (Zustandswechsel) während eines Schubs: FOV kehrt ≤ 0,2 s nach Schub-Ende auf 70 ±1 zurück.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| CameraConfig.BaseFov | 70 | Planner (Tuning) |
| CameraConfig.BoostFov | 80 | Recherche-Vorschlag „leichter FOV-Anstieg“ (Tuning) |
| CameraConfig.FovTransitionTime | 0,15 s | Planner (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
