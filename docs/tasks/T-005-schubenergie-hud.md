# T-005: Schubenergie-Anzeige im HUD

- **Status:** geplant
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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
