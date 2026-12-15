# T-013: Flug-Feedback – FOV beim Schub und Platzhalter-Effekte

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
