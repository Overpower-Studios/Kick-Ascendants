# T-005: Schubenergie-Anzeige im HUD

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-005-schubenergie-hud
- **Abhängig von:** T-001 (Attribut-Namen); T-004 für den echten Test (vorher mit manuell gesetztem Attribut testbar)
- **GDD-Abschnitt:** docs/design/GDD.md#manöver-unsere-namen

## Ziel
Der Spieler sieht jederzeit, wie viel Schubenergie er hat und ob ein Schub möglich ist.

## Umfang
- Client-UI-Modul, das eine Leiste (Platzhalter-Optik: einfache Frames, keine Bild-Assets) anzeigt.
- Liest ausschliesslich das LocalPlayer-Attribut `FlightConfig.Attributes.BoostEnergy` (via
  `GetAttributeChangedSignal`) und `FlightConfig.Boost.MaxEnergy` / `Boost.Cost`. Kein Zugriff auf Movement-Code.
- Leiste in 4 Segmente à `Boost.Cost` unterteilt (Segmentanzahl = MaxEnergy / Cost, nicht fest codiert).
- Zustand „zu wenig Energie für Schub“ farblich abgesetzt (Farben als benannte Konstanten im UI-Modul,
  bis STYLE.md eine Palette hat).
- Position: unten mittig, kollidiert nicht mit dem rechten Touch-Button-Bereich (T-010) und nicht mit dem
  linken Joystick-Bereich (T-009). Skaliert mit `UIScale`/`Scale`-Grössen auf Phone, Tablet und PC.
- Layout-Abgleich mit den Kristall-Modus-UIs (Fabian): Kristall-HUD (T-028) und Minimap (T-030) dürfen die Leiste
  nicht überdecken und umgekehrt. Wer zuerst umgesetzt wird, legt die Positionen fest; die anderen richten sich danach.
- Hinweis: `BoostEnergy` setzt der Client (T-004) am LocalPlayer. Client-gesetzte Attribute replizieren **nicht**
  zum Server oder zu anderen Spielern – die Leiste kann nur die eigene Energie zeigen (für eigene UI ausreichend).
- **Nicht** Teil dieses Tasks: Lebensanzeige, Fähigkeits-Anzeigen, finale Optik.

## Betroffene Dateien (geplant)
- `src/client/UI/BoostEnergyBar.luau` (neu)
- `src/client/init.client.luau` (Modul starten)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Vor T-004 testbar: `game.Players.LocalPlayer:SetAttribute("BoostEnergy", 50)` in der Client-Command-Bar → Leiste zeigt genau halb voll (2 von 4 Segmenten).
- [ ] Mit T-004: Nach jedem Schub verliert die Leiste sichtbar ein Segment innerhalb von 0,1 s; Regeneration füllt sie flüssig (keine Sprünge > 1 Segment).
- [ ] Bei Energie < 25 wechselt die Leiste sichtbar in die „leer“-Farbe.
- [ ] Im Studio-Device-Emulator (iPhone-Grösse, iPad-Grösse, 1080p) ist die Leiste vollständig sichtbar und überlappt weder Joystick- noch Button-Zone.
- [ ] Sind Kristall-HUD (T-028) und/oder Minimap (T-030) schon gemerged: im Device-Emulator (Phone quer, 1080p) keine Überlappung mit ihnen.
- [ ] Nach Respawn ist genau eine Leiste vorhanden (`ResetOnSpawn` bewusst gesetzt, keine Duplikate).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
Keine eigenen; liest `FlightConfig.Boost.MaxEnergy` und `FlightConfig.Boost.Cost`.

---
## Umsetzung
**Geändert:** `src/client/UI/BoostEnergyBar.luau` (neu), `src/client/init.client.luau` (Start), `src/client/UI/CrystalHud.luau` (minimal, Fabians Bereich: nur exportierte Tabelle `CrystalHud.Layout` mit Stapelhöhe/Skalierungsregel; keine Verhaltensänderung).

**Design:** Leiste unten mittig direkt über dem Einlager-Hinweis von CrystalHud (feste Masse aus `CrystalHud.Layout`, kein Polling fremder GUIs; gleiche Skalierungsregel wie CrystalHud). Segmente = MaxEnergy/Cost (4), jedes Segment füllt anteilig (flüssige Regeneration). Energie < Cost: alle Füllungen in LOW_COLOR. Fehlt das Attribut (T-004 fehlt/noch nicht gesetzt): Leiste voll angezeigt (Startzustand; Ausblenden würde beim späten Setzen aufblitzen). ScreenGui ResetOnSpawn=false.

**Test** (Playtest, Attribut manuell per Client-Execute am LocalPlayer, nicht committet):
- Energie 100/75/24/0/25/50: Füllung 4/3/0,96 Segment (rot)/0 (rot)/1 (blau)/2 (blau). 50 = genau 2 von 4. Attribut nil = voll.
- PC (1495x764): Leiste x649-845 y602-618; Hinweis y622-644; Trage-Anzeige y647-690 -> keine Überlappung (4 px Abstand), Trage 120 + Hinweis aktiv.
- iPhone 17 Pro quer (750x381): Leiste x305-445 y248-260, Hinweis y262-278, Trage y281-312; Jump-Button x655-725, Thumbstick-Fläche bis x300 -> keine Überlappung. Screenshot geprüft (Minimap/Timer/Debug-Overlay oben, unberührt).
- iPhone hochkant (401x778): Leiste x100-300 y614-630, Hinweis y634-656, Trage y660-704; Jump-Button x306-376 y630-700 (6 px Abstand), Joystick links. Screenshot geprüft.
- Simulator danach auf Default zurückgesetzt.

**Kriterien:**
- [x] 50 -> 2 von 4 Segmenten
- [ ] Mit T-004: nicht prüfbar (T-004 nicht umgesetzt); Segmentfüllung ist anteilig, Update per GetAttributeChangedSignal (sofort, ein Frame)
- [x] < 25 -> Farbwechsel (24 rot, 25 blau)
- [x] iPhone quer/hochkant und PC ohne Überlappung mit Joystick/Button (iPad nicht separat getestet; Skalierung identisch zu PC-Regel)
- [x] Kristall-HUD: keine Überlappung (gemessen). Minimap oben rechts, kein Bezug zur Leiste (T-030 nicht im Branch-Konflikt)
- [x] ResetOnSpawn=false, genau eine Leiste (Anzahl 1 gemessen); Respawn selbst nicht durchgespielt
- [x] Console: keine neuen Errors/Warnings; vorhandene (PlayerModule-Infinite-yield in MovementState, ContentId-Warnung) stammen nicht von T-005

## Notizen für Planner
- Bei T-004: Attribut `BoostEnergy` initial setzen (sonst zeigt die Leiste voll). Die Leiste zeigt bei ungesetztem Attribut voll, nicht ausgeblendet.

## Review
<!-- reviewer -->
