# T-034: Eigene Lebensleiste im HUD

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-034-lebensleiste-hud
- **Abhängig von:** T-028 (CrystalHud.Layout), T-031 (keine Regeneration) – beide gemerged
- **GDD-Abschnitt:** docs/design/GDD.md#game-ui-im-match-prototyp

## Ziel
Der Spieler sieht seine eigenen Lebenspunkte als deutliche Leiste in der unteren Bildmitte und merkt sofort,
wenn er Schaden nimmt. Die kleine Roblox-Standardanzeige oben rechts verschwindet.

## Umfang
- Neues Modul `src/client/UI/HealthBar.luau` (eigene `ScreenGui`, `ResetOnSpawn = false`, Platzhalter-Optik per Code,
  `DisplayOrder` unter CrystalHud, damit das Ergebnis-Overlay sie verdeckt):
  - Leiste + Zahl „aktuell / max“ (z. B. „75 / 100“), liest `Humanoid.Health` und `Humanoid.MaxHealth` des eigenen
    Charakters (MaxHealth nicht fest auf 100 annehmen – Charaktere bekommen später eigene HP).
  - Unter `LowHealthFraction` wechselt die Füllfarbe auf Warnfarbe.
  - Schaden: kurzes Aufblitzen (`DamageFlashDuration`) und ein heller „Nachlauf“-Balken, der nach `TrailDelay`
    in `TrailDrainTime` auf den neuen Wert schrumpft. Heilung (z. B. Spawn mit voller HP) ohne Nachlauf.
  - Während der Spieler tot ist (Humanoid tot oder kein Charakter): Leiste ausgeblendet. Nach dem Spawn wieder
    sichtbar mit voller HP. Verbindungen zum alten Humanoid werden beim Respawn getrennt.
- Position: **untere Mittelspalte**, über der Schubenergie-Leiste (Stapel von unten: Trage-Anzeige → Einlager-Hinweis
  → Schubenergie → Lebensleiste). Breite = `CrystalHud.Layout.CarryWidth`, Skalierung nach den Regeln aus
  `CrystalHud.Layout` (ReferenceHeight/MinScale/MaxScale). Dafür exportiert `BoostEnergyBar` seine Höhe
  (z. B. `BoostEnergyBar.Layout = { Height = … }`) statt dass `HealthBar` die Zahl kopiert.
- Roblox-Standard-Lebensanzeige abschalten: `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)` im Client.
- Neue gemeinsame Datei `src/shared/Data/HudConfig.luau` (shared → im PR-Text erwähnen) mit Abschnitt `Health`
  (Werte siehe unten). Spätere UI-Tasks (T-035 bis T-039) ergänzen eigene Abschnitte in derselben Datei.
- Start in `src/client/init.client.luau` (eine Zeile).
- **Nicht** Teil dieses Tasks: HP von Teammitgliedern (T-035), Spawnschutz-Anzeige, Schadensrichtung,
  Schadenszahlen, Element-/Charaktersymbol (kommt mit Charakteren/Kampf).

## Betroffene Dateien (geplant)
- `src/client/UI/HealthBar.luau` (neu)
- `src/client/UI/BoostEnergyBar.luau` (nur Layout-Export der Höhe)
- `src/client/init.client.luau`
- `src/shared/Data/HudConfig.luau` (neu, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
Alle Punkte mit **1 Spieler** in Studio prüfbar. Schaden per Command Bar (Server):
`game.Players.<Name>.Character.Humanoid:TakeDamage(25)` oder echt: in die Reichweite (25 Studs) des gegnerischen
Horts fliegen (25 Schaden pro Sekunde, T-024).
- [ ] Bei Spawn zeigt die Leiste „100 / 100“ und ist vollständig gefüllt.
- [ ] Nach `TakeDamage(25)` zeigt sie innerhalb von 0,2 s „75 / 100“ und ist zu 75 % gefüllt; der Nachlauf-Balken
      ist ca. 0,4 s noch bei 100 % zu sehen und erreicht nach höchstens 0,8 s ebenfalls 75 %.
- [ ] Bei 30 / 100 ist die Füllung in Normalfarbe, bei 29 / 100 in Warnfarbe.
- [ ] Keine Regeneration sichtbar: Nach `TakeDamage(25)` steht die Leiste auch 10 s später noch auf 75.
- [ ] Mit `Humanoid.MaxHealth = 150; Humanoid.Health = 150` (Command Bar) zeigt sie „150 / 150“, voll gefüllt.
- [ ] Bei Tod verschwindet die Leiste innerhalb von 0,2 s; nach dem Respawn (10 s) erscheint sie mit „100 / 100“.
      Nach drei Toden hintereinander reagiert sie weiterhin genau einmal pro Schaden (kein doppeltes Aufblitzen →
      keine verwaisten Verbindungen).
- [ ] Die Roblox-Standard-Lebensanzeige ist nach Schaden nicht zu sehen.
- [ ] Device-Simulator Phone **quer** (z. B. 750×381) und **hochkant** (z. B. 401×778): Leiste vollständig im Bild,
      keine Überlappung mit Trage-Anzeige, Einlager-Hinweis (per `CarriedCrystals = 10` sichtbar machen),
      Schubenergie-Leiste, Sprungknopf und Thumbstick-Bereich. Positionen als x/y-Bereiche im Umsetzungsteil notieren.
- [ ] Bei Matchende verdeckt das Ergebnis-Overlay die Leiste.
- [ ] Keine Errors/Warnings in der Console

## Balancing-/Layout-Startwerte
In `src/shared/Data/HudConfig.luau`, Abschnitt `Health`:
| Wert | Start | Quelle |
|---|---|---|
| `LowHealthFraction` | 0,3 (Warnfarbe unter 30 %) | P |
| `DamageFlashDuration` | 0,25 s | P |
| `TrailDelay` | 0,4 s | P |
| `TrailDrainTime` | 0,3 s | P |
| `BarHeight` | 18 virtuelle px (Breite = `CrystalHud.Layout.CarryWidth` = 140) | P |
| `TextSize` | 14 virtuelle px | P |
| `Gap` | = `CrystalHud.Layout.Gap` (4) zur Schubleiste | P |

Farben als benannte Konstanten oben im Modul (wie in CrystalHud). Rechenbeispiel Hochformat 401×778
(Skalierung 1,08): Lebensleiste ca. y 640–659, x 125–276; Sprungknopf beginnt bei x ≈ 306 → kein Überlappen.

---
## Umsetzung
**Geänderte Dateien:** `src/client/UI/HealthBar.luau` (neu), `src/shared/Data/HudConfig.luau` (neu, shared, Abschnitt `Health`),
`src/client/UI/BoostEnergyBar.luau` (nur `BoostEnergyBar.Layout = { Height }`), `src/client/init.client.luau` (eine Zeile).
Standardanzeige: `SetCoreGuiEnabled(Health, false)` mit bis zu 10 Wiederholungen (pcall), da der Aufruf kurz nach Start fehlschlagen kann.

**Test:** Rojo-Stand im Studio verifiziert, Playtest mit 1 Spieler; Client-Sampler (`execute_luau` Client) las Text/Füllung/Nachlauf/Farbe
alle 0,05–0,5 s, Schaden/Tod per `execute_luau` Server (`TakeDamage`, `Health = …`, `MaxHealth = 150`).

**Ergebnis pro Kriterium**
- [x] Spawn: „100 / 100“, Füllung 1,0.
- [x] `TakeDamage(25)`: „75 / 100“ und Füllung 0,75 im ersten Messpunkt nach dem Schaden (<0,1 s). Nachlauf blieb ca. 0,4 s bei 1,0, erreichte 0,75 nach ca. 0,7 s.
- [x] Health 30/100: Normalfarbe (0,37/0,84/0,47); 29/100: Warnfarbe (1/0,35/0,27).
- [x] Keine Regeneration: nach Schaden stand die Leiste über 12 s unverändert (125/150 bzw. 75/100).
- [x] `MaxHealth = 150; Health = 150`: „150 / 150“, Füllung 1,0, Nachlauf 1,0.
- [x] Tod: Leiste unsichtbar nach <0,2 s (Health=0 → 0,15 s im Messraster); Respawn nach ca. 10 s mit „100 / 100“. Drei Tode nacheinander, danach ein `TakeDamage(20)`: genau 1 Aufblitzen gemessen.
- [x] Standardanzeige: `GetCoreGuiEnabled(Health)` = false. Optisch nicht per Screenshot geprüft (Studio-Playtest zeigt die Core-Leiste ohnehin nur teils).
- [~] Layout Phone: im Device Simulator **nicht** geprüft (nur Desktop-Viewport 1495×706 gemessen: Lebensleiste y 580,5–598,1, Schubleiste y 602,1–617,8, x 678,5–815,8 → 4 px Abstand, keine Überlappung). Rechnerisch aus CrystalHud.Layout (unterer Abstand 110 virt. px): Hochkant 401×778 (Skalierung 1,08): y ≈ 640–659, x ≈ 125–276; quer 750×381 (Skalierung 0,7, geklemmt): y ≈ 291–304, x ≈ 326–424. Gleiche Breite/Mitte wie Schubleiste, Joystick/Knöpfe liegen ausserhalb. Einlager-Hinweis mit `CarriedCrystals = 10` nicht visuell geprüft.
- [~] Matchende-Overlay: nicht live geprüft; HealthBar hat DisplayOrder 3 (CrystalHud 6, dort liegt das Overlay) → liegt darunter.
- [x] Console: keine Errors/Warnings von HealthBar. Vorhanden (nicht von T-034): „Infinite yield … PlayerModule“ aus MovementState (Line 151) bei Spawn/Respawn, ContentId-Warnung 203785492.

## Notizen für Planner
- Device-Simulator-Test (quer/hochkant, Einlager-Hinweis) und Matchende-Overlay stehen noch aus (menschlich prüfen).
- MovementState.disableDefaultControls: Infinite yield auf PlayerModule bei jedem Respawn (Patrick).

## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff origin/plan/game-ui-tasks...HEAD` (5 Dateien), Rojo-Stand in Studio (HealthBar, HudConfig, BoostEnergyBar.Layout vorhanden),
eigener Playtest mit 1 Spieler. Messung per Client-Sampler (RenderStepped), Schaden/Tod per Server-`execute_luau`.
Device Simulator: eigenes Phone-Profil 778×401 (Viewport hochkant 400×756, quer 776×380), `CarriedCrystals = 10` nur clientseitig gesetzt.

### Akzeptanzkriterien
- [x] Spawn „100 / 100“, Füllung 1,0 – erfüllt.
- [x] `TakeDamage(25)`: „75 / 100“ + Füllung 0,75 im ersten Frame nach der Änderung; Nachlauf bei 1,0 bis ca. 0,4 s, 0,75 erreicht nach ca. 0,70 s – erfüllt. Aufblitzen sichtbar (Füllung startet fast weiss, nach 0,25 s Normalfarbe).
- [x] 30 / 100 Normalfarbe (0,37/0,84/0,47), 29 / 100 Warnfarbe (1,00/0,35/0,27) – erfüllt.
- [x] Keine Regeneration: 29 / 100 auch nach 11 s unverändert – erfüllt.
- [x] `MaxHealth = 150; Health = 150`: „150 / 150“, Füllung und Nachlauf 1,0 – erfüllt.
- [x] Tod: Leiste unsichtbar ca. 0,1 s nach `Health = 0`; Respawn nach ca. 10 s mit „100 / 100“. Drei Tode hintereinander, danach `TakeDamage(20)`: genau ein Aufblitzen, Text „80 / 100“ – erfüllt.
- [x] Standardanzeige: `GetCoreGuiEnabled(Health)` = false nach Schaden – erfüllt (Core-Leiste in Studio optisch nur eingeschränkt prüfbar).
- [x] Device Simulator (gemessene AbsolutePosition in Viewport-Pixeln):
  - Hochkant 400×756: Lebensleiste x 132–268, y 574–591; Schubleiste y 595–611; Einlager-Hinweis y 615–636 (Text 206 px breit, zentriert ≈ x 97–303); Trage-Anzeige y 640–682; Sprungknopf x 305–375 / y 608–678; Thumbstick x 29–103. Keine Überlappung der Lebensleiste.
  - Quer 776×380: Lebensleiste x 339–437, y 232–245; Schubleiste y 248–259; Hinweis y 262–277; Trage-Anzeige y 280–311; Sprungknopf x 681–751; Thumbstick x 29–103 (Aktivierungszone bis x 310). Keine Überlappung.
  - Screenshots beider Lagen bestätigen: Leiste vollständig im Bild.
- [x] Matchende: regulärer Ablauf (Zeitablauf 0:0 → SuddenDeath → „Unentschieden“). Ergebnis-Overlay (CrystalHud, DisplayOrder 6, Dimmung 0,45) liegt über der Lebensleiste (DisplayOrder 3); Screenshot bestätigt die abgedunkelte Leiste unter dem Overlay – erfüllt (Overlay ist bewusst halbtransparent, wie bei der Schubleiste).
- [x] Console: keine Errors/Warnings aus HealthBar. Vorhanden, nicht von T-034: ContentId-Warnung 203785492, „Infinite yield … PlayerModule“ (MovementState Line 151, Patrick).

### Regeln
- `--!strict` in beiden neuen Modulen, Services oben, `task.*`, keine deprecated APIs, Farben als benannte Konstanten, Tuning-Werte in `HudConfig.Health`.
- Ownership: nur `src/client/UI/` (Fabian), `src/shared/Data/HudConfig.luau` (shared → im PR-Text erwähnen), `init.client.luau` eine Zeile. Keine Remotes, keine Server-Logik → keine Sicherheitsfläche.
- Connections: Humanoid-Verbindungen werden bei jedem `onCharacter` getrennt (im Playtest bestätigt), Tweens/Verzögerungen über `animationId` entwertet.
- Scope: nichts über den Task hinaus. IP: keine Original-Namen oder -Inhalte.

### Mängel (nach Schwere: kritisch / wichtig / klein)
Keine kritischen oder wichtigen Mängel.
- klein – `src/client/UI/HealthBar.luau:203` – `WaitForChild("Humanoid", 10)`: Magic Number. Als Konstante oben (z. B. `HUMANOID_WAIT_TIMEOUT = 10`).
- klein – `src/client/UI/HealthBar.luau:52` / `:167` – `humanoid` wird gesetzt, aber nie gelesen (toter Zustand). Entfernen.
- klein – `src/client/UI/HealthBar.luau:124` – Bei einem zweiten Treffer innerhalb von `TrailDelay + TrailDrainTime` springt der Nachlauf vom noch sichtbaren älteren Wert auf `shownFraction` (Wert nach dem ersten Treffer); bei schnellen Kick-Serien geht der kumulierte Nachlauf verloren. Vorschlag: aktuellen Stand beibehalten, z. B. `trailFrame.Size = UDim2.fromScale(math.max(trailFrame.Size.X.Scale, shownFraction), 1)`. Für die Kriterien nicht relevant, beim nächsten Anfassen mitnehmen.
- Hinweis (nicht T-034): Der Einlager-Hinweis aus T-028 endet hochkant bei x ≈ 303, der Sprungknopf beginnt bei 305 – knapp, aber ohne Überlappung.
