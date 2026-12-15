# T-030: Minimap mit Kristallen, Horten und Top-Träger

- **Status:** freigegeben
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

### Nachbesserung Runde 1
Geändert: `src/client/UI/Minimap.luau` (nur diese Datei).
- Mangel 1: Grösse jetzt per Skript (`layout()`) aus `ScreenGui.AbsoluteSize`: Breite = clamp(17 % der Breite, 130, 300) px,
  Höhe aus Arena-Seitenverhältnis, Breite zusätzlich auf 35 % der Bildschirmhöhe begrenzt (aber nie unter 130 px);
  `AbsoluteSize`-Signal löst Neuberechnung aus. UIAspectRatio-/UISizeConstraint entfernt.
- Mangel 2: Marker-Grössen = Anteil der Kartenbreite mit Mindestgrösse (Konstanten `SIZE_FRACTION`/`SIZE_MIN`), bei Resize neu gesetzt.
- Mangel 3-6: leerer Hort Transparenz 0,45; geklemmte Marker um halbe Markergrösse nach innen; `:: any` entfernt;
  Horte pro Tick einmal abgefragt. Mangel 7 (TeamColor) bleibt als Notiz offen.
- Nachtest (Play, Maße per `AbsoluteSize`, `screen_capture`):
  - Desktop (Viewport 1495x764): Karte 254x163 bei (1233,8); Marker 3-4/11/20 px; Hort 0 (blass, Rot noch erkennbar) und 12; Eigenmarker bei Position (-600,-400) geklemmt (0,022|0,034), vollständig im Rahmen.
  - iPhone 17 Pro quer (750x381): Karte 130x83 bei (612,8), Unterkante y=91; JumpButton bei (655,233) – kein Kontakt; Marker 3/8/14 px.
  - iPhone 17 Pro hoch (401x778): Karte 130x83 bei (263,8); JumpButton (306,630) – frei.
  - Simulator danach auf Default (`GetDeviceAsync() == "default"`), Console ohne Fehler (nur bekannte ContentId-Meldung).
  - Korrektur der früheren Angabe: auf dem Phone quer ist die Karte 130x83 px (Mindestbreite), nicht ~227x146.

## Notizen für Planner
- T-028 sollte seine Positionen mit der Minimap (oben rechts, ~17 % Breite) abstimmen.
- Teamfarben der Roblox-Teams sind auf nächste BrickColor gerundet; Marker-Farben ggf. aus TestArena.Teams statt TeamColor lesen (STYLE.md/F8 offen).

## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff main...HEAD` (851ba51), Playtest im Studio (Rojo 34872 synchron, Minimap.luau 12430 Bytes = Datei),
eigene Messungen per `execute_luau` (Client/Server), Fake-Gegner über eine nicht committete Testkopie des Moduls im
laufenden Client (Players durch Fake-Liste ersetzt), Device-Simulator iPhone 17 Pro (Landscape + Portrait).
Alle Testvorrichtungen lebten nur in der Play-Session; danach geprüft: keine Reste, Simulator auf Default.

### Akzeptanzkriterien
- [x] **50 Kristall-Marker bei Matchstart** – erfüllt. 50 sichtbare Marker; jeder Marker entspricht exakt der
  Weltposition eines getaggten Kristalls (0 Abweichungen), jeder hat einen X-gespiegelten Partner.
- [x] **Eingesammelt verschwindet ≤ 0,5 s; Drops erscheinen** – erfüllt. Echtes Aufsammeln (Charakter auf Kristall):
  Welt 50→49 bei 1,199 s, Marker 50→49 bei 1,265 s (66 ms). Drops (Part mit Tag `Crystal` + `IsDrop`) erscheinen weiss;
  T-023 erzeugt Drops über `CrystalField.spawnAt` mit Tag – passt. Echter Tod-Drop nicht prüfbar (T-023 nicht auf main).
- [x] **Teamkameraden sichtbar, Gegner ohne Kristalle nicht** – erfüllt (Fake-Spieler). Spieler ohne Team (auch mit 9
  Kristallen) werden ignoriert; Positionen ausserhalb der Bounds werden auf (0|1) geklemmt.
- [x] **X=4 / Y=7 → nur Y; Y legt ein → X in ≤ 0,5 s** – erfüllt. Y=7 markiert; Gleichstand 4/4 behält Y; Y=0 → X nach
  0,10 s; toter Träger → Markierung weg nach 0,10 s; Wiederbelebung → wieder da. (Einlagern = Attribut auf 0 simuliert.)
- [x] **Horte in Teamfarbe, Bestand ≤ 0,5 s, leerer Hort blasser** – erfüllt, mit Einschränkung (Mangel 3):
  `Stored` 0→8 nach 0,15 s sichtbar, 8→0 wieder blass. Teamwechsel Rot→Blau: Karte dreht, eigener (blauer) Hort links;
  ohne Team bleibt die letzte Ausrichtung – ok.
- [x] **Symmetrie** – erfüllt (Horte u=0,20/0,80 bei gleichem v; alle Kristallmarker paarweise gespiegelt).
- [~] **FPS ≤ 5 %** – nicht unabhängig prüfbar (Studio-FPS auf 60 gekappt). Code-Analyse: 10 Hz, ~55 Property-Sets pro
  Tick, keine Instanzerzeugung im Takt – plausibel weit unter 5 %; die Messung des Implementers (0,18 ms/Update) ist schlüssig.
- [x] **Phone-Emulator: keine Überdeckung** – formal erfüllt: iPhone 17 Pro Landscape (Viewport 750x381): Karte bei
  (657,8) mit 85x55 px, kollidiert weder mit JumpButton (655,233), Thumbstick, Flug-Debug-Overlay noch Topbar
  (`IgnoreGuiInset=false`, 58 px reserviert). Portrait (401x778): Karte 130x84 oben rechts, frei. **Aber:** Grösse auf dem
  Phone, siehe Mangel 1. T-028 existiert noch nicht, Abgleich damit offen.
- [x] **Keine Errors/Warnings** – erfüllt (nur bekannte ContentId-Meldung 203785492, nicht vom Minimap-Code).

Weitere Prüfungen: Pooling ok – 6 Feld-Zyklen (alle Kristalle zerstört und neu erzeugt, einmal 60 Stück) → Pool wächst
auf max. 60 Frames, Deskendenten konstant (77), sichtbar korrekt 50. Tod/Respawn: genau eine Minimap-GUI
(`ResetOnSpawn=false`), eigener Marker im Tod aus, nach Respawn wieder an. Heartbeat-Connection wird in `Stop()` getrennt.
Keine Remotes → keine Angriffsfläche; liest nur ohnehin replizierte Attribute. `--!strict` von Hand geprüft: alle
verwendeten Typen existieren (`Frame`, `TextLabel`, `PlayerGui`, `Team`, `RBXScriptConnection`), Casts sind Downcasts
von `Instance?`, Refinements (`type(x) == "string"`, `if bestPlayer.Team then`) gültig – keine Typfehler gefunden.
Ownership: `src/client/UI/` (Fabian) ok; gemeinsame Dateien minimal (2 Zeilen in `init.client.luau`, 1 Datenwert +
Kommentar in `CrystalMode.luau`) – im PR-Text erwähnen. Scope: nichts Überschüssiges (Mittellinie ist triviale
Orientierungshilfe). IP: keine Original-Namen/-Inhalte, nur Platzhalterformen.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**Wichtig**
1. `src/client/UI/Minimap.luau:334,340-348` – Die Kartengrösse folgt **nicht** der dokumentierten Entscheidung
   (17 % Breite, min 130 px, „~227x146 px bei 1334x750“). `Size = fromScale(0.17, 0.17)` + `UIAspectRatioConstraint`
   mit Standard-`AspectType = FitWithinMaxSize` passt die Karte in eine Box mit 17 % der *Höhe* ein (`DominantAxis` wirkt
   nur bei `ScaleWithParentSize`); `MinSize` 130 greift dabei nicht. Gemessen: Desktop 187x120, **iPhone 17 Pro Landscape
   85x55 px**. Dort belegt ein Hort-Marker (20 px) 36 % der Kartenhöhe, Hort- und Eigenmarker überdecken die Kristalle in
   Spawnnähe, die Zahlen sind kaum lesbar (Screenshot). Im Landscape-Phone – dem Hauptziel – ist die Minimap damit
   praktisch unbrauchbar. Lösung: `aspect.AspectType = Enum.AspectType.ScaleWithParentSize` (Breite dominant) oder die
   Grösse per Skript aus der `AbsoluteSize` des ScreenGuis berechnen (Breite = clamp(0,17·W, MIN_WIDTH, MAX_WIDTH), Höhe
   aus Seitenverhältnis); danach im Phone-Emulator erneut gegen JumpButton/Topbar prüfen und die Angaben im Task korrigieren.
2. `src/client/UI/Minimap.luau:44-48` – Marker-Grössen sind feste Pixel unabhängig von der Kartengrösse; auch bei ~130 px
   Kartenbreite wirken 20/22-px-Marker sehr gross. Lösung: Marker-Grössen relativ zur Kartenbreite (Anteil mit
   Mindestgrösse) oder kleinere Werte; Wahl in den Konstanten begründen.

**Klein**
3. `src/client/UI/Minimap.luau:49,240` – Zu Matchbeginn sind beide Horte leer → Hintergrund 70 % transparent auf dunklem
   Panel; Rot und Blau sind im Screenshot kaum als Teamfarben zu unterscheiden („in Teamfarbe sichtbar“ nur knapp).
   Lösung: Transparenz ~0,45 oder Teamfarbe zusätzlich über den `UIStroke` des Markers zeigen.
4. `src/client/UI/Minimap.luau:108-116` – Geklemmte Marker sitzen mit dem Mittelpunkt auf dem Rand und werden durch
   `ClipsDescendants` halbiert. Lösung: beim Klemmen um die halbe Markergrösse nach innen versetzen.
5. `src/client/UI/Minimap.luau:178` – `diamond :: any` ist überflüssig (bereits `Frame`) und hebelt die Typprüfung aus.
   Lösung: Cast entfernen.
6. `src/client/UI/Minimap.luau:214,228` – `GetTagged(TAG_VAULT)` wird pro Tick zweimal aufgerufen. Lösung: einmal holen.
7. `src/client/UI/Minimap.luau:188,273,297` – Teamfarbe aus `TeamColor` (BrickColor-gerundet) statt aus
   `TestArena.Teams[..].Color`; bereits als Notiz offen – mit F8/STYLE.md klären, kein Blocker.

## Review Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff 0df4f4d 869464e` (nur `Minimap.luau` + Task-Datei), Playtest mit synchronem Rojo-Stand
(`MAX_HEIGHT_SCALE`/`vaultList` im Studio-Source vorhanden), Messung per `AbsoluteSize`/`AbsolutePosition`, `screen_capture`.

### Nachprüfung der Mängel aus Runde 1
- **1 Kartengrösse – behoben.** Desktop (Viewport 1495x764): 254x163 px bei (1233,8). iPhone 17 Pro quer (750x381):
  130x83 bei (612,8), Unterkante 91; JumpButton bei (655,233) – deutlicher Abstand. iPhone 17 Pro hochkant (401x778):
  130x83 bei (263,8), JumpButton (306,630) frei. Zusätzlich Samsung Galaxy A16 quer (685x338): 130x83 bei (547,8),
  JumpButton (590,190) frei. Kein Kontakt mit Flug-Debug-Overlay oder Topbar-Inset. Werte decken sich mit den Angaben
  des Implementers.
- **2 Markergrössen – behoben.** Desktop 4/11/20/23 px (Kristall/Eigen/Hort/Träger), Phone 3/8/14 px; im
  Phone-Screenshot sind Kristallreihen, Horte und Eigenmarker getrennt erkennbar, Hort-Zahl klein aber lesbar
  (Platzhalter bis A-005).
- **3 Leerer Hort – behoben.** Bei Transparenz 0,45 sind Rot und Blau im Screenshot klar unterscheidbar.
- **4 Klemmen – behoben.** Eigener Charakter bei (-600,100,400): Marker bei (0,75) mit 8 px in 130x83-Karte, vollständig
  im Rahmen. Alle 54 sichtbaren Elemente liegen auf allen Geräten innerhalb der Karte.
- **5/6 – behoben** (`:: any` entfernt; `GetTagged(TAG_VAULT)` einmal pro Tick, `vaultList` wiederverwendet).
- **7 TeamColor – offen als Notiz**, wie vereinbart kein Blocker.

### Re-Layout / Leaks
3 Runden Desktop → Phone quer → Phone hoch → A16 quer → Default im laufenden Play: Karte und Marker werden jedes Mal
korrekt neu skaliert (zurück auf Desktop exakt wieder 254x163 / 4-11-20 px); Deskendenten der Karte konstant 65,
sichtbar konstant 54, genau eine Minimap-GUI. Die `AbsoluteSize`-Verbindung wird nur in `Start()` (durch `started`
geschützt) einmal angelegt und landet in `connections`, die `Stop()` trennt – keine doppelten Verbindungen.
Console: keine Errors/Warnings (nur bekannte ContentId-Meldung 203785492). Simulator danach auf `default`.

### --!strict (von Hand)
Alle Typen existieren; `gui:GetPropertyChangedSignal` steht im `if gui then`-Zweig (refined), `layout()` prüft
`gui`/`mapFrame` auf nil, `for _, pool in { crystalPool, matePool, vaultPool }` ist `{ Pool }`. Einziger Punkt siehe unten.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**Klein**
1. `src/client/UI/Minimap.luau:47-60,100` – `SIZE_FRACTION[kind]`/`SIZE_MIN[kind]` mit `kind: string` auf Tabellen ohne
   Indexer: je nach Type-Solver eine Strict-Warnung, und ein Tippfehler im Schlüssel fiele erst zur Laufzeit auf
   (`math.max(nil, …)`). Lösung: `type MarkerKind = "Crystal" | "Mate" | "Self" | "Vault" | "Carrier"` und
   `kind: MarkerKind` in `markerSize`, `makeFrame`, `newPool` und `Pool.kind`; Tabellen als `{ [MarkerKind]: number }`
   annotieren. Kann im nächsten UI-Task mitgenommen werden.
2. Teamfarbe aus `TeamColor` (Mangel 7 aus Runde 1) – mit F8/STYLE.md klären.
