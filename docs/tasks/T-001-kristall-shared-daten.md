# T-001: Shared-Grundlage Kristall-Modus (Daten + Remotes)

- **Status:** review
- **Owner:** Fabian (Bereich `src/shared/` ist gemeinsam – im PR-Text erwähnen, Patrick reviewt)
- **Branch:** feature/T-001-kristall-shared-daten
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
  Movement (T-006) und Server-Plausibilität dieselbe Formel nutzen.
- Reine Hilfsfunktion `CrystalMode.getVaultHealth(stored: number, pendingDamage: number): number`
  = `stored * VaultHealthPerCrystal - pendingDamage`, min. 0 (GDD K-6) – genutzt von T-007/T-011.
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
- [ ] `ReplicatedStorage.Remotes` mit 3 RemoteEvents – NICHT im Playtest geprüft. Hinweis: der Ordner entsteht erst, wenn ein Server-Script `Remotes` requiret; `init.server.luau` tut das noch nicht (Aufgabe für T-003).
- [ ] Gleiche Instanzen auf Client / 2 Spieler – NICHT geprüft (Code: Server nutzt `FindFirstChild` vor Anlegen, Client `WaitForChild`).
- [ ] `getSpeedMultiplier` 0/5/10/17/30 -> 1.0/0.85/0.7/0.5/0.5 – nur rechnerisch hergeleitet, nicht in Studio ausgeführt.
- [ ] `getVaultHealth` 180/130/0 – nur rechnerisch hergeleitet.
- [x] Kein Tragelimit, kein fixer Hort-HP-Pool, keine Inaktivitäts-/Regenerationswerte in den Daten (per Code-Durchsicht).
- [ ] `--!strict` ist in allen drei Modulen gesetzt (geprüft); Typfehler im Script-Analysis-Fenster NICHT geprüft.
- [ ] Console ohne Errors/Warnings – NICHT geprüft.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- `Remotes` muss früh von einem Server-Script requiret werden (Ordner entsteht beim ersten Require); in T-003 `init.server.luau` einplanen.
- Playtest-Kriterien von T-001 müssen nachgeholt werden (Studio-MCP war nicht verbunden).

## Review
<!-- reviewer -->
