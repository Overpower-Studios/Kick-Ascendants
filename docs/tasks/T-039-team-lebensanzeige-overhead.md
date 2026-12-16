# T-039: Lebensanzeige der Teammitglieder über dem Kopf

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-039-team-lebensanzeige-overhead
- **Abhängig von:** T-034 (`HudConfig.Health`-Werte/Farben); baut auf T-029 (CarryOverhead, gemerged) auf
- **GDD-Abschnitt:** docs/design/GDD.md#game-ui-im-match-prototyp

## Ziel
Der Spieler sieht über jedem Teammitglied eine kleine Lebensleiste und erkennt so auf einen Blick, wer angeschlagen ist
und Schutz braucht. Für Gegner gilt eine klare, einstellbare Regel statt der zufälligen Roblox-Standardanzeige.

## Umfang
- `src/client/UI/CarryOverhead.luau` erweitern (gleiches `BillboardGui`, damit Trage-Zähler und Lebensleiste nie
  übereinander liegen; Modul darf dafür in `PlayerOverhead.luau` umbenannt werden – dann `init.client.luau` anpassen):
  - Dünne Lebensleiste (`Humanoid.Health / MaxHealth`) über **anderen Spielern des eigenen Teams**, unterhalb bzw.
    oberhalb des Trage-Zählers (fester Platz, auch wenn der Zähler ausgeblendet ist).
  - Warnfarbe unter `HudConfig.Health.LowHealthFraction` (gleiche Regel wie die eigene Leiste, T-034).
  - Bei voller HP ausgeblendet, wenn `HideAtFullHealth = true` (weniger Bildschirm-Lärm), sonst immer sichtbar.
  - Gegner: Lebensleiste nur, wenn `ShowEnemyHealth = true` (Start: false – Entscheidung gehört zum Kampf-Feature, U6).
  - Reaktion auf Teamwechsel (Gegner ↔ Teammitglied) ohne Respawn.
  - Verbindungen zum alten Humanoid werden bei Respawn/CharacterRemoving getrennt.
- Roblox-Standard-Lebensanzeige über **anderen** Charakteren lokal abschalten
  (`Humanoid.HealthDisplayType = AlwaysOff` beim Anhängen), damit die Regel oben die einzige Quelle ist. Namensanzeige
  bleibt unverändert.
- Sichtweite: `CrystalMode.OverheadMaxDistance` (300) für den ganzen Billboard wie bisher.
- **Nicht** Teil dieses Tasks: Team-Liste mit HP am Bildschirmrand (die Punktetafel T-036 zeigt HP aller Spieler),
  Schadenszahlen, Markierung „wird angegriffen“ (Kampf-Feature), Ziel-Markierungen/Lock-on (Patrick).

## Betroffene Dateien (geplant)
- `src/client/UI/CarryOverhead.luau` (ggf. umbenannt in `PlayerOverhead.luau`)
- `src/client/init.client.luau` (nur bei Umbenennung)
- `src/shared/Data/HudConfig.luau` (shared: Abschnitt `Overhead`)

## Akzeptanzkriterien (im Playtest prüfbar)
Die meisten Punkte brauchen **2 Clients** (Studio → Test → Local Server, 2 Spieler). Der Match-Code verteilt 2 Spieler
auf verschiedene Teams; für Teammitglied-Tests per Command Bar `game.Players.Player2.Team = game.Teams.<Team von Player1>`.
Schaden per Command Bar `game.Players.Player2.Character.Humanoid:TakeDamage(n)`.
- [ ] 2 Clients, gleiches Team: Player1 sieht über Player2 nach `TakeDamage(40)` innerhalb von 0,3 s eine Leiste bei 60 %.
- [ ] Bei 29 % ist sie in Warnfarbe, bei 30 % nicht.
- [ ] Mit `HideAtFullHealth = true` ist über einem Teammitglied mit voller HP keine Leiste; nach Schaden erscheint sie.
- [ ] Trägt Player2 gleichzeitig 12 Kristalle, sind Trage-Zähler (hervorgehoben) und Lebensleiste beide vollständig
      lesbar und überlappen sich nicht – geprüft aus ca. 20 und ca. 150 Studs Abstand (Screenshot).
- [ ] 2 Clients, verschiedene Teams, `ShowEnemyHealth = false`: Player1 sieht über dem verletzten Player2 **keine**
      Lebensleiste – weder unsere noch die Roblox-Standardanzeige. Mit `ShowEnemyHealth = true` erscheint unsere Leiste.
- [ ] Teamwechsel per Command Bar schaltet die Leiste über Player2 innerhalb von 0,5 s an bzw. aus, ohne Respawn.
- [ ] Nach Tod und Respawn von Player2 zeigt die Leiste wieder korrekt; nach drei Respawns keine doppelten Billboards
      über Player2 (Explorer: genau ein Overhead-Billboard am Kopf).
- [ ] 1 Client: Über dem eigenen Charakter erscheint keine Leiste.
- [ ] Keine Errors/Warnings in der Console

## Balancing-/Layout-Startwerte
In `src/shared/Data/HudConfig.luau`, Abschnitt `Overhead`:
| Wert | Start | Quelle |
|---|---|---|
| `HealthBarWidth` | 60 px (Billboard-Pixel) | P |
| `HealthBarHeight` | 6 px | P |
| `HideAtFullHealth` | true | P (U6) |
| `ShowEnemyHealth` | false | P (U6, Kampf-Feature entscheidet) |
| Sichtweite | `CrystalMode.OverheadMaxDistance` = 300 Studs | bestehend (T-029) |

---
## Umsetzung
**Geänderte Dateien:** `src/client/UI/CarryOverhead.luau` (Modul nicht umbenannt, `init.client.luau` unverändert),
`src/shared/Data/HudConfig.luau` (**shared**: neuer Abschnitt `Overhead` mit HealthBarWidth/-Height, HideAtFullHealth, ShowEnemyHealth).

**Umsetzung:** Das Billboard hat jetzt feste Grösse (Zähler oben, Lebensleiste 4 px darunter am Kopf), Zähler und Leiste
sind getrennte Kinder und können sich nicht überlappen. Humanoid-Verbindungen (HealthChanged, MaxHealth) hängen pro Eintrag
und werden in `destroyEntry` (Respawn/CharacterRemoving/PlayerRemoving) getrennt. Teamwechsel des anderen Spielers
(`Team`-Signal) und des lokalen Spielers (Refresh aller Einträge) aktualisieren die Leiste. `HealthDisplayType = AlwaysOff`
wird für alle fremden Charaktere beim Anhängen gesetzt. Leiste nur bei Humanoid-Health > 0.

**Test:** Studio hat nur 1 Spieler; Rojo-Sync geprüft (Quelltext im Studio enthält neuen Code), Playtest gestartet,
Console gelesen (nur bereits bestehende Meldungen: ContentId-Asset-Typ, Infinite-yield PlayerModule aus MovementState – nicht aus diesem Task).
Der Code verfolgt nur andere Spieler (`Player`-Objekte), ein Rig-Dummy ist daher nicht nutzbar.

| Kriterium | Ergebnis |
|---|---|
| 60 % nach TakeDamage(40) binnen 0,3 s | Nicht prüfbar (2 Clients nötig); per Code-Lesung: HealthChanged -> refresh -> Füllung = Health/MaxHealth sofort. Von Hand mit 2 Clients zu prüfen. |
| Warnfarbe unter 30 % | Nicht prüfbar (2 Clients); Code: `fraction < LowHealthFraction` (29 % rot, 30 % nicht), gleiche Regel wie T-034. Von Hand mit 2 Clients. |
| HideAtFullHealth | Nicht prüfbar (2 Clients); Code: bei fraction >= 1 und Schalter true wird die Leiste ausgeblendet. Von Hand mit 2 Clients. |
| Zähler + Leiste überlappen nicht (20/150 Studs) | Nicht prüfbar (2 Clients, Screenshot zeigt BillboardGui nicht); per Layout: feste Billboard-Grösse 96x54, Zähler oben (max. 44 px), Leiste unten (6 px) mit 4 px Abstand. Von Hand mit 2 Clients. |
| Gegner: keine Leiste, keine Standardanzeige; mit ShowEnemyHealth true unsere | Nicht prüfbar (2 Clients); Code: Nicht-Teammitglied + ShowEnemyHealth=false -> Leiste aus, HealthDisplayType AlwaysOff. Von Hand mit 2 Clients. |
| Teamwechsel ohne Respawn binnen 0,5 s | Nicht prüfbar (2 Clients); Code: Team-Signal -> sofortiger refresh (eigener + fremder Teamwechsel). Von Hand mit 2 Clients. |
| Respawn, keine doppelten Billboards | Nicht prüfbar (2 Clients); Code: `attach` ruft zuerst `destroyEntry` (Billboard + Verbindungen). Von Hand mit 2 Clients. |
| 1 Client: keine Leiste über eigenem Charakter | Geprüft: im Playtest 0 CarryOverhead-Instanzen im eigenen Charakter (LocalPlayer wird nicht getrackt). |
| Keine Errors/Warnings | Geprüft: keine neuen Errors/Warnings durch diesen Task (nur oben genannte bestehende Meldungen). |

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->

## Review (2026-12-15)
Urteil: FREIGEGEBEN (mit Handprüfung durch 2 Clients vor dem Merge, siehe unten)

Geprüft: `git diff origin/feature/T-038-respawn-anzeige...HEAD` (CarryOverhead.luau, HudConfig.luau, Task-Datei), GDD U6/U7,
CLAUDE.md. Playtest (1 Client) mit **Test-Harness nur in der laufenden Play-Sitzung**: Klon des Moduls im Client, der
`attach`/`refresh`/`entries`/`destroyEntry` exportiert, ein Schein-Player (Tabelle mit `Character`, `Team`, `GetAttribute`)
und ein verankerter Klon des eigenen Charakters 20 Studs vor der Kamera. Nichts in `src/` geändert, Harness und Rig
danach gelöscht, Play gestoppt. Screenshots zeigen BillboardGuis nicht (nur 2D-Ebene) – Layout daher über
`AbsolutePosition/AbsoluteSize` gemessen.

### Akzeptanzkriterien
- 60 % nach TakeDamage(40): **Logik erfüllt (Harness)** – Health 60 → Füllung 0,60, Leiste sichtbar, sofort per
  HealthChanged. Mit 2 echten Clients (Replikation) nicht prüfbar → von Hand.
- 29 % Warnfarbe, 30 % nicht: **Logik erfüllt (Harness)** – 29 → rot, 30 → grün (`<` wie HealthBar.luau:78).
- HideAtFullHealth: **Logik erfüllt (Harness)** – 100 HP → Leiste aus (Zähler bleibt, wenn Kristalle getragen),
  0 Kristalle + volle HP → Billboard aus; nach Schaden wieder an.
- Zähler (12, hervorgehoben) + Leiste ohne Überlappung: **Layout erfüllt (gemessen)** – Billboard 96x54, Zähler
  0..44 px, Leiste 48..54 px (60 px breit, zentriert). Offset-Grössen → gleiche Pixelgrösse bei 20 und 150 Studs.
  UIStroke (3 px, Outer) reicht bis 47 px → sichtbare Lücke nur 1 px (siehe klein 2). Screenshot aus 20/150 Studs mit
  2 Clients → von Hand.
- Gegner ohne Leiste / ohne Standardanzeige: **Logik erfüllt (Harness)** – anderes Team und `Team = nil` → Billboard aus;
  `HealthDisplayType = AlwaysOff` am Rig gesetzt. `ShowEnemyHealth = true` nicht im Harness geprüft (Config eingefroren),
  Code-Zweig trivial (CarryOverhead.luau:159). Sichtbarkeit der Roblox-Standardanzeige → von Hand.
- Teamwechsel ohne Respawn: **Logik erfüllt (Harness)** – Team umgestellt + refresh → sofort an/aus. Ob das
  `Team`-Signal auf dem Client (fremder und eigener Spieler) feuert → von Hand.
- Respawn, keine doppelten Billboards: **Logik erfüllt (Harness)** – 3x `attach` hintereinander → genau 1 Billboard,
  alte Humanoid-Verbindungen getrennt (destroyEntry). Tod: Health 0 → Leiste/Billboard aus. Echter Respawn → von Hand.
- 1 Client, keine Leiste über eigenem Charakter: **erfüllt** – 0 CarryOverhead-Instanzen am eigenen Charakter, auch nach
  Schaden (LocalPlayer wird in `track` übersprungen).
- Keine Errors/Warnings: **erfüllt** – Console nur mit bestehenden Meldungen (ContentId-Asset-Typ,
  Infinite yield PlayerModule aus Movement/MovementState), keine aus diesem Task oder dem Harness.

### Regeln / Robustheit
- `--!strict`, Services oben, keine deprecated APIs, `task.*`: ok. Werte in `HudConfig.Overhead` (shared – im PR-Text
  erwähnen), lokale Layout-Konstanten benannt. Ownership: nur `src/client/UI/` (Fabian) + shared. Scope eingehalten.
- Leaks: Humanoid-Verbindungen pro Eintrag, getrennt bei Respawn/CharacterRemoving/PlayerRemoving; Player-Verbindungen
  in `untrack`. Race „neuer Charakter während WaitForChild(Humanoid)“ durch `entries[player] == entry` abgefangen.
  Die einmalige `LocalPlayer.Team`-Verbindung lebt bewusst so lange wie das Modul (Start nur einmal) – ok.
- Keine Remotes, rein clientseitig; nichts Server-relevantes. IP: keine Original-Namen/-Inhalte.

### Mängel (nach Schwere)
**kritisch:** keine
**wichtig:** keine
**klein:**
- src/client/UI/CarryOverhead.luau:36 – Billboard-Breite ist fest `HEAVY_SIZE.X` (96); wird `HealthBarWidth` > 96
  eingestellt, ragt die Leiste über das Billboard hinaus. → `math.max(HEAVY_SIZE.X.Offset, Config.HealthBarWidth)`.
- src/client/UI/CarryOverhead.luau:28/91 – `BAR_GAP = 4` bei UIStroke 3 px (Outer) → nur 1 px sichtbarer Abstand
  zwischen hervorgehobenem Zähler-Rahmen und Leiste. → Abstand aus `STROKE_THICKNESS + BAR_GAP` berechnen.
- src/client/UI/CarryOverhead.luau:77-82 – Durch die feste Höhe 54 px sitzt der Trage-Zähler 5–12 px höher als in T-029
  (Billboard-Mitte = Kopf + 3 Studs). Optisch unkritisch; ggf. `HEAD_OFFSET` bzw. Anker nachjustieren.
- src/client/UI/CarryOverhead.luau:29-31 – Leistenfarben duplizieren HealthBar.luau:30-31. → gemeinsam in `HudConfig`
  (oder einem UI-Farbmodul) ablegen, damit die Warnfarbe nicht auseinanderläuft.
- src/client/UI/CarryOverhead.luau:243-245 (bestehend aus T-029) – CharacterRemoving zerstört den Eintrag ohne Prüfung,
  zu welchem Charakter er gehört; käme das Signal nach CharacterAdded, wäre die neue Anzeige weg. → Charakter-Argument
  mit `entry.gui.Adornee:IsDescendantOf(character)` vergleichen.
- src/client/UI/CarryOverhead.luau:204-210 (bestehend aus T-029) – Verlässt der Spieler während `WaitForChild("Head")`,
  kann noch ein Eintrag für ihn angelegt werden (Player-Referenz bleibt in `entries`). → zusätzlich `playerConns[player]`
  prüfen, bevor der Eintrag gesetzt wird.

### Vor dem Merge von Hand mit 2 Clients (Local Server) prüfen
1. Gleiches Team, `TakeDamage(40)` → Leiste 60 % sofort; 29 %/30 % Farbwechsel.
2. Volle HP → keine Leiste; nach Schaden erscheint sie.
3. 12 Kristalle + Schaden: Zähler und Leiste lesbar, keine Überlappung aus ca. 20 und 150 Studs (Screenshot).
4. Verschiedene Teams: keine Leiste und **keine Roblox-Standardanzeige** über verletztem Gegner.
5. Teamwechsel per Command Bar (Player2 und Player1) schaltet die Leiste binnen 0,5 s um.
6. 3x Tod/Respawn von Player2 → Leiste korrekt, genau ein `CarryOverhead`-Billboard am Kopf.
