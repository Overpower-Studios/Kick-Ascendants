# T-012: Kick-Treffer verursachen Hort-Schaden

- **Status:** geplant (blockiert, bis das Kick-Kampf-Feature geplant und umgesetzt ist)
- **Owner:** Patrick
- **Branch:** feature/T-012-kick-trifft-hort
- **Abhängig von:** T-011, Kick-Kampf-Feature (noch kein Task – `/feature kick-kampf`)
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Spieler können einen gegnerischen Hort mit ihren Kicks angreifen; jeder gültige Treffer reduziert
dessen HP über die Server-API aus T-011.

## Umfang
- Client-Treffererkennung erkennt Horte (Tag `Vault`) als gültiges Ziel.
- Server-Validierung im bestehenden `KickHit`-Pfad (Distanz, Cooldown, Winkel mit Ping-Toleranz) gilt
  auch für Horte; danach `VaultService.applyDamage(vault, kickDamage, player)`.
- Kein Knockback auf den Hort.
- Schadenswert pro Kick kommt aus den Kick-Daten in `src/shared/Data/`; ggf. eigener Multiplikator
  `VaultDamageMultiplier` in `CrystalMode.luau`.
- **Nicht** Teil dieses Tasks: Hort-Logik selbst (T-011), Effekte.

## Betroffene Dateien (geplant)
- `src/client/Combat/…` (Treffererkennung, je nach Kick-Feature)
- `src/server/Combat/…` (Validierung)
- `src/shared/Data/CrystalMode.luau` (`VaultDamageMultiplier`)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Kick auf gegnerischen Hort in Reichweite → `Health` sinkt um Kick-Schaden × `VaultDamageMultiplier`; je volle 60 fällt ein Kristall heraus.
- [ ] Kick auf eigenen Hort → keine Änderung.
- [ ] Kick auf leeren gegnerischen Hort → keine Änderung, kein Fehler.
- [ ] Kick ausserhalb der Kick-Reichweite (+ Ping-Toleranz) wird vom Server verworfen (Test mit künstlich gefeuertem Remote aus grösserer Distanz).
- [ ] Kick-Cooldown gilt auch für Hort-Treffer.
- [ ] Messung für Balancing: Wie lange brauchen 2 Spieler, um einem Hort mit 10 Kristallen (600 HP) 5 Kristalle abzunehmen? Ergebnis im Abschnitt „Umsetzung“ notieren; liegt es über 15 s, Balancing-Notiz an Planner (Ziel laut GDD: Teamangriff als realistische Aufholchance).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau`:
| Wert | Start | Quelle |
|---|---|---|
| VaultDamageMultiplier | 1.0 | Vorschlag Planner (nach Kick-Feature justieren) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
