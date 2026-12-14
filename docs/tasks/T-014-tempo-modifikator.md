# T-014: Tempo-Modifikator (Server setzt, Client wendet an)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-014-tempo-modifikator
- **Abhängig von:** T-012
- **GDD-Abschnitt:** docs/design/GDD.md#tempo-modifikatoren

## Ziel
Spielmodi (Fabian) können das Flugtempo eines Spielers serverseitig senken, z. B. beim Tragen von Kristallen.
Der Client fliegt entsprechend langsamer, und die Server-Prüfung passt ihre Grenze an.

## Umfang
- Server-API in `src/server/Movement/SpeedModifiers.luau`: `SetModifier(player, sourceId: string, multiplier: number)`
  und `ClearModifier(player, sourceId)`. Mehrere Quellen werden multipliziert; Ergebnis auf
  `SpeedModifier.MinMultiplier`..1 geklemmt und als Player-Attribut `FlightConfig.Attributes.FlightSpeedMultiplier`
  gesetzt (repliziert an alle).
- Client: `FlightController` multipliziert Grund-, Steig-, Schub- und Haken-Tempo mit dem Attribut.
- `FlightValidator` (T-012) multipliziert sein erlaubtes Tempo mit dem Multiplikator. Wird der Multiplikator
  **gesenkt**, gilt für `Validation.CheckInterval × 2` noch der alte, höhere Wert (Ping-Toleranz: der Client
  hat die Änderung evtl. noch nicht erhalten). Eine **Erhöhung** gilt sofort.
- Debug-Overlay zeigt den Multiplikator.
- Kurze Nutzungsdoku als Kommentar am Modulkopf (für Fabians Modus-Tasks).
- **Nicht** Teil dieses Tasks: konkrete Abzüge pro Modus (kommen mit dem Kristall-Modus-Feature), Erhöhungen über 1.

## Betroffene Dateien (geplant)
- `src/server/Movement/SpeedModifiers.luau` (neu)
- `src/server/Movement/FlightValidator.luau`
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/FlightDebugOverlay.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Server-Command-Bar: `SetModifier(player, "test", 0.5)` → Overlay zeigt 0,5; Grundtempo 30 ±2, Schub 55 ±3 Studs/s.
- [ ] Zwei Quellen 0,5 und 0,8 → Multiplikator 0,4.
- [ ] Quelle mit 0,1 → Multiplikator wird auf 0,3 geklemmt.
- [ ] `ClearModifier` aller Quellen → Tempo wieder 60 / 110 Studs/s.
- [ ] Modifikator setzen und wieder entfernen, während der Spieler mit Schub fliegt: keine Korrektur durch `FlightValidator`.
- [ ] Mit Multiplikator 0,5: Client-Cheat (LinearVelocity per Command Bar auf 150 Studs/s gehalten; ohne Multiplikator wäre das erlaubt) wird nach ≤ 1 s korrigiert.
- [ ] Nach Respawn bleibt ein aktiver Modifikator erhalten (er hängt am Player, nicht am Charakter); nach Verlassen des Spielers werden seine Einträge entfernt.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/FlightConfig.luau` (aus T-001):
| Wert | Start | Quelle |
|---|---|---|
| SpeedModifier.MinMultiplier | 0,3 | Planner (Tuning) |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
