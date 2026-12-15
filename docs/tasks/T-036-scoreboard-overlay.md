# T-036: Punktetafel-Overlay (beide Teams, Spielerwerte)

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
