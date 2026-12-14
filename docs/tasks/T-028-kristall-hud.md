# T-028: HUD Kristall-Modus (Timer, Teamscores, Trage-Menge, Ergebnis)

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-028-kristall-hud
- **Abhängig von:** T-017, T-019, T-021, T-027
- **GDD-Abschnitt:** docs/design/GDD.md#ui--feedback

## Ziel
Der Spieler sieht jederzeit Restzeit, Stand beider Teams und wie viele Kristalle er selbst trägt;
am Ende erscheint das Ergebnis, und er wird gewarnt, wenn ein eigener Hort angegriffen wird.

## Umfang
- `src/client/UI/CrystalHud.luau` (per Code erzeugte ScreenGui, Platzhalter-Optik, eigenes Layout):
  - Restzeit mm:ss aus `MatchTimeLeft`; in den letzten `FinalCountdownWarning` Sekunden rot; in `SuddenDeath` Hinweis „Sudden Death“.
  - Teamscores aus `Team.CrystalScore`, eigenes Team links / farblich markiert.
  - Eigene Trage-Menge als reine Zahl aus `CarriedCrystals` (kein Maximum, kein Tragelimit – GDD K-5);
    ab `HeavyCarryThreshold` hervorgehoben + Hinweis „Schwer beladen – einlagern!“.
  - Respawn-Countdown aus `RespawnAt` (T-018), solange tot.
  - `VaultAlert` → 2 s Warnbanner „Hort wird angegriffen“.
  - `MatchEnded` → Ergebnis-Overlay (Sieg / Niederlage / Unentschieden + Endstand) bis zum nächsten Zyklus.
- Texte im Code als Konstanten in einer Tabelle (später lokalisierbar); keine Texturen mit Schrift.
- Skaliert auf Mobile (UIScale/AnchorPoints; nichts ausserhalb des sichtbaren Bereichs bei 1334×750).
- **Nicht** Teil dieses Tasks: Minimap (T-030), Overhead-Anzeige (T-029), finale Icons (A-005).

## Betroffene Dateien (geplant)
- `src/client/UI/CrystalHud.luau` (neu)
- `src/client/init.client.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Timer zeigt während `Running` die Restzeit und weicht höchstens 1 s von `MatchTimeLeft` ab; ab 0:20 rot.
- [ ] Nach Einlagern ändert sich der Teamscore im HUD innerhalb von 0,5 s.
- [ ] Trage-Anzeige folgt `CarriedCrystals` innerhalb von 0,2 s und zeigt kein „/ Maximum“; bei 9 kein Hinweis, ab 10 erscheint der Einlager-Hinweis; auch 3-stellige Werte (per Command Bar 120) passen ins Feld.
- [ ] Während der Respawn-Wartezeit wird ein Countdown angezeigt, der bei 0 endet, wenn der Spieler erscheint.
- [ ] Bei Hort-Schaden (Debug-Befehl aus T-025) sehen nur Spieler des betroffenen Teams das Warnbanner.
- [ ] Bei Matchende sehen Gewinner „Sieg“, Verlierer „Niederlage“, bei Draw beide „Unentschieden“, jeweils mit Endstand.
- [ ] Im Device-Emulator (Phone, Querformat) sind alle Elemente vollständig sichtbar und überlappen sich nicht.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| FinalCountdownWarning | 20 s | Vorschlag Recherche |
| HeavyCarryThreshold (in `CrystalMode.luau`) | 10 | Vorschlag Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
