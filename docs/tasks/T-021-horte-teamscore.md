# T-021: Hort (Team-Lager) und Teamscore

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-021-horte-teamscore
- **Abhängig von:** T-015, T-016, T-017
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Jedes Team hat genau einen Hort mit Kristallbestand; seine Lebenspunkte ergeben sich aus dem Bestand
(Kristalle × 60). Der Teamscore ist der Bestand des Team-Horts und für alle Clients sichtbar.

## Umfang
- `src/server/Modes/CrystalMode/VaultService.luau`: findet die Horte mit Tag `Vault` (aus T-016, einer pro Team)
  und verwaltet pro Hort: `Team`, `Stored` (Anzahl), `PendingDamage` (angefangener Schaden < 60, intern
  oder als Attribut), `Health` (abgeleitet über `CrystalMode.getVaultHealth`, nie separat gespeichert).
  - `Stored` und `Health` als Attribute am Hort-Objekt (repliziert).
  - Einlagern von n Kristallen erhöht `Health` damit automatisch um n × 60 (GDD K-6).
  - Wird `Stored` auf 0 gesenkt, wird `PendingDamage` auf 0 gesetzt (leerer Hort = 0 HP).
  - Teamscore als Attribut am jeweiligen `Team`-Objekt: `CrystalScore` = `Stored` des Team-Horts
    (GDD K-3: nur Eingelagertes zählt).
  - Server-API: `VaultService.addCrystals(vault, n)`, `VaultService.removeCrystals(vault, n): number`,
    `VaultService.getTeamScore(team)`, `VaultService.getVaultForTeam(team)`, Signal `ScoreChanged`.
  - Reset bei neuem Match-Zyklus (Stored = 0, PendingDamage = 0).
- Es gibt **keinen** fixen HP-Pool, keinen Inaktiv-Zustand und keine Regeneration (GDD K-6, entschieden).
- **Nicht** Teil dieses Tasks: Einlagern (T-022), Abwehr (T-024), Schaden (T-025), Anzeige (T-028).

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/VaultService.luau` (neu)
- `src/server/Modes/CrystalMode/init.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Bei Matchstart hat jeder der 2 Horte die Attribute `Team`, `Stored = 0`, `Health = 0`.
- [ ] `VaultService.addCrystals(hortA, 7)` (Server Command Bar) → Hort A `Stored = 7`, `Health = 420`; Team-A-Objekt zeigt `CrystalScore = 7`, Team B bleibt 0.
- [ ] `removeCrystals(hortA, 10)` entfernt nur 7 (Bestand kann nicht negativ werden), Rückgabewert 7, `Health = 0`, Score = 0.
- [ ] `getVaultForTeam` liefert für jedes Team genau den Hort an seinem Spawn.
- [ ] Die Attribute sind im Client-Explorer sichtbar und aktualisieren sich innerhalb von 0,5 s.
- [ ] Neuer Match-Zyklus setzt Horte und Scores zurück.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| VaultsPerTeam | 1 | entschieden (GDD K-11) |
| VaultHealthPerCrystal | 60 | entschieden (GDD K-6) |

---
## Umsetzung
**Geänderte Dateien**
- `src/server/Modes/CrystalMode/VaultService.luau` (neu): Horte (Tag `Vault`) mit Attributen `Team`, `Stored`, `PendingDamage`, `Health` (nur abgeleitet über `CrystalMode.getVaultHealth`); Teamscore als Attribut `CrystalScore` am Team-Objekt; API `addCrystals`, `removeCrystals`, `getTeamScore`, `getVaultForTeam`, Signal `ScoreChanged`; Reset bei Phase `Countdown` (neuer Zyklus); `start()`/`stop()`.
- `src/server/init.server.luau`: 2 Zeilen (require + `VaultService.start()`).
- Abweichung vom Plan: `Modes/CrystalMode/init.luau` wurde NICHT angelegt (existiert erst mit T-019/PR #9; Add/Add-Konflikt vermeiden). VaultService wird direkt aus `init.server.luau` gestartet. Nach Merge von T-019 kann `VaultService.start()` optional in `CrystalMode.start()` wandern. Erwartbarer, trivialer Merge-Konflikt in `init.server.luau` (angrenzende Zeilen).
- `src/shared/Data/CrystalMode.luau`: unverändert (VaultsPerTeam/VaultHealthPerCrystal/getVaultHealth bereits vorhanden).

**Test:** Rojo-Server gestartet, Studio-Plugin verbunden, Playtest (Server-/Client-DataModel via execute_luau). Hinweis: execute_luau lädt eine eigene Modulkopie (`require` + `start()`), die auf denselben Horten/Teams arbeitet; der Initialzustand stammt aber von der echten Instanz aus `init.server.luau`.
- [x] Matchstart: Vault_Rot/Vault_Blau haben `Team`, `Stored=0`, `Health=0`, Scores 0.
- [x] `addCrystals(hortRot,7)` → Stored 7, Health 420, Rot `CrystalScore=7`, Blau 0.
- [x] `removeCrystals(hortRot,10)` → Rückgabe 7, Stored 0, Health 0, Score 0.
- [x] `getVaultForTeam`: Rot→Vault_Rot, Blau→Vault_Blau; Spawn-Marker tragen dieselben Team-Attribute (ArenaBuilder baut Hort und Spawn pro Team-Hälfte). Räumliche Nähe nicht gemessen.
- [~] Client-Sicht: Stored/Health/CrystalScore im Client-DataModel korrekt (3/180, 2/120, Scores 3/2). Die 0,5-s-Frist wurde nicht gemessen (zwei getrennte MCP-Aufrufe, Sekunden Abstand); Attribut-Replikation ist normalerweise deutlich schneller. Optisch im Client-Explorer nicht geprüft.
- [x] Neuer Zyklus: Nach Einlagern (Rot 3, Blau 2) und Ablauf von Running/Ended stand der nächste Zyklus in Running mit Stored 0/Health 0/Score 0 beider Teams.
- [x] Console: keine Errors/Warnings durch den Task; 3x vorhandene Meldung "ContentId rbxassetid://203785492 ... Asset type does not match" (Roblox-Standard-Asset, nicht aus unserem Code).
- Nicht getestet: PendingDamage-Pfad (kein Schaden-API in T-021; T-025), Hort mit `ScoreChanged`-Listener.

## Notizen für Planner
- `CrystalMode/init.luau` (T-019) soll nach dessen Merge `VaultService.start()` übernehmen; `PendingDamage` wird erst von T-025 beschrieben (Setter fehlt bewusst).

## Review
<!-- reviewer -->
## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff main...HEAD` (b47bccf), alle 3 Dateien; eigener Playtest in Studio (Rojo-Sync verifiziert: VaultService im Edit-DataModel vorhanden, `VaultService.start()` in `init.server.luau`).

### Akzeptanzkriterien
- [x] **Matchstart-Attribute:** erfüllt. Server: `Vault_Rot`/`Vault_Blau` mit `Team` = Rot/Blau, `Stored = 0`, `Health = 0`, `PendingDamage = 0`; `CrystalScore` = 0 bei beiden Teams.
- [x] **addCrystals(hortA, 7):** erfüllt. `Stored = 7`, `Health = 420`, Rot `CrystalScore = 7`, Blau 0; `getTeamScore` 7/0.
- [x] **removeCrystals(hortA, 10):** erfüllt. Rückgabe 7, `Stored = 0`, `Health = 0`, `PendingDamage = 0`, Score 0. Zusätzlich geprüft: Bestand 2 mit `PendingDamage = 30` → nach dem Leeren `PendingDamage = 0`, `Health = 0`; `addCrystals(-3)` und `addCrystals(0.5)` ändern nichts.
- [x] **getVaultForTeam:** erfüllt. Rot → `Vault_Rot` (-168,100,24), Spawn Rot (-150,100,0), Abstand ca. 30 Studs; Blau gespiegelt. Der gegnerische Spawn ist ca. 320 Studs entfernt, die Zuordnung ist also auch räumlich richtig.
- [x] **Client-Sicht innerhalb von 0,5 s:** erfüllt, **gemessen**. Client-Listener (`GetAttributeChangedSignal`) mit `workspace:GetServerTimeNow()` gegen den Server-Zeitstempel beim Aufruf: add 68.6950 → Client 68.7280 (33 ms), remove 69.7115 → Client 69.7441 (33 ms), jeweils für `Stored`, `Health` und `CrystalScore`. Einschränkung: Play Solo, kein echter Netzwerk-Ping. Bei 33 ms bleibt aber reichlich Luft.
- [x] **Reset bei neuem Zyklus:** erfüllt, und zwar mit der **echten** Instanz aus `init.server.luau` (die Testkopie wurde vorher per `stop()` abgemeldet). Rot 3 / Blau 2 eingelagert: In `Ended` bleibt das so stehen (gut für einen späteren Endbildschirm), in `Countdown` werden beide Horte auf `Stored`/`Health`/Score = 0 gesetzt, in `Running` bleiben sie bei 0.
- [x] **Console:** erfüllt. Nur die bekannte Meldung `ContentId rbxassetid://203785492 ... Asset type does not match` (3x). Sie stammt nicht aus unserem Code.

### Regeln (CLAUDE.md)
- Ownership: Die Änderungen liegen nur in `src/server/Modes/` (Fabian) und `src/server/init.server.luau` (Einstieg, 2 Zeilen). Ok.
- `--!strict`, Services über `GetService`, keine deprecated APIs, kein `wait`/`spawn`, Connections werden in `stop()` getrennt. Ok.
- Magic Numbers: 60 HP/Kristall nur über `CrystalMode.getVaultHealth`, Attribut- und Tag-Namen als Konstanten. Ok.
- Remotes/Sicherheit: Es gibt keine neuen Remotes, alle Werte setzt nur der Server. Client-seitige Attributänderungen werden nicht repliziert. Einen Angriffsweg für Exploiter gibt es nicht.
- Scope: Es wurde nur die geforderte API gebaut, nichts darüber hinaus (`stop()` ist Teil des üblichen Start/Stop-Musters). IP: keine Original-Namen oder -Inhalte.

### Abweichung `CrystalMode/init.luau` / Merge mit T-019 (PR #9)
- Bewertung: **vertretbar.** Eine eigene `init.luau` hätte einen Add/Add-Konflikt mit PR #9 erzeugt. Der Start direkt aus `init.server.luau` ist dagegen eine reine Reihenfolgefrage, und `VaultService.start()` läuft korrekt nach `ArenaBuilder.build()` und `MatchService.start()`.
- Merge-Konflikt per `git merge-tree` gegen `origin/feature/T-019-kristalle-sammeln` geprüft. Konflikt gibt es **nur** in `src/server/init.server.luau`, an den angrenzenden require/start-Zeilen. Lösung: beide Zeilen behalten (`require(script.Modes.CrystalMode)` + `CrystalMode.start()` **und** VaultService). Alternativ wandert `VaultService.start()` in `CrystalMode.start()`. Dann **nicht** zusätzlich in `init.server.luau` lassen; doppelt wäre durch das `started`-Flag zwar harmlos, aber unübersichtlich.
- Pfade bleiben nach dem Merge gültig: Mit `init.luau` wird `CrystalMode` zum ModuleScript, und `VaultService` ist dann dessen Kind. `script.Parent.Parent.Parent.Match.MatchService` (VaultService → CrystalMode → Modes → Server) und `script.Modes.CrystalMode.VaultService` funktionieren damit weiter.

### Mängel (nach Schwere: kritisch / wichtig / klein)
Kritisch: keine. Wichtig: keine.
- klein – `src/server/Modes/CrystalMode/VaultService.luau:110` – `addCrystals` fängt NaN/inf nicht ab: `math.floor(NaN)` ergibt NaN, `NaN <= 0` ist false, dadurch würde `Stored = NaN`. Heute gibt es keinen Client-Pfad dorthin. Für T-022 trotzdem eine Absicherung ergänzen: `if amount ~= amount or amount == math.huge or amount <= 0 then return end` (dasselbe für `removeCrystals:120`).
- klein – `VaultService.luau:69-84` – Es gibt keinen `GetInstanceRemovedSignal`. Wird die Arena neu gebaut (`ArenaBuilder.build()` zerstört den alten Ordner), bleibt der alte Hort in `vaults` stehen. Der neue Hort wird dann mit der Warnung "mehrere Horte" abgelehnt. Heute wird nur einmal gebaut. Falls Arenen später gewechselt werden: Eintrag bei Removed löschen oder ersetzen, wenn der alte Hort nicht mehr `IsDescendantOf(workspace)` ist.
- klein – `VaultService.luau:109/118` – `addCrystals`/`removeCrystals` akzeptieren jeden Part mit `Team`-Attribut (bzw. jeden Part überhaupt), auch nicht registrierte. Optional prüfen: `vaults[team] == vault`.
- Hinweis (kein Mangel): `ScoreChanged` ist ein BindableEvent und läuft deshalb mit Deferred Signal Behavior. Listener (T-025/T-028) bekommen das Ereignis erst am nächsten Resumption-Punkt und nicht synchron im `addCrystals`-Aufruf. Beim Playtest sichtbar: Zwei Änderungen im selben Frame wurden erst nach dem Ende des Aufrufs zugestellt.
