# T-031: Lebensregeneration spielweit abschalten

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-031-lebensregeneration-aus
- **Abhängig von:** keine (baut auf `main`)
- **GDD-Abschnitt:** docs/design/GDD.md#kampf

## Ziel
Spieler-HP regenerieren sich nicht mehr von selbst. Erlittener Schaden bleibt bis zum Tod bzw. Respawn
bestehen, damit Schadenswerte (Hort-Abwehr, später Kicks) genau so viele Treffer brauchen wie geplant.

## Hintergrund
Im Review von T-024 (siehe Review-Abschnitt in `docs/tasks/T-024-hort-abwehr.md`) zeigte sich: Das
Roblox-Standardskript `Health` im Charakter heilt +1 % MaxHealth pro Sekunde. Dadurch braucht die
Hort-Abwehr 5 statt der geplanten 4 Treffer. Entscheidung Fabian (2026-12-15): Regeneration
spielweit aus, als eigener kleiner Task.

## Umfang
- Ein **leeres Script mit dem Namen `Health`** in `StarterPlayer.StarterCharacterScripts`. Roblox
  ersetzt damit das Standardskript gleichen Namens im Charakter, es findet keine Regeneration mehr statt.
- Das Script über **Rojo** ausliefern (CLAUDE.md, Regel 1: nichts in Studio anlegen). Vorschlag:
  - neue Datei `src/character/Health.server.luau`, Inhalt nur ein Kommentar
    (z. B. `-- Ersetzt das Roblox-Standardskript "Health": keine Lebensregeneration. Siehe T-031.`),
    damit Rojo ein `Script` namens `Health` erzeugt;
  - in `default.project.json` unter `StarterPlayer` einen Knoten `StarterCharacterScripts` ergänzen,
    der **direkt** die Datei als Kind `Health` einbindet, also
    `"StarterCharacterScripts": { "Health": { "$path": "src/character/Health.server.luau" } }`.
    Nicht den ganzen Ordner per `$path` auf `StarterCharacterScripts` legen, sonst wird der Ordner selbst
    zum Container und `Health` landet eventuell eine Ebene zu tief (dann greift die Ersetzung nicht).
  - Prüfen, ob Rojo die Klasse `StarterCharacterScripts` aus dem Namen ableitet (wie bei
    `StarterPlayerScripts`). Falls nicht, `"$className": "StarterCharacterScripts"` ergänzen.
- Der Ordner `src/character/` ist künftig der Ort für Skripte, die jeder Charakter bei jedem Spawn
  bekommt. Ownership: noch nicht in CLAUDE.md geregelt, im PR-Text erwähnen (Vorschlag: gemeinsam,
  wie `src/shared/`).
- **Nicht** Teil dieses Tasks: eigene Heilmechaniken (Heil-Fähigkeiten, Heilung im Spawn), Änderung von
  MaxHealth, Änderungen an `VaultDefense.luau` oder anderem Spielcode, Anpassung von CLAUDE.md
  (macht ein Mensch).

## Hinweise für den PR
- **Betrifft auch Combat (Patrick):** Ohne Regeneration ändert sich, wie viele Kicks ein Spieler aushält.
  Im PR-Text ausdrücklich erwähnen und Patrick als Reviewer.
- `default.project.json` ist gemeinsame Infrastruktur: Änderung im PR-Text nennen.
- Nach Merge T-024 erneut gegen Kriterium 1 prüfen (Tod nach 4 Treffern).

## Betroffene Dateien (geplant)
- `src/character/Health.server.luau` (neu)
- `default.project.json`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Im Playtest existiert unter `StarterPlayer.StarterCharacterScripts` genau ein `Script` namens `Health`,
      und im Charakter des Spielers (`workspace.<Spieler>.Health`) ist es dieses leere Script (Quelltext nur Kommentar).
- [ ] Spieler mit 100 HP nimmt per Testbefehl 30 Schaden (`Humanoid:TakeDamage(30)`) → HP bleibt **10 s lang
      konstant bei 70** (Abweichung 0).
- [ ] Nach Tod und Respawn hat der Spieler wieder volle 100 HP; nach erneut 30 Schaden bleibt die HP wieder
      10 s konstant bei 70 (Ersetzung greift auch nach Respawn).
- [ ] Gegenprobe Hort-Abwehr (T-024, falls auf dem Teststand vorhanden): Gegner bleibt in Reichweite eines
      gegnerischen Horts → HP 100 → 75 → 50 → 25 → 0, **Tod nach genau 4 Treffern**.
- [ ] Rojo-Sync läuft ohne Fehler; nach Neustart des Rojo-Servers ist `Health` weiterhin an der richtigen Stelle.
- [ ] Keine Errors/Warnings in der Console (bekannte Avatar-Warnung „ContentId … Asset type does not match“
      ausgenommen).

## Balancing-Startwerte
Keine neuen Werte. Regeneration = 0 ist eine Designentscheidung (GDD, Abschnitt Kampf), kein Tuning-Wert.
Falls später Regeneration als Tuning gewünscht ist, kommt sie als eigener Wert in `src/shared/Data/` und als
eigenes Skript – nicht über das Roblox-Standardskript.

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
