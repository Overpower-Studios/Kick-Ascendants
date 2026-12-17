# T-113: Manöver-Posen Schub und Haken (mit Smear-Takt)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-113-posen-schub-haken
- **Abhängig von:** T-111, T-112 (bringen T-108 mit). T-004 (Schub), T-007 (Haken) und T-013 (Kanal für Schub/Haken)
  sind gemerged.
- **GDD-Abschnitt:** docs/design/GDD.md#posen-und-effekte-pro-manöver-und-übergang

## Ziel
Schub und Haken sind für alle sofort an der Pose erkennbar: Schub = gestreckter Stoss nach vorn, Haken = ein
einzelner verwischter Takt in Ausweichrichtung und eine kurze Abfang-Pose.

## Umfang
- **Signale:** Schub und Haken werden **schon** gemeldet – seit T-013 über die LocalPlayer-Attribute
  `IsBoosting`/`IsDashing`, die `MovementSignals` (T-108) als Arten `Boost` (an/aus) und `Dash` meldet. Dieser Task
  baut **kein** zusätzliches `Emit` in `Boost.luau` ein (sonst doppelte Meldung). Neu ist nur die Haken-Richtung:
  `Dash.luau` stellt die Weltrichtung des laufenden Hakens bereit (z. B. Getter oder lokales Player-Attribut, gesetzt
  **vor** `IsDashing = true`), und `MovementSignals` schickt sie als `payload.dir` mit (Server → `FxDashDir`, T-108).
- `src/client/Animation/Maneuvers/BoostDashPoses.luau` (neu), angemeldet über `MovementSignals.Observe`:
  - **Schub (Flug):** 1 Takt `BoostSmear` (Gliedmassen um `SmearStretch` entgegen der Schubrichtung versetzt),
    dann `BoostPush` (gestreckt, Beine zurück) bis `Boost` aus, danach normale Auswahl.
    Fremde Spieler: Ende aus `FxBoosting = false`; zusätzlich höchstens `Boost.Duration` + 1 Takt (Sicherheitsnetz,
    falls das „aus“ verloren geht).
  - **Schub am Boden:** `BoostSmear` → `GroundSprint` (aufrechte Sprint-Lehne) für `Boost.Duration`; hat Vorrang vor
    `Slide` (T-112).
  - **Schub im Segelabstieg:** `BoostSmear` → `BoostPush` mit halber Vorneigung, danach zurück zur Segel-Pose.
  - **Haken:** 1 Takt `DashSmear`: Rumpf und Gliedmassen in Haken-Richtung (relativ zum Charakter: links/rechts/
    vor/zurück/hoch/runter, nächstliegende von 6 Varianten) um `SmearStretch` versetzt; dann `DashCatch` für
    `Dash.CatchTicks`, danach normale Auswahl.
- Ein neues Manöver unterbricht ein laufendes sofort (Haken während Schub → Haken-Folge).
- Zustandswechsel während eines Manövers beendet die Manöver-Pose sofort.
- **Teleport/Korrektur (T-012):** Art `Teleport` beendet Schub- und Haken-Pose sofort (`PosePlayer.Reset()`), auch
  wenn `Boost` noch an ist.
- **Tempo-Multiplikator (T-014):** keine Änderung an den Posen; Schub/Haken sehen bei jedem Multiplikator gleich aus.
- **Nicht** Teil dieses Tasks: Effekte (T-117), Bremse/Kehre (T-114).

## Betroffene Dateien (geplant)
- `src/client/Animation/Maneuvers/BoostDashPoses.luau` (neu)
- `src/client/Movement/Dash.luau` (nur Bereitstellen der Haken-Richtung), `src/client/Movement/MovementSignals.luau` (`payload.dir` mitschicken)
- `src/shared/Data/Poses.luau`, `src/shared/Data/AnimationConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; 2 Clients A und B)
- [ ] Schub im Flug: Overlay zeigt `BoostSmear` genau 1 Takt, dann `BoostPush` für 0,6 ±0,09 s (= `Boost.Duration` ± 1 Takt), danach Gleitflug-Posen.
- [ ] B sieht dieselbe Folge ≤ 0,5 s nach A (Billboard `Boost`).
- [ ] Pro Schub kommt auf dem Server genau eine „an“- und eine „aus“-Meldung an (Server-Zähler aus T-108), kein doppeltes Melden.
- [ ] Schub am Boden: `GroundSprint` statt `BoostPush`; danach `Slide`, solange das Tempo über 24 Studs/s liegt.
- [ ] Schub im Segelabstieg: danach zurück zur Segel- bzw. Sturz-Pose.
- [ ] Haken Q + D im Flug: `DashSmear` (Variante rechts) genau 1 Takt, dann `DashCatch` 2 Takte. Q ohne Eingabe: Variante „zurück“. Q + Leertaste: Variante „hoch“.
- [ ] B sieht beim Haken von A dieselbe Variante (Richtung aus `FxDashDir`).
- [ ] Haken per Controller (R1 + Stick rechts, T-008) und per Touch-Button „Haken“ mit Joystick rechts (T-010): Variante rechts, wie Q + D.
- [ ] Haken während Schub: Schub-Pose endet sofort, Haken-Folge startet im nächsten Takt.
- [ ] Schub-Start und Haken-Start werden visuell **nicht** verzögert: Die Bewegung (Overlay-Tempo) springt im selben Frame wie ohne diesen Task (Messwerte T-004/T-007 unverändert).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/AnimationConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| SmearHoldTicks | 1 (aus T-107) | Planner |
| Dash.CatchTicks | 2 | Planner |
| Boost.DescentLeanFactor | 0,5 | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
