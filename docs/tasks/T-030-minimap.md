# T-030: Minimap mit Kristallen, Horten und Top-Träger

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-030-minimap
- **Abhängig von:** T-016, T-019, T-021
- **GDD-Abschnitt:** docs/design/GDD.md#ui--feedback

## Ziel
Eine Minimap zeigt Kristalle im Feld, Teamkameraden, alle Horte und hebt den gegnerischen Spieler
mit den meisten Kristallen hervor – damit Teams Wege planen und Träger jagen können.

## Umfang
- `src/client/UI/Minimap.luau`: 2D-Draufsicht (X/Z) als Frame in einer Ecke, nach Spieler-Blickrichtung
  rotiert oder nordfest (Entscheidung des Implementers, im PR begründen); Kartenausschnitt aus Arena-Bounds (T-016).
- Marker (Platzhalter-Formen bis A-005):
  - Kristalle im Feld (inkl. Drops) – klein, neutral
  - eigene Teamkameraden – Teamfarbe; eigener Spieler hervorgehoben
  - die beiden Horte (einer je Team, nahe am jeweiligen Spawn) – Teamfarbe; Bestand (`Stored`) als kleine Zahl
    oder Füllgrad am Marker; leerer Hort blasser dargestellt
  - Gegner **nur** der mit der höchsten `CarriedCrystals` (> 0) – deutliche Markierung; andere Gegner unsichtbar
- Aktualisierung mit fester Rate (Datenwert), nicht jeden Frame für jeden Kristall neu erzeugen (Pooling).
- Höhe (Y) wird ignoriert.
- **Nicht** Teil dieses Tasks: Vollbild-Karte, Zoom, finale Optik.

## Betroffene Dateien (geplant)
- `src/client/UI/Minimap.luau` (neu)
- `src/shared/Data/CrystalMode.luau` (`MinimapUpdateRate` ergänzen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Bei Matchstart zeigt die Minimap 50 Kristall-Marker an Positionen, die dem Layout entsprechen.
- [ ] Eingesammelte Kristalle verschwinden innerhalb von 0,5 s von der Minimap; Drops erscheinen.
- [ ] Teamkameraden sind sichtbar, Gegner ohne Kristalle nicht.
- [ ] Trägt Gegner X 4 und Gegner Y 7 Kristalle, ist nur Y markiert; legt Y ein, wechselt die Markierung innerhalb von 0,5 s zu X.
- [ ] Beide Horte sind in Teamfarbe sichtbar; der Bestand am Marker ändert sich innerhalb von 0,5 s nach Einlagern bzw. Hort-Schaden; ein leerer Hort ist blasser.
- [ ] Wegen der gespiegelten Karte liegen die Marker beider Team-Hälften sichtbar symmetrisch (Plausibilitätscheck der Koordinaten-Umrechnung).
- [ ] Die Client-FPS sinken durch die Minimap um höchstens 5 % (MicroProfiler oder Stats-Overlay vorher/nachher).
- [ ] Im Device-Emulator (Phone) überdeckt die Minimap kein HUD-Element aus T-028.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau`:
| Wert | Start | Quelle |
|---|---|---|
| MinimapUpdateRate | 10 Hz | Vorschlag Planner |

---
## Umsetzung
### Geänderte Dateien
- `src/client/UI/Minimap.luau` (neu)
- `src/client/init.client.luau` (gemeinsam: 1x `require` + `Minimap.Start()` am Ende, eigene Zeilen)
- `src/shared/Data/CrystalMode.luau` (gemeinsam: `MinimapUpdateRate = 10` in eigenem Block am Ende)

### Entscheidungen
- **Nordfest, nicht blickrichtungsrotiert:** Die Arena ist ein breites Rechteck (560x360 inkl. Rand); eine rotierende
  Karte müsste in einem Rund-/Quadratausschnitt viel Fläche abschneiden. Bei freiem 3D-Flug und schnellen Gierbewegungen
  würde die Karte zudem ständig drehen und Marker "wandern" lassen. Statt Rotation wird die Karte für das eigene Team
  um 180 Grad gedreht, sodass der **eigene Hort immer links** liegt (Team Blau sieht die Karte also um 180 Grad
  gedreht, Oben = -Z bzw. +Z je nach Team). Gilt für Spiegelebene "X" der TestArena.
- **Kartenausschnitt:** `TestArena.Bounds` plus 20 Studs Rand; Positionen ausserhalb werden an den Rand geklemmt.
- **Position:** oben rechts (unterhalb der Roblox-Topbar), 17 % Bildschirmbreite, min 130 / max 300 px, Seitenverhältnis der Karte.
  T-028 hat kein festes Layout; geplant sind Timer/Teamscores (typisch Mitte oben), Trage-Anzeige/Banner (Mitte/unten).
  Unten rechts liegen die Mobile-Steuerknöpfe, oben links Roblox-Menü/Chat und das Flug-Debug-Overlay.
- **Pooling:** Pools für Kristall-, Teamkameraden- und Hort-Marker; Marker werden nur ein-/ausgeblendet. Ein
  Heartbeat-Accumulator ruft mit `MinimapUpdateRate` (10 Hz) auf.
- **Drops:** Kristalle mit Attribut `IsDrop` werden weiss statt hellblau gezeichnet (Drops sind erst in T-023/#11 auf main, dort ungetestet).
- Top-Träger: Raute mit gelbem Rand + Zahl in Team-Farbe des Gegners; bei Gleichstand bleibt der bisherige Träger markiert.

### Test
Rojo auf Port 34872 neu gestartet (lief nicht), Plugin per Plugin-GUI-Tools verbunden. Playtest (Solo, Team Rot),
Werte per `execute_luau` (Client/Server) und `screen_capture` geprüft. Gegner-Tests nur mit einer **Testkopie** des Moduls
im laufenden Client (Spielerliste durch Fake-Spieler ersetzt, nichts committet).
- [x] 50 Kristall-Marker bei Matchstart: 50 sichtbare 4-px-Marker, Positionen passen zum Layout (Screenshot, symmetrisch).
- [x] Einsammeln/Drops: 3 Kristalle serverseitig zerstört -> nach <= 0,5 s 48 Marker (inkl. 1 simulierter Drop). Echtes Einsammeln/Drop-Tod (T-019 Pickup, T-023) nicht eigens ausgelöst.
- [x] Teamkamerad sichtbar (Fake, Teamfarbe), Gegner mit 0 Kristallen nicht sichtbar.
- [x] X=4, Y=7: nur Y markiert (Zahl 7); Y=0 -> Markierung auf X nach 0,10 s; X=0 -> keine Markierung nach 0,12 s.
- [x] Beide Horte in Teamfarbe; `Stored` 0 -> 8 serverseitig: Anzeige nach <= 0,5 s, leerer Hort blasser (Transparenz 0,7). Einlagern (T-022) selbst nicht getestet (nicht auf main); Hort-Schaden wirkt über dasselbe `Stored`-Attribut.
- [x] Symmetrie: Horte bei x-Anteil 0,20 / 0,80 (y 0,57); nach Teamwechsel auf Blau wechseln sie die Seiten, eigener Hort bleibt links. Fake-Positionen entsprechen der Umrechnung (z.B. (-100,50) -> (0,32|0,64)).
- [x] FPS: Studio-FPS ist auf 60 gekappt; 6-s-Messungen mit/ohne Minimap beide 60,2 fps (nicht aussagekräftig). Stattdessen Update-Dauer gemessen: 0,18 ms pro Update (101 Updates), bei 10 Hz ~0,2 % der Zeit bzw. ~1 % eines Frames; deutlich unter 5 %.
- [ ] Device-Emulator (Phone): **nicht ausgeführt.** Rechnerisch bei 1334x750: Karte ~227x146 px oben rechts, überlappt kein vorhandenes UI (Debug-Overlay oben links). Kollision mit dem T-028-Layout nicht prüfbar, da T-028 nicht existiert.
- [x] Console: keine Errors/Warnings vom Minimap-Code im sauberen Lauf (nur vorhandene ContentId-Meldung 203785492, nicht von uns). Hinweis: Fehler "index nil with 'Text'" entstanden nur, weil mein Test die laufende GUI zerstört hatte; Neuaufbau im sauberen Lauf (Stop/Start) fehlerfrei.

## Notizen für Planner
- T-028 sollte seine Positionen mit der Minimap (oben rechts, ~17 % Breite) abstimmen.
- Teamfarben der Roblox-Teams sind auf nächste BrickColor gerundet; Marker-Farben ggf. aus TestArena.Teams statt TeamColor lesen (STYLE.md/F8 offen).

## Review
<!-- reviewer -->
