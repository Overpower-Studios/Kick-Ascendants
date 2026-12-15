# T-029: Trage-Anzeige über Spielern

- **Status:** review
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
**Geänderte Dateien:** `src/client/UI/CarryOverhead.luau` (neu), `src/client/init.client.luau` (+2 Zeilen am Ende: Start-Aufruf), `src/shared/Data/CrystalMode.luau` (+`OverheadMaxDistance = 300`, vor dem Drop-Block). `HeavyCarryThreshold` existierte schon.

**Umsetzung:** BillboardGui pro anderem Spieler am Kopf (Adornee/Parent = Head, wird mit Charakter zerstört), `AlwaysOnTop`, `MaxDistance = OverheadMaxDistance`, Pixelgrösse (Offset) 64x30, ab Threshold 96x44 + goldene Zahl. Rahmen = UIStroke in `player.Team.TeamColor`. Kristall-Symbol = Platzhalter (gedrehtes Quadrat, kein Asset). Reagiert auf `CarriedCrystals`-Attribut und Team-Wechsel; CharacterAdded/Removing und PlayerRemoving räumen auf. Eigener Spieler ausgeblendet.

**Testvorgehen:** Nur 1 Studio-Spieler. Für den Test wurde die Selbst-Ausblendung temporär in der Datei umgangen (`if false and ...`, danach zurückgesetzt und nicht committet). Attribut per Server-`execute_luau` gesetzt (echte Replikation), Zustand per Client-`execute_luau` gelesen.

| Kriterium | Ergebnis |
|---|---|
| 3 Kristalle sichtbar innerhalb 0,3 s | Teilweise: nach Setzen von 3 zeigte der direkt folgende Client-Read Enabled=true, Text "3". Exakte Latenz nicht gemessen; die Anzeige ist ereignisgesteuert (AttributeChangedSignal), keine Polling-Verzögerung. Echter 2-Spieler-Test nicht möglich. |
| 0 Kristalle: keine Anzeige | OK (Enabled=false bei Start und nach Rücksetzen auf 0) |
| 9 normal / 10 hervorgehoben / 24 vollständig | OK per Property-Check: 9 -> 64x30 weiss; 10 -> 96x44 gold; 24 -> Text "24", 96x44. Visuell nicht geprüft (s. u.). |
| Lesbar auf 150 Studs, weg ab 300 | Nicht visuell geprüft. Grösse ist Pixel-Offset (distanzunabhängig), MaxDistance=300 und AlwaysOnTop=true per Property bestätigt; Culling macht die Engine. |
| Rahmenfarbe = Teamfarbe | OK per Property: Rot und nach Teamwechsel Blau, UIStroke.Color == Team.TeamColor.Color |
| Tod/Respawn | OK: nach Tod (Health=0) bei 24 Kristallen genau 1 CarryOverhead im Workspace, am neuen Kopf, Text 24, kein verwaistes Billboard |
| Console | Keine Errors/Warnings aus T-029-Code. Vorhanden: "ContentId ... Asset type does not match" (3x) und ein Assistant-Hinweis zum Kamera-Typ, beide nicht von diesem Code. |

**Nicht geprüft / Grund:** `screen_capture` zeigte BillboardGuis grundsätzlich nicht (auch ein Kontroll-BillboardGui mit rotem/grünem Frame blieb unsichtbar, ein ScreenGui-Frame dagegen sichtbar). Lesbarkeit, Hervorhebung und Teamfarbe sind daher nur per Property geprüft, nicht per Screenshot. Bitte manuell mit 2 Clients visuell prüfen.

**Infrastruktur:** rojo serve lief nicht, neu gestartet auf 34872; Rojo-Plugin zeigte Fehlerdialog, per GUI-Klick bestätigt und verbunden.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
