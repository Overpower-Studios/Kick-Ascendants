# T-039: Lebensanzeige der Teammitglieder über dem Kopf

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
