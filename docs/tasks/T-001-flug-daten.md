# T-001: Flug-Balancingdaten anlegen

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-001-flug-daten
- **Abhängig von:** –
- **GDD-Abschnitt:** docs/design/GDD.md#flug

## Ziel
Alle Tuning-Werte des Flug-Features liegen zentral in `src/shared/Data/`, damit die folgenden Tasks
(auch parallel, auch Fabians HUD-Task) dieselben Namen und Werte verwenden und keine Magic Numbers entstehen.

## Umfang
- Vier Daten-Module mit `--!strict`, exportiertem Typ und eingefrorener Tabelle (`table.freeze`):
  - `FlightConfig.luau` – Abschnitte `Move`, `Physics`, `Boost`, `Brake`, `Turn`, `Dash`, `SpeedModifier`,
    `Validation`, `Attributes` (Attribut-Namen als Strings: `BoostEnergy`, `IsBoosting`, `IsDashing`, `FlightSpeedMultiplier`),
    `Debug` (Schalter `ShowOverlay`, Start `true` in Studio).
  - `CameraConfig.luau`
  - `ArenaConfig.luau`
  - `InputConfig.luau` – Keyboard- und Gamepad-Belegung als `Enum.KeyCode`, Totzone, Touch-Joystick-Radius.
- Jeder Wert mit Kommentar: Einheit + `-- Tuning (R)` oder `-- Tuning (P)` (Quelle laut GDD-Tabelle).
- `src/shared/Hello.luau` darf entfernt werden, falls ungenutzt.
- **Nicht** Teil dieses Tasks: Logik, die die Werte nutzt.

## Betroffene Dateien (geplant)
- `src/shared/Data/FlightConfig.luau` (neu)
- `src/shared/Data/CameraConfig.luau` (neu)
- `src/shared/Data/ArenaConfig.luau` (neu)
- `src/shared/Data/InputConfig.luau` (neu)
- Hinweis: `src/shared/` ist gemeinsamer Bereich → im PR-Text erwähnen.

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Rojo synct die vier Module nach `ReplicatedStorage.Shared.Data`; im Studio-Explorer sichtbar.
- [ ] In der Command Bar liefert `require(game.ReplicatedStorage.Shared.Data.FlightConfig).Boost.Speed` den Wert `110`
      (analog Stichprobe je Modul: `CameraConfig.BaseFov` = 70, `ArenaConfig.MaxHeight` = 300).
- [ ] Ein Schreibversuch (`FlightConfig.Boost.Speed = 1`) in der Command Bar wirft einen Fehler (Tabelle eingefroren).
- [ ] Alle Werte und Einheiten entsprechen den Tabellen im GDD-Abschnitt „Balancing-Startwerte Flug“.
- [ ] Die Tastenbelegung in `InputConfig` entspricht der GDD-Tabelle „Steuerung pro Plattform“, reservierte Kampf-Tasten sind nicht belegt.
- [ ] Keine Errors/Warnings in der Console; Script Analysis zeigt keine Typfehler.

## Balancing-Startwerte
Siehe GDD, Tabellen „Balancing-Startwerte Flug“ (FlightConfig, CameraConfig, ArenaConfig, InputConfig).
Physik-Grenzwerte ohne GDD-Zahl (z. B. `LinearVelocity.MaxForce`, `AlignOrientation.MaxTorque`) legt der
implementer als benannten Wert in `FlightConfig.Physics` fest und dokumentiert sie unter „Umsetzung“.

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
