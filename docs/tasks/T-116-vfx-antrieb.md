# T-116: Antriebs-Stösse im Flug (Lagedüsen, Fussstösse, Abheben, Ausklinken)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-116-vfx-antrieb
- **Abhängig von:** T-115, T-111 (Posen + Signale `Takeoff`/`Release`; bringt T-108/T-110 und damit T-012 mit);
  T-014 (PR #66, offen) für das Multiplikator-Kriterium. T-102/T-103/T-106 sind gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-zustand

## Ziel
Der Flug-Antrieb ist sichtbar: Beim Schweben stabilisieren kleine Stösse aus Händen und Füssen, beim Fliegen und
Steigen stossen die Füsse rhythmisch, und Abheben/Ausklinken zünden einen kräftigen Stoss nach unten.

## Umfang
- `src/client/Vfx/Effects/Propulsion.luau` (neu), für jeden Charakter (eigener + fremde, Distanz-Regeln aus T-115):
  - **Schweben:** `Jet` klein (`HoverPulseSize`) abwechselnd linke Hand → rechter Fuss → rechte Hand → linker Fuss,
    alle `HoverPulseInterval`, Richtung: nach unten-aussen. Priorität `Low`.
  - **Gleitflug:** `Jet` aus beiden Füssen entgegen der Flugrichtung alle `CruisePulseInterval`; Grösse nach Tempo
    (Tempo-Stufen `CruisePulseSpeedSteps` in `VfxConfig`; die Flug-Neigung heisst seit T-126 `LeanCurve` und ist
    stufenlos – die Effekt-Grösse darf weiter in Stufen springen, siehe GDD AV-11). Priorität `Low`.
  - **Steigen:** `Jet` aus beiden Füssen nach unten alle `ClimbPulseInterval`. Priorität `Low`.
  - **Ausgleiten, Segeln, Sturzflug, Anbremsen, Bodengang:** keine Antriebsstösse (Antrieb „aus“).
  - **Abheben** (`Takeoff`): ein grosser `Jet` (`TakeoffJetSize`) aus beiden Füssen nach unten + kleiner `Puff`.
    Priorität `High`. (Bodenring: T-119.)
  - **Ausklinken** (`Release`): wie Abheben, `ReleaseJetSize`. Priorität `High`.
- Ansatzpunkte: Attachments an Händen und Füssen (R15-Teile), einmal pro Charakter angelegt.
- **Tempo-Multiplikator (T-014):** Die Tempostufen für die Grösse der Fussstösse gelten relativ (Schwellen ×
  `speedMultiplier`, wie die `LeanCurve` in T-110). Takt der Stösse unverändert. Kein eigener „verlangsamt“-Effekt.
- **Teleport/Korrektur (T-012):** Art `Teleport` → `VfxService.ClearCharacter`; ein Teleport löst **kein**
  `Takeoff`/`Release` aus (es gibt keinen Abheb-Stoss am Spawn).
- **Lesbarkeit:** Eigene Stösse werden halbtransparent (`OwnEffectTransparency`), wenn die Kamera näher als
  `OwnEffectFadeDistance` am Effekt ist; Stösse zeigen nie Richtung Kamera des eigenen Spielers (Richtung wird in
  diesem Fall auf „nach unten“ geklemmt).
- **Nicht** Teil dieses Tasks: Schub-Stoss-Kette (T-117), Bremse-Gegenstösse (T-120), Staub (T-119).

## Betroffene Dateien (geplant)
- `src/client/Vfx/Effects/Propulsion.luau` (neu)
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A schwebt: Lagedüsen-Stösse in der Reihenfolge linke Hand, rechter Fuss, rechte Hand, linker Fuss, je ein Stoss alle 0,4 ±0,09 s (Debug-Ausgabe/Overlay zählt Pulse); B sieht sie ebenfalls.
- [ ] A fliegt mit W: Fussstösse nach hinten alle 0,3 ±0,09 s, keine Hand-Stösse.
- [ ] A hält Leertaste: Fussstösse nach unten alle 0,2 ±0,09 s.
- [ ] A segelt/stürzt/läuft/gleitet ohne Eingabe aus: keine Antriebsstösse.
- [ ] Doppeltipp am Boden: genau ein grosser Stoss nach unten beim Abheben (A und B). Ausklinken aus dem Segeln: genau ein grosser Stoss.
- [ ] Teamfarbe: Stösse von A und B (verschiedene Teams) unterscheiden sich in der Farbe; Kern weiss.
- [ ] Eigene Kamera nah am Charakter (Kamera-Abstand ≤ 8 Studs, z. B. vor einer Wand): eigene Stösse halbtransparent, verdecken das Fadenkreuz-Zentrum nicht.
- [ ] Multiplikator 0,5 (`SetModifier(A, "test", 0.5)`): A fliegt mit W (30 Studs/s) → Fussstösse in der grössten Stufe (2,5 Studs), alle 0,3 ±0,09 s.
- [ ] Rücksetzung unter `ArenaConfig.MinHeight` (T-012): am Spawn erscheint kein Abheb-Stoss, laufende Stösse brechen ab.
- [ ] 4 Spieler schweben nebeneinander (Studio 4 Clients), Stufe `High`: aktive Elemente ≤ 160, keine Warnungen.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| HoverPulseInterval / HoverPulseSize | 0,4 s / 1,2 Studs | Planner |
| CruisePulseInterval | 0,3 s; Grösse 1,5 / 2,0 / 2,5 Studs nach Tempostufe | Planner |
| CruisePulseSpeedSteps | < 20 / < 45 / ≥ 45 Studs/s (× Multiplikator; bisher aus `LeanSteps`, das mit T-126 entfällt) | Planner |
| ClimbPulseInterval | 0,2 s; 2,0 Studs | Planner |
| TakeoffJetSize / ReleaseJetSize | 3,5 / 3,0 Studs | Planner |
| OwnEffectFadeDistance / OwnEffectTransparency | 8 Studs / 0,6 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
