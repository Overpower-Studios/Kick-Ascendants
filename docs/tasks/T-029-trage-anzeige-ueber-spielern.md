# T-029: Trage-Anzeige über Spielern

- **Status:** freigegeben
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

**Runde 1 (Nacharbeit):** `RTBConnection` -> `RBXScriptConnection` (2 Stellen); Layout-Zahlen als Konstanten (`HEAD_OFFSET`, `STROKE_THICKNESS`, `CORNER_RADIUS`, `FRAME_TRANSPARENCY`); `carried` explizit als `any` typisiert, damit `--!strict` die Zahl-Pruefung sauber akzeptiert. Kein luau-analyze/luau-lsp verfuegbar (nur selene), Rest von Hand geprueft.
**Begruendung Grösse nur Offset:** Die Anzeige soll auf jede Distanz (auch 150 Studs) gleich gross und lesbar bleiben. Scale-Grösse bei BillboardGui schrumpft mit der Entfernung (Welt-Studs), Offset bleibt konstant in Pixeln. Die Spezifikation „Offset+Scale" wird bewusst auf Offset reduziert; `MaxDistance` begrenzt die Sichtweite.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->

## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff main...HEAD` (Commit 59b6d59), Playtest in Studio (Rojo-Sync bestätigt: Studio-Quelle = Datei, Selbst-Ausblendung aktiv).
Testvorrichtung ohne Dateiänderung: eine 1:1-Kopie der Modul-Logik (nur Selbst-Ausblendung entfernt, anderer GUI-Name) per Client-`execute_luau` gestartet; das Original-Modul lief parallel und erzeugte für den eigenen Spieler korrekt kein Billboard. Nach dem Test Play gestoppt, keine Datei geändert.

### Akzeptanzkriterien
- **3 Kristalle in ≤ 0,3 s sichtbar: erfüllt (eingeschränkt).** Gemessen per `GetServerTimeNow`: Server-Zeitstempel beim `SetAttribute` → erster Client-Frame (RenderStepped) mit `Enabled=true` und passendem Text. 8 Wechsel (0/3/0/9/10/24/0/5): 34–51 ms in Studio-Loopback. Unter echtem Ping kommt die Netzwerklatenz hinzu; der Code selbst ist ereignisgesteuert, ohne Polling. Ein echter Test mit 2 Clients war nicht möglich.
- **0 Kristalle, keine Anzeige: erfüllt.** `Enabled=false` beim Start und nach jedem Zurücksetzen auf 0.
- **9 normal / ab 10 hervorgehoben / 24 vollständig: erfüllt.** Nach Properties: 9 → 64x30 weiss, 10 und 24 → 96x44 gold. Visuell über einen Proxy geprüft: BillboardGuis erscheinen in `screen_capture` grundsätzlich nicht (bestätigt). Deshalb wurde der Frame des echten Billboards in eine ScreenGui geklont, in gleicher Pixelgrösse. Screenshot: „9“ klar lesbar, „10“ und „24“ deutlich grösser und gold, beide Ziffern vollständig (TextBounds 41x39 in 96x44). Nicht pulsierend, das war aber nur ein Beispiel im Task.
- **Lesbar auf 150 Studs / weg ab `OverheadMaxDistance`: teilweise prüfbar.** `AbsoluteSize` des echten Billboards bleibt bei Kameradistanz 20/150/290/310 konstant bei 96x44 (Grösse nur in Offset, daher distanzunabhängig, also auf 150 Studs genauso lesbar wie im Proxy-Screenshot). `MaxDistance=300` aus Daten gesetzt, `AlwaysOnTop=true`. Das Ausblenden ab 300 Studs übernimmt die Engine und war mangels Billboard-Rendering im Capture nicht visuell prüfbar.
- **Rahmenfarbe = Teamfarbe: erfüllt.** Proxy-Screenshot zeigt einen roten bzw. blauen Rahmen. Nach dem Teamwechsel Rot → Blau zur Laufzeit gilt `UIStroke.Color == Team.TeamColor.Color` (0.27, 0.40, 0.64).
- **Tod/Respawn: erfüllt.** Bei 24 Kristallen Health=0, Respawn: danach genau 1 Billboard im Spiel, am neuen Head, Text 24, `entries=1`, 4 Verbindungen, kein verwaistes Billboard.
- **Keine Errors/Warnings: erfüllt (Laufzeit).** In der Console nur die bekannte, fremde Meldung „ContentId rbxassetid://203785492 … Asset type does not match“. **Aber:** Typfehler unter `--!strict`, siehe Mangel 1.

Aufräumen: Der PlayerRemoving-Pfad (`untrack`) wurde direkt aufgerufen: Billboard zerstört, `entries` leer, Verbindungs-Tabelle entfernt. CharacterRemoving zerstört das Billboard, und der Respawn-Test zeigte, dass sich nichts ansammelt. Die beiden Top-Level-Verbindungen (PlayerAdded/PlayerRemoving) leben so lange wie der Client. Das ist in Ordnung, `Start()` ist idempotent.

Sicherheit: keine Remotes. Reine Anzeige eines vom Server gesetzten Attributs, der Client entscheidet nichts. In Ordnung.
IP: Platzhalter ist ein um 45° gedrehtes Quadrat, kein Asset, keine Original-Namen oder -Texte. In Ordnung.
Scope: wie geplant. Zusätzlich 2 Zeilen in `src/client/init.client.luau` für den Start; das ist nötig und in der Umsetzung genannt.

### Mängel
**Wichtig**
- `src/client/UI/CarryOverhead.luau:32` und `:130`: Typ `RTBConnection` existiert nicht (Tippfehler für `RBXScriptConnection`). Unter `--!strict` meldet die Typprüfung „Unknown type“, und `conns`/`playerConns` sind dadurch faktisch ungetypt. Zur Laufzeit wirkungslos, verletzt aber die `--!strict`-Konvention (die Datei typcheckt nicht sauber). Lösung: an beiden Stellen `RBXScriptConnection` verwenden, wie in `FlightCamera.luau:36`.

**Klein**
- `src/client/UI/CarryOverhead.luau:48, 50–63`: Layout-Zahlen stehen inline (`StudsOffsetWorldSpace` 3, `BackgroundTransparency` 0.2, CornerRadius 8, Stroke-Thickness 3, Positionen/Grössen von Symbol und Label). Farben und Grössen sind dagegen schon Konstanten. Vorschlag: mindestens den Kopf-Offset (`HEAD_OFFSET`) und die Stroke-Dicke als benannte Konstanten oben im Modul. Kein Balancing-Wert, daher nicht in `Data/` nötig.
- Task verlangt „Grösse in Offset+Scale“, umgesetzt ist nur Offset. Fachlich vertretbar (konstante Pixelgrösse = auf jede Distanz lesbar, siehe Messung), sollte aber im PR-Text kurz begründet werden.
- `src/shared/Data/CrystalMode.luau` (gemeinsamer Bereich) und `src/client/init.client.luau` müssen laut CLAUDE.md im PR-Text erwähnt werden.
- Nicht prüfbar mit den vorhandenen Werkzeugen und deshalb vor dem Merge manuell mit 2 Clients anzusehen: echtes Billboard-Rendering und Ausblenden ab 300 Studs.

## Review Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff d51e20d..c9edd68` sowie die ganze Datei `src/client/UI/CarryOverhead.luau`.

### Nacharbeit aus Runde 1
- `RTBConnection` → `RBXScriptConnection` an beiden Stellen (Z. 36, 134): **behoben.** Kein `RTBConnection` mehr in Datei oder Studio-Quelle.
- Layout-Konstanten `HEAD_OFFSET`, `STROKE_THICKNESS`, `CORNER_RADIUS`, `FRAME_TRANSPARENCY` oben im Modul: **behoben.** Im Playtest wirken sie mit unveränderten Werten (3 / 3 / 8 / 0,2).
- Offset-Begründung in der Umsetzung: **vorhanden und schlüssig.**
- `carried: any`: harmlos. `GetAttribute` liefert ohnehin `any`, die Annotation macht das nur explizit.

### --!strict-Durchsicht (von Hand, kein Analyzer verfügbar)
Für `selene` gibt es im Projekt-Manifest (`rokit.toml`) keinen Eintrag, deshalb ist es hier nicht ausführbar. Ich habe die Datei Zeile für Zeile auf Typprobleme geprüft und keine weiteren gefunden:
- `WaitForChild("Head", 10)` gibt `Instance?` zurück. Die Prüfung mit `not head` und `IsA("BasePart")` engt den Typ korrekt ein, bevor `Adornee` und `Parent` gesetzt werden.
- `task.spawn(attach, player, player.Character)` passt zur generischen Signatur von `task.spawn`.
- `Entry`-Typ, die Tabellen `entries` und `playerConns` sowie der `if … then … else`-Ausdruck sind konsistent typisiert.
- Das `require(ReplicatedStorage.Shared.Data.CrystalMode)` folgt demselben Muster wie die anderen Module im Projekt.

### Kurzer Playtest
- Rojo-Sync bestätigt: Studio-Quelle = Datei, 5108 Bytes. Das Original-Modul erzeugt für den eigenen Spieler kein Billboard, wie vorgesehen.
- Testkopie der neuen Logik (nur Selbst-Ausblendung entfernt, per Client-`execute_luau`, keine Dateiänderung), Werte 3 / 9 / 10 / 24 / 0:
  - Anzeige sichtbar mit „3“ und Grösse 64 px; 9 mit 64 px; 10 und 24 mit 96 px (hervorgehoben); bei 0 ausgeblendet.
  - Rahmen in Teamfarbe Rot.
  - Latenz vom Setzen auf dem Server bis zum ersten sichtbaren Client-Frame: 34–51 ms (Studio-Loopback).
- Console: keine Errors oder Warnings aus T-029, nur die bekannte fremde ContentId-Meldung.

### Mängel
- Keine offenen. Hinweis für den PR: Die Änderungen an `src/shared/Data/CrystalMode.luau` und `src/client/init.client.luau` müssen im PR-Text erwähnt werden. Echtes Billboard-Rendering und das Ausblenden ab 300 Studs vor dem Merge kurz manuell mit 2 Clients ansehen; mit den MCP-Werkzeugen ist das nicht sichtbar zu machen.
