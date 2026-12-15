# T-015: Shared-Grundlage Kristall-Modus (Daten + Remotes)

- **Status:** freigegeben
- **Owner:** Fabian (Bereich `src/shared/` ist gemeinsam – im PR-Text erwähnen, Patrick reviewt)
- **Branch:** feature/T-015-kristall-shared-daten
- **Abhängig von:** –
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Alle Balancing-Werte des Kristall-Modus und der Match-Grundregeln liegen als Daten in `src/shared/Data/`,
und es gibt ein zentrales Remotes-Modul, über das alle späteren Tasks ihre Remotes beziehen.

## Umfang
- `src/shared/Data/Match.luau`: Teamgrösse, Matchdauer, Respawn-Zeit, Spawnschutz, Zeitdruck-Schwelle,
  Sudden-Death-Dauer, Countdown vor Matchstart.
- `src/shared/Data/CrystalMode.luau`: alle Kristall-/Hort-Werte aus der Tabelle unten.
- Reine Hilfsfunktion `CrystalMode.getSpeedMultiplier(carried: number): number`
  = `math.max(MinSpeedMultiplier, 1 - SlowdownPerCrystal * carried)` (kein Tragelimit, GDD K-5) – damit
  Movement (T-020) und Server-Plausibilität dieselbe Formel nutzen.
- Reine Hilfsfunktion `CrystalMode.getVaultHealth(stored: number, pendingDamage: number): number`
  = `stored * VaultHealthPerCrystal - pendingDamage`, min. 0 (GDD K-6) – genutzt von T-021/T-025.
- `src/shared/Remotes.luau`: legt beim ersten Require auf dem Server den Ordner `ReplicatedStorage.Remotes`
  an und erzeugt alle registrierten Remotes; auf dem Client wartet es auf den Ordner. Zugriff typisiert
  über Namen (z. B. `Remotes.MatchEnded`). Startliste:
  - `MatchEnded` (RemoteEvent, Server → Client): Ergebnis (Sieger-Team oder Unentschieden, Endscores)
  - `CrystalFeedback` (RemoteEvent, Server → Client): Ereignis-Art (`Pickup`, `Deposit`, `Dropped`, `Released`) + Menge + Position – nur für Effekte/Sounds
  - `VaultAlert` (RemoteEvent, Server → Team-Clients): ein eigener Hort nimmt Schaden
- Bestehendes `src/shared/Hello.luau` bleibt unangetastet.
- **Nicht** Teil dieses Tasks: jede Spiellogik; Remotes für Kampf (`KickHit` kommt mit dem Kick-Feature von Patrick und wird nur in dieselbe Liste eingetragen).

## Betroffene Dateien (geplant)
- `src/shared/Data/Match.luau` (neu)
- `src/shared/Data/CrystalMode.luau` (neu)
- `src/shared/Remotes.luau` (neu)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Im Playtest existiert `ReplicatedStorage.Remotes` mit genau den drei oben genannten RemoteEvents.
- [ ] Ein Client-Script, das `Remotes` requiret, erhält dieselben Instanzen (kein doppeltes Anlegen, auch bei 2 Spielern im lokalen Server-Test).
- [ ] In der Command Bar liefert `require(ReplicatedStorage.Shared.Data.CrystalMode).getSpeedMultiplier(x)` für x = 0, 5, 10, 17, 30 die Werte 1.0, 0.85, 0.7, 0.5, 0.5 (Untergrenze greift, kein Fehler bei grossen Mengen).
- [ ] `getVaultHealth(3, 0)` = 180, `getVaultHealth(3, 50)` = 130, `getVaultHealth(0, 0)` = 0.
- [ ] Die Daten enthalten **keinen** Wert für ein Tragelimit, keinen fixen Hort-HP-Pool und keine Werte für Hort-Inaktivität oder -Regeneration.
- [ ] Alle drei Module haben `--!strict` und erzeugen keine Typfehler im Script Analysis-Fenster.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau`:
| Wert | Start | Quelle |
|---|---|---|
| TeamSize | 4 | Recherche, belegt |
| MatchDuration | 180 s | Recherche, eine Quelle (GDD K-9) |
| PreMatchCountdown | 5 s | Vorschlag Planner |
| RespawnDelay | 5 s | Vorschlag (GDD K-8) |
| SpawnProtection | 2 s | Vorschlag (GDD K-8) |
| FinalCountdownWarning | 20 s | Vorschlag Recherche |
| SuddenDeathMax | 60 s | Vorschlag (GDD K-2) |

In `src/shared/Data/CrystalMode.luau`:
| Wert | Start | Quelle |
|---|---|---|
| CrystalsInCirculation | 50 | Recherche, eine Quelle (GDD K-4) |
| SlowdownPerCrystal | 0.03 | entschieden: kein Limit, linear (GDD K-5); Wert Vorschlag |
| MinSpeedMultiplier | 0.5 | entschieden: Untergrenze (GDD K-5); Wert Vorschlag |
| HeavyCarryThreshold | 10 | Vorschlag Planner (nur UI-Hervorhebung, kein Limit) |
| PickupRadius | 4 Studs | Vorschlag Planner |
| DepositHoldTime | 1.5 s | Vorschlag Recherche |
| DepositZoneRadius | 12 Studs | Vorschlag Planner |
| VaultsPerTeam | 1 | entschieden (GDD K-11) |
| VaultHealthPerCrystal | 60 | entschieden (GDD K-6): HP = Bestand × 60, je 60 Schaden 1 Kristall |
| VaultDefenseRange | 25 Studs | Vorschlag (GDD K-7) |
| VaultDefenseDamage | 25 | Vorschlag (GDD K-7) |
| VaultDefenseInterval | 1.0 s | Vorschlag (GDD K-7) |
| DropScatterRadius | 6 Studs | Vorschlag (GDD K-1) |
| DropLifetime | 15 s | Vorschlag (GDD K-1) |
| CountsCarriedAtEnd | false | Vorschlag (GDD K-3) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Geänderte Dateien (alle in `src/shared/` – gemeinsamer Bereich, im PR-Text erwähnen, Patrick reviewt):**
- `src/shared/Data/Match.luau` (neu)
- `src/shared/Data/CrystalMode.luau` (neu, inkl. `getSpeedMultiplier`, `getVaultHealth`)
- `src/shared/Remotes.luau` (neu; Server legt `ReplicatedStorage.Remotes` mit `MatchEnded`, `CrystalFeedback`, `VaultAlert` an, Client wartet; Tabelle ist gefroren und über `RemotesMap` typisiert)
- `Hello.luau` unverändert.

**Testvorgehen:** Studio-MCP stand in dieser Session NICHT zur Verfügung, daher kein Playtest und keine Command-Bar-Prüfung. Durchgeführt: `rojo build` (erfolgreich, Projekt baut). `selene` ist nicht installiert, kein Luau-Analyzer verfügbar. Formelwerte nur von Hand nachgerechnet.

**Ergebnis pro Kriterium:**
- [ ] `ReplicatedStorage.Remotes` mit 3 RemoteEvents – NICHT im Playtest geprüft. Hinweis: der Ordner entsteht erst, wenn ein Server-Script `Remotes` requiret; `init.server.luau` tut das noch nicht (Aufgabe für T-017).
- [ ] Gleiche Instanzen auf Client / 2 Spieler – NICHT geprüft (Code: Server nutzt `FindFirstChild` vor Anlegen, Client `WaitForChild`).
- [ ] `getSpeedMultiplier` 0/5/10/17/30 -> 1.0/0.85/0.7/0.5/0.5 – nur rechnerisch hergeleitet, nicht in Studio ausgeführt.
- [ ] `getVaultHealth` 180/130/0 – nur rechnerisch hergeleitet.
- [x] Kein Tragelimit, kein fixer Hort-HP-Pool, keine Inaktivitäts-/Regenerationswerte in den Daten (per Code-Durchsicht).
- [ ] `--!strict` ist in allen drei Modulen gesetzt (geprüft); Typfehler im Script-Analysis-Fenster NICHT geprüft.
- [ ] Console ohne Errors/Warnings – NICHT geprüft.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- `Remotes` muss früh von einem Server-Script requiret werden (Ordner entsteht beim ersten Require); in T-017 `init.server.luau` einplanen.
- Playtest-Kriterien von T-015 müssen nachgeholt werden (Studio-MCP war nicht verbunden).

## Review
<!-- reviewer -->

## Review (2026-12-14)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff main...HEAD` (Umsetzung = Commit 3a80803, drei neue Dateien in `src/shared/`), `rojo build`
(erfolgreich, `Remotes.luau`/`Data/*` landen unter `ReplicatedStorage.Shared`), Formeln per Node nachgerechnet
(IEEE-754 wie Luau). Studio-MCP war auch beim Review **nicht verfügbar** → kein Playtest, keine Command Bar,
kein Script-Analysis-Fenster. `selene`/`luau-lsp` nicht installiert (selene nicht in `rokit.toml`).

### Akzeptanzkriterien
- [ ] `ReplicatedStorage.Remotes` mit genau 3 RemoteEvents im Playtest – **nicht erfüllt (statisch belegt)**.
  Das Modul erzeugt die drei Events korrekt, aber kein Server-Script requiret `Remotes`
  (`src/server/init.server.luau` enthält nur `print`). Im Playtest existiert der Ordner daher nicht.
  Die Notiz „für T-017 einplanen“ steht nur in diesem Task; T-017 erwähnt `Remotes` weder im Umfang noch
  in den betroffenen Dateien – die Verschiebung ist also nicht abgesichert.
- [ ] Client erhält dieselben Instanzen, 2 Spieler – **nicht prüfbar** (kein Studio). Code-Logik plausibel:
  Server `FindFirstChild` vor Anlegen, Ordner wird erst nach Befüllen geparentet, Client `WaitForChild`.
  Hängt aber an Kriterium 1: ohne Server-Require yieldet der Client unendlich.
- [ ] `getSpeedMultiplier` 0/5/10/17/30 → 1/0.85/0.7/0.5/0.5 – **nicht in Studio geprüft, rechnerisch erfüllt**
  (Node: exakt 1, 0.85, 0.7, 0.5, 0.5; `1-0.03*5 == 0.85` und `1-0.03*10 == 0.7` sind auch bitgenau wahr).
- [ ] `getVaultHealth` 180/130/0 – **nicht in Studio geprüft, rechnerisch erfüllt**.
- [x] Kein Tragelimit, kein fixer Hort-HP-Pool, keine Inaktivitäts-/Regenerationswerte – **erfüllt** (Code-Durchsicht;
  `HeavyCarryThreshold` ist laut Kommentar und Task nur UI). Konsistent mit GDD K-5, K-6, K-11 (`VaultsPerTeam = 1`,
  `VaultHealthPerCrystal = 60`, linearer Slowdown 0.03 mit Untergrenze 0.5).
- [ ] `--!strict` + keine Typfehler – `--!strict` in allen drei Modulen **erfüllt**; Typfehlerfreiheit **nicht prüfbar**
  ohne Analyzer. Beim Lesen keine Typfehler erkennbar (Felder am noch unversiegelten Tabellen-Literal ergänzt,
  `Remotes` per `:: any :: RemotesMap` gecastet).
- [ ] Keine Errors/Warnings in der Console – **nicht prüfbar**.

Bilanz: 1 erfüllt, 1 nicht erfüllt, 5 ohne Playtest (davon 2 rechnerisch belegt).

### Regeln / Sicherheit / Scope / IP
- CLAUDE.md: `--!strict` ja, keine deprecated APIs, Services via `GetService`, keine Magic Numbers (alle Werte
  benannt in `Data/`), Remotes zentral in `src/shared/Remotes.luau`, PascalCase. Ownership: nur `src/shared/`
  (gemeinsam) – im PR-Text erwähnen. `Hello.luau` unverändert.
- Sicherheit: Alle drei Remotes sind Server → Client, es gibt keinen `OnServerEvent`-Handler. Ein Exploiter kann
  zwar `FireServer` darauf aufrufen, das bleibt aber ohne Wirkung. Spätere Tasks dürfen an diese Events keinen
  `OnServerEvent` hängen.
- Scope: Umsetzung bleibt im Umfang. Hinweis: Der Branch enthält auch den Plan-Commit c9a5908 (GDD, Recherche,
  T-015–T-030, Briefs). Das ist kein Umsetzungsmangel, im PR aber explizit nennen oder getrennt einreichen.
- IP: keine Original-Namen oder -Inhalte in `src/`.

### Mängel
**wichtig**
- `src/server/init.server.luau:1` (bzw. fehlender Aufruf) – Kriterium 1 ist im Playtest nicht erfüllbar, weil
  niemand `Remotes` auf dem Server requiret. Clients, die das Modul nutzen (ab T-019/T-028), würden unendlich in
  `WaitForChild` hängen. – Lösung: in T-015 eine Zeile `require(game:GetService("ReplicatedStorage").Shared.Remotes)`
  am Anfang von `init.server.luau` ergänzen (gehört zum Zweck dieses Tasks: „Remotes, über das alle späteren
  Tasks ihre Remotes beziehen“). Alternative nur, wenn der Planner T-017 ausdrücklich um diesen Punkt
  (Umfang + Akzeptanzkriterium) erweitert; dann muss Kriterium 1 hier umformuliert werden
  (Prüfung per Server-Command-Bar-`require`). Die reine Notiz in diesem Task reicht nicht.
- Playtest-Kriterien 1–4, 6, 7 – nicht verifiziert. – Lösung: sobald das Studio-MCP verbunden ist, Playtest mit
  2 Spielern (lokaler Server), Command-Bar-Aufrufe und Script Analysis nachholen und hier eintragen. Ohne das keine
  Freigabe.

**klein**
- `src/shared/Remotes.luau:13-23` – Remote-Namen stehen doppelt (`REMOTE_NAMES` und `RemotesMap`), Drift-Risiko,
  wenn z. B. `KickHit` nur an einer Stelle eingetragen wird. – Lösung: Kommentar „beide Listen pflegen“ direkt an
  beiden Stellen oder eine Laufzeitprüfung, dass jeder Typ-Schlüssel in `REMOTE_NAMES` vorkommt (mindestens Kommentar).
- `src/shared/Remotes.luau:26-29` – Existiert der Ordner bereits, aber unvollständig (z. B. in der Place-Datei
  gespeichert oder nach dem Hinzufügen eines neuen Remotes), legt der Server nichts nach. Zeile 50 `WaitForChild`
  hängt dann auf dem **Server** unendlich. – Lösung: auf dem Server pro Name `FindFirstChild` und fehlende Remotes
  einzeln anlegen.
- `src/shared/Remotes.luau:45,50` – Client-`WaitForChild` ohne Timeout. Bei Fehlkonfiguration gibt es nur die
  generische „Infinite yield“-Warnung. – Lösung: optional Timeout + `error` mit klarer Meldung („Server hat Remotes
  nicht initialisiert“); erledigt sich weitgehend mit dem wichtigen Mangel oben.
- `src/shared/Data/CrystalMode.luau:31-33` – `getSpeedMultiplier` liefert bei negativem `carried` Werte > 1. Bei
  Server-Zählern unkritisch. – Lösung: optional `math.max(0, carried)`; kein Muss.

## Umsetzung Runde 2 (Review-Fixes)
**Geändert:**
- `src/server/init.server.luau`: requiret jetzt `ReplicatedStorage.Shared.Remotes` (+ `--!strict`). Datei gehört keinem Owner-Bereich explizit; im PR-Text erwähnen.
- `src/shared/Remotes.luau`: Namen nur noch an einer Stelle (Typ `RemotesMap` + typgeprüftes Literal, der Strict-Check meldet Abweichungen); Server legt fehlende Remotes einzeln an, auch bei vorhandenem Ordner; Client `WaitForChild` mit benanntem Timeout `CLIENT_WAIT_TIMEOUT` und klarer Fehlermeldung.
- `src/shared/Data/CrystalMode.luau`: `getSpeedMultiplier` nutzt `math.max(0, carried)`.

**Test:** Studio-MCP weiterhin NICHT verfügbar. Nur `rojo build` (siehe Commit-Meldung/Rückgabe). Playtest-Kriterien 1–4, 6, 7 bleiben UNGEPRÜFT und müssen mit Studio nachgeholt werden. Kein Analyzer verfügbar; Typfehlerfreiheit nicht geprüft.

## Review Runde 2 (2026-12-14)
Urteil: ÄNDERUNGEN NÖTIG – am Code ist nichts zu ändern. Es fehlt nur der echte Playtest auf synchronisiertem Stand (Rojo-Sync in Studio veraltet, siehe unten).

Geprüft: `git diff origin/main...HEAD` (Code: `src/shared/Remotes.luau`, `src/shared/Data/CrystalMode.luau`,
`src/shared/Data/Match.luau`, `src/server/init.server.luau`), Studio-MCP (Place „Kick-Entwickler Fabian“, Edit + Playtest Server/Client).

**Sync-Befund (blockiert die formale Abnahme):** `rojo serve` (7.7.1, Port 34872) läuft und ist mit Studio verbunden,
der Stand in Studio ist aber **veraltet**. `ServerScriptService.Server` enthält bereits die neue Version (mit `require(...Remotes)`),
in `ReplicatedStorage.Shared` fehlen jedoch `Remotes`, `Data.CrystalMode` und `Data.Match` (nur `ArenaConfig`, `CameraConfig`,
`FlightConfig`, `InputConfig`). Auch die `sourcemap.json` des `rojo sourcemap --watch` enthält diese drei Module nicht. Vermutlich hat
der File-Watcher die beim Rebase (22:10) neu angelegten Dateien verpasst; `rojo serve` läuft seit 21:20. In Studio wurde nichts geändert.
Folge im Playtest: Console-Error `Remotes is not a valid member of Folder "ReplicatedStorage.Shared"` (Script `ServerScriptService.Server`, Zeile 5).

**Ersatzprüfung:** Der Quelltext von `Remotes.luau` und `CrystalMode.luau` wurde 1:1 per `execute_luau` im laufenden Playtest
(Server- bzw. Client-DataModel) ausgeführt. Nur das `return` wurde durch Ausgaben ersetzt; nichts gespeichert, mit Stop verworfen.

### Akzeptanzkriterien
- [ ] `ReplicatedStorage.Remotes` mit genau 3 RemoteEvents im Playtest – **Logik erfüllt (Ersatzprüfung), formal offen**.
  Server: Ordner mit genau `CrystalFeedback`, `MatchEnded` und `VaultAlert` (alle `RemoteEvent`). Ein zweites Laden legt nichts doppelt an
  (gleiche Instanzen). Bei einem unvollständigen Ordner (`VaultAlert` gelöscht) wird nur das fehlende Remote ergänzt (wieder 3). Tabelle ist gefroren.
  Über das echte Rojo-Modul war es nicht prüfbar, weil Studio veraltet ist.
- [ ] Client erhält dieselben Instanzen, kein doppeltes Anlegen – **auf Client erfüllt (Ersatzprüfung), 2-Spieler-Test nicht prüfbar**.
  Client: genau 1 `Remotes`-Ordner, alle 3 Remotes gefunden, der Client-Pfad legt nie etwas an. Timeout-Pfad: Fehlermeldung
  „Remotes: Ordner '…' fehlt - hat der Server das Remotes-Modul nicht geladen?“ wird korrekt geworfen. Einen lokalen Server mit 2 Spielern
  kann das MCP nicht starten.
- [x] `getSpeedMultiplier` 0/5/10/17/30 → 1 / 0.85 / 0.7 / 0.5 / 0.5 – **erfüllt (in Studio ausgeführt, Ersatzprüfung)**. `==0.85` und `==0.7`
  sind true. Zusätzlich: −3 → 1 (Clamp wirkt), 1e6 → 0.5.
- [x] `getVaultHealth(3,0)=180`, `(3,50)=130`, `(0,0)=0` – **erfüllt (in Studio ausgeführt)**. Zusätzlich `(1,100)=0`.
- [x] Kein Tragelimit, kein fixer Hort-HP-Pool, keine Inaktivitäts-/Regenerationswerte – **erfüllt** (Code-Durchsicht, unverändert seit Runde 1).
- [ ] `--!strict` + keine Typfehler – `--!strict` in allen drei Modulen und in `init.server.luau` **erfüllt**. Typfehlerfreiheit **nicht prüfbar**:
  Das MCP bietet keinen Zugriff auf Script Analysis. `luau-analyze`/`luau-lsp` sind nicht installiert, `selene` steht nicht in `rokit.toml`.
  Beim Lesen sind keine Typfehler erkennbar. Achtung: `init.server.luau:5` (`ReplicatedStorage.Shared.Remotes`) ist im Strict-Modus nur typfehlerfrei,
  wenn Studio bzw. die Sourcemap das Modul kennt. Das ist derzeit nicht der Fall (siehe Sync-Befund).
- [ ] Keine Errors/Warnings in der Console – **nicht erfüllt im aktuellen Studio-Stand**. Ursache ist der veraltete Sync, nicht der Code:
  `Remotes is not a valid member…`. Die Meldung `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type` (3×)
  stammt weder aus dem Repo noch aus Workspace/Lighting/ReplicatedStorage/StarterGui/StarterPlayer/SoundService. Wahrscheinlich ein Studio- oder
  Default-Asset, kein Mangel dieses Tasks; beim Nachtest trotzdem beobachten.

### Fixes aus Runde 1
- Server-Require fehlt → **behoben** (`init.server.luau:5`, Kommentar und `--!strict`).
- Namen doppelt → **behoben**: Namen stehen nur noch im Typ `RemotesMap` und im typisierten Literal. Abweichungen meldet der Typecheck.
- Unvollständiger Ordner → **behoben und in Studio verifiziert** (fehlendes Remote wird einzeln ergänzt).
- Client-Timeout → **behoben**: benannte Konstante `CLIENT_WAIT_TIMEOUT` und klare Fehlermeldung, verifiziert.
- Negatives `carried` → **behoben**, verifiziert.

### Regeln / Sicherheit / Scope / IP
- CLAUDE.md: `--!strict`, `GetService`, keine deprecated APIs, keine Magic Numbers (Timeout benannt), Remotes zentral, PascalCase – ok.
  `src/server/init.server.luau` liegt in keinem Owner-Bereich; die Änderung im PR-Text erwähnen (wie in Umsetzung Runde 2 vermerkt).
  `Hello.luau` wurde auf main gelöscht, das Kriterium ist gegenstandslos.
- Sicherheit: Alle drei Remotes laufen nur Server → Client, es gibt keinen `OnServerEvent`. `FireServer` eines Exploiters bleibt ohne Wirkung.
- Robustheit: keine Connections, keine Leaks. Der Client yieldet beim Require bis zu 10 s und wirft dann einen klaren Fehler.
- Scope: Der Code bleibt im Umfang. Plan- und Umnummerierungs-Commit stehen auf dem Branch, laut Auftrag im PR-Text genannt.
- IP: keine Original-Namen oder -Inhalte in `src/`.

### Mängel
**wichtig (blockiert Freigabe, keine Code-Änderung)**
- Studio-Sync – Studio hat `Remotes`, `Data.CrystalMode` und `Data.Match` nicht, deshalb schlägt der Playtest mit einem Console-Error fehl.
  Lösung: `rojo serve` und `rojo sourcemap --watch` neu starten und das Rojo-Plugin in Studio neu verbinden. Prüfen, dass die drei Module unter
  `ReplicatedStorage.Shared` erscheinen. Danach den Playtest wiederholen: Console ohne Errors, `ReplicatedStorage.Remotes` mit 3 Events,
  Command-Bar-`require` von `CrystalMode`, Script-Analysis-Fenster für die vier Dateien ohne Typfehler. Wenn das grün ist, kann ohne
  weitere Code-Runde freigegeben werden.

**klein (optional)**
- `src/shared/Remotes.luau:28` und `:44` – `existing :: Folder` / `existing :: RemoteEvent` casten ohne Klassenprüfung. Liegt eine gleichnamige
  Instanz anderer Klasse vor (z. B. ein `RemoteFunction` namens `MatchEnded`), stimmt der Typ nicht und der Fehler tritt erst spät auf.
  Lösung: `if existing and existing:IsA("RemoteEvent") then … elseif existing then error(...) end` (analog für den Ordner).
- 2-Spieler-Test (Kriterium 2) ist per MCP nicht machbar. Bei der menschlichen Abnahme einmal per Test → Clients & Servers → 2 Spieler prüfen.

## Review Runde 3 (2026-12-14)
Urteil: FREIGEGEBEN

Geprüft: `git diff main...HEAD` (Code seit Runde 2 unverändert: `src/shared/Remotes.luau`, `src/shared/Data/CrystalMode.luau`,
`src/shared/Data/Match.luau`, `src/server/init.server.luau`), Studio-MCP (Place „Kick-Entwickler Fabian“, Edit + Playtest Server/Client).
In Studio wurde nichts geändert. Der Playtest wurde danach gestoppt, im Edit-DataModel gibt es keinen `Remotes`-Ordner.

**Sync-Befund:** behoben. `ReplicatedStorage.Shared` enthält `Remotes`, `Data.CrystalMode`, `Data.Match` (neben ArenaConfig/CameraConfig/
FlightConfig/InputConfig). Die Quelltexte in Studio entsprechen den Dateien in `src/` exakt: gleicher Inhalt, und jede Studio-Länge ist die
Dateigrösse minus CRLF (Remotes 2088 = 2150−62, CrystalMode 1252 = 1292−40, Match 335 = 350−15, Server 247 = 254−7).

### Akzeptanzkriterien
- [x] `ReplicatedStorage.Remotes` mit genau 3 RemoteEvents – **erfüllt (Playtest, echtes Rojo-Modul)**. Server: genau 1 Ordner mit
  `MatchEnded`, `CrystalFeedback`, `VaultAlert`, alle `RemoteEvent`. Ein erneutes `require` liefert dieselben Instanzen, danach weiterhin 3 Kinder,
  die Tabelle ist gefroren.
- [x] Client erhält dieselben Instanzen – **erfüllt für 1 Client (Playtest)**. Client: genau 1 `Remotes`-Ordner, `require` liefert dieselben
  Instanzen wie der replizierte Ordner, danach weiterhin 3 Kinder. **Offen für die menschliche Abnahme:** den 2-Spieler-Test (Test → Clients & Servers → 2 Spieler)
  kann das MCP nicht ausführen. Blockiert nicht, die Logik ist serverseitig idempotent.
- [x] `getSpeedMultiplier` 0/5/10/17/30 → 1 / 0.85 / 0.7 / 0.5 / 0.5 – **erfüllt** (Server-`require` des echten Moduls; `==0.85` und `==0.7` sind true;
  auf dem Client ergibt 17 ebenfalls 0.5).
- [x] `getVaultHealth(3,0)=180`, `(3,50)=130`, `(0,0)=0` – **erfüllt** (Server; auf dem Client ergibt `(3,50)` ebenfalls 130).
- [x] Kein Tragelimit, kein fixer Hort-HP-Pool, keine Inaktivitäts-/Regenerationswerte – **erfüllt** (unverändert).
- [~] `--!strict` + keine Typfehler – `--!strict` in allen Modulen **erfüllt**. Das Script-Analysis-Fenster ist per MCP **nicht prüfbar**. Lokal gibt es
  weder `luau-lsp` noch `luau-analyze`, und `selene` steht nicht im Projekt-Manifest. Beim Lesen sind keine Typfehler erkennbar. Die Voraussetzung aus Runde 2
  (Studio kennt `ReplicatedStorage.Shared.Remotes` für `init.server.luau:5`) ist jetzt erfüllt. **Bei der menschlichen Abnahme einmal das Script-Analysis-Fenster öffnen.**
- [x] Keine Errors/Warnings in der Console – **erfüllt für unseren Code**. Die Console zeigt nur `Hello world, from server!`, `Hello world, from client!` und
  3× `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type`.
  Einordnung der Asset-Meldung: Sie stammt **nicht aus unserem Code oder Place**. Die ID kommt im Repo nicht vor (nur in dieser Task-Datei). Ein Scan aller
  Instanzen im Server- und Client-DataModel ergab 0 Treffer, geprüft wurden gängige Content-Properties (Image, Texture, MeshId, SoundId, AnimationId, Skybox …) und Script-`Source`.
  Die Module dieses Tasks laden keine Assets. Wahrscheinlich kommt die Meldung aus Studio, CoreScripts oder dem Standard-Charakter. Kein Mangel dieses Tasks.

### Regeln / Sicherheit / Robustheit / Scope / IP
- Unverändert gegenüber Runde 2 und in Ordnung: `--!strict`, `GetService`, keine deprecated APIs, keine Magic Numbers, Remotes zentral, PascalCase.
- Sicherheit: Alle drei Remotes laufen nur Server → Client, es gibt keinen `OnServerEvent`. Keine Angriffsfläche.
- Robustheit: keine Connections, keine Leaks. Der Client-Timeout gibt eine klare Fehlermeldung.
- Scope und IP: in Ordnung. Im PR-Text nennen: Änderungen in `src/shared/` (gemeinsam), `src/server/init.server.luau` (ohne Owner-Bereich),
  die mitgeführten Plan- und Umnummerierungs-Commits und das auf main bereits gelöschte `Hello.luau`.

### Mängel
**kritisch / wichtig:** keine.

**klein (optional, aus Runde 2 übernommen)**
- `src/shared/Remotes.luau:28` und `:44` – `existing :: Folder` / `existing :: RemoteEvent` casten ohne `IsA`-Prüfung. Liegt eine gleichnamige
  Instanz anderer Klasse vor, tritt der Fehler erst spät auf. Lösung: `IsA` prüfen und sonst `error(...)`.

**Offen für die menschliche Abnahme (blockiert nicht):** 2-Spieler-Test (Kriterium 2), Script-Analysis-Fenster (Kriterium 6).
