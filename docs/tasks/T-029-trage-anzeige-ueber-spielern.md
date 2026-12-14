# T-029: Trage-Anzeige über Spielern

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-029-trage-anzeige-ueber-spielern
- **Abhängig von:** T-019
- **GDD-Abschnitt:** docs/design/GDD.md#ui--feedback

## Ziel
Jeder sieht über anderen Spielern, wie viele Kristalle sie tragen – Träger werden zu sichtbaren Zielen.

## Umfang
- `src/client/UI/CarryOverhead.luau`: pro anderem Spieler ein clientseitiges BillboardGui über dem Kopf,
  sichtbar nur wenn `CarriedCrystals > 0`; zeigt Kristall-Symbol (Platzhalter bis A-005) + Zahl.
- Rahmenfarbe = Teamfarbe des Trägers.
- Reine Zahl ohne Maximum (kein Tragelimit, GDD K-5); ab `HeavyCarryThreshold` hervorgehoben (z. B. grösser/pulsierend).
- `AlwaysOnTop = true`, `MaxDistance` als Datenwert; Grösse in Offset+Scale so, dass auf Distanz lesbar.
- Eigene Anzeige über dem eigenen Kopf nicht nötig (steht im HUD).
- **Nicht** Teil dieses Tasks: Spielernamen-/HP-Leisten.

## Betroffene Dateien (geplant)
- `src/client/UI/CarryOverhead.luau` (neu)
- `src/shared/Data/CrystalMode.luau` (`OverheadMaxDistance` ergänzen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Lokaler Test mit 2 Spielern: Spieler 2 sammelt 3 Kristalle → Spieler 1 sieht über ihm „3“ innerhalb von 0,3 s.
- [ ] Bei 0 Kristallen ist keine Anzeige sichtbar.
- [ ] Bei 9 Kristallen normale Anzeige, ab 10 deutlich hervorgehoben; zweistellige Werte (z. B. 24) werden vollständig angezeigt.
- [ ] Anzeige ist auf 150 Studs Entfernung noch lesbar (Zahl erkennbar) und verschwindet ab `OverheadMaxDistance`.
- [ ] Rahmenfarbe entspricht der Teamfarbe des Trägers.
- [ ] Nach Tod/Respawn des Trägers erscheint die Anzeige am neuen Charakter korrekt (kein verwaistes Billboard).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau`:
| Wert | Start | Quelle |
|---|---|---|
| OverheadMaxDistance | 300 Studs | Vorschlag Planner |
| HeavyCarryThreshold | 10 (aus T-015) | Vorschlag Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
