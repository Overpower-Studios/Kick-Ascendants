# T-007: Hort (Team-Lager) und Teamscore

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-007-horte-teamscore
- **Abhängig von:** T-001, T-002, T-003
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Jedes Team hat genau einen Hort mit Kristallbestand; seine Lebenspunkte ergeben sich aus dem Bestand
(Kristalle × 60). Der Teamscore ist der Bestand des Team-Horts und für alle Clients sichtbar.

## Umfang
- `src/server/Modes/CrystalMode/VaultService.luau`: findet die Horte mit Tag `Vault` (aus T-002, einer pro Team)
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
- **Nicht** Teil dieses Tasks: Einlagern (T-008), Abwehr (T-010), Schaden (T-011), Anzeige (T-014).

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
In `src/shared/Data/CrystalMode.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| VaultsPerTeam | 1 | entschieden (GDD K-11) |
| VaultHealthPerCrystal | 60 | entschieden (GDD K-6) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
