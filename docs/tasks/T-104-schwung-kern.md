# T-104: Schwung-Kern im FlightController (Blend, Impulse, Sprung-Zähler)

- **Status:** freigegeben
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
**Stand (nach Review-Runde 1): überarbeitet, aber NICHT im Playtest geprüft** (kein Studio-MCP; kein Luau-Analyzer verfügbar).
Verifiziert ist nur: `rojo build default.project.json` läuft fehlerfrei durch. Alle Akzeptanzkriterien sind
**unverifiziert** und müssen mit den Anleitungen unten von Hand geprüft werden.

### Geänderte Dateien
- `src/client/Movement/FlightController.luau` – Schwung-Kern, neue Schnittstellen, Setup-Fix
- `src/client/Movement/FlightDebugOverlay.luau` – Zeilen „Beschleunigung“ (+ Spitze) und „Sprünge“
- `src/client/Camera/FlightCamera.luau` – `WaitForChild` mit Timeout, stiller Abbruch
- `src/shared/Data/FlightConfig.luau` – **shared:** neu `Debug.MaxSmoothAcceleration = 600`, neu `Setup.CharacterWaitTimeout = 5`
- `src/shared/Data/InputConfig.luau` – **shared:** neu `Debug.ResetJumpCounter = Enum.KeyCode.P`
  (**für den PR-Text:** beide Dateien sind shared und haben neue Config-Werte.)

### Bestand (unverändert, jetzt dokumentiert)
Die Vektor-Rampe aus T-002 (`moveToward` in `step`, Rate `BaseSpeed/AccelTime` bzw. `BaseSpeed/DecelTime`, Start
immer bei `currentVelocity`) erfüllt das Schwung-Prinzip für Beschleunigen, Abbremsen und Richtungswechsel. Keine
Werte geändert. Alle Änderungen an `currentVelocity` laufen in `step()` zusammen (Voraussetzung für T-106:
Betrag/Richtung später trennbar).

### Neue Schnittstellen (für Folge-Tasks)
- `BlendFromCurrent(duration): boolean` – Rampenrate `|currentVelocity − Ziel| / duration`; Details (Scharfstellen, Retargeting, Override) siehe Review-Behebung unten und Code-Kommentar.
- `SetTargetProvider(fn(dt) -> TargetSpec?)` / `ClearTargetProvider()` – Zustands-Modul liefert pro Frame
  `{ target: Vector3, maxRate: number, facing: Vector3?, state: string? }`. `nil`/ungültig = normale Eingabe.
  Ein Provider, bleibt über Respawn erhalten (Modul-Ebene). `currentVelocity` folgt immer über die Rampe.
  `State` ist jetzt `string` (Zustandsname frei, Overlay zeigt ihn).
- `ApplyImpulse(velocity: Vector3): boolean` – setzt Geschwindigkeit sofort (nächster Frame), als Impuls markiert.
- `SetSpeedOverride(speed, duration, direction?, endRate?)` – Start = Impuls; `endRate` = Auslauf-Rate bis das Ziel
  erreicht ist; Default-Richtung = Richtung von `currentVelocity` (3D) bei Tempo > Epsilon, sonst Kamera-Blickrichtung (3D).
  Ungültige Argumente (NaN/∞, `speed < 0`, `duration <= 0`, `endRate <= 0`) geben `false` zurück (Review-Punkt NaN aus T-002).
  Kommentar zu `speed = 0` korrigiert (keine sanfte Vollbremsung).
- `DebugInjectUnflaggedJump(velocity): boolean` – Testhilfe, nur bei `Debug.ShowOverlay` (Studio); Änderung ohne
  Impuls-Markierung → Sprung-Zähler.
- `GetVelocity(): Vector3` – neu, Soll-Geschwindigkeit als Vektor.

### Setup-Rennen / Respawn
`setup` in Controller und Kamera: `WaitForChild(name, FlightConfig.Setup.CharacterWaitTimeout)`; bei `nil`, entferntem
oder ersetztem Charakter (`player.Character ~= character`) stiller Abbruch, danach `cleanup()` direkt vor dem Anlegen
(Controller; Kamera hatte das schon). Mit Timeout gibt es keine „Infinite yield“-Warnung.

### Abweichungen / Entscheidungen
- Overlay zeigt zusätzlich „Spitze“ (höchste Beschleunigung der nicht als Impuls markierten Frames seit Reset);
  die Reset-Taste setzt Zähler und Spitze zurück. Nicht gefordert, erleichtert den 2-Minuten-Test.
- Sprung-Zähler und Spitze gelten pro Charakter-Session (Reset bei Respawn).
- Taste P (`InputConfig.Debug.ResetJumpCounter`): nur aktiv, wenn das Overlay an ist (Studio), und nicht bei Chat-/GUI-Fokus.
- `FlightDebugOverlay.new()` wartet weiterhin ohne Timeout auf `PlayerGui` (existiert zu dem Zeitpunkt praktisch immer).

### Review-Runde 1: Behebung
- **W1** `BlendFromCurrent`: Scharfstellen erst bei Abstand > `FlightConfig.Blend.ArmThreshold` (5 Studs/s); ändert sich das
  Ziel während des Blends um > `Blend.RetargetThreshold` (5 Studs/s), wird die Rate neu berechnet (Abstand / duration) und die
  Dauer beginnt von vorn. Rechnung Kriterium 7 mit drehender Kamera: W gehalten, Tempo folgt dem Ziel mit Rückstand < 5 →
  nicht scharf, keine Rate. Beim Loslassen springt das Ziel um 60 > 5 → Rate = 60 / 1 = 60 Studs/s², 1,0 s bis 0. Bei sehr
  schneller Kamera (Rückstand > 5) wird der Blend früh mit kleiner Rate scharf, das Loslassen löst aber dennoch das
  Retargeting mit 60 / 1 aus. Kleine Zieländerungen (Kameradrehung) ändern die Rate nicht.
- **W2** Ein nie gestarteter Blend verfällt `duration` nach dem Aufruf, geprüft **vor** dem Scharfstellen und auch während
  eines Overrides. Während eines Overrides startet er nicht (wartet höchstens bis zum Verfall). Dokumentiert am Kommentar.
- **W3** Neues Modul `src/client/Movement/FlightDebugTools.luau` (nur Studio/Overlay), gestartet in `src/client/init.client.luau`:
  Debug-Tasten rufen das **laufende** FlightController-Modul auf, plus Mess-Aufzeichnung in die Output-Konsole.
  Neue Config (shared): `InputConfig.Debug.TestOverride = Z`, `TestUnflaggedJump = C`, `TestBlend = V`, `Measure = B`
  (keine Kollision mit Flug-/Reservierungs-Tasten); `FlightConfig.Debug.TestOverrideSpeed/-Duration`, `TestJumpSpeed`,
  `TestBlendDuration`, `MeasureSeconds`, `MeasureArmSeconds`; `FlightConfig.Blend.*`.
- **K1** `warn` bei Timeout, wenn der Charakter noch aktuell ist (Controller und Kamera); still nur bei ersetztem/entferntem Charakter.
- **K2** Vorrang `exitRate` > Blend > Provider-/Standard-Rate dokumentiert; `ClearSpeedOverride` und `BlendFromCurrent` löschen `exitRate`.
- **K3** Provider-Aufruf per `pcall`; bei Fehler einmal `warn` und Provider entfernt.
- **K4** Eigene Konstante `OVERRIDE_DIRECTION_SPEED_EPSILON`. **K5** Overlay wird vor dem Anlegen der Instanzen erzeugt, danach
  erneute Prüfung `player.Character == character` (Overlay wird sonst zerstört). **K7** Leerzeile entfernt.
- K6: „Spitze“ und `GetVelocity` bleiben, im PR-Text erwähnen. Zusätzlich im PR-Text: neue Datei `FlightDebugTools.luau`, `init.client.luau` geändert.

### Prüfanleitung (alles unverifiziert)
Vorbereitung: Rojo läuft, Dev-Place verbunden, **Play komplett neu starten** (Config wirkt erst nach Neustart). Kein Command-Bar-`require`
mehr nötig (wäre eine eigene Modul-Instanz). Alle Testhilfen laufen über Tasten im Spielfenster (Fokus im Spiel, nicht in Command Bar/Chat).
Overlay oben links: Tempo, Höhe, Zustand, Beschleunigung (Spitze), Sprünge. **P** setzt Sprünge/Spitze zurück.
Mess-Aufzeichnung (Output): **Num 4** macht die Messung scharf; sie startet beim ersten Eingabewechsel (Tastenwechsel W/S/…) und
läuft `MeasureSeconds` = 3 s. Ausgabe: Zeitreihe alle 0,1 s plus Auswertung „min Tempo“, `t(Tempo < 1)`, `t(Tempo ≥ 58 nach dem Minimum)`.
Genauigkeit ±1 Frame. **Num 1** = Override-Test (Messung startet sofort), **Num 2** = unmarkierter Sprung (nach oben, 100 Studs/s), **Num 3** = Blend(1,0 s) + scharfe Messung.

1. **T-002-Messwerte:** Num 4 drücken, dann W halten → `t(Tempo ≥ 58 nach dem Minimum)` ≈ 0,35 s (Kriterium: ≤ 0,4 s, 60 ±2). Num 4, bei W gehaltenem Tempo 60 W loslassen → `t(Tempo < 1)` ≤ 0,7 s. Leertaste halten: Tempo 45 ±2 steigend (Overlay).
2. **Overlay:** „Beschleunigung: … (Spitze …)“ und „Sprünge: n“ sichtbar, aktualisieren sich.
3. **2 Minuten freies Fliegen:** P drücken, alle Eingaben inkl. schneller Wechsel W → S → A → D, Loslassen, Kamera drehen. Erwartung: Sprünge = 0, Spitze ≤ 600.
4. **W → S:** W halten (60), Num 4 drücken, dann S drücken und W im selben Moment loslassen (Überlappung/Lücke verfälscht die 0,7 s): Output zeigt min Tempo ≈ 0 und `t(Tempo ≥ 58 nach dem Minimum)` = 0,7 ±0,1 s. Sprünge bleibt 0.
5. **Override:** **Num 1** drücken: Output „SetSpeedOverride: true“, Zeitreihe zeigt Tempo 110 für 0,5 s, danach stetiges Abfallen zum Eingabeziel; Sprünge bleibt 0.
6. **Nicht markierter Sprung:** **Num 2** drücken: Output „… true“, Sprünge steigt um ≥ 1, Spitze > 600.
7. **BlendFromCurrent(1,0):** W halten (60), **Num 3** drücken (W weiter halten, Kamera ruhig oder drehend), dann W loslassen (innerhalb 1 s): Output `t(Tempo < 1)` = 1,0 ±0,1 s (ab Loslassen), stetig, Sprünge 0. Wiederholung mit gedrehter Kamera beim Drücken von Num 3.
   **7b (Retargeting, Review S4):** W halten, **Num 3** drücken, W loslassen (Blend wird scharf), sofort wieder W drücken und die Kamera gleichmässig drehen. Erwartung: spätestens 1 s nach dem Loslassen folgt die Flugrichtung der Kamera wieder ohne Rückstand; Sprünge bleibt 0.
   *Hinweis (S5):* Kommen die Numpad-Tasten nicht an (Laptop ohne Numpad, NumLock aus), die Tasten in `InputConfig.Debug` umlegen.
   W2-Test: Num 1 drücken und gleich danach Num 3 (Override läuft 0,5 s): Blend darf nicht verspätet nach dem Override starten; nach > 1 s W loslassen → normale Abbremsung (`t(Tempo < 1)` ≈ 0,6 s).
8. **3D-Override ohne Richtung:** schräg nach oben fliegen (Kamera hoch, W), **Num 1** → Zeitreihe zeigt v mit positiver Y-Komponente (Stoss schräg nach oben, Betrag 110). Im Schweben: Stoss in Kamerarichtung.
9. **Respawn 10×:** 10× schnell Command Bar (Client): `game.Players.LocalPlayer.Character.Humanoid.Health = 0`; danach im Explorer unter dem HumanoidRootPart genau je eine `FlightLinearVelocity`, `FlightAlignOrientation`, `FlightAttachment`.
10. **Respawn mit T-018:** 5 Playtest-Starts mit sofortigem Match-Countdown und 5× `Health = 0`: keine „Infinite yield“-Warnung aus `FlightController`/`FlightCamera`; nach jedem Respawn Steuerung + Kamera testen. Die neue `warn`-Meldung („Charakter nach 5 s unvollstaendig“) darf nicht erscheinen.
11. **Console:** keine Errors/Warnings (auch keine aus `FlightDebugTools`).


### Review-Runde 2: Behebung
- **R1** Retargeting startet die Dauer **nicht** mehr neu: der Blend endet spätestens `duration` nach dem Scharfstellen, die Rate wird
  nur erhöht: `rate = max(alt, Abstand / duration)`. Begründung Obergrenze: Abstand ≤ ca. 2 × Höchsttempo (Umkehr 60 → −60 = 120),
  also Rate ≤ 120 / duration; unter 600 Studs/s² für duration ≥ 0,2 s (bei 1,0 s: ≤ 120). Kein Tiefpass beim Lenken mehr. Hinweis:
  Wurde der Blend früher scharf als das Ziel sich ändert, kann er vor dem Erreichen des Ziels enden; der Rest läuft mit der Standardrate
  (stetig). Kommentar an `BlendFromCurrent` korrigiert. **Neuer Prüfschritt 7b:** Num 3 drücken, 3 s lang bei gehaltenem W gleichmäßig die
  Kamera drehen, dann W loslassen: der Blend ist nach spätestens 1 s ab Scharfstellen beendet; die Flugrichtung folgt der Kamera ohne
  merklichen Rückstand (Zeitreihe: Richtung von v folgt Kamera).
- **R2** Mess-Zeitreihe zeigt jetzt Soll- **und** Ist-Tempo (`AssemblyLinearVelocity`). Schritt 4: S drücken und W im selben Moment
  loslassen (kurzes gleichzeitiges Halten oder eine Lücke verfälscht die 0,7 s; Toleranz beachten).
- **R3** Debug-Tasten auf Numpad 1–4 umgelegt (siehe oben; Prüfanleitung angepasst; Laptop ohne Numpad: in `InputConfig.Debug` umlegen).
- **R4** `%.1f` für `MeasureArmSeconds`. **R5** warn-Text nennt die maximale Wartezeit (2 × `CharacterWaitTimeout`).
### Ergebnis pro Kriterium
Alle 11 Kriterien: **nicht geprüft** (kein Playtest möglich). Nur der Rojo-Build wurde geprüft (erfolgreich).

## Notizen für Planner
- T-106/T-107: `FlightConfig.Debug.MaxSmoothAcceleration = 600` gilt für Impuls-freie Frames. Bei hohen Raten (z. B. kurze
  Blends, Bremse `TimeToStop` 0,25 s ≙ 240 Studs/s² bei 60 Studs/s) bleibt der Wert ok; sehr kurze `BlendFromCurrent`-Dauern
  können ihn überschreiten.
- `Dash.EndDecel` (T-007) existiert noch nicht in `FlightConfig`; `SetSpeedOverride(..., endRate)` ist dafür vorbereitet.
- Ziel-Provider ist ein einzelner Slot. Wenn T-102/T-105 gleichzeitig Zustände liefern, braucht es ein Zustands-Register
  (Prioritäten) oder eine Übergangs-Steuerung in einem Modul – bei Planung von T-105 berücksichtigen.

## Review
<!-- reviewer -->

## Review (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff origin/docs/flug-bodengang-schwung...origin/feature/T-104-schwung-kern` (Commit 3e452dc), alle 6 Dateien.
**Kein Studio-MCP verfügbar – kein Playtest, keine Script Analysis.** Alle Kriterien sind nur statisch bewertet
(Code gelesen, Raten nachgerechnet). Kein Kriterium ist im Playtest bestätigt.

### Akzeptanzkriterien
- [~] T-002-Messwerte unverändert – **nicht prüfbar** (Playtest). Statisch erfüllt: Rampe unverändert (`moveToward`,
  Raten 60/0,35 = 171,4 und 60/0,6 = 100 Studs/s²) → 60 in 0,35 s, 60 → 0 in 0,6 s, Steigen 45. Ohne Provider,
  Override und Blend ist `step` rechnerisch gleich wie in T-002. Keine Regression bei Rampe und Schweben gefunden.
- [~] Overlay zeigt „Beschleunigung“ und „Sprünge: n“ – **nicht prüfbar**. Statisch erfüllt (FlightDebugOverlay.luau:53-73).
- [~] 2 min freies Fliegen, 0 Sprünge, nie > 600 – **nicht prüfbar**. Statisch plausibel: Gemessen wird die Soll-Änderung
  `|Δ currentVelocity| / dt`. In Rampen-Frames ist das genau die Rate (≤ 171,4), unabhängig von dt. Physik-Ist,
  Kollision und Rampe gehen nicht ein. Respawn startet mit `previous = 0` → kein Fehlalarm. `dt <= 0` wird abgefangen.
- [~] W → S stetig, 0,7 ±0,1 s – **nicht prüfbar**. Statisch: Δ = 120 bei Rate 171,4 → 0,70 s, Vektor-Rampe geht durch 0.
- [~] `SetSpeedOverride(110, 0.5)` → Zähler 0, weiches Ende – **nicht prüfbar** (siehe Mangel W3: Command-Bar-`require`).
  Statisch erfüllt: Start über `fresh` als Impuls markiert (Z. 192-195), Ende über Rampe mit 171,4 bzw. `endRate`.
- [~] Nicht markierter Sprung erhöht Zähler – **nicht prüfbar** (W3). Statisch erfüllt (`DebugInjectUnflaggedJump`).
- [~] `BlendFromCurrent(1.0)` + Loslassen → < 1 nach 1,0 ±0,1 s – **nicht prüfbar**. Statisch nur erfüllt, wenn
  die Kamera beim Aufruf still steht (siehe W1). Prüfschritt 7 ist so nicht durchführbar (W3).
- [~] Override ohne Richtung beim Schrägflug geht 3D – **nicht prüfbar**. Statisch erfüllt (`currentVelocity.Unit`, sonst
  `camera.CFrame.LookVector`, Z. 382-389). Damit ist T-002-Review-Punkt 3 behoben.
- [~] Respawn 10× → je genau ein Constraint-Satz – **nicht prüfbar**. Statisch erfüllt: Nach dem Yield wird
  `player.Character == character` geprüft, danach `cleanup()` (Z. 265-269). Damit ist T-002-Review-Punkt 2 behoben.
  Restfall: siehe K5.
- [~] T-018-Respawn ohne „Infinite yield“ – **nicht prüfbar**. Statisch erfüllt: `WaitForChild` mit Timeout in Controller und
  Kamera, stiller Abbruch.
- [~] Keine Errors/Warnings – **nicht prüfbar** (keine Console/Script Analysis). Auffällige Strict-Typfehler habe ich nicht gefunden.

Regeln: `--!strict` ja; `task.*` ja; Services oben ja; Cleanup über die `connections`-Liste (neue InputBegan-
Verbindung wird mit aufgeräumt); keine Magic Numbers (neue Werte in FlightConfig/InputConfig, numerische Schwellen
benannt); Ownership eingehalten (nur Movement, Camera und shared/Data, keine Dateien von Fabian); keine Remotes
(Sicherheit nicht betroffen); IP: keine Original-Namen oder -Inhalte. Shared-Änderungen sind in der Umsetzung für
den PR-Text vermerkt. T-002-Review-Punkt 4 (NaN/negativ) ist behoben (Z. 371-380).

### Mängel

**kritisch:** keine.

**wichtig:**
- **W1** src/client/Movement/FlightController.luau:201-206 – `BlendFromCurrent` legt die Rate im ersten Frame mit
  Abstand > `BLEND_RATE_EPSILON` (1e-3) fest. Dreht der Spieler beim Aufruf die Kamera (W gehalten), ändert sich das
  Eingabe-Ziel jeden Frame leicht. Der Blend startet dann sofort mit einem winzigen Abstand, z. B. 1 Stud/s → Rate
  1 Studs/s². Diese Rate gilt die ganze `duration` lang, auch wenn sich das Ziel danach stark ändert (W loslassen,
  Zustandswechsel). Der Spieler kann dann ~1 s praktisch weder lenken noch bremsen. Das Gleiche passiert in
  T-101/T-102, wenn das Ziel beim Start fast erreicht ist und sich danach ändert („Ziel ändert sich nach Aufruf“).
  Kriterium 7 besteht damit nur zufällig (Maus still halten).
  *Lösung:* (a) Rate neu festlegen, wenn sich das Ziel während des Blends um mehr als eine benannte Schwelle ändert
  (z. B. `FlightConfig.Blend.RetargetThreshold`), mit Rate = Abstand / Restdauer bzw. Neustart mit voller Dauer, und
  (b) zum Scharfstellen eine sinnvolle benannte Schwelle statt 1e-3 nehmen (z. B. 1 Stud/s). Gewähltes Verhalten
  unter „Umsetzung“ dokumentieren.
- **W2** src/client/Movement/FlightController.luau:201-210 + 189-196 – Ein abgelaufener, nie gestarteter Blend wird
  nicht verworfen, wenn im selben Frame Abstand besteht. Die Abstandsprüfung kommt **vor** `now >= armUntil`, und
  während eines Overrides läuft der Blend-Zweig gar nicht. Beispiel: `BlendFromCurrent(1)` während eines Overrides
  (oder kurz davor), Override endet Sekunden später → der veraltete Blend startet dann mit
  Rate (110 − 60)/1. Das widerspricht dem Kommentar Z. 405 („die Zeit läuft trotzdem ab“).
  *Lösung:* zuerst `if now >= blend.armUntil then current.blend = nil` prüfen, erst danach scharfstellen. Den Ablauf
  auch im Override-Zweig prüfen.
- **W3** docs/tasks/T-104-schwung-kern.md, Prüfanleitung Schritte 5-8 – Der Pfad
  `game.Players.LocalPlayer.PlayerScripts.Client.Movement.FlightController` passt zu default.project.json
  (`StarterPlayerScripts/Client` mit `init.client.luau`, also ein LocalScript mit Kindern). **Aber** ein `require` aus
  der Command Bar bekommt sehr wahrscheinlich eine **eigene Modul-Instanz**: Command Bar und Spiel-Skripte haben
  getrennte Require-Caches. Dann ist dort `session == nil`, alle Aufrufe geben `false` zurück und die Kriterien
  5-8 sind so nicht prüfbar. Bitte im ersten Playtest bestätigen. Ausserdem lässt sich Schritt 7 („W halten und in
  der Command Bar ausführen“) nicht durchführen: Die Command Bar nimmt den Tastatur-Fokus, W ist dann nicht mehr
  gedrückt. Die Zeitkriterien (0,7 ±0,1 s, 1,0 ±0,1 s) haben wie in T-002 (Review-Punkt 1) kein reproduzierbares
  Messverfahren.
  *Lösung:* Eine Debug-Testhilfe, die das **laufende** Modul erreicht. Beispiel: Nur bei `Debug.ShowOverlay` legt
  der Controller eine `BindableFunction` (oder ein Attribut-gesteuertes Kommando) unter dem LocalPlayer an, die die
  Testaufrufe weiterreicht. Oder Debug-Tasten in `InputConfig.Debug` für Override, Blend und unmarkierten Sprung.
  Blend-Test per Taste oder `task.delay`. Dazu ein Mess-Snippet wie in T-002 (Zeit ab Tastendruck, Soll-Tempo per
  `GetSpeed`) in die Anleitung.

**klein:**
- **K1** FlightController.luau:262-264 und FlightCamera.luau:182-184 – Läuft der Timeout ab und der Charakter ist
  **noch aktuell** (z. B. sehr langsames Laden), bricht das Setup ebenfalls still ab. Dann gibt es weder Flug noch
  Flugkamera und keinen Hinweis. Der Task verlangt den stillen Abbruch nur für ersetzte Charaktere. *Lösung:*
  `warn(...)`, wenn nach dem Timeout `player.Character == character` und der Charakter in workspace ist.
- **K2** FlightController.luau:217-223 und 396-400 – Vorrang `exitRate` > Blend > Provider/Standard ist nicht dokumentiert.
  Eine kleine `endRate` gilt, bis das Ziel exakt erreicht ist, also u. U. lange und auch gegen einen später gesetzten
  Provider oder Blend. `ClearSpeedOverride` lässt eine laufende `exitRate` stehen. *Lösung:* Vorrang im Kommentar
  festhalten. `exitRate` auch in `ClearSpeedOverride` und `BlendFromCurrent` löschen (oder bewusst nicht, dann dokumentieren).
- **K3** FlightController.luau:168 – Ein Fehler im Ziel-Provider wirft jeden Heartbeat-Frame einen Error (Console-Spam,
  Flug steht). *Lösung:* `pcall` um den Provider-Aufruf, bei Fehler einmal `warn` und wie `nil` behandeln.
- **K4** FlightController.luau:384 – Für die Richtungsschwelle wird `HIDDEN_SPEED_EPSILON` mitbenutzt (Name passt
  nicht). *Lösung:* eigene benannte Schwelle, z. B. `OVERRIDE_DIRECTION_SPEED_EPSILON`.
- **K5** FlightController.luau:311 – `FlightDebugOverlay.new()` kann ohne Timeout auf `PlayerGui` warten. Das passiert
  **nach** dem Anlegen der Constraints und **vor** `session = …`. Ein überlappendes `setup` würde dann einen
  zweiten Constraint-Satz anlegen. Das war schon in T-002 so und ist praktisch unwahrscheinlich. *Lösung:* das
  Overlay vor dem Anlegen der Instanzen erzeugen und nach dem Yield noch einmal `player.Character == character` prüfen.
- **K6** Scope: „Spitze“ im Overlay und `GetVelocity` wurden nicht verlangt. Beides ist klein und dokumentiert. Ok,
  aber im PR-Text erwähnen.
- **K7** FlightController.luau:137-138 – doppelte Leerzeile (Formatierung, StyLua).

### Für den Menschen vor dem Merge
W1-W3 beheben. Danach einen Playtest mit den Schritten 1-11 machen, besonders: Kriterium 7 mit **drehender** Kamera
beim Aufruf, `BlendFromCurrent` während eines laufenden Overrides (W2), 10× Respawn und Script Analysis der fünf
Lua-Dateien.

### Runde 2 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG** (ein wichtiger Mangel, sonst klein)

Geprüft: `git diff df2e5ac..07a58e6` (Controller, Kamera, neues FlightDebugTools, init.client, FlightConfig, InputConfig,
Task-Datei). **Wieder kein Studio-MCP:** Ich habe nur statisch geprüft, ohne Playtest und ohne Script Analysis.

**Was behoben ist:**
- **W2** ist behoben. Der Verfall eines nie gestarteten Blends wird jetzt vor dem Scharfstellen und auch während
  eines Overrides geprüft (Z. 192-197).
- **W3** ist behoben. Die Testhilfen laufen über Tasten im laufenden Modul, der require-Weg fällt weg, und es gibt eine
  Mess-Aufzeichnung.
- **K1-K5** und **K7** sind behoben.
- Neue Verstösse gegen CLAUDE.md habe ich nicht gefunden: `--!strict`, Services oben, Werte in Config, Ownership
  eingehalten. Neu im shared-Bereich sind `FlightConfig.Blend.*`, `FlightConfig.Debug.*` und `InputConfig.Debug.*`;
  das ist für den PR-Text vermerkt.
- **W1** ist nur teilweise behoben. Das Scharfstellen bei 5 Studs/s löst den Fall „winzige Rate beim Aufruf“, aber
  das neue Retargeting bringt einen neuen Fehler (siehe R1).

**Antworten auf die Prüffragen:**
- **Endlose Verlängerung durch Retargeting: ja.** Details in R1. Echte Sprünge entstehen dadurch nicht: Die Rate
  bleibt Abstand/Dauer, bei 1 s also höchstens etwa 2 × Höchsttempo/s und damit unter 600.
- **Kollision der Debug-Tasten Z/C/V/B mit der GDD-Tabelle: nein.** Belegt sind WASD, Leertaste, LStrg, LShift, Q, X, R
  und LAlt. Für den Kampf reserviert sind E, F und die Maustasten, für die Interaktion ist G vorgeschlagen (F34). P ist
  ebenfalls frei. Siehe aber R3.
- **Nur in Studio aktiv: ja.** Bei `ShowOverlay = false` (also nicht in Studio) gibt `Start()` sofort zurück, ohne eine
  Verbindung anzulegen. In Studio bleiben die zwei Verbindungen auf Modul-Ebene bestehen. Das Skript liegt in
  StarterPlayerScripts und wird beim Respawn nicht neu gestartet, dadurch wächst nichts an. Kein Leck.
- **Prüfanleitung ausführbar: im Wesentlichen ja.** Die Messung startet beim ersten Eingabewechsel, Blend-Test per V bei
  gehaltenem W und dann Loslassen funktioniert. Einschränkungen siehe R2.

#### Mängel
**wichtig:**
- **R1** src/client/Movement/FlightController.luau:221-225 – Das Retargeting startet bei jeder Zieländerung über
  5 Studs/s die volle Dauer neu und setzt die Rate auf aktueller Abstand / duration. Zwei Folgen:
  1. **`refTarget` ändert sich nur beim Retargeting.** Kleine Zieländerungen summieren sich deshalb auf. Bei einer
     gleichmässigen Kameradrehung (bei 60 Studs/s reichen ~5° Drehung für 5 Studs/s) gibt es fortlaufend ein Retargeting.
  2. **Der Blend endet dann nicht mehr.** Er läuft weiter, solange der Spieler lenkt (oder W/S wechselt), und wirkt wie
     ein Tiefpass mit der Zeitkonstante `duration`. Bei einem Schwenk von 45°/s bei 60 Studs/s wandert das Ziel mit
     ~47 Studs/s. Der Rückstand pendelt sich bei ~47 Studs/s ein, die Flugrichtung hinkt also grob 45° hinter der
     Kamera her. Ohne Blend gilt die Rate 171 Studs/s², mit praktisch null Rückstand. Wird der Blend früh scharf
     (Abstand knapp > 5), ist die Rate anfangs nur ~5 Studs/s².

  Das betrifft genau die Nutzer der Schnittstelle: T-101 (Abheben), T-102 (Ausklinken/Einklappen) und T-103. Dort
  lenkt der Spieler fast immer mit der Kamera. Der Kommentar Z. 430-432 und die Umsetzung („Kleine Zieländerungen
  (Kameradrehung) ändern die Rate nicht“) stimmen nicht.

  *Lösung (Vorschlag):* Die Dauer beim Retargeting **nicht** neu starten; der Blend endet spätestens `duration` nach dem
  Scharfstellen. Die Rate beim Retargeting nur **erhöhen**:
  `rate = max(blend.rate, distance / duration)`. Optional als Untergrenze ab dem Scharfstellen die Standardrate des
  Zustands × Faktor. Damit ist der Blend zeitlich begrenzt und nie träger als beim Start. Kriterium 7 bleibt erfüllt,
  weil der Blend erst beim Loslassen scharf wird. Falls der Neustart beim Loslassen gewollt bleibt: höchstens einmal
  neu starten oder eine Obergrenze für die Gesamtdauer (z. B. `Blend.MaxTotalFactor` × duration) setzen. Zusätzlicher
  Prüfschritt: V, dann 3 s lang gleichmässig die Kamera drehen bei gehaltenem W, dann loslassen. Erwartung: Der Blend
  ist nach spätestens `duration` ab dem Scharfstellen beendet, die Flugrichtung folgt der Kamera ohne merklichen Rückstand.

**klein:**
- **R2** src/client/Movement/FlightDebugTools.luau:123 – Gemessen wird nur das **Soll**-Tempo (`GetSpeed`). Kriterium 1
  (aus T-002) meint das tatsächliche Tempo. Hängt die Physik nach, wird das nicht erkannt. *Lösung:* zusätzlich
  `root.AssemblyLinearVelocity.Magnitude` aufzeichnen und ausgeben. Prüfschritt 4 (W → S): Die Messung startet beim
  ersten Wechsel. Wer kurz W **und** S gleichzeitig hält (Ziel 0, Rate 100) oder zwischen Loslassen und Drücken eine
  Lücke lässt, verfälscht die 0,7 s. In der Anleitung „S drücken und W im selben Moment loslassen; Toleranz beachten“
  ergänzen.
- **R3** src/shared/Data/InputConfig.luau:75-78 – Z/C/V/B sind heute frei. Es sind aber naheliegende Kandidaten für
  spätere Skill-/Kampftasten (GDD Kampf/Charaktere). In Studio würden sie dann doppelt auslösen. *Lösung:* Kommentar
  „bei Belegung von Skill-Tasten neu prüfen“ oder Debug-Tasten auf F-Tasten/Numpad legen.
- **R4** src/client/Movement/FlightDebugTools.luau:45-49 – `%d` mit `MeasureArmSeconds` wirft einen Fehler, sobald der
  Wert keine ganze Zahl ist (Tuning-Wert). *Lösung:* `%.1f` verwenden.
- **R5** FlightController.luau / FlightCamera.luau, `warn` bei Timeout – Der Text sagt „nach 5 s“. Die beiden
  `WaitForChild` laufen aber nacheinander, die Wartezeit kann bis 10 s sein. Rein kosmetisch.

#### Für den Menschen vor dem Merge
R1 beheben. Danach Playtest mit den Schritten 1-11 und dem zusätzlichen Kameradreh-Schritt aus R1. Script Analysis
für alle sechs Lua-Dateien prüfen.

### Runde 3 (2026-12-15)
Urteil: **FREIGEGEBEN** (statisch; Bedingung: Playtest durch den Menschen vor dem Merge, siehe unten)

Geprüft: `git diff 1a81012..43fa89c`. **Wieder kein Studio-MCP:** kein Playtest, keine Script Analysis. Kein
Akzeptanzkriterium ist im Playtest bestätigt.

**R1-R5 behoben:**
- **R1** Das Retargeting verlängert den Blend nicht mehr. Die Rate wird nur noch erhöht
  (`max(alt, Abstand/duration)`, FlightController.luau:221-226). Der Blend endet spätestens `duration` nach dem
  Scharfstellen. Beim Lenken gibt es damit keinen Tiefpass mehr, und die Dauer ist begrenzt.
- **R2** Die Mess-Zeitreihe zeigt jetzt Soll- und Ist-Tempo, und Schritt 4 hat den Hinweis zum gleichzeitigen Halten.
- **R3** Die Debug-Tasten liegen auf Numpad 1-4.
- **R4** `%.1f` ist umgesetzt.
- **R5** Der warn-Text nennt jetzt bis zu 2 × Timeout.

**Prüffragen:**
- **Unstetiges Ende des Blends: nein.** Am Ende wechselt nur die Rate von der Blend-Rate auf die Standardrate.
  `currentVelocity` bleibt stetig, weil `moveToward` jeden Schritt begrenzt. Nur die Beschleunigung springt, von
  Blend-Rate auf 100 bzw. 171. Beide Werte liegen unter 600, der Sprung-Zähler schlägt also nicht an.
  Mit den geplanten Dauern (BlendTime 1,0 s, ExitToFlightTime 0,8 s) bleibt die Blend-Rate auch bei 150 Studs/s
  Höchsttempo (Abstand bis ~300) unter 375.
- **Blend verpufft bei frühem Scharfstellen: tragbar, nicht blockierend.**
  - Verpuffen kann er nur, wenn `BlendFromCurrent` *vor* der Zieländerung aufgerufen wird **und** in der
    Zwischenzeit schon ein Abstand > 5 besteht. Bei gehaltenem W tritt das erst bei Kameraschwenks über ~160°/s auf.
  - T-101/T-102/T-103 rufen den Blend beim Zustandswechsel auf, also im selben Frame, in dem der Provider das neue
    Ziel liefert. Der nächste `step` stellt dann mit dem vollen Abstand scharf. Das ist verlässlich, auch in
    beliebiger Reihenfolge innerhalb des Frames, weil `step` auf Heartbeat läuft.
  - Aber auch im ungünstigen Fall bleibt es stetig: Der Rest läuft mit der Standardrate.
  - Dieser Nutzungsvertrag sollte ausdrücklich im Kommentar stehen (siehe S1).

#### Mängel
**kritisch / wichtig:** keine.

**klein:**
- **S1** FlightController.luau, Kommentar an `BlendFromCurrent` – Den Nutzungsvertrag festhalten: „Aufrufen, wenn das
  neue Ziel gilt (gleicher Frame wie der Zustands-/Provider-Wechsel); ein Aufruf *vor* der Zieländerung ist nur
  verlässlich, solange `currentVelocity` dem alten Ziel bis auf `Blend.ArmThreshold` folgt.“ Das kann in T-101 erledigt werden.
- **S2** FlightController.luau:222-224 und Task-Datei „Review-Runde 2: Behebung“ – Die Obergrenzen-Rechnung ist ungenau.
  Der Abstand ist nicht ≤ 120: Nach Schub sind es 110 + 60 = 170, ab T-106 bis ~300. Die Aussagen „unter 600 ab
  duration ≥ 0,2 s / 0,4 s“ stimmen deshalb nicht allgemein. Für die geplanten Dauern ist das unkritisch (siehe oben).
  *Lösung:* In der Rechnung `Momentum.AbsoluteMaxSpeed` verwenden (ab T-106), oder Blend-Dauern < 0,6 s als
  Planner-Hinweis festhalten.
- **S3** Prüfanleitung – Es sind Reste der alten Tasten stehen geblieben: In Schritt 1 steht „B, bei W gehaltenem Tempo 60 …“
  (richtig: Num 4), in Schritt 7 „… beim Drücken von V“ (richtig: Num 3).
- **S4** Prüfschritt 7b prüft den Fall aus R1 nicht. Bei ruhig gehaltenem W wird der Blend nie scharf und verfällt nach
  1 s, danach wird nur gelenkt. *Besser:* Num 3, W loslassen (Blend wird scharf), innerhalb von 0,5 s W wieder drücken
  und gleichmässig die Kamera drehen. Erwartung: Spätestens 1 s nach dem Loslassen folgt die Flugrichtung der Kamera
  wieder ohne Rückstand. Statisch habe ich das Verhalten bestätigt.
- **S5** Numpad-Tasten: Ohne Numpad (Laptop) oder bei ausgeschaltetem NumLock kommen die Tasten eventuell nicht als
  `Keypad*` an. Im Playtest prüfen. Umlegen geht über `InputConfig.Debug`, das ist dokumentiert.

#### Für den Menschen vor dem Merge
Die Freigabe beruht nur auf statischer Prüfung. Vor dem Merge:
- Playtest mit Prüfschritten 1-11 (Tasten wie in S3 korrigiert lesen) und 7b in der Form aus S4.
- Script Analysis für alle sechs Lua-Dateien ohne Warnungen.
- Im PR-Text die shared-Änderungen nennen (FlightConfig: Debug.*, Blend.*, Setup.*; InputConfig: Debug.*) sowie
  `FlightDebugTools.luau` und die Änderung an `init.client.luau`.

Schlägt ein Kriterium fehl, geht der Task zurück auf `in-arbeit`.
