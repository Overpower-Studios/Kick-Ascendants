# T-005: Schubenergie-Anzeige im HUD

- **Status:** freigegeben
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

## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: Commit f12d440 (nur der T-005-Anteil; die übrigen Diff-Zeilen gegen `main` stammen aus dem gestapelten
T-028-Branch / PR #26). Studio-Quelltext per Rojo gegen die Dateien abgeglichen (gleiche Länge). Playtest im Studio,
`BoostEnergy` nur zur Laufzeit am LocalPlayer gesetzt (nichts committet). Device-Simulator danach auf `default` (geprüft).

### Akzeptanzkriterien
- **50 -> 2 von 4: erfüllt.** Gemessen (nach `task.wait()`, Signale sind deferred): 100 = 4 voll; 75 = 3; 50 = Segment 1+2
  voll, 3+4 ausgeblendet; 26 = 1 + 0,04; 25 = 1 (blau); 10 = 0,4 (rot); 0 und -5 = leer (rot); 150 = voll (geklemmt).
- **Mit T-004: nicht prüfbar** (T-004 existiert nicht; laut Auftrag kein Mangel). Code-Seite plausibel: Update im selben
  Frame-Zyklus per `GetAttributeChangedSignal`, Segmente füllen anteilig -> Regeneration ohne Sprünge.
- **< 25 -> "leer"-Farbe: erfüllt.** 24,9 -> (255,90,70) für alle Füllungen, 25 -> (90,200,255). Screenshot iPhone hochkant
  mit 20: rote Teilfüllung gut sichtbar.
- **Device-Emulator iPhone / iPad / 1080p: erfüllt** (iPad vom Implementer nicht getestet, hier nachgeholt). Gemessene
  AbsolutePositions (TouchGui und Leiste haben beide `IgnoreGuiInset=false`/`CoreUISafeInsets`, Koordinaten vergleichbar):
  - iPad Pro 13" quer: Leiste x562-812 y841-861; Jump x1205-1325; Thumbstick-Ring x58-206 -> weit frei. Screenshot geprüft.
  - iPad 10. Gen quer: Leiste x483-694 y648-665; Jump x1009+; Ring bis x206 -> frei.
  - iPad Pro 13" hochkant: Leiste x390-640 y1183-1203; Jump x862+; Ring bis x206 -> frei.
  - iPhone 17 Pro quer: Leiste x304-444 y248-259; Jump x655+; Ring bis x103 -> frei.
  - HD 1080: Leiste x834-1084 y887-907, vollständig sichtbar.
  - iPhone 17 Pro hochkant: Leiste x100-300 y614-630; Jump x306-376 y630-700 (6 px waagerecht, Ecken berühren sich
    diagonal); Thumbstick-Ring x29-103 y627-701 -> **Bounding-Boxen überschneiden sich 3x3 px** (vom Implementer nicht
    gemeldet). Visuell (Screenshot) liegt die Leiste knapp zwischen den beiden Kreisen, keine sichtbare Überdeckung, weil
    die Kreise die Box-Ecken nicht füllen. Daher gerade noch erfüllt, aber ohne Reserve (siehe Mangel 1).
  - Zur Frage "6 px zu knapp für Touch?": Die Leiste besteht nur aus `Frame`s mit `Active=false` und schluckt keine Touches;
    ein Tipp auf die Leiste geht ans Spiel. Ein Fehltipp-Risiko besteht daher nicht, es ist rein optisch eng.
- **Kristall-HUD / Minimap: erfüllt.** Abstand Leiste -> Einlager-Hinweis immer 4 virtuelle px (iPad 841-861 / 866-893,
  iPhone quer 248-259 / 262-277, 1080p 887-907 / 912-940), Trage-Anzeige darunter. Minimap oben rechts, kein Bezug.
- **Respawn: erfüllt (durchgespielt).** Energie 50 gesetzt, Humanoid.Health = 0, neuer Charakter nach 5 s: weiterhin genau
  1 `BoostEnergyBar`, dieselbe ScreenGui-Instanz, Attribut 50, Segment 2 sichtbar / 3 ausgeblendet.
- **Console: erfüllt.** Keine Ausgaben von BoostEnergyBar. Vorhandene Meldungen (PlayerModule-Infinite-yield in
  `Movement/MovementState`, ContentId-Warnung) stammen nicht aus T-005.
- **Fehlendes Attribut: wie dokumentiert.** Initial `nil` -> voll; 10 -> `nil` -> wieder voll; String "abc" und NaN -> voll.

### Regeln (CLAUDE.md)
- Ownership: nur `src/client/UI/` (Fabian) und `init.client.luau`; kein Zugriff auf Movement-Code. OK.
- Werte nur aus `FlightConfig.Boost.MaxEnergy/Cost` und `Attributes.BoostEnergy`; die Felder existieren in den Typen. OK.
- `--!strict` von Hand geprüft: Typannotationen auf existierende Typen (`ScreenGui?`, `UIScale?`, `{ Frame }`,
  `{ RBXScriptConnection }`); `CrystalHud.Layout` wird an eine ungesiegelte Tabelle im selben Scope gehängt -> zulässig.
- Keine deprecated APIs, `task`-Bibliothek nicht nötig, Services oben, Verbindungen in `Stop()` getrennt. OK.
- Keine Remotes -> keine Server-Validierung nötig; die Leiste zeigt nur Client-Zustand. Keine Sicherheitsfläche.
- IP: keine Original-Namen oder -Inhalte.
- Scope: `CrystalHud.Layout` ist ein kleiner, eigener Bereich (Fabian), dokumentiert; kein Mehrumfang.

### Kopplung über `CrystalHud.Layout`
Sinnvoll und T-028-neutral: die Tabelle wird aus genau denselben Konstanten berechnet, die CrystalHud selbst für Trage-
Anzeige und Hinweis benutzt (16 + 44 + 4 + 22 = 86, Gap 4), ist eingefroren und wird von CrystalHud selbst nicht gelesen ->
keine Verhaltensänderung an T-028 (gemessen: Carry/Hint-Positionen unverändert zu den T-028-Messwerten). Ändert jemand
CARRY_* oder HEAVY_HINT_HEIGHT, wandert die Leiste automatisch mit. Nachteile siehe Mangel 2.

### Mängel (nach Schwere)
**Kritisch:** keine.

**Wichtig (nicht blockierend):**
1. `src/client/UI/BoostEnergyBar.luau:17` – `BAR_SIZE` 200 virtuelle px ist im Hochformat kleiner Phones zu breit. Samsung
   Galaxy A06 hochkant (359x718, nicht in der Pflichtliste, aber `ScreenOrientation = Sensor` erlaubt Hochformat): Leiste
   x87-270 y562-577 überschneidet Jump-Button-Box x264-334 y570-640 (6x7 px) und Thumbstick-Ring-Box x29-103 y567-641
   (16x10 px); auf dem iPhone hochkant bleibt null Reserve. – Vorschlag: Breite auf den freien Mittelstreifen begrenzen,
   z. B. in `layout()` `frame.Size` auf `min(BAR_SIZE.X, (screen.AbsoluteSize.X * MAX_WIDTH_SHARE) / factor)` setzen
   (neue Konstante, z. B. 0,4) oder die Breite an `CARRY_SIZE.X` (140) koppeln. Spätestens T-010 (eigene Touch-Buttons)
   muss die Leiste ohnehin einplanen – dort im Kriterium bereits vorgesehen; dieser Hinweis gehört in den T-010-Test.

**Klein:**
2. `src/client/UI/BoostEnergyBar.luau:13` / `CrystalHud.luau:129-137` – Die Schubleiste lädt das ganze Kristall-HUD-Modul nur
   für Layout-Konstanten und dupliziert die Skalierungsformel (`layout()` in beiden Modulen). In einem späteren Nicht-Kristall-
   Modus hängt die Leiste dann trotzdem an CrystalHud. – Vorschlag (bei T-030-/STYLE-Arbeit): gemeinsames Modul
   `src/client/UI/HudLayout.luau` mit ReferenceHeight/Min/MaxScale, `scaleFor(height)` und den Bottom-Stack-Massen.
3. `src/client/UI/BoostEnergyBar.luau:16` – `GUI_DISPLAY_ORDER = 5` ist gleich dem der Minimap (5). Derzeit keine Überlappung,
   also folgenlos; eindeutige Werte (oder eine zentrale DisplayOrder-Tabelle) vermeiden später Zufallsreihenfolge.
4. `src/client/UI/BoostEnergyBar.luau:39` – `math.floor(MaxEnergy / Cost + 0.5)`: ist MaxEnergy kein Vielfaches von Cost,
   zeigt die Leiste z. B. bei 110/25 vier Segmente, und 100 erscheint bereits als „voll“. Für die aktuellen Werte egal;
   ggf. `math.ceil` und letztes Segment anteilig, oder ein Kommentar/Assert, dass MaxEnergy ein Vielfaches sein muss.
5. `src/client/UI/BoostEnergyBar.luau:42-47` – Nicht-numerische Attributwerte (String, NaN) werden stumm als „voll“ angezeigt.
   Das kaschiert einen T-004-Fehler. Vorschlag: einmaliges `warn` bei falschem Typ (nil bleibt still = voll).
6. `src/client/UI/BoostEnergyBar.luau:156-165` – `Stop()` setzt `uiScale`/`root` nicht auf nil (hängende Referenzen auf
   zerstörte Instanzen). Funktional harmlos, da `layout()` über `gui` abbricht; der Vollständigkeit halber mit leeren.

### Hinweise
- Der Branch enthält T-028 (PR #26). PR für T-005 erst nach #26 mergen bzw. gegen `feature/T-028-kristall-hud` öffnen,
  sonst reviewt der Partner den T-028-Code doppelt.
- Bei T-004: `BoostEnergy` beim Start explizit setzen (wie in den Planner-Notizen).

## Nachbesserung nach Review
**Änderungen:** Breite der Leiste = Breite der Trage-Anzeige (neu `CrystalHud.Layout.CarryWidth`, 140 virtuelle px; vorher fest 200; `BAR_HEIGHT` als Konstante). `DisplayOrder` 4 (unter Minimap 5 und CrystalHud 6). `Stop()` setzt jetzt auch `uiScale` und `root` zurück.

**Nachtest** (Playtest, gemessene AbsolutePosition/AbsoluteSize + screen_capture; Attribut BoostEnergy=50, CarriedCrystals=120 manuell):
- Galaxy A06 hochkant (359x718): Leiste x115-243 y563-578; Sprungknopf x264-334, Thumbstick-Ring (ThumbstickStart) x29-103 -> kein Kontakt (21 px bzw. 12 px Abstand).
- iPhone 17 Pro hochkant (401x778): Leiste x130-270 y614-630; Sprungknopf x306-376, Thumbstick x29-103 -> kein Kontakt.
- iPhone 17 Pro quer (750x381): Leiste x326-424 y248-260; Sprungknopf x655-725, Thumbstick x29-103 -> kein Kontakt.
- PC (1495x764): Leiste x679-816 y602-618, Hinweis y622-643, Trage-Anzeige y647-690 -> keine Überlappung.
- Console: keine neuen Meldungen. Simulator auf Default zurückgesetzt.

**Beobachtung (nicht T-005):** Das Rechteck des Einlager-Hinweises aus CrystalHud (T-028) ist 2,4x Trage-Breite; auf A06 hochkant (x25-333, y581-601) überlappt es rechnerisch den Sprungknopf (y570-640), der Text selbst ist aber zentriert und kürzer (Screenshot: kein sichtbarer Kontakt). Ggf. Hinweisbreite in T-028 deckeln.
