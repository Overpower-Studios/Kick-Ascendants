# T-033: Kristall-Modus reagiert auf Teleport und Absturz

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-033-kristalle-teleport-absturz
- **Abhängig von:** **T-012** (liefert `ServerTeleport.Teleported` und `FlightValidator.FellOut`), T-019, T-023;
  sinnvoll nach T-032 (gleiche Datei `CrystalField.luau`, sonst Merge-Konflikt)
- **GDD-Abschnitt:** docs/design/GDD.md#abgleich-flug--kristall-modus-2026-12-14 (F32, Kristall-Pickup bei hohem Tempo)

## Ziel
Wer vom Server versetzt wird (Absturz, Respawn-Platzierung, Cheat-Korrektur), sammelt auf der gedachten Linie
zwischen alter und neuer Position keine Kristalle ein. Wer mit Kristallen abstürzt, verliert sie wie beim Tod und
kann sich nicht mit seiner Beute zum Hort „heimfallen“ lassen (GDD F32, entschieden 2026-12-15).

## Umfang
**(b) Segment-Reset bei Teleport** (`src/server/Modes/CrystalMode/CrystalField.luau`)
- Auf `ServerTeleport.Teleported(player, fromPosition, toPosition)` (T-012) den Track des Spielers verwerfen
  (`tracks[player] = nil`), sodass die nächste Prüfung nur den aktuellen Punkt wertet. Gilt für alle Gründe, bei denen
  T-012 das Signal feuert (Teleport, Absturz-Rücksetzung, `Correction`, Spawn-Versetzung über `moveToSpawn`).
- Die Plausibilitätsgrenze aus T-032 bleibt als zweite Sicherung bestehen.
- Verbindung einmalig in `CrystalField.init()` herstellen (Guard wie bei den vorhandenen Verbindungen).

**(c) Drop beim Absturz** (`src/server/Modes/CrystalMode/CrystalDrops.luau`)
- Auf `FlightValidator.FellOut(player, position)` (T-012) die getragenen Kristalle fallen lassen wie beim Tod
  (gleicher Weg `dropCarried`: erst `CarriedCrystals = 0`, dann Drops; ausserhalb der Kampfphase keine Drops).
- **Achtung, echter Code:** `CrystalDrops.spawnDrops` schickt Kristalle bei `position.Y < ArenaConfig.MinHeight`
  („Abgrund“) direkt an Fundorte. Die `FellOut`-Position liegt per Definition unter `MinHeight`. Für den Absturz
  deshalb die Position **vorher** auf `TestArena.Bounds` klemmen (vorhandenes `clampToBounds`; `Bounds.Min.Y` = 50
  liegt über `MinHeight`), damit die Drops an der geklemmten letzten Position liegen und nicht nach Hause gehen
  (Entscheidung F32: „Drop an der letzten Position, geklemmt auf TestArena.Bounds“). Das bestehende Verhalten bei Tod
  und Spielerabgang bleibt unverändert.
- Der Spieler selbst wird weiter von T-012 ohne Tod zurückgesetzt; dieser Task setzt niemanden um.
- Signale so nutzen, wie T-012 sie bereitstellt (nur verbinden, `src/server/Movement/` nicht ändern).
  Require-Richtung nur Modes → Movement (kein Require aus Movement auf Modes, sonst Require-Kreis).

- **Nicht** Teil dieses Tasks: Änderungen an `FlightValidator`/`ServerTeleport`, Absturz = Tod (verworfen),
  Pickup-Grenze/Spawn/Einlager-Taste (T-032).

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalField.luau`
- `src/server/Modes/CrystalMode/CrystalDrops.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
Testarena, Phase `Running`, Kristall-Menge per Server-Command-Bar oder echt eingesammelt.
- [ ] Absturz mit Kristallen: mit 8 Kristallen bei x ≈ 300 (ausserhalb der Inseln) unter `MinHeight` absinken →
      innerhalb von 1 s `CarriedCrystals` = 0, Spieler lebt und steht auf dem eigenen Spawn; 8 Drops liegen
      gestreut (Radius ≤ 6) um den auf `TestArena.Bounds` geklemmten Punkt (x = 260, y = 50, z wie beim Absturz bzw.
      geklemmt), **nicht** an Fundorten; Feedback „Dropped“ erscheint.
- [ ] Heimweg-Exploit: Direkt nach dem Absturz-Reset steht der Spieler am Spawn, der Einlager-Prompt am eigenen Hort
      erscheint nicht (0 Kristalle), Hort-Bestand unverändert.
- [ ] Die Drops lassen sich von jedem Spieler einsammeln und kehren nach 15 s ohne Aufnahme an Fundorte zurück (wie T-023).
- [ ] Erhaltung: Feld + getragen + eingelagert = 50 vor und nach dem Absturz.
- [ ] Absturz ohne Kristalle: keine Drops, kein Feedback, kein Warn-Log.
- [ ] Absturz in `Countdown`/`Ended`: keine Drops (wie beim Tod ausserhalb der Runde).
- [ ] Tod durch `Health = 0` mit 5 Kristallen verhält sich unverändert wie in T-023 (Drops am Todesort).
- [ ] Teleport-Linie: Absturz an einer Stelle, deren gerade Linie zum eigenen Spawn durch eine Kristallreihe führt
      (vorher 0 Kristalle) → danach `CarriedCrystals` = 0 und die Reihe liegt vollständig im Feld.
- [ ] Gleiches für eine Cheat-Korrektur (`MovementCorrection` „Correction“, T-012): keine Kristalle entlang der
      Korrekturlinie eingesammelt.
- [ ] Respawn nach Tod (Platzierung über `moveToSpawn`/`ServerTeleport`): keine Kristalle entlang der Linie
      Todesort → Spawn eingesammelt.
- [ ] Normaler Durchflug direkt nach einem Teleport (≥ 0,2 s später) sammelt wieder wie gewohnt ein (Reihe aus 6 → +6).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
Keine neuen Werte. Genutzt: `CrystalMode.DropScatterRadius` (6), `CrystalMode.DropLifetime` (15),
`TestArena.Bounds`, `ArenaConfig.MinHeight`.
| Wert | Start | Quelle |
|---|---|---|

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
