# T-036: Punktetafel-Overlay (beide Teams, Spielerwerte)

- **Status:** review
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

## Notizen für Planner
- Wenn `ShowCombatColumns = true`: Namensspalte wird sehr schmal, Tafel stapelt dann auch im Querformat (automatisch); Feintuning im Kampf-Feature.
- Namensspalte im Querformat nebeneinander ist ~90 virtuelle px breit; evtl. `NameMaxChars` oder Spaltenbreiten anpassen.
- Tafel deckt bei Touch die Score-Zeile nicht ab (zentriert), Hochformat teilweise schon (Tipp auf Tafel schliesst).

## Review
<!-- reviewer -->
