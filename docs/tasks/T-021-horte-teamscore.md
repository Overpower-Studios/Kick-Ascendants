# T-021: Hort (Team-Lager) und Teamscore

- **Status:** review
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
