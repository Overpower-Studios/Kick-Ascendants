# T-045: Abgrund aktivieren (Sicherheitsboden aus)

- **Status:** geplant (blockiert, bis T-012 und T-033 gemerged sind)
- **Owner:** Fabian
- **Branch:** feature/T-045-abgrund-aktivieren
- **Abhängig von:** T-040; **T-012** (Patrick: Absturzgrenze, `FlightValidator.FellOut`, `ArenaConfig.MinHeight`
  = −50); **T-033** (Kristalle fallen beim Absturz)
- **GDD-Abschnitt:** docs/design/GDD.md#form-und-masse (M3), docs/design/GDD.md#arena-grenzen (F17, F32)

## Ziel
Die Karte „Kreuzwind“ ist unten offen: Wer von den Inseln fällt und sich nicht selbst rettet, stürzt in den
Abgrund. Er wird ohne Tod an den eigenen Spawn gesetzt und verliert getragene Kristalle. Ränder werden dadurch
riskant, und die Kristalle kann man sich nicht per „Heimfallen“ sichern.

## Umfang
- `Crosswind.SafetyFloor.Enabled = false`. Der Sicherheitsboden bleibt als Datenoption erhalten (für Tests oder
  falls M3 anders entschieden wird).
- Den Randschleier (T-042, falls gemerged) nach unten bis `Bounds.Min.Y` statt bis zum Sicherheitsboden führen.
  Das ist datengetrieben und sollte schon so umgesetzt sein, hier nur prüfen.
- Prüfen, dass `CrystalDrops` und die Klemmung aus T-033 mit `Active`-Bounds arbeiten (nicht mehr mit
  `TestArena.Bounds`). T-033 wurde vor T-040 geschnitten, der Name kann dort noch fest stehen. Falls ja: auf
  `Active` umstellen.
- Messen, wie lange ein Absturz bis zur Rücksetzung dauert (siehe Kriterien). Liegt das über
  `AbyssResetTargetTime`, **nicht** selbst ändern, sondern unter „Notizen für Planner“ einen Vorschlag für Patrick
  notieren (z. B. `ArenaConfig.MinHeight` für diese Karte anheben; `ArenaConfig` gehört Patrick).
- **Nicht** Teil dieses Tasks: Änderungen an `FlightValidator`, `ServerTeleport` oder `ArenaConfig` (Patrick),
  Fall-Effekte, Absturz-Hinweis im HUD.

## Betroffene Dateien (geplant)
- `src/shared/Data/Arenas/Crosswind.luau` (shared)
- ggf. `src/server/Modes/CrystalMode/CrystalDrops.luau` (nur `require` auf `Active`)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] In `Workspace.Arena.Geometry` gibt es keinen Sicherheitsboden mehr.
- [ ] Von der Hortinsel springen und nichts drücken: Der Spieler wird aufgefangen, segelt nach unten und landet
      nach Unterschreiten von Y −50 ohne Tod und ohne HP-Verlust auf dem eigenen Spawn (Y ≈ 110). Die Zeit vom
      Verlassen der Kante bis zur Rücksetzung wird gemessen und in der Umsetzung eingetragen.
- [ ] Rettung: Nach dem Absturz von der Hortinsel kann man sich mit einem Tipp Leertaste ausklinken und
      zurück auf die Insel fliegen, ohne zurückgesetzt zu werden.
- [ ] Absturz mit 7 getragenen Kristallen: `CarriedCrystals` = 0 nach der Rücksetzung. 7 Drops liegen innerhalb der
      Bounds an der geklemmten letzten Position (Y = `Bounds.Min.Y` = 40, X/Z an der Absturzstelle) und sind dort
      einsammelbar. Kein Kristall erscheint am Hort.
- [ ] Der Kristall-Zähler im Umlauf bleibt bei 50 (Feld + getragen + eingelagert + Drops, Debug-Ausgabe).
- [ ] Nach dem Zurücksetzen sammelt die Linie Absturzort → Spawn keine Kristalle ein (T-033 Segment-Reset).
- [ ] Keine Errors/Warnings in der Console

## Testanleitung
1. Playtest (1 Spieler), Kristalle per Debug-Befehl geben (`DebugCommands`), von der Hortinsel nach unten springen.
2. Zeit mit Stoppuhr messen: einmal ohne Eingabe, einmal mit W (Sturzflug), einmal mit S (Anbremsen).
3. Command Bar: Position der neuen Drops und `CarriedCrystals` ausgeben.
4. Rettungs-Test: kurz nach dem Absturz Leertaste tippen und zur Insel zurückfliegen.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Crosswind.luau`:
| Wert | Start | Quelle |
|---|---|---|
| `SafetyFloor.Enabled` | false | M3 |

Prüfwert, nur in diesem Dokument (kein Datenwert, kein Code):
| Wert | Start | Quelle |
|---|---|---|
| `AbyssResetTargetTime` | ≤ 8 s ohne Eingabe von der Hortinsel | P. Rechnung: (72 − (−50)) / 12 Studs/s Sinkrate ≈ 10 s, also wahrscheinlich zu lang. Vorschlag an Patrick: `MinHeight` für diese Karte ≈ 0 (≈ 6 s) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
