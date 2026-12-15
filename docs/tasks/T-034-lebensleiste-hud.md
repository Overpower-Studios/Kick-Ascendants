# T-034: Eigene Lebensleiste im HUD

- **Status:** geplant
- **Owner:** Fabian
- **Branch:** feature/T-034-lebensleiste-hud
- **Abhängig von:** T-028 (CrystalHud.Layout), T-031 (keine Regeneration) – beide gemerged
- **GDD-Abschnitt:** docs/design/GDD.md#game-ui-im-match-prototyp

## Ziel
Der Spieler sieht seine eigenen Lebenspunkte als deutliche Leiste in der unteren Bildmitte und merkt sofort,
wenn er Schaden nimmt. Die kleine Roblox-Standardanzeige oben rechts verschwindet.

## Umfang
- Neues Modul `src/client/UI/HealthBar.luau` (eigene `ScreenGui`, `ResetOnSpawn = false`, Platzhalter-Optik per Code,
  `DisplayOrder` unter CrystalHud, damit das Ergebnis-Overlay sie verdeckt):
  - Leiste + Zahl „aktuell / max“ (z. B. „75 / 100“), liest `Humanoid.Health` und `Humanoid.MaxHealth` des eigenen
    Charakters (MaxHealth nicht fest auf 100 annehmen – Charaktere bekommen später eigene HP).
  - Unter `LowHealthFraction` wechselt die Füllfarbe auf Warnfarbe.
  - Schaden: kurzes Aufblitzen (`DamageFlashDuration`) und ein heller „Nachlauf“-Balken, der nach `TrailDelay`
    in `TrailDrainTime` auf den neuen Wert schrumpft. Heilung (z. B. Spawn mit voller HP) ohne Nachlauf.
  - Während der Spieler tot ist (Humanoid tot oder kein Charakter): Leiste ausgeblendet. Nach dem Spawn wieder
    sichtbar mit voller HP. Verbindungen zum alten Humanoid werden beim Respawn getrennt.
- Position: **untere Mittelspalte**, über der Schubenergie-Leiste (Stapel von unten: Trage-Anzeige → Einlager-Hinweis
  → Schubenergie → Lebensleiste). Breite = `CrystalHud.Layout.CarryWidth`, Skalierung nach den Regeln aus
  `CrystalHud.Layout` (ReferenceHeight/MinScale/MaxScale). Dafür exportiert `BoostEnergyBar` seine Höhe
  (z. B. `BoostEnergyBar.Layout = { Height = … }`) statt dass `HealthBar` die Zahl kopiert.
- Roblox-Standard-Lebensanzeige abschalten: `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)` im Client.
- Neue gemeinsame Datei `src/shared/Data/HudConfig.luau` (shared → im PR-Text erwähnen) mit Abschnitt `Health`
  (Werte siehe unten). Spätere UI-Tasks (T-035 bis T-039) ergänzen eigene Abschnitte in derselben Datei.
- Start in `src/client/init.client.luau` (eine Zeile).
- **Nicht** Teil dieses Tasks: HP von Teammitgliedern (T-035), Spawnschutz-Anzeige, Schadensrichtung,
  Schadenszahlen, Element-/Charaktersymbol (kommt mit Charakteren/Kampf).

## Betroffene Dateien (geplant)
- `src/client/UI/HealthBar.luau` (neu)
- `src/client/UI/BoostEnergyBar.luau` (nur Layout-Export der Höhe)
- `src/client/init.client.luau`
- `src/shared/Data/HudConfig.luau` (neu, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
Alle Punkte mit **1 Spieler** in Studio prüfbar. Schaden per Command Bar (Server):
`game.Players.<Name>.Character.Humanoid:TakeDamage(25)` oder echt: in die Reichweite (25 Studs) des gegnerischen
Horts fliegen (25 Schaden pro Sekunde, T-024).
- [ ] Bei Spawn zeigt die Leiste „100 / 100“ und ist vollständig gefüllt.
- [ ] Nach `TakeDamage(25)` zeigt sie innerhalb von 0,2 s „75 / 100“ und ist zu 75 % gefüllt; der Nachlauf-Balken
      ist ca. 0,4 s noch bei 100 % zu sehen und erreicht nach höchstens 0,8 s ebenfalls 75 %.
- [ ] Bei 30 / 100 ist die Füllung in Normalfarbe, bei 29 / 100 in Warnfarbe.
- [ ] Keine Regeneration sichtbar: Nach `TakeDamage(25)` steht die Leiste auch 10 s später noch auf 75.
- [ ] Mit `Humanoid.MaxHealth = 150; Humanoid.Health = 150` (Command Bar) zeigt sie „150 / 150“, voll gefüllt.
- [ ] Bei Tod verschwindet die Leiste innerhalb von 0,2 s; nach dem Respawn (10 s) erscheint sie mit „100 / 100“.
      Nach drei Toden hintereinander reagiert sie weiterhin genau einmal pro Schaden (kein doppeltes Aufblitzen →
      keine verwaisten Verbindungen).
- [ ] Die Roblox-Standard-Lebensanzeige ist nach Schaden nicht zu sehen.
- [ ] Device-Simulator Phone **quer** (z. B. 750×381) und **hochkant** (z. B. 401×778): Leiste vollständig im Bild,
      keine Überlappung mit Trage-Anzeige, Einlager-Hinweis (per `CarriedCrystals = 10` sichtbar machen),
      Schubenergie-Leiste, Sprungknopf und Thumbstick-Bereich. Positionen als x/y-Bereiche im Umsetzungsteil notieren.
- [ ] Bei Matchende verdeckt das Ergebnis-Overlay die Leiste.
- [ ] Keine Errors/Warnings in der Console

## Balancing-/Layout-Startwerte
In `src/shared/Data/HudConfig.luau`, Abschnitt `Health`:
| Wert | Start | Quelle |
|---|---|---|
| `LowHealthFraction` | 0,3 (Warnfarbe unter 30 %) | P |
| `DamageFlashDuration` | 0,25 s | P |
| `TrailDelay` | 0,4 s | P |
| `TrailDrainTime` | 0,3 s | P |
| `BarHeight` | 18 virtuelle px (Breite = `CrystalHud.Layout.CarryWidth` = 140) | P |
| `TextSize` | 14 virtuelle px | P |
| `Gap` | = `CrystalHud.Layout.Gap` (4) zur Schubleiste | P |

Farben als benannte Konstanten oben im Modul (wie in CrystalHud). Rechenbeispiel Hochformat 401×778
(Skalierung 1,08): Lebensleiste ca. y 640–659, x 125–276; Sprungknopf beginnt bei x ≈ 306 → kein Überlappen.

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
