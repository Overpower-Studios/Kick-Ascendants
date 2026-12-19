# T-121: Impact-Frames (Baustein + harte Landung)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-121-vfx-impact-frames
- **Abhängig von:** T-115 (Bildschirm-Ebene), T-112 (harte Landung + Impact-Pose; bringt T-108/T-012 mit), T-119
  (grosser Staubring). T-009/T-010 (Touch, Querformat) sind gemerged.
  *Hinweis 2026-12-19 (T-126):* Die Impact-Pose ist jetzt ein „Impact-Halt“ in Sekunden (`ImpactHoldSeconds` 0,17 s,
  T-112), nicht mehr in Takten. Burst und Bild-Akzent bleiben in Effekt-Takten (GDD AV-11); sie müssen nicht
  taktgenau mit der Pose enden, sollen aber im selben Frame wie das `Land`-Ereignis starten.
- **GDD-Abschnitt:** docs/design/GDD.md#stilregeln-in-eigenen-worten

## Ziel
Harte Ereignisse bekommen einen kurzen, comichaften Akzent: einen gezeichneten Aufprall-Stern in der Welt (für
alle) und für den eigenen Spieler einen sehr kurzen Bild-Akzent. Der Baustein wird später vom Kampf (Kick-Treffer)
wiederverwendet.

## Umfang
- `src/client/Vfx/Effects/Impact.luau` (neu) mit `Impact.Play(position, strength, isOwn)`:
  - **Welt-Burst (für alle):** `BillboardGui` mit sternförmigem Strahlenkranz aus gedrehten, spitzen `Frame`s in
    Weiss mit schwarzem Rand (`ImpactInk`), dahinter schwarze Strahlen versetzt (zweitönig, teamneutral);
    sichtbar `ImpactWorldTicks` Takte, Grösse nach `strength`, höchstens `MaxEffectSize`. Priorität `High`.
  - **Bild-Akzent (nur eigener Spieler):** `ImpactScreenHoldTicks` Takte lang:
    Modus `Gentle` (Standard, GDD AV-4): Bildschirm leicht abdunkeln (`GentleDim`) + 6–8 schwarze Strich-Akzente vom
    Rand zur Mitte (ausserhalb der freien Mittelzone). Modus `Flash`: kurzes Kontrastbild (weisse Fläche mit
    `FlashTransparency`). Modus `Off`: kein Bild-Akzent.
  - **Rate-Limit:** höchstens ein Bild-Akzent pro `ImpactMinInterval`; Welt-Bursts ohne Limit, aber im Budget.
- **Erster Nutzer: harte Landung** (`Land` mit Aufprall ≥ `HardLandSpeed`): Welt-Burst am Aufsetzpunkt; beim eigenen
  Spieler zusätzlich Bild-Akzent. Ein Server-Teleport (T-012) erzeugt keinen Impact (kein `Land`, siehe T-112).
- **Bild-Akzent auf der Bildschirm-Ebene aus T-115:** unter Touch-Steuerung und HUD, `Active = false`; das
  Abdunkeln (`GentleDim`) darf Buttons, Joystick und HUD nicht abdunkeln oder blockieren.
- Modus als Config-Wert `ImpactScreenMode` (Einstellungs-UI für Spieler: späterer Task bei Fabian, GDD AV-4).
- **Nicht** Teil dieses Tasks: Kick-Treffer (Kampf-Feature), Kamera-Wackeln.

## Betroffene Dateien (geplant)
- `src/client/Vfx/Effects/Impact.luau` (neu)
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] A landet aus vollem Sturzflug: B sieht am Aufsetzpunkt einen schwarz-weissen Strahlenkranz für 3 Takte (≤ 0,26 s), höchstens 10 Studs gross.
- [ ] A sieht zusätzlich den Bild-Akzent (Modus `Gentle`): Abdunkeln + Strich-Akzente für 2 Takte; die Mittelzone bleibt frei.
- [ ] B sieht A's Bild-Akzent **nicht**.
- [ ] Touch-Emulator im Querformat: Während des Bild-Akzents bleiben Touch-Buttons, Joystick und HUD unverdunkelt und bedienbar (Schub-Button direkt nach der harten Landung löst Schub aus).
- [ ] Rücksetzung unter `ArenaConfig.MinHeight` aus vollem Sturzflug (T-012): kein Welt-Burst, kein Bild-Akzent.
- [ ] Weiche Landung (normaler Sprung): kein Impact.
- [ ] Zwei harte Landungen innerhalb von 0,6 s (z. B. Debug-Taste `Impact.Play` doppelt): nur ein Bild-Akzent, zwei Welt-Bursts.
- [ ] `ImpactScreenMode = Off` (lokal): kein Bild-Akzent, Welt-Burst bleibt; `Flash`: weisses Kontrastbild 2 Takte.
- [ ] Die Bewegung friert während des Impacts nicht ein (Overlay-Tempo läuft weiter, Messwerte T-105 unverändert).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| ImpactWorldTicks | 3 | Planner |
| ImpactScreenHoldTicks | 2 | Planner |
| ImpactMinInterval | 0,6 s | Planner (Schutz vor Blitz-Folgen) |
| ImpactScreenMode | "Gentle" | Planner (GDD AV-4) |
| GentleDim / FlashTransparency | 0,25 Deckkraft schwarz / 0,5 | Planner |
| ImpactInk | #111216 | STYLE.md-Vorschlag |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
