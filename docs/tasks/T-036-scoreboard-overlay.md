# T-036: Punktetafel-Overlay (beide Teams, Spielerwerte)

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-036-scoreboard-overlay
- **Abhängig von:** T-035 (Stat-Attribute), T-034 (`HudConfig.luau` existiert)
- **GDD-Abschnitt:** docs/design/GDD.md#game-ui-im-match-prototyp

## Ziel
Der Spieler kann im Match jederzeit eine Punktetafel öffnen und sieht für beide Teams, wer wie viele Kristalle trägt
und eingelagert hat, wer gerade tot ist und wie es um die Lebenspunkte steht. So erkennt er, wen er jagen oder
schützen muss.

## Umfang
- Neues Modul `src/client/UI/Scoreboard.luau` (eigene `ScreenGui`, `ResetOnSpawn = false`, Platzhalter-Optik):
  - Zwei Teamblöcke, eigenes Team zuerst; Kopfzeile je Team: Teamname in Teamfarbe + Teamscore (`CrystalScore`).
  - Pro Spieler eine Zeile: Name (`DisplayName`, abgeschnitten mit „…“), Lebenszustand (HP-Mini-Leiste aus
    `Humanoid.Health/MaxHealth`, bei Tod stattdessen Respawn-Sekunden aus `RespawnAt`), **Getragen**
    (`CarriedCrystals`, ab `HeavyCarryThreshold` hervorgehoben), **Eingelagert** (`StatDeposited`), **Tode**
    (`StatDeaths`). Spalten **K.O.** und **Kicks** existieren, sind aber über `ShowCombatColumns = false` ausgeblendet,
    bis der Kampf da ist.
  - Sortierung innerhalb eines Teams: Eingelagert absteigend, dann Getragen absteigend, dann Name.
  - Eigene Zeile hervorgehoben (Rahmen). Zuschauer ohne Team erscheinen nicht.
  - Aktualisierung ereignisgesteuert (Attribut-/Team-/Spieler-Signale) plus HP-/Respawn-Anzeige mit höchstens
    `RefreshRate` Hz, **nur solange die Tafel offen ist**.
  - Zeilen-Aufbau als wiederverwendbare Funktion bzw. eigenes kleines Modul (z. B. `src/client/UI/PlayerStatsTable.luau`),
    damit T-037 dieselbe Tabelle im Ergebnis-Bildschirm nutzen kann.
- Bedienung:
  - Tastatur: **Tab gedrückt halten** = offen, loslassen = zu. Neu in `src/shared/Data/InputConfig.luau` (shared → im
    PR-Text erwähnen): `Keyboard.Scoreboard = Tab`.
  - Controller: **Steuerkreuz unten gedrückt halten**. Neu: `Gamepad.Scoreboard = DPadDown`.
  - Touch: Antippen der Teamscore-Anzeige oben (CrystalHud, Score-Zeile) öffnet/schliesst die Tafel; zusätzlich
    schliesst ein Tipp auf die offene Tafel. Dafür bekommt CrystalHud eine kleine, klar benannte Schnittstelle
    (z. B. Signal/Callback „ScoresTapped“) – kein Suchen nach GUI-Namen.
  - Die Roblox-Standard-Spielerliste wird abgeschaltet (`SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)`),
    weil sie ebenfalls auf Tab liegt.
  - Eingaben über `ContextActionService` (oder Input Action System) so binden, dass Tab/Steuerkreuz unten keine
    Flug-/Kampfaktion auslösen; keine Kollision mit `InputConfig` (Tab und DPadDown sind dort bisher frei, Kampf-
    Reserve E/F/Maustasten bzw. X/Y/R3 bleibt unberührt).
- Layout:
  - Breites Fenster (Seitenverhältnis Breite/Höhe ≥ `StackBelowAspect`): Teams nebeneinander, zentriert, höchstens
    `PanelMaxWidth` breit.
  - Schmal/Hochformat: Teams **untereinander**, volle Breite minus Rand; bei Bedarf scrollbar (`ScrollingFrame`),
    nie ausserhalb des Bildes.
  - Skalierung nach `CrystalHud.Layout` (ReferenceHeight/MinScale/MaxScale). `DisplayOrder` über HUD, unter dem
    Ergebnis-Overlay.
- Während des Ergebnis-Overlays (Phase `Ended`) lässt sich die Tafel nicht öffnen (T-037 zeigt dort die Werte).
- **Nicht** Teil dieses Tasks: K.O./Kicks-Werte (Kampf-Feature), Ping/Freundes-Funktionen, Melden/Stummschalten
  (das Roblox-Menü bleibt dafür zuständig), Spalte „Eingesammelt“ (nur in T-037).

## Betroffene Dateien (geplant)
- `src/client/UI/Scoreboard.luau` (neu), ggf. `src/client/UI/PlayerStatsTable.luau` (neu)
- `src/client/UI/CrystalHud.luau` (Tap-Schnittstelle an der Score-Zeile)
- `src/client/init.client.luau`
- `src/shared/Data/InputConfig.luau` (shared: `Keyboard.Scoreboard`, `Gamepad.Scoreboard`)
- `src/shared/Data/HudConfig.luau` (shared: Abschnitt `Scoreboard`)

## Akzeptanzkriterien (im Playtest prüfbar)
Mit **1 Spieler** prüfbar, ausser wo „2 Clients“ steht (Studio → Test → Local Server, 2 Spieler; Teamwechsel per
Command Bar `game.Players.<Name>.Team = game.Teams.<Team>`).
- [ ] Tab halten öffnet die Tafel innerhalb von 0,1 s, Loslassen schliesst sie; währenddessen fliegt der Spieler normal
      weiter (keine Flug-/Kampfaktion durch Tab). Die Roblox-Spielerliste erscheint nicht.
- [ ] Controller (Studio-Emulation oder echtes Pad): Steuerkreuz unten halten öffnet, loslassen schliesst.
- [ ] Touch (Device-Simulator): Tipp auf die Teamscores öffnet, zweiter Tipp (Scores oder Tafel) schliesst.
      Joystick und Kamera-Ziehen funktionieren bei geschlossener Tafel unverändert.
- [ ] Eigene Zeile zeigt Getragen/Eingelagert/Tode passend zu `CarriedCrystals`/`StatDeposited`/`StatDeaths`; nach
      Einsammeln, Einlagern und Tod aktualisiert sie sich bei offener Tafel innerhalb von 0,5 s.
- [ ] Bei `CarriedCrystals = 10` ist der Getragen-Wert hervorgehoben, bei 9 nicht.
- [ ] Nach `TakeDamage(40)` zeigt die HP-Mini-Leiste 60 %; tot zeigt die Zeile statt HP die verbleibenden
      Respawn-Sekunden (10 … 1).
- [ ] Teamkopf zeigt den Teamscore wie das HUD oben.
- [ ] Spalten K.O. und Kicks sind nicht sichtbar; mit `ShowCombatColumns = true` erscheinen sie (Wert 0).
- [ ] 2 Clients: Beide Spieler erscheinen im richtigen Team; Werte des anderen (Getragen, Eingelagert) stimmen mit
      dessen Attributen überein; Sortierung nach Eingelagert stimmt, wenn beide im selben Team sind.
- [ ] Device-Simulator quer (750×381) und hochkant (401×778): Tafel vollständig im Bild bzw. scrollbar, Hochformat
      zeigt die Teams untereinander, kein Text läuft aus seiner Zelle (lange Namen werden abgeschnitten).
      Volle Belegung (2 × 4 Zeilen) mit `HudConfig.Scoreboard.DebugFillRows = 4` prüfen (nur in Studio wirksam,
      füllt jedes Team mit Platzhalterzeilen auf 4 auf; danach wieder 0).
- [ ] In Phase `Ended` öffnet Tab die Tafel nicht.
- [ ] Keine Errors/Warnings in der Console

## Balancing-/Layout-Startwerte
In `src/shared/Data/HudConfig.luau`, Abschnitt `Scoreboard`:
| Wert | Start | Quelle |
|---|---|---|
| `RefreshRate` (HP/Respawn bei offener Tafel) | 10 Hz | P |
| `PanelMaxWidth` | 720 virtuelle px | P |
| `RowHeight` | 26 virtuelle px | P |
| `HeaderHeight` | 30 virtuelle px | P |
| `StackBelowAspect` | 1,2 (schmaler → Teams untereinander) | P |
| `NameMaxChars` | 16 (danach „…“) | P |
| `ShowCombatColumns` | false | P (bis Kampf-Feature) |
| `DebugFillRows` | 0 (nur Studio-Layouttest; 4 = jedes Team mit Platzhalterzeilen auf 4 auffüllen) | P |

In `src/shared/Data/InputConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| `Keyboard.Scoreboard` | Tab (halten) | P |
| `Gamepad.Scoreboard` | DPadDown (halten) | P (Select/View-Taste meiden: Roblox nutzt sie für UI-Navigation) |

---
## Umsetzung
**Geänderte Dateien**
- `src/client/UI/Scoreboard.luau` (neu): ScreenGui `Scoreboard` (DisplayOrder 7), ContextActionService-Bindung
  (High-Priorität, Sink) für Tab/DPadDown (halten), Toggle über `CrystalHud.ScoresTapped`, Tipp auf Tafel schliesst,
  Fensterfokusverlust schliesst, Phase `Ended` schliesst/sperrt, Roblox-Spielerliste aus (mit Wiederholungen).
  Ereignisse setzen nur ein Dirty-Flag; Heartbeat-Schleife läuft nur bei offener Tafel (Neuaufbau bei Dirty, HP/Respawn mit `RefreshRate`).
- `src/client/UI/PlayerStatsTable.luau` (neu): wiederverwendbare Team-Tabelle (`PlayerStatsTable.new(parent, showCombat)` →
  `SetTeam/Rebuild/Tick/Destroy`, außerdem `minWidth`, `teamColor`) für T-037.
- `src/client/UI/CrystalHud.luau`: `CrystalHud.ScoresTapped` (RBXScriptSignal) + unsichtbarer `ScoresButton` in jedem Score-Feld.
- `src/client/init.client.luau`: `Scoreboard.Start()`.
- **shared:** `src/shared/Data/InputConfig.luau` (`Keyboard.Scoreboard = Tab`, `Gamepad.Scoreboard = DPadDown`),
  `src/shared/Data/HudConfig.luau` (Abschnitt `Scoreboard`, Typ `ScoreboardConfig`) – im PR-Text erwähnen.

**Test** (Studio, 1 Spieler, Rojo-Sync, Playtest; Tasten per user_keyboard_input, Server-Werte per Server-execute_luau):
- [x] Tab halten öffnet (Enabled nach 0,2–0,3 s true), Loslassen schliesst. Roblox-Spielerliste: `GetCoreGuiEnabled(PlayerList) = false`.
      Tab ist in keinem Flugmodul gebunden (grep), Sink verhindert Weitergabe. NICHT geprüft: Flug während Tab-Halten
      gezielt beobachtet.
- [x] Controller: DPadDown per Tasteneingabe (KeyCode-Emulation) hält/schliesst. Kein echtes Pad.
- [~] Touch: Klick auf Teamscore öffnet, Klick auf Score bei offener Tafel schliesst, Klick auf Tafel schliesst (per Maus im Spiel,
      weil Maus-Eingabe im Device-Simulator nicht ankam). Joystick/Kamera-Ziehen NICHT geprüft (kein Touch-Eingabewerkzeug).
- [x] Eigene Zeile: Getragen/Eingelagert/Tode passend zu den Attributen (10/5/2, dann Tod: Getragen 0), Update bei offener Tafel < 0,5 s.
- [x] Getragen=10 gelb hervorgehoben, 9 weiss (Tod-Test mit 9 gesetzt, danach 0; Farbe bei 10 geprüft, bei 9 über Logik `>=` – nicht separat per Screenshot).
- [x] `TakeDamage(40)` → Leiste 0,6 (Füllfarbe normal); tot → "Respawn 8" nach 2,2 s (Start 10).
- [x] Teamkopf-Score = HUD-Score (Blau 7 / HUD 7); eigenes Team zuerst nach Teamwechsel.
- [x] K.O./Kicks aus; mit `ShowCombatColumns = true` erscheinen Spalten (Wert 0), Stapel-Layout dann automatisch (Teams untereinander).
- [ ] 2 Clients: von Hand mit 2 Clients zu prüfen (Fremdwerte, Sortierung); nicht geprüft.
- [x] Layout: 750×381 (Viewport im Test 750×301..359) Teams nebeneinander, 401×778 Teams untereinander, alles im Bild, keine
      Text-Überläufe; mit `DebugFillRows = 4` (2×4 Zeilen) geprüft, danach 0. Lange Namen werden mit "…" gekürzt; in der engen
      Querformat-Spalte (Skala 0,7) kürzt Roblox zusätzlich per TextTruncate (z. B. "Fantasie_mond" bei 13 Zeichen). Scrollen nicht ausgereizt.
- [x] Phase `Ended` (per Server-Attribut gesetzt): Tab öffnet nicht.
- [x] Console: keine Meldungen von der Tafel. Es gibt bestehende Warnungen "Infinite yield ... PlayerModule" aus MovementState (Patrick, nicht T-036).

**Nachbesserung nach Review (2026-12-15)**
- Tafel ist jetzt ein Frame; Schliessen per Tipp nur bei Touch (InputBegan, UserInputType Touch). Mausklicks werden nicht verbraucht. Test: Tab halten + Linksklick auf Tafelmitte: Tafel bleibt offen. ScoresButton im CrystalHud liegt oben ueber den Score-Feldern, nicht in Bildmitte; bei gesperrter Maus (Bildmitte) kein Treffer; unveraendert.
- Scrollleiste: VerticalScrollBarInset Always, Inhaltsbreite um Leistenbreite verringert, Tafelhoehe aufgerundet: Canvas 77,46 <= Fenster 77,46 (Breite 725,6 <= 729,5).
- teamColor: eine Quelle, `CrystalHud.teamColor` (Kopie in PlayerStatsTable entfernt).
- Namensspalte: Spalten schmaler (72/50/62/36), MIN_NAME_WIDTH 128, `HudConfig.Scoreboard.PanelMaxWidth` 720 -> 760 (shared); am Desktop kein TextFits=false mehr (Fantasie_mond voll sichtbar). Device-Simulator quer/hoch nach der Aenderung NICHT erneut geprueft (Rechnung: Hochformat Namensspalte ~131 px >= 128).

**Nachbesserung Runde 2**
- Touch-Schliessen: TextButton `CloseButton` (Active, ueber der Scrollflaeche) auf der ganzen Tafel; sichtbar nur wenn `PreferredInput == Touch` oder per ScoresTapped geoeffnet, und nicht wenn die Tafel scrollt (Scrollen hat Vorrang). Bei Maus/Tastatur keine Klickflaeche: Tab halten + Linksklick laesst die Tafel offen (CloseButton.Visible = false). Ursache der verlorenen Tipps war die ScrollingFrame, die Touch schluckt, nicht der Frame.
- Test Simulator hochkant: Tipp auf Scores oeffnet, Tipp auf Tafel schliesst, 5/5 (10 Wechsel, am Ende zu). Mit Mausklicks im Simulator (als Touch gemeldet).
- `HEIGHT_ROUNDING_MARGIN` als Konstante; Spaltenkoepfe feste Textgroesse 10 statt skaliert (nicht per Screenshot beurteilt).
- Simulator auf default, Testgeraete geloescht, DebugFillRows = 0. Console ohne Tafel-Meldungen.

## Notizen für Planner
- Wenn `ShowCombatColumns = true`: Namensspalte wird sehr schmal, Tafel stapelt dann auch im Querformat (automatisch); Feintuning im Kampf-Feature.
- Namensspalte im Querformat nebeneinander ist ~90 virtuelle px breit; evtl. `NameMaxChars` oder Spaltenbreiten anpassen.
- Tafel deckt bei Touch die Score-Zeile nicht ab (zentriert), Hochformat teilweise schon (Tipp auf Tafel schliesst).

## Review
<!-- reviewer -->
## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff origin/feature/T-035-match-statistik...HEAD` (7 Dateien), Playtest in Studio (1 Spieler, Rojo-Stand =
Branch, Dateigrößen verglichen), Tasten per user_keyboard_input, Server-Werte per Server-execute_luau.

### Akzeptanzkriterien
- **Tab halten / Flug läuft weiter / keine Spielerliste – erfüllt.** Selbst gemessen (Abtastung alle 0,25 s): im Zustand
  `Flight` mit W gehalten blieb Tempo konstant 60, Höhe 16, Zustand `Flight`, `MouseBehavior = LockCenter` vor, während
  (3 s Tab) und nach Tab; auch am Boden (Space+W) identisches Bewegungsmuster. Tafel offen genau solange Tab gedrückt.
  `GetCoreGuiEnabled(PlayerList) = false`. **Aber** siehe Mangel 1 (Mausklick bei gehaltenem Tab).
- **Controller DPadDown – erfüllt** (KeyCode-Emulation: halten = offen, loslassen = zu). Kein echtes Pad.
- **Touch – teilweise, nicht voll prüfbar.** Kein Touch-Eingabewerkzeug. Geprüft: `ScoresButton` liegt nur über den zwei
  Score-Feldern (je ca. 126×27 px bei 1495×764, oben Mitte, `Active = true`), nicht in der Joystick-Zone links unten;
  Kamera-Ziehen wird nur geschluckt, wenn es genau auf einem Score-Feld beginnt (vertretbar). Tipp-Umschalten nur per
  Code und Selbstauskunft (Maus) bestätigt.
- **Eigene Zeile, Aktualisierung < 0,5 s – erfüllt.** Getragen 9 → 10 bei offener Tafel nach 0,3 s aktualisiert; Tode
  0 → 1 nach Tod sofort.
- **Getragen 10 hervorgehoben, 9 nicht – erfüllt.** 9 → Textfarbe (1, 1, 1); 10 → (1, 0.84, 0.25), selbst ausgelesen.
- **HP 60 % / Respawn 10…1 – erfüllt.** `TakeDamage(40)` → `Fill.Size.X.Scale = 0.6`; tot: „Respawn 10“ … „Respawn 1“
  im Sekundentakt, danach wieder Leiste.
- **Teamkopf = HUD-Score – erfüllt** (Screenshot 0/0 = HUD; Aktualisierung über `CrystalScore`-Signal + Tick).
- **K.O./Kicks ausgeblendet – erfüllt** (Screenshot: nur Getragen/Eingelagert/Tode). `ShowCombatColumns = true` nicht
  selbst geprüft (Code plausibel).
- **2 Clients – nicht prüfbar** (Studio nur 1 Spieler; von Hand). Code: Teamzuordnung über `player.Team`, Sortierung
  Eingelagert ↓, Getragen ↓, Name, Schlüssel – korrekt.
- **Device-Simulator quer/hochkant – nicht selbst geprüft** (nur Selbstauskunft). Am Desktop siehe Mängel 2 und 4.
- **Phase `Ended` – erfüllt.** Phase auf `Ended` gesetzt → offene Tafel schloss sich; erneutes Tab öffnet nicht. Danach
  `Running` wiederhergestellt.
- **Console – erfüllt** für T-036 (keine Meldungen der Tafel; „Infinite yield … PlayerModule“ stammt aus MovementState).

Weitere Prüfpunkte:
- **Performance/Leaks – erfüllt (Code + Test).** Heartbeat-Verbindung nur bei offener Tafel (`stopOpenLoop` bei jedem
  Wechsel); Ereignisse setzen nur `dirty`, und nur bei offener Tafel. Nach Tod/Respawn, 9× Tab-Tippen und DPadDown weiterhin
  49 Nachfahren und genau eine ScreenGui (`ResetOnSpawn = false`). Spieler-/Team-Verbindungen werden bei
  `PlayerRemoving`/`ChildRemoved` getrennt, Zeilen verschwundener Spieler zerstört.
- **CLAUDE.md:** `--!strict` in beiden neuen Modulen, nur `task.*`, Services oben, Startwerte in `HudConfig`/`InputConfig`,
  sonstige Konstanten benannt. Ownership: Fabians `src/client/UI/` + gemeinsames `src/shared/Data/` (InputConfig,
  HudConfig) → im PR-Text erwähnen. Keine Remotes/Server-Änderungen (reine Anzeige, keine Sicherheitsfläche).
- **GDD U4/U7:** Tab/DPadDown halten, Touch umschalten, Select gemieden, Spielerliste aus – umgesetzt.
- **Scope:** passend (`PlayerStatsTable` ist im Task verlangt). **IP:** keine Originalnamen/-inhalte.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**wichtig**
- `src/client/UI/Scoreboard.luau:274-283, 328-333` – Die Tafel ist ein `TextButton`, der auf **jede** Eingabeart reagiert.
  Im Flug ist die Maus mittig gesperrt (`LockCenter`), die Tafel liegt mittig: Im Playtest schloss ein Linksklick bei
  **gehaltenem Tab** die Tafel sofort (Tab weiter gedrückt, Tafel zu, öffnet erst nach erneutem Drücken). Zudem verbraucht
  der Knopf den Klick (`gameProcessedEvent = true`); Maustasten sind laut `InputConfig` Kampf-Reserve – sobald Kicks auf
  der Maus liegen, würde Kicken bei offener Tafel verschluckt und die Tafel geschlossen. **Lösung:** Schliessen-per-Tipp
  nur für Touch: Panel als `Frame` (bzw. `Active = false`) und `InputBegan` mit
  `input.UserInputType == Enum.UserInputType.Touch` auswerten, oder den Knopf nur aktiv schalten, wenn die Tafel per
  `ScoresTapped` geöffnet wurde. Danach prüfen: Tab halten + Linksklick → Tafel bleibt offen.

**klein**
- `src/client/UI/Scoreboard.luau:122-127, 288-297` – Scrollleiste immer sichtbar, obwohl nichts zu scrollen ist: gemessen
  `AbsoluteCanvasSize.Y = 76,48` > `AbsoluteWindowSize.Y = 75,50` (Rundung durch UIScale); Inhalt 690 px breit bei 686 px
  Fensterbreite, die Spalte „Tode“ des zweiten Teams liegt 4 px unter der Leiste. **Lösung:**
  `VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar` (oder Inhaltsbreite `innerWidth - SCROLLBAR_THICKNESS`) und
  Tafelhöhe aufrunden (`math.ceil`) bzw. aus `contentFrame.AbsoluteSize` ableiten.
- `src/client/UI/PlayerStatsTable.luau:133-143` – `teamColor` ist eine Kopie von `CrystalHud.luau:186-193` (beide fest an
  `TestArena`). **Lösung:** eine Quelle (z. B. `CrystalHud.teamColor` exportieren oder kleines UI-Hilfsmodul).
- `src/client/UI/PlayerStatsTable.luau:46-56` – Auch am Desktop (1495×764, Teams nebeneinander) ist die Namensspalte so
  schmal, dass „Fantasie_mond“ (13 Zeichen) per `TextTruncate` zu „Fantasie_m…“ wird; `NameMaxChars = 16` greift
  praktisch nie. Kein Überlauf (Kriterium erfüllt), aber schlecht lesbar. **Lösung** (auch mit T-037 möglich):
  Zahlenspalten schmaler/Überschriften kürzer oder `PanelMaxWidth` erhöhen.

Nach Behebung von Mangel 1 genügt eine Kurzprüfung (Tab + Linksklick, Console) zur Freigabe.

### Runde 2 (2026-12-15, Commit 279e898)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft per Playtest (Rojo-Stand = 279e898, Dateigrößen verglichen). Für den Layouttest wurde `DebugFillRows` nur lokal
und nicht committet auf 4 gesetzt und danach wieder auf 0 zurückgesetzt (`git checkout`, in Studio bestätigt). Die
Simulator-Geräte wurden wieder entfernt, Studio steht auf „default“.

**Behobene Punkte aus Runde 1**
- **Mangel 1 (Mausklick) – behoben.** Tab gehalten (Desktop 1495×764, `LockCenter`), Linksklick in die Bildmitte über der
  Tafel: Tafel bleibt offen, `UserInputService.InputBegan` meldet `MouseButton1` mit `gameProcessedEvent = false`, der
  Klick wird also nicht verbraucht. Unter dem Cursor liegen nur Elemente mit `Active = false`.
- **Scrollleiste – behoben.** Desktop: Leinwand 725,6×77,46, Fenster 729,5×77,46, also keine Leiste. Quer 749×359 mit
  8 Zeilen: Leinwand 114,80 = Fenster 114,80, keine Leiste. Hochkant 400×756 mit 8 Zeilen: Leinwand 327,67 = Fenster
  327,67, keine Leiste. Der Inhalt ist immer schmaler als das Fenster.
- **`teamColor` – behoben** (nur noch `CrystalHud.teamColor`).
- **Desktop-Namensspalte – behoben.** „Fantasie_mond“ wird bei 1495×764 vollständig angezeigt.

**Device-Simulator (eigene Geräte 750×381 und 778×401 hochkant, `DebugFillRows = 4`, 2 × 4 Zeilen)**
- **Quer (Viewport 749×359, Skala 0,7):** Teams nebeneinander, Tafel 108,87–640,213, vollständig im Bild. Kein
  `TextLabel` mit `TextFits = false`; lange Namen werden mit „…“ gekürzt.
- **Hochkant (Viewport 400×756, Skala 0,97):** Teams untereinander, Tafel 7,177–391,520, vollständig im Bild, keine
  Überläufe (`TextFits` überall true). Die Tafel verdeckt hier die Teamscores oben (ScoresButton liegt bei y 238–265,
  innerhalb der Tafel).
- **Touch:** Die Maus wird im Simulator als `Touch` gemeldet, das ließ sich also prüfen. Ein Tipp auf die Teamscores bei
  geschlossener Tafel öffnet sie (`ScoresButton.Activated` → `en=true`), das funktioniert. **Das Schliessen per Tipp
  funktioniert nicht zuverlässig**, siehe Mangel R2-1.

**Console:** keine Meldungen der Tafel. Die „Infinite yield … PlayerModule“ kommen aus MovementState, nicht aus T-036.

#### Mängel Runde 2
**wichtig**
- `src/client/UI/Scoreboard.luau:275, 329-334`: Seit die Tafel ein `Frame` (`Active = false`) ist, kommt der Touch-Tipp
  dort meist nicht mehr an. Hochkant mit offener Tafel habe ich 8 Tipps auf die Tafel bzw. die verdeckten Scores gemacht
  (Positionen 200,450 / 135,251 / 140,252 / 350,210 / 300,380). Bei 7 davon feuerte `Panel.InputBegan` nicht, die
  Tafel blieb offen und `ScoresButton.Activated` kam ebenfalls nicht an. `UserInputService` meldete die Touches jeweils
  mit `gameProcessed = true`. Nur ein einziger Tipp schloss die Tafel. Wahrscheinliche Ursache: Unter der nicht
  sinkenden Tafel liegt die Touch-Steuerung (`TouchGui` / `DynamicThumbstickFrame`, `GetGuiObjectsAtPosition`), und
  sie bekommt den Touch. Folge: Im Hochformat (`ScreenOrientation = Sensor`) verdeckt die Tafel die Scores, und ein
  Touch-Spieler kann sie praktisch nicht mehr schliessen. Damit ist das Kriterium „zweiter Tipp (Scores oder Tafel)
  schliesst“ nicht erfüllt.
  **Lösung:** Ein Schliessen-Knopf über die ganze Tafel (`TextButton`, `Active = true`, `Activated` → `setOpen(false)`),
  der nur bei Touch sichtbar bzw. aktiv ist. Zum Beispiel `Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch`
  (auf `PreferredInput`-Änderung reagieren) oder nur aktiv, wenn die Tafel über `ScoresTapped` geöffnet wurde. Bei Maus
  und Tastatur bleibt die Tafel damit ohne Klickfläche, Mangel 1 bleibt also behoben. Danach im Simulator hochkant
  prüfen: Tipp auf die Tafel schliesst sie, und ein Tipp auf die Scores bei geschlossener Tafel öffnet sie.

**klein**
- `src/client/UI/Scoreboard.luau:124`: `+ 1` ist eine unbenannte Zahl (Rundungsreserve). **Lösung:** benannte
  Konstante, z. B. `PANEL_HEIGHT_SLACK = 1`.
- `src/client/UI/PlayerStatsTable.luau:268-273`: Die Spaltenköpfe „Getragen“ und „Eingelagert“ stossen ohne Abstand
  aneinander (Screenshots Desktop und hochkant: „GetragenEingelagert“). „Tode“ steht leicht versetzt, weil
  `TextScaled` unterschiedlich verkleinert. **Lösung:** pro Kopf einen kleinen Innenabstand (`UIPadding`) oder kürzere
  Köpfe (z. B. „Trägt“ / „Lager“). Einheitliche Grösse erreicht man mit festem `TextSize` statt `TextScaled`.

Nach Behebung von R2-1 genügt eine Kurzprüfung (Simulator hochkant: Tipp öffnet und schliesst; Desktop: Tab + Klick bleibt
offen; Console).

### Runde 3 (2026-12-15, Commit a276bbf)
Urteil: FREIGEGEBEN

Geprüft per Playtest (Rojo-Stand = a276bbf, Dateigrößen verglichen). `DebugFillRows` war wieder nur lokal und nicht
committet auf 4 gesetzt und ist danach auf 0 zurückgesetzt (`git checkout`, in Studio bestätigt). Das Simulator-Gerät ist
wieder entfernt, Studio steht auf „default“.

- **R2-1 Touch-Schliessen – behoben.** Simulator hochkant (Viewport 400×756, `PreferredInput = Touch`, 2 × 4 Zeilen):
  9 Tipps im Wechsel, alle mit dem erwarteten Ergebnis. Die Tipps lagen auf den Scores bei geschlossener Tafel, auf den
  verdeckten Scores, auf der Tafel unten links (200,450 / 100,500) und auf der Tafel oben rechts (350,210). Jeder Tipp
  öffnet bzw. schliesst die Tafel genau einmal, ohne sofortiges Wieder-Öffnen. `CloseButton.Visible` ist bei offener
  Tafel true und bei geschlossener false.
- **Desktop Tab + Linksklick – weiterhin in Ordnung.** Bei `PreferredInput = KeyboardAndMouse` und `LockCenter` bleibt die
  Tafel offen, `CloseButton.Visible = false`, und der Klick kommt mit `gameProcessedEvent = false` an, wird also nicht
  verbraucht.
- **Spaltenköpfe – behoben.** Screenshots am Desktop (1495×764) und hochkant: „Getragen“, „Eingelagert“ und „Tode“ stehen
  getrennt in gleicher Grösse.
- **`HEIGHT_ROUNDING_MARGIN` – behoben.**
- **Scroll-Fall:** Hochkant mit 4v4 scrollt nichts (Leinwand 327,67 = Fenster 327,67, Tafel 177–520 bei 756 px Höhe).
  Die Schliessfläche ist also aktiv, und man kann schliessen. Quer (750×381) mit 4v4 nebeneinander scrollt ebenfalls nichts
  (Runde 2). Rechnerisch passt auch quer gestapelt mit `ShowCombatColumns = true` (ca. 353 von ca. 497 virtuellen px).
- **Console:** keine Meldungen der Tafel. Die „Infinite yield … PlayerModule“ kommen aus MovementState, nicht aus T-036.

**klein (kein Freigabe-Hindernis, für später)**
- `src/client/UI/Scoreboard.luau:131, 173`: Wenn der Inhalt doch einmal scrollt (sehr kleine Querformat-Geräte, später
  mehr Spalten oder Zeilen), ist `CloseButton` ausgeblendet. Die Tafel nimmt dann fast die ganze Höhe ein und verdeckt
  die Scores, und auf den 8-px-Rand ausserhalb der Tafel reagiert nichts. Ein Touch-Spieler könnte sie dann nicht
  schliessen. Mit der heutigen Konfiguration wird dieser Fall nicht erreicht. **Lösungsvorschlag für später:** eine
  eigene kleine Schliessfläche, die immer sichtbar ist, z. B. ein „×“ in der Teamkopfzeile oder ein aktiver
  Vollbild-Hintergrund hinter der Tafel, der bei Tipp schliesst.
- 2 Clients (Fremdwerte, Sortierung) bleiben eine Handprüfung vor dem Merge.
