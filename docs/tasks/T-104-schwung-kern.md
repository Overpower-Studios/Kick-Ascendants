# T-104: Schwung-Kern im FlightController (Blend, Impulse, Sprung-Zähler)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-104-schwung-kern
- **Abhängig von:** T-002 (gemerged). Muss **vor** T-101 gemerged sein.
- **GDD-Abschnitt:** docs/design/GDD.md#oberstes-bewegungsprinzip-schwung-bleibt-erhalten-entschieden-patrick-2026-12-14

## Ziel
Der `FlightController` bekommt die gemeinsame Schwung-Grundlage, auf der alle folgenden Bewegungs-Tasks aufbauen:
eine einzige Rampen-/Blend-Logik auf `currentVelocity`, gekennzeichnete Impulse und eine messbare Prüfung
„kein Tempo-Sprung“ im Debug-Overlay. Für den Spieler ändert sich am Flug nichts Sichtbares.

## Umfang
- **Bestand prüfen und dokumentieren:** Die Vektor-Rampe aus T-002 (Rate `BaseSpeed/AccelTime` bzw.
  `BaseSpeed/DecelTime`, Start immer bei `currentVelocity`) erfüllt das Schwung-Prinzip für Beschleunigen,
  Abbremsen und Richtungswechsel im Flug bereits (180°-Richtungswechsel bei 60 Studs/s ≈ 0,7 s). Keine Werte-Änderung.
- **`BlendFromCurrent(duration)`** (neu): Für `duration` Sekunden gilt als Rampenrate
  `|currentVelocity − Ziel| / duration` (zum Startzeitpunkt berechnet), danach wieder die normale Rate des Zustands.
  Wird von T-101 (Abheben), T-102 (Flug ↔ Segelabstieg, Auffangen) und T-103 genutzt. `currentVelocity` wird
  dabei **nie** zurückgesetzt.
- **Allgemeine Ziel-/Raten-Schnittstelle**, damit spätere Zustände (Bodengang in T-105, Segelabstieg in T-102/T-103)
  eigene Zielgeschwindigkeiten und Raten vorgeben können, ohne an `currentVelocity` vorbei zu schreiben.
  Form legt der implementer fest (z. B. pro Frame `target` + `maxRate` von einem Zustands-Modul), unter „Umsetzung“ dokumentieren.
- **`SetSpeedOverride` anpassen:**
  - Start bleibt sofort (Impuls), wird aber als **Impuls** gekennzeichnet (für den Sprung-Zähler).
  - Ende: wie bisher Übergang in die normale Rampe ab dem Override-Tempo (das ist bereits weich); zusätzlich
    optionaler Parameter für eine eigene Auslauf-Rate (für den Haken, `Dash.EndDecel`, T-007).
  - Standardrichtung ohne `direction`: Richtung von `currentVelocity` (3D), wenn das Tempo > Epsilon, sonst
    Kamera-Blickrichtung (behebt Review-Punkt 3 aus T-002).
  - Kommentar korrigieren: `speed = 0` ist **keine** Vollbremsung mehr (wäre ein Tempo-Sprung); die Bremse kommt
    als Verzögerungsrate in T-006.
- **Impuls-Schnittstelle** für Manöver, die die Richtung sprunghaft ändern dürfen (Kehre, T-006): ein Weg, eine
  Geschwindigkeitsänderung als Impuls zu markieren.
- **Sprung-Zähler im Debug-Overlay:** zeigt pro Frame die Soll-Änderungsrate `|Δ currentVelocity| / dt` und zählt
  Frames über `Debug.MaxSmoothAcceleration`, die nicht als Impuls markiert sind („Sprünge: n“). Zähler per Taste
  (nur Studio/Debug, Taste in `InputConfig.Debug`) zurücksetzbar. Dient allen folgenden Tasks als Prüfmittel.
- **Setup-Rennen beheben** (Review-Punkt 2 aus T-002, gleiches Muster wie in T-003): nach den `WaitForChild` prüfen,
  ob `player.Character == character`, `cleanup()` direkt vor dem Anlegen.
  Zusätzlich (Hinweis aus Fabians Review von T-018, Respawn): `WaitForChild("Humanoid"/"HumanoidRootPart")` in
  `FlightController` **und** `FlightCamera` mit Timeout (benannter Wert, z. B. `FlightConfig.Setup.CharacterWaitTimeout`
  5 s) und stillem Abbruch, wenn der Charakter inzwischen ersetzt wurde – sonst entstehen bei schnellem Respawn
  „Infinite yield“-Warnungen. (`src/client/Camera/` ist Patricks Bereich, Änderung hier ausdrücklich erlaubt.)
- Neue Config-Werte (shared, im PR erwähnen): `FlightConfig.Debug.MaxSmoothAcceleration`, `InputConfig.Debug.ResetJumpCounter`.
- **Nicht** Teil dieses Tasks: neue Zustände, Bodengang, Manöver, das Schwung-Modell mit Überschuss,
  Höhe ↔ Tempo und harten Grenzen (T-106 baut auf diesem Kern auf; die Schnittstellen hier so anlegen, dass
  Tempo-Betrag und Richtung später getrennt geführt werden können).

## Betroffene Dateien (geplant)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`
- `src/client/Camera/FlightCamera.luau` (nur Timeout beim Setup)
- `src/shared/Data/FlightConfig.luau`, `src/shared/Data/InputConfig.luau` (shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Alle Messwerte aus T-002 gelten unverändert (Stichprobe: W 60 ±2 Studs/s in ≤ 0,4 s; Loslassen < 1 Stud/s in ≤ 0,7 s; Leertaste 45 ±2 steigend).
  *Hinweis (bewusste Änderung, GDD F29, Freigabe 2026-12-14):* „Loslassen < 1 Stud/s in ≤ 0,7 s“ gilt nur bis T-106.
  Ab T-106 gleitet man nach dem Loslassen mit Schwung aus (60 → 0 in ≈ 3 s); das ist gewollt, kein Regressionsfehler.
- [ ] Overlay zeigt „Beschleunigung“ (Studs/s²) und „Sprünge: n“.
- [ ] 2 Minuten freies Fliegen mit allen Eingaben, inklusive abruptem Wechsel W → S → A → D und Loslassen: Sprung-Zähler bleibt 0, angezeigte Beschleunigung nie > 600 Studs/s².
- [ ] W gehalten, dann S: Tempo läuft stetig über 0 in die Gegenrichtung (kein Frame mit Tempo-Sprung), Dauer 0,7 ±0,1 s.
- [ ] Test über die Client-Command-Bar (Modul per `require`): `SetSpeedOverride(110, 0.5)` → Zähler bleibt 0 (Impuls); danach fällt das Tempo stetig auf das Eingabe-Ziel (kein Sprung am Override-Ende).
- [ ] Test-Aufruf einer absichtlich **nicht** als Impuls markierten Sprung-Änderung (Testhilfe des implementers, nur Debug): Zähler erhöht sich um ≥ 1.
- [ ] `BlendFromCurrent(1.0)` während 60 Studs/s Flug und Loslassen von W: Tempo ist nach 1,0 ±0,1 s < 1 Stud/s (statt 0,6 s), stetig.
- [ ] `SetSpeedOverride(110, 0.5)` ohne Richtung, während man schräg nach oben fliegt: Stoss geht schräg nach oben (3D).
- [ ] Respawn 10× schnell hintereinander: je genau eine `FlightLinearVelocity`/`FlightAlignOrientation`/`FlightAttachment`.
- [ ] Mit Fabians Respawn (T-018, gemerged): 5 Playtest-Starts mit sofortigem Match-Countdown und 5× Tod per Command Bar (`Health = 0`): keine „Infinite yield“-Warnung aus `FlightController` oder `FlightCamera`; nach jedem Respawn funktionieren Steuerung und Kamera.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| FlightConfig.Debug.MaxSmoothAcceleration | 600 Studs/s² (≙ 10 Studs/s pro Frame bei 60 FPS) | Planner (Prüfwert) |
| InputConfig.Debug.ResetJumpCounter | vom implementer (nicht mit Spiel-/Kampftasten kollidierend) | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
