# T-024: Hort-Abwehr beschiesst Gegner in der Nähe

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-024-hort-abwehr
- **Abhängig von:** T-018, T-021
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-7)

## Ziel
Gegner, die einem aktiven Hort zu nahe kommen, nehmen regelmässig hohen Schaden – wer allein
angreift, überlebt nur wenige Sekunden.

## Umfang
- `src/server/Modes/CrystalMode/VaultDefense.luau`: pro Hort (einer je Team) alle `VaultDefenseInterval` Sekunden
  jeden lebenden Gegner (anderes Team) innerhalb `VaultDefenseRange` mit `VaultDefenseDamage` treffen.
- Schaden ausschliesslich über `Humanoid:TakeDamage` (respektiert Spawnschutz-ForceField aus T-018).
- Die Abwehr feuert immer, auch wenn der Hort leer ist (kein Inaktiv-Zustand, GDD K-6/K-7).
- Sichtbares Platzhalter-Feedback: kurzer Strahl (Beam oder dünnes Part, 0,15 s) vom Hort zum Ziel.
- Schaden durch die Abwehr zählt als „Schaden“ für den Einlager-Abbruch (T-022) – betrifft aber nur Gegner,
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
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| VaultDefenseRange | 25 Studs | Vorschlag (GDD K-7) |
| VaultDefenseDamage | 25 | Vorschlag (GDD K-7) |
| VaultDefenseInterval | 1.0 s | Vorschlag (GDD K-7) |

---
## Umsetzung
**Geänderte Dateien:** `src/server/Modes/CrystalMode/VaultDefense.luau` (neu), `src/server/init.server.luau` (2 Zeilen: require + `VaultDefense.start()`). Balancing-Werte waren schon in `src/shared/Data/CrystalMode.luau`.

**Vorgehen:** Studio-Playtest (1 Spieler, Team Rot). Per Server-Skript (nur zum Messen) den Spieler verankert an Positionen relativ zu den Horten gesetzt. Beide Horte hatten `Stored = 0`.

**Ergebnis je Kriterium:**
- [x] 25 HP/s, Tod nach 4 Treffern: bei 24 Studs vom gegnerischen Hort HP 100 -> 75 -> 51 -> 27 -> 3 -> tot nach ca. 4 s (zwischen den Treffern +1 HP natuerliche Humanoid-Regeneration).
- [x] 26 Studs Abstand: nach 3,5 s HP 100, kein Schaden. (25-Studs-Grenzfall exakt nicht getestet.)
- [x] Eigener Hort: 5 Studs neben Vault_Rot als Team Rot, 3,5 s lang HP 100.
- [ ] Zwei Gegner gleichzeitig: NICHT getestet (nur ein Spieler verfuegbar; Code zielt nur auf Player, ein Dummy wuerde nicht erfasst). Logik ist eine Schleife ueber alle Spieler ohne Abbruch nach dem ersten Treffer.
- [x] Spawnschutz: ForceField am Charakter, 10 Studs vom Hort, 3,5 s: HP 100 (Schaden ueber `TakeDamage`). Test mit einem manuell erzeugten ForceField, nicht mit dem echten Respawn-Schutz aus T-018 (gleiche Klasse). Nach Entfernen: Schaden setzt wieder ein.
- [x] Leerer Hort: alle Tests mit `Stored = 0`, Abwehr feuerte.
- [x] Strahl: pro Treffer ein Part `VaultDefenseBeam` (0,4 x 0,4 x Laenge = Abstand), Mittelpunkt auf halber Strecke, 0,15 s via Debris. Per ChildAdded gezaehlt (6 Strahlen bei 6 Intervallen). Optisch nicht per Screenshot geprueft. Strahl erscheint auch, wenn ein ForceField den Schaden schluckt.
- [x] Console: keine Errors/Warnings von T-024. Vorhanden: 3x "ContentId rbxassetid://203785492 failed ... Asset type does not match" (Avatar-Laden, nicht aus unserem Code).

## Notizen für Planner
- `src/server/Modes/CrystalMode/init.luau` existiert auf diesem Branch nicht (kommt mit T-019, PR #9). VaultDefense wird daher direkt in `src/server/init.server.luau` gestartet (neben VaultService). Nach Merge von #9 in `CrystalMode/init.luau` verschieben (Merge-Konflikt in init.server.luau moeglich).
- Abwehr laeuft in jeder Match-Phase (auch Waiting/Ended). Falls sie nur in Running feuern soll, ist das eine Planer-Entscheidung.
- Ziele sind nur Spieler (`Players`). NPC/Dummy-Ziele wuerden nicht getroffen.

## Review
<!-- reviewer -->
