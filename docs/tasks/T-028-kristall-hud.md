# T-028: HUD Kristall-Modus (Timer, Teamscores, Trage-Menge, Ergebnis)

- **Status:** freigegeben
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
- [x] Timer zeigt während `Running` die Restzeit und weicht höchstens 1 s von `MatchTimeLeft` ab; ab 0:20 rot.
- [x] Nach Einlagern ändert sich der Teamscore im HUD innerhalb von 0,5 s.
- [x] Trage-Anzeige folgt `CarriedCrystals` innerhalb von 0,2 s und zeigt kein „/ Maximum“; bei 9 kein Hinweis, ab 10 erscheint der Einlager-Hinweis; auch 3-stellige Werte (per Command Bar 120) passen ins Feld.
- [x] Während der Respawn-Wartezeit wird ein Countdown angezeigt, der bei 0 endet, wenn der Spieler erscheint.
- [x] Bei Hort-Schaden (Debug-Befehl aus T-025) sehen nur Spieler des betroffenen Teams das Warnbanner.
- [x] Bei Matchende sehen Gewinner „Sieg“, Verlierer „Niederlage“, bei Draw beide „Unentschieden“, jeweils mit Endstand.
- [x] Im Device-Emulator (Phone, Querformat) sind alle Elemente vollständig sichtbar und überlappen sich nicht.
- [x] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| FinalCountdownWarning | 20 s | Vorschlag Recherche |
| HeavyCarryThreshold (in `CrystalMode.luau`) | 10 | Vorschlag Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Geänderte Dateien**
- `src/client/UI/CrystalHud.luau` (neu): ScreenGui `CrystalHud`, Texte in `TEXT`-Tabelle, Layout-Konstanten oben, `UIScale` nach Bildschirmhöhe (0,7 bis 1,25).
- `src/client/init.client.luau`: eine Zeile (`require(script.UI.CrystalHud).Start()`).
- `src/shared/Data/CrystalMode.luau` (gemeinsam): neuer Wert `VaultAlertBannerDuration = 2`.

**Layout:** Zeit + Scores + Status + Warnbanner als Stapel oben mittig, aber nur im freien Streifen zwischen Debug-Overlay (oben links, liest dessen Label-Rechtskante) und Minimap (liest `Minimap.Map`-Linkskante), nachgeführt alle 0,25 s. Trage-Anzeige unten mittig, Hinweis darüber. Respawn-Countdown Bildmitte, Ergebnis-Overlay Vollbild (DisplayOrder 6, versteckt den Respawn-Text).

**Test (Studio-Playtest, Rojo 34872)**
- Timer: MatchTimeLeft 172 -> "2:52"; Anzeige = Attribut (Abweichung 0 s, event-gesteuert). Rot ab <= 20 s bestätigt (0:17 bis 0:01 Farbe 1,0.27,0.27; davor weiss). Sudden Death: Statuszeile "Sudden Death", Timer 0:10 laufend (Screenshot).
- Einlagern mit E (user_keyboard_input, Charakter am Hort fixiert, sonst driftet er ausser Reichweite): Score im HUD 7 bzw. 5, Trage-Anzeige 0; Anzeige aktualisiert über Attribut-Signale im selben Frame (Latenz nicht separat gemessen).
- CarriedCrystals 9: kein Hinweis; 10: "Schwer beladen – einlagern!" + Gold; 120: passt ins Feld (TextFits true, auch auf Phone). Kein "/ Maximum".
- Respawn: Tod per Humanoid.Health=0: "Respawn in 5" bis "1", Label verschwindet beim Spawn.
- Warnbanner: VaultAlert per Server-FireClient (Health 345/1234), ~2 s sichtbar, zeigt "Hort-HP". `/vaultdmg` kann bei einem Spieler nicht testen (trifft den gegnerischen Hort, den Gegner-Team-Clients sehen würden). Die Team-Beschränkung liegt im Server (VaultService, nur Teammitglieder) und wurde nur per Code-Lesung, nicht im Playtest geprüft.
- Ergebnis: Sieg real (Rot 5 : 0 Blau nach Einlagern, MatchDuration lokal 30 s); Unentschieden real (0:0, Sudden Death, SuddenDeathMax lokal 10 s; Screenshot); Niederlage per Server-FireAllClients (winner=Blau) – nicht über echten Spielverlauf; Overlay verschwindet im Countdown. Match.luau-Änderung zurückgesetzt, nicht committet.
- Device-Simulator iPhone 17 Pro quer (Viewport 750x381, UIScale 0,7), gemessen: Stapel x 479-603 (Debug-Overlay endet bei 472, Minimap beginnt bei 612), Banner y 54-86, Timer/Scores y 5-51; Carry x 325-423 y 280-311, Hinweis x 257-492 y 262-277; JumpButton x 655-725 y 233-303; Minimap y 8-91. Keine Überlappung, alles im Viewport; Texte TextFits true. Simulator danach auf default.
- Console: keine neuen Errors/Warnings (bekannt: ContentId 203785492, "Infinite yield PlayerModule" aus MovementState, nicht von diesem Task).
- Nicht geprüft: Portrait, Team-Sicht von Spielern des Gegnerteams, mehrere echte Spieler.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- Debug-Overlay (T-104) ist 460 px breit und lässt auf Phone quer nur ~140 px Streifen zwischen sich und der Minimap; HUD weicht dynamisch aus. Overlay verkleinern oder per Config ausblenden wäre sinnvoll.
- `/vaultdmg` trifft nur den gegnerischen Hort; ein Debugbefehl für den eigenen Hort würde den Banner-Test mit einem Spieler erlauben.

## Review
<!-- reviewer -->

## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff main...HEAD` (CrystalHud.luau neu, init.client.luau +1 Zeile, CrystalMode.luau +VaultAlertBannerDuration), eigener Playtest im Studio (Rojo synchron, Solo-Play, Device-Simulator iPhone 17 Pro). Keine Testvorrichtung committet, keine Datei ausser dieser geändert; Stored-Werte der Horte nur zur Laufzeit gesetzt, Simulator auf default zurückgesetzt.

### Akzeptanzkriterien
- Timer: erfüllt. Stichproben Anzeige/Attribut 1:08/68, 1:07/67, 1:06/66 (Abweichung 0 s); Farbwechsel auf Rot genau bei 0:20 (MatchTimeLeft 20) gemessen.
- Teamscore nach Einlagern ≤ 0,5 s: erfüllt. Echtes Einlagern (E gehalten, Hort Blau): Attribut-Ankunft am Client und Label-Wechsel 5→8 im selben Frame (os.clock identisch).
- Trage-Anzeige ≤ 0,2 s, 9/10/120: erfüllt. Server setzt CarriedCrystals 9/10/120/0, Label-Änderung 33–49 ms später (Server-Zeit); bei 9 kein Hinweis, ab 10 Hinweis; 120 TextFits=true; kein „/ Maximum“.
- Respawn-Countdown: erfüllt. „Respawn in 5“ … „1“ im Sekundentakt; Label verschwindet bei 4,77 s, Charakter erscheint bei 5,06 s (siehe Mangel klein #3).
- Warnbanner nur für betroffenes Team: erfüllt, soweit mit einem Spieler prüfbar. Echter Weg (`/vaultdmg 1` per TextChannel, Horte mit Bestand): Spieler in Rot → Hort Blau nimmt Schaden (PendingDamage 1), Client erhält 0 VaultAlert, Banner bleibt aus; nach Teamwechsel zu Blau → Hort Rot nimmt Schaden, wieder 0 Events. Positivfall: Darstellung per Server-FireClient (identischer Payload wie VaultService) – Banner sichtbar, Dauer 1,98 s ab letztem Alert, ungültiger Payload („abc“) blendet HP-Zeile sauber aus. Zustellung an Teammitglieder (`team:GetPlayers()`) per Code-Lesung VaultService:186-188. Zwei-Client-Test nicht möglich (MCP startet nur Solo-Play).
- Ergebnis Sieg/Niederlage/Unentschieden mit Endstand: erfüllt. Niederlage jetzt über echten Spielverlauf geprüft: Spieler Rot 5 : 8 Blau bei Zeitablauf → „Niederlage“, „Rot 5 : 8 Blau“ (Screenshot); Sieg/Draw laut implementer real geprüft, Code-Pfad (winner nil → Draw) stimmt mit CrystalOutcome.report überein.
- Phone Querformat: erfüllt. iPhone 17 Pro quer (750×381): Stapel x 480–604 zwischen Debug-Overlay (bis 472) und Minimap (ab 612), keine Überlappung.
- Console: erfüllt. Keine Errors/Warnings aus CrystalHud (nur bekannte ContentId-/PlayerModule-Meldungen fremder Module).

### Regeln / Sicherheit / Robustheit / IP
- Ownership: client/UI (Fabian) und shared/Data (gemeinsam, im PR-Text erwähnen). Kein Eingriff in Patricks Dateien. `--!strict` vorhanden; per Hand keine nicht existierenden Typen gefunden (TeamInfo.Color: Color3, Remotes-Typ hat VaultAlert/MatchEnded). Keine deprecated APIs, `task.delay` statt `delay`.
- Sicherheit: reiner Client-Anzeigecode, keine neuen Remotes, Client sendet nichts. Eingehende Payloads werden defensiv gelesen (readNumber mit NaN-Prüfung, Health-Typprüfung).
- Respawn: `ResetOnSpawn = false`, alle Verbindungen hängen an Player/ReplicatedStorage/Teams, nicht am Charakter → kein Leak bei Respawn; Heartbeat für den Countdown wird beim Löschen von RespawnAt getrennt (geprüft: zwei Tode, kein Mehrfach-Countdown).
- IP: nur eigene, generische Texte („Hort“, „Sieg“, „Sudden Death“); keine Original-Namen oder -Assets.
- Kopplung an fremde GUIs (FlightDebugOverlay, Minimap.Map): Polling-Kosten vernachlässigbar (gemessen ~1,6 µs pro Lookup-Durchlauf, 4 Hz). Fehlt das Overlay (Live-Server: `ShowOverlay = RunService:IsStudio()`), fällt die linke Grenze sauber auf 0 – geprüft. Wird es umbenannt, überlappt der Stapel das Overlay auf Phone quer (gemessen x 284–466 über Overlay 12–472) – nur Studio-Debug, daher hinnehmbar. Die Kopplung ist aber implizit (Patrick weiss nichts davon) und versagt im Hochformat, siehe wichtig #1. Weil das Overlay nur in Studio existiert, betrifft das keine Live-Spieler → nicht blockierend.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**kritisch:** keine.

**wichtig (Folgetask, nicht blockierend – nur Studio):**
1. `src/client/UI/CrystalHud.luau:484-489` – Ist der freie Streifen schmaler als nötig (`left > right`), schrumpft der Stapel auf ~0 px und wird bei x = `left` platziert, also ausserhalb des Bildschirms. Gemessen iPhone 17 Pro hochkant (401×778, Spiel erlaubt Hochformat: `ScreenOrientation = Sensor`) mit Debug-Overlay: TopStack x 480–480, Timer TextFits=false → Restzeit und Scores unsichtbar (Screenshot). Ohne Overlay korrekt (x 0–254 neben Minimap). Vorschlag: Untergrenze `TOP_MIN_WIDTH`; reicht der Streifen nicht, die Overlay-Grenze ignorieren bzw. den Stapel unter die untere Kante des Overlays legen. Langfristig statt Fremd-GUI-Namen eine gemeinsame Layout-Tabelle (z. B. `src/shared/Data/HudLayout.luau` mit reservierten Zonen für Minimap/Debug-Overlay) oder Debug-Overlay verkleinern/verschieben (Absprache mit Patrick, siehe Planner-Notiz).

**klein:**
2. `src/client/UI/CrystalHud.luau:59, 694-704` – Polling alle 0,25 s nur, weil Overlay/Minimap später entstehen; ereignisgesteuert (PlayerGui.ChildAdded + AbsolutePosition/AbsoluteSize-Signale der beiden Ränder) wäre sauberer. Kosten aktuell unkritisch.
3. `src/client/UI/CrystalHud.luau:341-355` – Countdown zeigt nie „0“ und verschwindet ~0,3 s vor dem Erscheinen (Server löscht RespawnAt vor LoadCharacter, RespawnService:66-70). Vorschlag: Label bis CharacterAdded mit „Respawn in 0“/leer halten oder akzeptieren.
4. `src/client/UI/CrystalHud.luau:298, 562, 594, 602-603, 612, 614, 626, 637, 645-653, 596` – verbliebene Zahlen-Literale (Transparenz 0.1, Scale-Anteile 0.2/0.36/0.58/0.55/0.4/0.8/0.25/0.12, Faktor 2.4, Rotation 45, ZIndex 10/11, TextStroke 0.4/0.5) als benannte Layout-Konstanten oben ablegen.
5. `src/client/UI/CrystalHud.luau:719` – `Teams.ChildRemoved` trennt die Verbindung in `teamConnections` des entfernten Teams nicht (Teams sind statisch, daher nur theoretischer Leak). Vorschlag: im Handler `teamConnections[child]:Disconnect()` und Eintrag löschen.
6. `src/client/UI/CrystalHud.luau:16, 152-159` – Teamfarbe fest aus `TestArena` gelesen; bei weiteren Arenen falsch. Vorschlag: Farbe als Team-Attribut vom Server oder aktive Arena-Daten verwenden.
7. `src/client/UI/CrystalHud.luau:487-489` – ohne Overlay klebt der Stapel bei schmalem Bildschirm an x = 0 (kein EDGE_MARGIN links), z. B. hochkant x 0–254.

## Nachbesserung nach Review
- `CrystalHud.luau`: `MIN_TOP_WIDTH = 100`. Ist der freie Streifen zwischen Debug-Overlay und Minimap schmaler, nutzt der Stapel die ganze Breite (mit Rand `EDGE_MARGIN`) und sitzt unterhalb von Overlay und Minimap. Ohne Overlay liegt der linke Rand bei `EDGE_MARGIN` statt 0.
- Verbleibende Layout-Zahlen als benannte Konstanten (Transparenzen, Banner-/Carry-/Hinweis-/Ergebnis-Anteile, ZIndex); `teamConnections` wird bei `Teams.ChildRemoved` getrennt.
- Nachtest iPhone 17 Pro (Debug-Overlay per `Enabled = false` ausgeblendet; Positionen als x/y-Bereiche, gemessen mit AbsolutePosition/AbsoluteSize, plus screen_capture), Zustand mit Statuszeile, Banner und Carry 120:
  - Hochkant 401x778, mit Overlay: Stapel x 70-330, y 202-340 (Overlay endet y 194, Minimap y 91), Carry x 130-270 y 660-704, JumpButton x 306-376 y 630-700. Ohne Overlay: Stapel x 7-254, y 8-124 (Minimap ab x 263). Alles im Viewport, keine Überlappung eigener Elemente. Das Overlay selbst (460 px breit, x bis 472) ragt im Hochformat ueber den Viewport und liegt unter der Minimap, das gehört zu Patricks Overlay.
  - Quer 750x381, mit Overlay: Stapel x 479-603, y 7-104 (Overlay bis x 472, Minimap ab 612). Ohne Overlay: x 283-465 mittig, y 7-88. Carry x 325-423 y 280-311, JumpButton x 655-725 y 233-303. Keine Überlappung.
- Console ohne neue Meldungen, Simulator auf default.

## Review-Nachtrag (2026-12-15, Commit df1563a)
Urteil: bleibt FREIGEGEBEN

- **Code-Diff:** keine neuen Fehler gefunden. `--!strict` ist eingehalten: `freeStrip` liefert jetzt drei Rückgabewerte, die Signatur passt; in `teamConnections[child]` ist `child` nach `IsA("Team")` als Team eingeengt. Die Konstanten sind korrekt ersetzt, das Verhalten ist unverändert. Durch `EDGE_MARGIN` gibt es jetzt links und rechts einen Rand von 8 px (klein #7 erledigt). `ChildRemoved` trennt die Team-Verbindung (klein #5 erledigt).
- **Playtest iPhone 17 Pro** (Werte aus AbsolutePosition/AbsoluteSize, jeweils mit screen_capture):
  - **Hochkant (401×778) mit Overlay:** Stapel x 70–330, y 202–268, also unter Overlay (bis y 194) und Minimap (bis y 91). Timer und Scores sind sichtbar, TextFits=true. Wichtig #1 ist behoben.
  - **Hochkant ohne Overlay:** Stapel x 8–254, y 8–74, links neben der Minimap (ab x 263), keine Überlappung.
  - **Quer (750×381) mit Overlay:** Stapel x 480–604, y 8–54, zwischen Overlay (bis x 472) und Minimap (ab x 612). Der Streifen ist 124 px breit, also über `MIN_TOP_WIDTH`, und der Stapel bleibt oben.
  - **Tod im Hochformat mit Overlay:** Patricks Overlay wird beim Tod zerstört und beim Spawn neu erzeugt. Der Stapel springt deshalb für die Zeit des Todes nach oben (y 8) und nach dem Respawn zurück (y 202). Er überlappt dabei das Respawn-Label (y 284–320) nicht. Das Springen ist nur kosmetisch und tritt nur in Studio auf, kein Mangel.
- **Console:** keine Meldungen aus CrystalHud. Simulator steht wieder auf default.
- **Weiter offen (klein, unverändert):**
  - #2 Polling statt Ereignissen
  - #3 Respawn-Countdown ohne „0“
  - #6 Teamfarbe aus TestArena
  - Die Kopplung an Fremd-GUI-Namen bleibt; für später eine gemeinsame Layout-Absprache mit Patrick.
