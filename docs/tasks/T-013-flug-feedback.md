# T-013: Flug-Feedback – FOV beim Schub und Platzhalter-Effekte

- **Status:** umgesetzt
- **Owner:** Patrick
- **Branch:** feature/T-013-flug-feedback
- **Abhängig von:** T-003, T-004, T-007
- **GDD-Abschnitt:** docs/design/GDD.md#kamera

## Ziel
Schub und Haken sind sofort spür- und sichtbar: Die Kamera weitet sich beim Schub, und Platzhalter-Effekte
zeigen Tempo und Ausweichen an – auch für andere Spieler sichtbar.

## Umfang
- FOV: `CameraConfig.BaseFov` → `BoostFov` beim Start eines Schubs, zurück nach Ende; Übergang `FovTransitionTime`.
  Gilt für jeden Schub, also auch Schub am Boden und im Segelabstieg (T-004).
  Ausgelöst über das LocalPlayer-Attribut `IsBoosting` (keine direkte Kopplung an `Boost.luau`).
- Geschwindigkeitslinien: Platzhalter-`ParticleEmitter`/`Trail` am Charakter mit Roblox-Standardtextur,
  aktiv während Schub. Austauschbar gegen das Asset aus Brief A-001, ohne Code-Änderung (Referenz an einer Stelle).
- Haken: kurzer Platzhalter-Effekt (z. B. Trail-Stoss) während `IsDashing`.
- Effekte am Charakter sind auch für andere Spieler sichtbar (Effekt-Instanzen am eigenen Charakter, die
  durch Client-Ownership repliziert werden, oder anderer begründeter Weg – unter „Umsetzung“ dokumentieren).
- Alle Effekt-Parameter (Rate, Lebensdauer, Farben) als benannte Werte in `CameraConfig` bzw. neuem Abschnitt
  `FlightConfig.Effects`.
- **Nicht** Teil dieses Tasks: Sounds, finale VFX-Assets, Konter-Haken-Blitz (Kampf-Feature).

## Betroffene Dateien (geplant)
- `src/client/Camera/FlightCamera.luau`
- `src/client/Movement/FlightEffects.luau` (neu)
- `src/shared/Data/FlightConfig.luau` (Abschnitt `Effects` – shared, im PR erwähnen)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Schub: `workspace.CurrentCamera.FieldOfView` erreicht 80 ±1 in ≤ 0,2 s und ist ≤ 0,2 s nach Schub-Ende wieder 70 ±1.
- [ ] Mehrere Schübe direkt hintereinander: FOV springt nicht ruckartig (kein Wert ausserhalb 70–80).
- [ ] Während des Schubs sind Geschwindigkeitslinien sichtbar, ausserhalb nicht – geprüft im Flug und im Bodengang.
- [ ] Haken zeigt einen sichtbaren Effekt von ≤ 0,3 s.
- [ ] Im 2-Spieler-Test (Studio „Start Server“ mit 2 Clients) sieht Spieler B die Schub- und Haken-Effekte von Spieler A.
- [ ] FPS sinkt im Studio-Test beim Schub nicht um mehr als 5 % gegenüber normalem Flug (MicroProfiler oder Stats-Overlay).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| CameraConfig.BaseFov | 70 | Planner (Tuning) |
| CameraConfig.BoostFov | 80 | Recherche-Vorschlag „leichter FOV-Anstieg“ (Tuning) |
| CameraConfig.FovTransitionTime | 0,15 s | Planner (Tuning) |
| FlightConfig.Effects.* | vom implementer festgelegt, unter „Umsetzung“ dokumentiert | Tuning |

---
## Umsetzung

**Status-Hinweis:** Statisch geprueft, `rojo build` ok. **Kein Playtest** (Auftrag: kein Studio-MCP). Alle Akzeptanzkriterien sind daher
UNGEPRUEFT; die Pruefanleitung unten ist fuer Patrick/Reviewer.

### Geaenderte Dateien
- `src/client/Camera/FlightCamera.luau` – FOV (kleine Aenderung: `updateFov`, Modulvariable `currentFov` (bewusst nicht in `Session`, wegen Merge-Naehe), Reset in `cleanup`); Kollision/Mausfreigabe unberuehrt.
- `src/client/Movement/FlightEffects.luau` (neu) – Effekte fuer alle Charaktere, Meldung des eigenen Zustands.
- `src/client/init.client.luau` – eine Zeile `require(script.Movement.FlightEffects).Start()` zwischen `Dash.Start()` und `TouchButtons.Start()` (kein Top-Level-Require, wegen Merge-Naehe zu Fabians Aenderungen).
- `src/server/Movement/MovementFxService.luau` (neu) – nimmt Meldungen an, setzt Attribute am Character.
- `src/server/init.server.luau` – genau eine Zeile (`require(script.Movement.MovementFxService).start()` direkt nach dem Remotes-Require, bewusst nicht am Dateiende, wo Fabian anhaengt).
- `src/shared/Remotes.luau` – neues Remote `MovementFxState` (shared).
- `src/shared/Data/FlightConfig.luau` – Abschnitt `Effects`, Attribute `FxBoosting`/`FxDashAt` (shared).
- `src/shared/Data/CameraConfig.luau` – nur ein Assert fuer die FOV-Werte (shared).

### Replikationsweg (Begruendung)
Client-erzeugte Instanzen und Attribute (auch am eigenen Charakter/Player) replizieren nie zu Server oder anderen Clients; die im Task
vorgesehene Variante "Effekt-Instanzen am eigenen Charakter durch Client-Ownership repliziert" funktioniert deshalb nicht. Stattdessen:
1. Eigener Client meldet Wechsel per `Remotes.MovementFxState:FireServer(kind, active)` (`"Boost"` an/aus, `"Dash"` nur Start).
2. `MovementFxService` prueft minimal: `kind` String und `active` boolean, Spieler hat lebenden Charakter (nur der eigene, `player.Character`),
   Rate-Limit (Token-Bucket 6 Meldungen Burst, 4/s Nachfuellung), nur bekannte Arten.
3. Server setzt am Character `FxBoosting` (bool) bzw. `FxDashAt` (Serverzeit, vom Server gestempelt, nicht vom Client). Als Schutz vor
   verlorenem "Aus" setzt der Server `FxBoosting` nach `Effects.Net.BoostMaxSeconds` (2 s) selbst zurueck.
4. Jeder Client rendert fuer fremde Charaktere lokal (ParticleEmitter/Trail am HumanoidRootPart) anhand der Attribute. Der eigene Charakter
   reagiert sofort auf die LocalPlayer-Attribute `IsBoosting`/`IsDashing` ohne Serverrunde; FOV ebenso (nur lokal, kein Remote).
Rein kosmetisch: das Remote hat keinen Einfluss auf Tempo, Schaden oder Punkte (Tempo-Validierung bleibt unberuehrt).
Aufraeumen: pro Spieler/Charakter eigene Verbindungen und Instanzen, bei `CharacterRemoving`, Respawn (`attach` ruft `detach`) und
`PlayerRemoving` getrennt/zerstoert; laufende Haken-Timer per `task.cancel`; Server-Buckets bei `PlayerRemoving` entfernt.

### Einklinken der VFX-Tasks (T-107ff)
- Effekt-Referenzen und Parameter ausschliesslich in `FlightConfig.Effects` (`Assets.BoostParticleTexture`, `Assets.DashTrailTexture`; Textur tauschen = eine Zeile).
- Zustandssignal: `FlightEffects.Observe(function(character, kind, active) ... end)` (liefert Abmelde-Funktion), `FlightEffects.IsActive(character, kind)`.
  Feuert fuer jeden Charakter, auch den eigenen, und beim Entfernen des Charakters mit `active = false`.
- Platzhalter-Texturen: nur Roblox-Standard (`rbxasset://textures/particles/smoke_main.dds`), Haken-Trail ohne Textur.

### Annahmen
- Der Haken-Effekt fremder Charaktere dauert `Dash.Duration` (0,2 s) ab `FxDashAt`-Aenderung, plus 0,08 s Trail-Nachleuchten = 0,28 s (Assert <= 0,3 s).
- Der Task nannte einen "Alt-Toggle" aus T-003; im aktuellen `FlightCamera` gibt es dafuer keinen eigenen Code (nur Menue/Chat/Touch geben die Maus frei). Die FOV-Logik ist davon unabhaengig.
- Die Boost-Linien sind Partikel mit `VelocityParallel` und Rauch-Standardtextur; Aussehen ist Platzhalter.
- Dash nur Start gemeldet: Wiederholte Haken innerhalb < 0,2 s gibt es wegen Cooldown 1 s nicht.

### Hinweise fuer den PR-Text (shared)
- `src/shared/Remotes.luau`: neues RemoteEvent `MovementFxState` (Client -> Server, kosmetisch).
- `src/shared/Data/FlightConfig.luau`: neuer Abschnitt `Effects` (+ Typen, Assert), neue Attribut-Namen `FxBoosting`, `FxDashAt`.
- `src/shared/Data/CameraConfig.luau`: Assert fuer FOV-Werte.
- `src/server/init.server.luau`: eine Zeile (Movement-Service, direkt nach dem Remotes-Require).

### Pruefanleitung (Rojo laeuft, Dev-Place verbunden)
Vorbereitung: Studio Test > "Start Server" mit 2 Spielern. In jedem Client Output und Stats (Shift+F3 / Strg+Shift+F3 MicroProfiler) offen.
Zum Messen im Client A (Command Bar oder Debug): `workspace.CurrentCamera.FieldOfView` per Run-Skript/Watch ausgeben, z. B. in Client A
`task.spawn(function() while true do print(os.clock(), workspace.CurrentCamera.FieldOfView) task.wait() end end)` (nur zum Test).
1. **FOV:** In A fliegen, Schub (Standardtaste). Erwartung: FieldOfView steigt von 70 auf 80 (+-1) innerhalb 0,15-0,2 s, bleibt 80 waehrend des Schubs (0,6 s), faellt nach Ende binnen 0,2 s auf 70 (+-1). Kein Wert < 70 oder > 80.
2. **Schub-Serie:** 3x Schub direkt hintereinander: Verlauf stetig (Schritte je Frame <= ca. 1,2 bei 60 FPS), nie ausserhalb 70-80.
3. **Linien:** Schub im Flug und im Bodengang (laufen + Schub) sowie im Segelabstieg: Linien/Partikel hinter dem Charakter nur waehrend des Schubs, danach weg (Selbstansicht ggf. Kamera drehen).
4. **Haken:** Haken im Flug: weisser Trail, sichtbar insgesamt <= 0,3 s. Auch am Boden.
5. **2 Spieler:** In Client B Spieler A beobachten; A macht Schub und Haken. Erwartung: B sieht Linien waehrend A's Schub und den Trail beim Haken (Verzoegerung = Ping, ca. < 0,1 s lokal). Im Explorer von B: `Workspace.<A>.HumanoidRootPart` hat `FlightBoostFx`, `FlightDashFx`; Attribut `FxBoosting` am Character wechselt true/false, `FxDashAt` aendert sich pro Haken.
6. **Respawn/Verlassen:** A respawnen (Reset) und B beobachtet; Server-Explorer: neuer Character ohne alte Fx-Attribute; in B keine Warnings, alte Effekt-Instanzen weg. A verlassen: keine Fehler in B.
7. **Haengen:** Schub waehrend Reset ausloesen, Attribut `FxBoosting` bleibt nie > 2 s `true`.
8. **FPS:** In A 10 s normal fliegen, FPS (Stats-Overlay, Shift+F3) notieren; dann 10 s mit wiederholtem Schub (Haken/Schub-Wechsel). Erwartung: Abweichung <= 5 %. Wiederholen mit B als Beobachter von A.
9. **Console:** In Server und beiden Clients keine Errors/Warnings (aus Fx).
10. **Regeln unveraendert:** Schubenergie/Kosten, Haken-Cooldown und Tempo wie vor T-013 (Fx ist rein kosmetisch).

### Ergebnis pro Kriterium
Alle sieben Akzeptanzkriterien: **nicht im Playtest geprueft** (kein Studio-MCP laut Auftrag). Statisch: `rojo build` fehlerfrei, Asserts in
`FlightConfig`/`CameraConfig` decken Dash-Effektdauer <= 0,3 s und FOV-Spanne ab; FOV-Logik begrenzt rechnerisch auf [BaseFov, BoostFov] mit
Rate 10/0,15 s = 66,7 Grad/s (80 in 0,15 s).

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
