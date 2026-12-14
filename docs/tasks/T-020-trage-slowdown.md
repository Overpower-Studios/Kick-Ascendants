# T-020: Trage-Slowdown (langsamer mit Kristallen)

- **Status:** geplant
- **Owner:** Patrick
- **Branch:** feature/T-020-trage-slowdown
- **Abhängig von:** T-015, T-019
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Wer Kristalle trägt, bewegt sich spürbar langsamer – linear pro getragenem Kristall, ohne Tragelimit,
aber nie langsamer als die Mindestgeschwindigkeit (GDD K-5, entschieden).

## Umfang
- `src/client/Movement/SpeedModifiers.luau`: kleiner Registry-Mechanismus für Geschwindigkeits-Multiplikatoren
  (Name → Faktor), Ergebnis = Produkt aller Faktoren. Der künftige Flug-Controller liest
  `SpeedModifiers.get()` und multipliziert seine Max-Speed damit.
- Modifier `CrystalCarry`: hört auf `LocalPlayer:GetAttribute("CarriedCrystals")` und setzt den Faktor über
  `CrystalMode.getSpeedMultiplier()` (T-015: `max(MinSpeedMultiplier, 1 - SlowdownPerCrystal × n)`) –
  keine eigene Formel.
- Übergangslösung, solange es noch keinen Flug-Controller gibt: Faktor auf `Humanoid.WalkSpeed`
  (Basis = Standardwert, nicht kumulativ) anwenden. Sobald der Flug-Task existiert, wird dort derselbe
  Faktor genutzt (im PR-Text notieren).
- Server-Plausibilität: falls zum Zeitpunkt der Umsetzung schon eine Max-Speed-Prüfung in
  `src/server/Movement/` existiert, muss sie denselben Multiplikator berücksichtigen (sonst: Notiz für Planner).
- **Nicht** Teil dieses Tasks: Flugsteuerung selbst, visuelle Effekte.

## Betroffene Dateien (geplant)
- `src/client/Movement/SpeedModifiers.luau` (neu)
- `src/client/Movement/CrystalCarryModifier.luau` (neu) oder in `SpeedModifiers` integriert
- `src/client/init.client.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Ohne Kristalle: Bewegungsgeschwindigkeit = Basiswert (WalkSpeed 16 bzw. Flug-Max-Speed).
- [ ] Mit 5 Kristallen: Geschwindigkeit = 85 % ± 1 % des Basiswerts (im Properties-Fenster / per Messung 100-Studs-Strecke).
- [ ] Mit 10 Kristallen: 70 % ± 1 % des Basiswerts.
- [ ] Mit 17 und mit 30 Kristallen: jeweils 50 % ± 1 % (Untergrenze), der Spieler bleibt nie stehen.
- [ ] Nach Einlagern oder Tod (`CarriedCrystals` = 0) ist innerhalb von 0,2 s wieder volle Geschwindigkeit erreicht.
- [ ] Mehrfaches Ändern von `CarriedCrystals` führt nicht zu kumulativem Verlangsamen (0 → 10 → 0 → 10 ergibt beide Male 70 %).
- [ ] Ändert man `MinSpeedMultiplier` in den Daten auf 0.6, sind es bei 30 Kristallen 60 %.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| SlowdownPerCrystal | 0.03 | entschieden: linear ohne Limit (GDD K-5); Wert Vorschlag |
| MinSpeedMultiplier | 0.5 | entschieden: Untergrenze (GDD K-5); Wert Vorschlag |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
