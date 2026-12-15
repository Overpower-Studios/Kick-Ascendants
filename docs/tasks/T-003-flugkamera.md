# T-003: Flugkamera (Schulterkamera, Maussteuerung)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-003-flugkamera
- **Abhängig von:** T-002
- **GDD-Abschnitt:** docs/design/GDD.md#kamera

## Ziel
Der Spieler sieht über die Schulter in Flugrichtung und dreht die Kamera direkt mit der Maus, ohne
Rechtsklick halten zu müssen. Weil die Flugrichtung kamerarelativ ist, lenkt die Maus damit den Flug.

## Umfang
- Client-Modul `FlightCamera` (`CameraType = Scriptable`), Aktualisierung per `RunService:BindToRenderStep`
  mit Priorität `Enum.RenderPriority.Camera`.
- Yaw/Pitch-Zustand im Modul; Pitch auf ±`CameraConfig.PitchLimit` begrenzt.
- Maus: `MouseBehavior = LockCenter` im Flug, Mauszeiger ausgeblendet; Drehung = Mausdelta × `MouseSensitivity`.
- Position: HumanoidRootPart + Schulter-Versatz, Abstand `Distance`; Raycast vom Charakter zur Kamera,
  bei Hindernis Kamera davor setzen (`CollisionPadding`), Charakter vom Raycast ausgeschlossen.
- Schnittstelle für Folge-Tasks: Drehung um einen Winkel hinzufügen (für Kehre, T-006) und Eingabe-Deltas
  von Stick/Touch einspeisen (T-008/T-009). Form legt der implementer fest, unter „Umsetzung“ dokumentieren.
- Escape/Menü öffnen gibt den Mauszeiger frei; zurück im Spiel wieder gesperrt.
- **Nicht** Teil dieses Tasks: FOV-Effekte (T-013), Zielerfassung/Lock-on (Kampf-Feature), Controller/Touch-Eingabe.

## Betroffene Dateien (geplant)
- `src/client/Camera/FlightCamera.luau` (neu)
- `src/client/Movement/FlightController.luau` (Richtung aus der neuen Kamera lesen, falls nötig)
- `src/client/init.client.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Mausbewegung dreht die Kamera ohne gedrückte Taste; Mauszeiger ist im Flug unsichtbar und zentriert.
- [ ] 360° Drehung um die Hochachse ist ohne Absetzen möglich; Neigung stoppt bei ±80° (kein Überschlag).
- [ ] Kamera-Abstand zum Charakter beträgt im freien Raum 14 ±0,5 Studs, Charakter ist links-unterhalb der Bildmitte sichtbar (Kamera über der rechten Schulter; Änderungswunsch Patrick).
- [ ] **Änderungswunsch Patrick:** Linke Alt-Taste schaltet die Maus um (Toggle): frei = Zeiger sichtbar und beweglich, Kamera dreht nicht, folgt dem Charakter aber weiter in der zuletzt gewählten Richtung, WASD fliegt weiter kamerarelativ; erneut Alt = wieder gesperrt ohne Ruck. Respawn setzt auf gesperrt zurück.
- [ ] Fliegt der Spieler mit dem Rücken an eine Wand, schiebt sich die Kamera vor die Wand (sie zeigt nie das Innere einer Wand).
- [ ] W fliegt immer in Richtung Bildmitte (Fadenkreuz-Richtung) – geprüft in 4 verschiedenen Blickrichtungen.
- [ ] Escape öffnet das Roblox-Menü mit sichtbarem Mauszeiger; nach Schliessen ist der Zeiger wieder gesperrt.
- [ ] Nach Respawn funktioniert die Kamera sofort wieder, keine doppelten RenderStep-Bindungen (Name der Bindung eindeutig, beim Aufräumen gelöst).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CameraConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| Distance | 14 Studs | Planner (Tuning) |
| ShoulderOffset | (2, 2, 0) | Planner (Tuning) |
| PitchLimit | 80° | Planner (Tuning) |
| MouseSensitivity | 0,3 °/Pixel | Planner (Tuning) |
| CollisionPadding | 0,5 Studs | Planner (Tuning) |

---

## Umsetzung
**Wichtig: NICHT im Playtest geprüft.** Kein Studio-MCP verfügbar. Geprüft wurde nur `rojo build default.project.json` (erfolgreich, keine Syntax-/Projektfehler auf Rojo-Ebene). Alle Kriterien unten sind **ungeprüft** und brauchen die manuelle Prüfung durch einen Menschen.

### Geänderte Dateien
- `src/client/Camera/FlightCamera.luau` (neu): Modul mit `Start()` und `AddRotation(yawDeg, pitchDeg)`.
- `src/client/init.client.luau`: startet `FlightCamera.Start()` vor `FlightController.Start()`.
- `src/shared/Data/CameraConfig.luau` (shared, im PR erwähnen): neue Werte `CollisionPadding = 0.5` (Kugelradius) und `MinDistance = 1.5`; Kommentare zu ShoulderOffset präzisiert.
- `default.project.json` (projektweit, **nicht** Fabians/Patricks Bereich, im PR erwähnen): `StarterPlayer.EnableMouseLockOption = false`, damit der Roblox-Shift-Lock-Schalter und die Standard-Shift-Bindung nicht mehr existieren und Shift für Schub frei ist. (Die Property heißt in Rojo `EnableMouseLockOption`; `rojo build` ist ok.)
- `src/client/Movement/FlightController.luau`: **nicht geändert.** Er liest `workspace.CurrentCamera.CFrame` in Heartbeat; die Kamera setzt den CFrame im Render-Schritt, also immer aktuell. Der LookVector ist die Fadenkreuz-Richtung; W fliegt **parallel** dazu (der Schulter-Versatz bleibt bestehen, der Charakter bleibt an derselben Bildschirmposition).

### Design
- Namen der Config-Werte weichen vom Task ab (so in T-001 umgesetzt): `MaxPitchDegrees` (statt PitchLimit), `ShoulderOffsetRight`/`ShoulderOffsetUp` (statt ShoulderOffset).
- Position (Änderungswunsch Patrick: rechte Schulter): `Wurzel + R(pitch,yaw) * (+ShoulderOffsetRight, ShoulderOffsetUp, Distance)`. Kamera rechts-oberhalb, Charakter erscheint links-unterhalb der Bildmitte. Tatsächlicher Abstand sqrt(2²+2²+14²) = 14,28 Studs (innerhalb 14 ±0,5).
- Kollision (Review W1, R2-1, R2-2): `Spherecast` (Radius `CollisionPadding`) **und** zusätzlich dünner `Raycast`, jeweils Charakter ausgeschlossen, `RespectCanCollide = true`. Abstand = `min(Wunschabstand, sphere.Distance, max(ray.Distance - CollisionPadding, 0))`. Die Kamera ist nie weiter vom Charakter entfernt als der Treffer. Der Strahl ist nötig, weil Spherecast Teile nicht meldet, die die Kugel schon am Startpunkt schneidet. Unterschreitet der Abstand `MinDistance` (1,5), wird der eigene Charakter per `LocalTransparencyModifier = 1` lokal ausgeblendet (Teile einmal gesammelt) und beim Wiederherstellen/`cleanup` auf 0 zurückgesetzt.
- Durchgerechnete Fälle (Wunschabstand 14,28): (1) freier Raum: beide Casts nil, Abstand 14,28, Charakter sichtbar. (2) Rückenkontakt, Wand 0,3 Studs hinter der Wurzel, Strahl trifft bei 0,3: Abstand = max(0,3-0,5, 0) = 0, Kamera in der Wurzel, nicht dahinter; Charakter ausgeblendet. (3) Start-Überlappung (Wand schneidet die Kugel am Start): Spherecast nil, Strahl trifft (z. B. bei 0,2) -> Abstand 0, kein Durchfallen auf 14 Studs; liegt der Strahl-Ursprung selbst im Teil, meldet auch der Strahl nichts (ungeprüfter Restfall). (4) Kante: Mittelstrahl geht knapp vorbei, Kugel (Radius 0,5) trifft die Kante, Abstand = Kugeldistanz, Bildecken bleiben frei. (Alles gerechnet, nicht im Spiel geprüft.)
- Maus: jedes Frame `LockCenter` + `MouseIconEnabled=false`. Zeiger frei und keine Drehung bei offenem Roblox-Menü (`GuiService.MenuIsOpen`), fokussiertem Textfeld (`GetFocusedTextBox`) oder fokussierter TextChatService-Eingabe (`ChatInputBarConfiguration.IsFocused`, K7; **ungeprüftes Risiko**, ob das den Chat sicher erkennt). Nach dem Sperren werden Mausdeltas verworfen, bis `MouseBehavior == LockCenter` plus `MOUSE_SETTLE_FRAMES` (2) Frames (K6).
- Shift-Lock: Standardkamera durch `Scriptable` ersetzt, zusätzlich `EnableMouseLockOption = false` (K1).
- Render-Priorität `Enum.RenderPriority.Camera.Value + 1` als Konstante `RENDER_PRIORITY` (K2), läuft nach dem Standard-CameraModule.
- Lebenszyklus: Eine Sitzung pro Charakter. Nach den `WaitForChild` wird geprüft, ob `player.Character == character` noch gilt (sonst Abbruch), dann `cleanup()` direkt vor dem Anlegen (K4). `cleanup` löst die Bindung `KickAscendantsFlightCamera`, trennt Verbindungen, gibt die Maus frei und setzt CameraType auf Custom. Pro Frame wird `Scriptable` erzwungen.
- Chat-Konfiguration (`ChatInputBarConfiguration`) wird einmal in `setup` gecacht (R2-5); toter Zweig in der Mauslogik entfernt (R2-4).
- **Alt-Toggle (Änderungswunsch Patrick):** `InputConfig.Keyboard.FreeMouse = LeftAlt` (shared; keine Kollision: Alt ist weder in InputConfig noch als reserviert belegt, Maustasten/E/F bleiben für Kampf frei). `UserInputService.InputBegan` (ignoriert `gameProcessed`) schaltet `session.freeMouse` um. Frei: Zeiger sichtbar, kein Mausdelta, Kamera-Update/Folgen läuft weiter mit gespeichertem Yaw/Pitch, FlightController unverändert (liest weiter die Kamera). Zurück auf gesperrt: `settleFrames` verwirft Deltas (kein Ruck). Menü/Chat wie bisher (zusätzlich frei). **Entscheidung:** Respawn setzt auf gesperrt zurück (neue Sitzung, Verbindung wird in cleanup getrennt). Ungeprüft: ob Windows/Roblox Alt allein abfängt (Alt+Tab, Fenstermenü) und ein InputBegan ausbleibt oder der Fokus verloren geht.
- Schnittstelle: `FlightCamera.AddRotation(yawDegrees, pitchDegrees): boolean` (Yaw + = rechts, Pitch + = hoch, geklemmt auf ±MaxPitchDegrees) – für Kehre (T-006) und Stick/Touch (T-008/T-009: Aufrufer rechnet Stick × GamepadTurnSpeed × dt bzw. Pixel × TouchSensitivity in Grad um). `GetLookVector()` entfernt (K9).

### Manuelle Prüfanleitung
Vorbereitung: `rojo serve`, Plugin in Studio verbinden, **Play (F5) neu starten** nach jeder Config- oder Codeänderung (Module werden beim Start gecacht). Für Command-Bar-Prints den Client-Kontext wählen: im Studio-Reiter **Test** den Button „Current: Server/Client“ auf **Client** stellen (während des Playtests), sonst sieht man den Server-Zustand. Zum Testen im Edit-Modus Testgeometrie bauen (anchored, CanCollide an): eine große Wand, eine Wand mit freier Kante (Ecke), eine Decke, evtl. flache Wand.

1. **Maus dreht ohne Taste / Zeiger unsichtbar und zentriert:** Play, Maus bewegen ohne Taste. Erwartung: Ansicht dreht sofort; Zeiger nicht sichtbar. Maus rechts = Blick rechts, Maus hoch = Blick nach oben.
2. **360° und Pitch ±80°:** Maus mehrfach in eine Richtung wischen, volle Umdrehungen ohne Absetzen. Maus nach oben/unten ziehen: Blick stoppt bei ca. 80°, kein Überschlag. Optional Client-Command-Bar: `print(math.deg(math.asin(workspace.CurrentCamera.CFrame.LookVector.Y)))` ≈ ±80 am Anschlag.
3. **Abstand 14 ±0,5 und Charakter links-unterhalb:** im freien Raum (Höhe >20, weit von Wänden), Client-Command-Bar: `print((workspace.CurrentCamera.CFrame.Position - game.Players.LocalPlayer.Character.HumanoidRootPart.Position).Magnitude)`. Erwartung ≈ 14,28. Sichtprüfung: Charakter links und unterhalb der Bildmitte.
4. **Wand und Hindernisse:** (a) Mit dem Rücken zu einer Wand fliegen, bis die Kamera hineinragen würde: Kamera schiebt sich davor, nie Wandinneres sichtbar. (b) Wand im flachen Winkel (Kamera schräg zur Wand drehen, entlang der Wand fliegen): kein Wandinneres in den Bildecken. (c) An einer Kante/Ecke vorbeifliegen: kein Hineinragen, kein starkes Zittern. (d) Unter einer Decke fliegen und steil nach oben schauen: Kamera bleibt unter der Decke. (e) Nahe am Boden (wenige Studs) steil nach oben schauen: Kamera zeigt nie das Innere der Baseplate. (f) Die Kamera ist nie in oder hinter der Wand; sehr nah am Charakter (unter 1,5 Studs) wird dieser ausgeblendet, danach wieder sichtbar. (g) Mit voller Geschwindigkeit rückwärts gegen eine Wand fliegen und dort halten (S bzw. Kamera von der Wand weg drehen, W/Rückwärts gegen die Wand): Kamera nie hinter der Wand, kein Wandinneres, Charakter ausgeblendet/wieder sichtbar beim Wegfliegen.
5. **W = Fadenkreuz-Richtung:** In 4 Blickrichtungen (z. B. Norden, Osten, hoch, runter) W halten. Erwartung: Der Charakter fliegt **parallel** zur Blickrichtung (Richtung der Bildmitte); er bleibt dabei an derselben Bildschirmposition (links-unterhalb), kein Abdriften nach unten/seitlich, kein Verschieben auf dem Bildschirm.
5b. **Alt-Toggle (Änderungswunsch Patrick):** Linke Alt drücken: Zeiger erscheint und ist frei beweglich, Mausbewegung dreht die Kamera nicht. Fliegen mit WASD: Richtung weiter relativ zur eingefrorenen Kamera, Kamera folgt dem Charakter. Erneut Alt: Zeiger weg, Kamera dreht wieder ohne Ruck (Maus vorher bewegen/bei freier Maus an den Rand fahren, dann Alt: kein Sprung). Alt bei offenem Menü/Chat: keine Wirkung. Alt-frei drücken, dann Charakter resetten: Maus nach Respawn wieder gesperrt. Prüfen, dass Alt keine Fensterleiste/Menü öffnet.
6. **Escape und Shift-Lock:** Esc: Roblox-Menü offen, Zeiger sichtbar und frei, Kamera dreht nicht. Menü schließen: Zeiger wieder gesperrt, Kamera dreht ohne Sprung/Ruck (beim Schließen auf einen Ruck achten, K6). Shift-Lock: In den Roblox-Einstellungen (Esc → Settings) darf kein „Shift Lock Switch“ mehr angeboten sein bzw. LeftShift darf keine Kameraänderung auslösen.
7. **Chat-Fokus:** „/“ drücken (oder auf das Chatfeld klicken): Zeiger wird frei, Kamera dreht nicht; nach Enter/Esc wieder gesperrt. Falls nicht: als Fehler melden (K7-Risiko).
8. **Respawn:** Charakter resetten (Esc → Reset Character), mehrfach. Erwartung: Kamera funktioniert sofort wieder; die Drehgeschwindigkeit pro Mausbewegung bleibt gleich (doppelte Bindungen würden die Drehung verdoppeln); beim Tod kurz Standardkamera (CameraType Custom) ist erwartet.
9. **Console:** Output-Fenster während aller Schritte beobachten; keine Errors/Warnings erwartet.

### Ergebnis pro Kriterium
Alle Kriterien: **nicht geprüft** (kein Studio-Zugriff, auch nach der Überarbeitung nicht). Nur `rojo build` ist ok.

## Notizen für Planner
- `CollisionPadding` und `MinDistance` fehlten in CameraConfig und wurden ergänzt (shared). Config-Namen weichen von der Task-Tabelle ab (MaxPitchDegrees, ShoulderOffsetRight/Up).
- `default.project.json` wurde angefasst (`EnableMouseLockOption = false`), projektweit; im PR erwähnen.
- Spätere UI (Menüs, Fabian) braucht evtl. einen Mechanismus zum Freigeben des Zeigers (z. B. `FlightCamera.SetMouseFree`), falls Roblox-Menü/Textfeld/Chat nicht reichen.
- Beim Tod fällt die Kamera auf Custom zurück; eine Todes-/Respawn-Kamera ist nicht Teil von T-003.
- Das gleiche setup-Überlappungsrisiko (K4) gibt es im FlightController (Folge-Task).

## Review
<!-- reviewer -->

## Review (2026-12-14)
Urteil: ÄNDERUNGEN NÖTIG

**Kein Playtest möglich:** Dem Reviewer stand kein Studio-MCP zur Verfügung. Geprüft wurde statisch
(Diff `main...HEAD`, Mathematik von Hand nachgerechnet, Integration mit `FlightController`/`FlightInput`)
und `rojo build default.project.json` (erfolgreich). Kein Kriterium ist im Spiel bestätigt, auch nicht vom
implementer. Vor der Freigabe muss ein Mensch die Prüfanleitung durchspielen (nach den Korrekturen unten).

### Akzeptanzkriterien
- **Maus dreht ohne Taste, Zeiger unsichtbar/zentriert** – nicht prüfbar (statisch plausibel). `LockCenter` +
  `MouseIconEnabled=false` jedes Frame (FlightCamera.luau:50-51, 73). Vorzeichen nachgerechnet:
  `fromEulerAnglesYXZ(p, y, 0)` → LookVector = (-sin y·cos p, sin p, -cos y·cos p); Maus rechts (ΔX>0) →
  yaw sinkt → Blick nach rechts; Maus hoch (ΔY<0) → pitch steigt → Blick nach oben. Korrekt.
  Startwert `atan2(-look.X, -look.Z)` ist die exakte Umkehrung (Zeile 140).
- **360° Yaw, Pitch stoppt bei ±80°** – nicht prüfbar (statisch korrekt). Yaw ungeklemmt, Pitch auf
  ±MaxPitchDegrees geklemmt (Zeile 42). Yaw/Pitch getrennt gespeichert, Pitch < 90° → kein Gimbal-Problem,
  kein Überschlag. `asin(LookVector.Y)` liefert genau den Pitch, der Command-Bar-Test in Schritt 2 stimmt.
- **Abstand 14 ±0,5, Charakter rechts-unterhalb** – nicht prüfbar (statisch korrekt). Offset (-2, 2, 14) im
  Kamera-Raum → |offset| = 14,28; Charakter liegt im Kamera-Raum bei (+2, -2, -14) = rechts-unterhalb.
- **Kamera vor der Wand, nie Wandinneres** – nicht prüfbar, **statisch nur teilweise erfüllt**: einzelner
  dünner Strahl + Padding entlang des Strahls; bei flachem Winkel zur Wand und an Kanten kann die
  Near-Plane/Frustum-Ecke in die Wand ragen (siehe Mangel W1).
- **W fliegt in Fadenkreuz-Richtung (4 Richtungen)** – nicht prüfbar (statisch erfüllt). Kamera-CFrame wird
  im Render-Schritt gesetzt, `FlightController.step` liest ihn in Heartbeat desselben Frames
  (PreRender → … → PostSimulation). LookVector = Fadenkreuz-Richtung, Offset ist parallel zum Blick.
  Achtung: Flug ist **parallel** zum Fadenkreuz-Strahl (2 Studs rechts, 2 unten versetzt), nicht auf den
  Bildmittelpunkt zu – die Prüfanleitung erwartet Letzteres (Mangel W2).
- **Escape → Menü mit Zeiger, danach wieder gesperrt** – nicht prüfbar (statisch plausibel), `GuiService.MenuIsOpen`
  (Zeile 68), erstes Delta nach Rückkehr wird verworfen (Zeilen 74-80).
- **Respawn sofort, keine doppelte Bindung** – nicht prüfbar (statisch weitgehend erfüllt). Eindeutiger Name,
  `cleanup` bei Died/AncestryChanged/CharacterRemoving und am Anfang von `setup`, Scriptable wird pro Frame
  erzwungen. Restrisiko bei überlappenden `setup`-Aufrufen (Mangel K4).
- **Keine Errors/Warnings** – nicht prüfbar. Build ok; kein luau-lsp/selene im Repo, Typprüfung nicht gelaufen.

### Regeln (CLAUDE.md)
- `--!strict`, `task.*`, keine deprecated APIs, Services oben: erfüllt (ReplicatedStorage inline per
  `GetService` im `require`, gleiches Muster wie FlightController – ok).
- Keine Magic Numbers: erfüllt (alle Tuning-Werte in `CameraConfig`, nur numerisches Epsilon lokal).
- Ownership: `src/client/Camera/` (Patrick) ok; `src/shared/Data/CameraConfig.luau` ist gemeinsam →
  **muss im PR-Text erwähnt werden** (konnte nicht geprüft werden, `gh` nicht verfügbar).
- Sicherheit: keine Remotes, kein Server-Code → nicht betroffen.
- Scope: `GetLookVector()` ist nicht verlangt und ungenutzt (klein, toleriert). Chat-Freigabe ist sinnvoll.
- IP: keine Original-Namen/-Inhalte gefunden.

### Mängel (nach Schwere: kritisch / wichtig / klein)
**Kritisch:** keine.

**Wichtig**
- W1 – src/client/Camera/FlightCamera.luau:94-98 – Kollision nur per einzelnem `Raycast`, Padding wird entlang
  des Strahls abgezogen. Bei flachem Winkel zur Wand ist der senkrechte Abstand nur 0,5·sin(Winkel) Studs; die
  Near-Plane-Ecken (FOV 70°, 16:9 ≈ ±0,13 Studs bei 0,1 Studs Abstand) ragen dann in die Wand, ebenso an
  Kanten, an denen der Mittelstrahl knapp vorbeigeht. Damit ist „zeigt nie das Innere einer Wand“ nicht
  gesichert. **Vorschlag:** `workspace:Spherecast(origin, CameraConfig.CollisionPadding, toCamera, params)`
  verwenden und die Kamera auf `result.Distance` (Kugelmittelpunkt) setzen; oder zusätzlich die vier
  Near-Plane-Ecken casten (wie das Standard-Popper-Modul).
- W2 – docs/tasks/T-003-flugkamera.md, Prüfanleitung Schritt 5 – Erwartung „fliegt auf den Punkt der Bildmitte
  zu“ ist mit dem gewählten parallelen Schulter-Versatz falsch; der Charakter bleibt rechts-unterhalb auf dem
  Bildschirm und fliegt parallel zum Fadenkreuz-Strahl. Ein Tester würde das Kriterium fälschlich als
  verfehlt werten. **Vorschlag:** Erwartung umformulieren („Charakter bleibt beim Halten von W an derselben
  Bildschirmposition, kein Abdriften nach unten/seitlich“) oder den Flug auf einen Zielpunkt entlang des
  Fadenkreuz-Strahls ausrichten (dann FlightController betroffen).
- W3 – Prozess – Kein einziges Kriterium wurde im Playtest geprüft. **Vorschlag:** nach Behebung von W1/W2
  Prüfanleitung durch einen Menschen durchspielen lassen und das Ergebnis pro Kriterium in „Umsetzung“ eintragen.

**Klein**
- K1 – docs/tasks/T-003-flugkamera.md (Design, Shift-Lock; Prüfanleitung Schritt 6) – Aussage „LeftShift löst
  keine Kameraaktion aus“ ist nicht gesichert: Der `MouseLockController` des Standard-PlayerModule bleibt aktiv
  (`StarterPlayer.EnableMouseLock` = true) und bindet LeftShift/RightShift, sobald der Spieler in den Roblox-
  Einstellungen „Shift Lock Switch“ aktiviert. Folge: Nach dem Tod (CameraType Custom) kann die Standardkamera im
  Shift-Lock-Zustand sein, und Shift (= Schub laut GDD) wird per CAS gesunken. **Vorschlag:** in
  `default.project.json` `StarterPlayer.EnableMouseLock = false` setzen (eigener kleiner Task oder hier mit
  Zustimmung des Planners) und Schritt 6 um „mit aktiviertem Shift-Lock-Schalter in den Einstellungen“ ergänzen.
- K2 – src/client/Camera/FlightCamera.luau:148 – Bindung auf exakt `RenderPriority.Camera.Value`, dieselbe
  Priorität wie das Standard-`CameraModule`; Reihenfolge bei gleicher Priorität ist undefiniert. Heute harmlos,
  weil das CameraModule bei Scriptable keinen Controller hat, aber im Frame des Umschaltens (Respawn) kann es den
  CFrame noch nach uns schreiben. **Vorschlag:** `Enum.RenderPriority.Camera.Value + 1` (als benannte Konstante).
- K3 – src/client/Camera/FlightCamera.luau:96-97 – `clearance` kann 0 werden → Kamera im HumanoidRootPart,
  Spieler sieht den eigenen Körper von innen. **Vorschlag:** Mindestabstand aus Config oder lokale Teile per
  `LocalTransparencyModifier` ausblenden, wenn die Kamera näher als ein Schwellwert ist.
- K4 – src/client/Camera/FlightCamera.luau:121-148 – `setup` ruft `cleanup` vor den yieldenden `WaitForChild`
  auf; zwei sich überlappende `setup` (CharacterAdded während der Initial-`task.spawn` noch wartet) können
  beide binden und `active` überschreiben, ohne die Verbindungen des ersten zu trennen. **Vorschlag:** nach
  den `WaitForChild` zusätzlich `if player.Character ~= character then return end` prüfen und `cleanup()`
  direkt vor dem Anlegen von `active` erneut aufrufen. (Gleiches Muster in FlightController, dort ggf. Folge-Task.)
- K5 – src/client/Camera/FlightCamera.luau:86 vs. src/shared/Data/CameraConfig.luau:21 – Config-Kommentar sagt
  „Schulter-Versatz nach rechts“, der Code setzt die Kamera um diesen Wert nach **links**. **Vorschlag:**
  Kommentar präzisieren („Charakter erscheint um diesen Wert rechts der Bildmitte; Kamera sitzt links“).
- K6 – src/client/Camera/FlightCamera.luau:74-80 – Das erste Delta wird im Frame des Sperrens verworfen; der
  Zeigersprung zur Mitte kann aber erst im Folgeframe in `GetMouseDelta` auftauchen (nicht prüfbar).
  **Vorschlag:** im Playtest auf Ruck nach Menü-Schliessen achten; falls ja, zwei Frames verwerfen.
- K7 – src/client/Camera/FlightCamera.luau:68 – Ob `GetFocusedTextBox()` die CoreGui-Chat-Eingabe
  (TextChatService) liefert, ist nicht gesichert. **Vorschlag:** in die Prüfanleitung aufnehmen („/“ drücken:
  Zeiger frei, Kamera dreht nicht“); falls nicht, `UserInputService.TextBoxFocused/FocusReleased` verwenden.
- K8 – docs/tasks/T-003-flugkamera.md, Prüfanleitung – Client/Server-Umschalter liegt im Studio-Reiter
  „Test“ (Button „Current: Server/Client“), nicht „unten im Output-Fenster“; Begründung in Schritt 7 („Mausdelta
  aufteilen“) ist widersprüchlich (doppelte Bindung würde die Drehung verdoppeln). Fehlende Prüfungen: Wand im
  flachen Winkel/Kante, Decke, Blick steil nach oben nahe am Boden, Chat-Fokus (K7), Shift-Lock-Einstellung (K1).
- K9 – src/client/Camera/FlightCamera.luau:174-180 – `GetLookVector()` nicht verlangt und ungenutzt
  (Scope). **Vorschlag:** entfernen oder als Teil der Schnittstelle im Task begründen.

### Runde 2 (2026-12-14, Commit f122ce9)
Urteil: ÄNDERUNGEN NÖTIG

Wieder **kein Playtest** (kein Studio-MCP). Statisch geprüft, `rojo build` ok; `EnableMouseLockOption=false`
landet laut Build-Ausgabe korrekt an StarterPlayer (Property-Name stimmt).

#### Status der Mängel aus Runde 1
- W1 (Kollision nur Strahl) – **nicht behoben, Regression** (siehe R2-1, R2-2).
- W2 (Prüfanleitung Schritt 5) – behoben.
- W3 (kein Playtest) – offen.
- K1 (Shift-Lock) – behoben (`EnableMouseLockOption = false`; default.project.json ist projektweit → im PR erwähnen).
- K2 (Render-Priorität) – behoben (`RENDER_PRIORITY = Camera + 1`).
- K3 (Kamera im Körper) – „behoben“ auf falsche Weise, erzeugt R2-1.
- K4 (überlappendes setup) – behoben (Character-Check + `cleanup()` nach den `WaitForChild`).
- K5 (Config-Kommentar) – behoben.
- K6 (erstes Delta) – behoben (2 Settle-Frames).
- K7 (Chat-Fokus) – behoben, soweit statisch prüfbar (`ChatInputBarConfiguration.IsFocused`), Playtest-Schritt 7 vorhanden.
- K8 (Prüfanleitung) – behoben, bis auf 4(f) (siehe R2-3).
- K9 (`GetLookVector`) – behoben (entfernt).

#### Neue / verbleibende Mängel
**Kritisch**
- R2-1 – src/client/Camera/FlightCamera.luau:115 – `clearance = math.max(result.Distance, CameraConfig.MinDistance)`
  lässt den Mindestabstand die Kollision **überstimmen**. Steht der Charakter mit dem Rücken nah an der Wand
  (Treffer-Distanz < 1,5), wird die Kamera trotzdem 1,5 Studs entlang des Strahls gesetzt, also bis zu ~1,5 Studs
  **hinter** die Wandoberfläche: in die Wand oder auf ihre Rückseite. Das ist genau Prüfschritt 4(a) und verfehlt
  Kriterium 4. In Runde 1 (`max(d - padding, 0)`) war das nicht möglich, also eine Regression.
  **Vorschlag:** Die Kamera nie weiter als die Kollision setzen: `clearance = result.Distance`. Den Fall „Kamera im
  Körper“ (K3) anders lösen: unterhalb von `MinDistance` die Teile des eigenen Charakters per
  `LocalTransparencyModifier` ausblenden, wie es die Standardkamera tut. Alternativ zuerst das Minimum anwenden
  und danach erneut durch die Kollision begrenzen, also `math.min(math.max(d, MinDistance), d)`. Das ist aber nur
  `d`, deshalb die Lösung über die Transparenz.
- R2-2 – src/client/Camera/FlightCamera.luau:112-117 – Loch beim Start-Overlap: `Spherecast` meldet laut Doku
  Teile, die die Kugel **schon am Startpunkt** schneiden, **nicht**. Das Ergebnis ist dann `nil` und nicht
  Distanz 0. Der Code fällt damit auf `position = desired` zurück, also volle 14 Studs **durch die Wand**. Wann
  passiert das? Die Kugel (r = 0,5) sitzt am Mittelpunkt des HumanoidRootPart. Der Torso ist ca. 1 Stud tief, also
  liegt der Mittelpunkt bei Rückenkontakt nur ca. 0,5 Studs von der Wand entfernt. Schon minimale Eindringtiefe
  (Rückwärtsflug mit 60 Studs/s gegen hohe `LinearVelocity.MaxForce`) oder Schrägstellung lässt die Kugel die
  Wand am Start schneiden. Dann springt die Kamera hinter die Wand. Die Annahme „dann Distanz 0“ in der Umsetzung
  ist falsch. Startpunkt und Radius fangen das nicht ab.
  **Vorschlag:** Zusätzlich einen `workspace:Raycast(origin, toCamera, params)` ausführen. Ein Strahl vom
  Wurzelmittelpunkt trifft die Wandoberfläche, solange der Mittelpunkt selbst ausserhalb der Wand liegt. Dann gilt
  `clearance = min(sphere.Distance, ray.Distance - CollisionPadding)`, geklemmt auf ≥ 0, mit dem jeweils
  vorhandenen Ergebnis. Optional `workspace:GetPartBoundsInRadius(origin, CollisionPadding, overlapParams)`: Ist
  dort etwas (ausser dem eigenen Charakter), den Abstand aus dem Strahl nehmen statt aus der Kugel. In die
  Prüfanleitung aufnehmen: Rückwärts (S) mit voller Geschwindigkeit gegen eine Wand fliegen und dort halten.

**Wichtig**
- R2-3 – docs/tasks/T-003-flugkamera.md, Prüfanleitung 4(f) – erwartet „mindestens 1,5 Studs“ auch bei sehr nahem
  Hindernis und schreibt damit den Fehler R2-1 als Soll fest. **Vorschlag:** ersetzen durch „Kamera nie hinter/in
  der Wand; ist sie sehr nah am Charakter, wird der Charakter ausgeblendet bzw. die Sicht ist nicht von innen“.
- W3 – weiterhin kein Playtest eines Kriteriums.

**Klein**
- R2-4 – src/client/Camera/FlightCamera.luau:89-90 – Der Zweig `MouseBehavior ~= LockCenter` ist praktisch tot:
  Die Property wurde zwei Zeilen vorher gesetzt, und das Auslesen liefert sofort `LockCenter`. Harmlos, weil die
  2 Settle-Frames ohnehin greifen. **Vorschlag:** entfernen oder den Kommentar anpassen („verwerfe
  MOUSE_SETTLE_FRAMES Frames nach dem Sperren“).
- R2-5 – src/client/Camera/FlightCamera.luau:66 – `FindFirstChildOfClass` läuft jedes Frame. Unkritisch, könnte
  aber einmal in `setup` zwischengespeichert werden.

### Runde 3 (2026-12-14, Commits 2b96b4f, b58ab4d)
Urteil: FREIGEGEBEN – **unter Auflage:** Vor dem Merge muss ein Mensch die manuelle Prüfanleitung (Schritte 1-9)
in Studio durchspielen und das Ergebnis pro Kriterium unter „Ergebnis pro Kriterium“ eintragen. Der Reviewer hatte
in keiner Runde Studio-Zugriff; alle 8 Kriterien sind nur statisch geprüft (Code und Mathematik), `rojo build` ok.
Schlägt ein Schritt fehl, geht der Task zurück auf `in-arbeit`.

#### Status der Mängel aus Runde 2
- R2-1 – behoben. FlightCamera.luau:135-147: `clearance` startet beim Wunschabstand und wird nur verkleinert.
  Die Kamera liegt nie weiter als ein Treffer. `MinDistance` steuert nur noch das Ausblenden (Zeile 149).
- R2-2 – behoben für den realistischen Fall. Zusätzlicher `Raycast` (Zeile 143-146) mit
  `max(ray.Distance - CollisionPadding, 0)`. Schneidet die Kugel die Wand am Start, liegt der Wurzelmittelpunkt
  aber ausserhalb, meldet der Strahl die Wand und die Kamera bleibt davor. Durchgerechnet: Wand 0,3 hinter der
  Wurzel → Abstand 0, Kamera in der Wurzel, Blick von der Wand weg, Charakter ausgeblendet.
- R2-3 – behoben (Prüfschritt 4(f) korrigiert, 4(g) Rückwärtsflug gegen die Wand neu).
- R2-4 – behoben (toter Zweig entfernt).
- R2-5 – behoben (`ChatInputBarConfiguration` in `setup` zwischengespeichert).

#### Geprüft auf neue Fehler
- Transparenz-Reset: `cleanup` ruft als Erstes `setCharacterHidden(current, false)` auf (Zeile 161). Das deckt
  Died, AncestryChanged, CharacterRemoving und den neuen `setup` ab. Ein neuer Charakter startet mit
  `hiddenParts = nil`. Das Standard-CameraModule schreibt bei Scriptable keine `LocalTransparencyModifier` (sein
  TransparencyController läuft nur mit aktivem Kamera-Controller), überschreibt das Ausblenden also nicht. In
  Ordnung.
- Typen: `type Session` mit `hiddenParts: { BasePart }?` und `chatInput: ChatInputBarConfiguration?`. Die
  Verfeinerung in `setCharacterHidden` (Cast in Zeile 85, `elseif current.hiddenParts` in Zeile 88) ist gültiges
  strict-Luau. `addLook(active, …)` passt zu `Session?`. `ChatInputBarConfiguration.IsFocused` existiert. Eine
  Typprüfung mit luau-lsp lief nicht (nicht installiert).
- Keine neuen Magic Numbers, `--!strict`, keine Leaks gefunden.

#### Bewertung der Restrisiken (kein Merge-Blocker, als bekannte Einschränkung tragbar)
- **Strahl-Ursprung im Teil:** Dafür müsste der Wurzelmittelpunkt mehr als ca. 0,5 Studs in eine kollidierende
  Wand eindringen. Das verhindert die Physik im Normalfall; passieren kann es nur bei Teleport oder Exploit. Tragbar.
  Folge-Task optional: `GetPartBoundsInRadius` am Ursprung, bei Treffer Abstand 0.
- **hiddenParts nur einmal gesammelt:** Die Liste wird bei jedem neuen Ausblenden frisch gesammelt und beim
  Einblenden verworfen. Nur Teile, die *während* des Ausblendens hinzukommen, bleiben sichtbar, und das nur für
  diese Zeit. Rein optisch. Tragbar.
- **Chat-Fokus (K7):** Zwei Erkennungswege (`GetFocusedTextBox` + `IsFocused`), Prüfschritt 7 vorhanden. Bestätigt
  wird das nur im Playtest. Ohne Erkennung dreht schlimmstenfalls die Kamera beim Tippen, der Chat bleibt aber
  benutzbar, weil „/“ und Enter ohne Maus funktionieren. Kein Blocker.

#### Verbleibende Mängel
**Kritisch:** keine. **Wichtig:** keine (ausser der Playtest-Auflage oben).

**Klein**
- R3-1 – src/client/Camera/FlightCamera.luau:149 – Kein Abstandsbereich zwischen Aus- und Einblenden: Pendelt
  `clearance` um 1,5 (Charakter schwebt an der Wand), wechselt die Sichtbarkeit jedes Frame. Bei jedem neuen
  Ausblenden läuft `GetDescendants`. Möglich sind Flackern und unnötige Arbeit. **Vorschlag (Folge-Task oder vor
  dem Merge):** zwei Schwellen, z. B. ausblenden unter `MinDistance` und einblenden erst über
  `MinDistance + CollisionPadding`. Eine zusätzliche Schwelle gehört in `CameraConfig`.
- R3-2 – PR-Text muss die Änderungen an gemeinsamen bzw. projektweiten Dateien nennen (`CameraConfig.luau`,
  `default.project.json`). Nicht prüfbar, weil `gh` nicht installiert ist.

### Änderungswunsch Patrick (2026-12-14, Commits 38c6bc2, 1766802; geprüft: `git diff 2ed7c1f..HEAD`)
Urteil: FREIGEGEBEN, mit derselben Auflage wie in Runde 3: Ein Mensch spielt die Prüfanleitung vor dem Merge
durch, **einschliesslich 5b**. Geprüft wurde nur statisch, ohne Studio.

#### Geprüft
- **Position (FlightCamera.luau:129):** Der Versatz (+2, 2, 14) im Kamera-Raum ergibt eine Kamera rechts-oben
  hinter dem Charakter. Der Charakter liegt im Kamera-Raum bei (-2, -2, -14), also links-unterhalb der Bildmitte.
  Der Abstand bleibt 14,28. Vorzeichen korrekt, Kriterium 3 und Prüfschritt 3/5 sind passend angepasst. Kollision
  und Ausblenden hängen nicht vom Vorzeichen ab und sind unverändert korrekt.
- **Alt-Handling (:213-225):** `gameProcessed` wird beachtet. Alt in einem fokussierten Textfeld (Chat) schaltet
  also nicht um. Die Verbindung liegt in `connections` und wird in `cleanup` getrennt (kein Leak).
  `freeMouse = false` in `setup` setzt beim Respawn auf „gesperrt“ zurück. Das Umschalten setzt `settleFrames`.
  Solange die Maus frei ist, wird `settleFrames` jedes Frame neu gesetzt (:113). Beim Zurückschalten verfallen
  also 2 Frames Mausdelta, der Sprung zur Bildmitte erzeugt keinen Ruck.
- **Freie Maus und Menü:** Ist `freeMouse` an und das Menü wird geschlossen, bleibt die Maus frei. Das ist
  konsistent, weil der Toggle Vorrang hat (:111). Es geht kein Zustand verloren.
- **Regeln:** Taste in `InputConfig`, keine Magic Numbers, `--!strict`, Services oben. Alt kollidiert nicht mit
  den für den Kampf reservierten Tasten.

#### Mängel
**Kritisch:** keine. **Wichtig:** keine.

**Klein**
- P-1 – src/client/Camera/FlightCamera.luau:215 – Kein Schutz bei offenem Roblox-Menü. Ob LeftAlt bei offenem
  Menü mit `gameProcessed = true` ankommt, ist nicht gesichert. Sonst kippt der Zustand unsichtbar und ist nach
  dem Schliessen umgekehrt. Prüfschritt 5b erwartet aber „keine Wirkung“. **Vorschlag:** im Handler zusätzlich
  `if isMouseNeededByUi(session.chatInput) then return end`.
- P-2 – src/client/Camera/FlightCamera.luau:213-225 – Alt+Tab und Alt+F4 lösen ebenfalls InputBegan(LeftAlt) aus
  und schalten dabei die freie Maus um. Nach dem Zurückwechseln ist der Zustand zufällig, aber per Alt behebbar.
  Windows öffnet bei Alt allein im Roblox-Fenster kein Menü (kein Fenstermenü), das bleibt aber eine
  Playtest-Frage. **Vorschlag:** In Prüfschritt 5b „Alt+Tab hin und zurück“ aufnehmen. Optional erst beim
  Loslassen (InputEnded) umschalten und nur, wenn zwischendurch keine andere Taste gedrückt wurde.
- P-3 – src/shared/Data/InputConfig.luau:5 – Der Kommentar „Maus-Zeigersperre sind keine KeyCodes“ ist jetzt
  teilweise überholt (FreeMouse ist ein KeyCode). In docs/design/GDD.md fehlt Alt in der Tabelle „Steuerung pro
  Plattform“ (Entscheidung F4). **Vorschlag:** Kommentar anpassen. Die GDD-Zeile ergänzt der Planner.
- P-4 – PR-Text: Neben `CameraConfig.luau` und `default.project.json` ist jetzt auch `InputConfig.luau`
  (gemeinsamer Bereich) geändert und muss im PR-Text erwähnt werden.
