# T-010: Hort-Abwehr beschiesst Gegner in der Nähe

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-010-hort-abwehr
- **Abhängig von:** T-004, T-007
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-7)

## Ziel
Gegner, die einem aktiven Hort zu nahe kommen, nehmen regelmässig hohen Schaden – wer allein
angreift, überlebt nur wenige Sekunden.

## Umfang
- `src/server/Modes/CrystalMode/VaultDefense.luau`: pro Hort (einer je Team) alle `VaultDefenseInterval` Sekunden
  jeden lebenden Gegner (anderes Team) innerhalb `VaultDefenseRange` mit `VaultDefenseDamage` treffen.
- Schaden ausschliesslich über `Humanoid:TakeDamage` (respektiert Spawnschutz-ForceField aus T-004).
- Die Abwehr feuert immer, auch wenn der Hort leer ist (kein Inaktiv-Zustand, GDD K-6/K-7).
- Sichtbares Platzhalter-Feedback: kurzer Strahl (Beam oder dünnes Part, 0,15 s) vom Hort zum Ziel.
- Schaden durch die Abwehr zählt als „Schaden“ für den Einlager-Abbruch (T-008) – betrifft aber nur Gegner,
  also kein Konflikt.
- **Nicht** Teil dieses Tasks: finale Effekte/Sounds, Zielpriorisierung, Line-of-Sight-Prüfung.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/VaultDefense.luau` (neu)
- `src/server/Modes/CrystalMode/init.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Spieler von Team B bleibt innerhalb von 25 Studs eines Horts von Team A → verliert 25 HP pro Sekunde und stirbt nach 4 Treffern (≈ 3–4 s).
- [ ] Bei 26+ Studs Abstand: kein Schaden.
- [ ] Spieler von Team A erhält am eigenen Hort nie Schaden.
- [ ] Zwei Gegner gleichzeitig in Reichweite werden beide getroffen.
- [ ] Frisch respawnter Spieler mit Spawnschutz nimmt keinen Schaden (Test: Spawn von Team B testweise in Reichweite des Horts von Team A legen).
- [ ] Ein leerer Hort (`Stored = 0`) schiesst genauso wie ein gefüllter.
- [ ] Pro Treffer ist ein Strahl vom Hort zum Ziel sichtbar.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| VaultDefenseRange | 25 Studs | Vorschlag (GDD K-7) |
| VaultDefenseDamage | 25 | Vorschlag (GDD K-7) |
| VaultDefenseInterval | 1.0 s | Vorschlag (GDD K-7) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
