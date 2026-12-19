# T-115: VFX-Grundgerüst (Pool, Budget, Qualitätsstufen, Takt, Teamfarbe, Platzhalter-Bausteine)

- **Status:** geplant (Plan freigegeben: Patrick, 2026-12-17)
- **Owner:** Patrick
- **Branch:** feature/T-115-vfx-grundgeruest
- **Abhängig von:** T-107 (Takt-Uhr). Gemerged und genutzt: Fabians Teams aus T-017, Touch-Erkennung aus T-009/T-010,
  Platzhalter-Effekte aus T-013 (bleiben in diesem Task unberührt). Kann parallel zu T-108 laufen.
- **GDD-Abschnitt:** docs/design/GDD.md#performance--und-lesbarkeitsregeln

## Ziel
Es gibt eine gemeinsame Grundlage, mit der alle Effekt-Tasks flächige, zweitönige Comic-Effekte im Pose-Takt
erzeugen – ohne hochgeladene Texturen, mit festem Budget, Distanz-Abschaltung und Teamfarbe.

## Umfang
- `src/client/Vfx/VfxService.luau` (neu): zentrale Stelle für alle Effekte.
  - **Pool:** Effekt-Elemente (BillboardGui + Frames, flache Parts, Beams) werden vorab angelegt und wiederverwendet;
    kein `Instance.new` pro Puls nach dem Aufwärmen.
  - **Budget:** `VfxConfig.Budget[Stufe].MaxActiveElements` und `.MaxPerCharacter`. Priorität je Effekt
    (`Low` = Lagedüsen/Staub, `High` = Schub/Haken/Impact): Bei vollem Budget werden `Low`-Effekte nicht erzeugt,
    `High`-Effekte verdrängen das älteste `Low`-Element.
  - **Qualitätsstufen** `High`/`Medium`/`Low`: automatisch aus der Roblox-Grafikqualität des Spielers
    (Schwellen in Config); Touch-Geräte starten auf `Low` (GDD AV-5). Touch-Gerät = dieselbe Erkennung wie die
    Touch-Steuerung aus T-009/T-010 (`FlightInput`), nicht eine eigene zweite Regel. Manuell per Config-Override (für Tests).
  - **Distanz:** Effekte fremder Charaktere nur bis `EffectsMaxDistance`; ab `ReducedDistance` halbe Fetzenzahl;
    Charaktere ausserhalb des Kamerabilds erzeugen keine neuen Effekte.
  - **Takt:** Alle Effekt-Elemente ändern Grösse, Position-Schritte und Sichtbarkeit nur im Tick der `PoseClock`.
    *Hinweis 2026-12-19 (T-126):* Körper-Posen nutzen den Takt nicht mehr (sie sind flüssig); `PoseClock.OnTick` und
    `PoseRate` sind ab T-126 der Effekt- und Abtast-Takt. Ob Effekte getaktet bleiben, ist offen (GDD AV-11) – den
    Takt der Effekte darum nur über Config steuern, nicht fest an `PoseRate` koppeln (eigener Wert in `VfxConfig`,
    Start = `PoseRate` 12), damit ein späterer Wechsel ohne Logik-Änderung geht.
  - **Teamfarbe:** `GetTeamColors(player)` → `{ main = Team-Hauptton, light = Team-Hell, dark = Team-Dunkel }`.
    Bis zur Bestätigung von F8/M5: aus `player.Team.TeamColor.Color` abgeleitet (hell/dunkel per fester
    Aufhellung/Abdunklung aus Config), ohne Team: neutrale Farben (GDD AV-9). **Welches Team welche Farbe hat, ist
    offen** (STYLE.md-Vorschlag und GDD M5 widersprechen sich, siehe GDD F8). Der Code legt deshalb nirgends fest,
    dass ein Team blau oder orange ist: keine Farbkonstanten pro Team, einzige Quelle ist das Team-Objekt (später die
    gemeinsame Farbtabelle aus AV-9).
  - **Bildschirm-Ebene** für Bildschirm-Effekte (T-118, T-121): eine `ScreenGui` mit `IgnoreGuiInset`,
    `DisplayOrder = VfxConfig.ScreenDisplayOrder` **unter** Touch-Steuerung (2, T-009/T-010) und HUD (3–6); alle
    Elemente `Active = false`, damit sie keine Touch-Eingabe abfangen.
  - **Teleport-Hilfe:** `VfxService.ClearCharacter(character)` beendet alle laufenden Effekte eines Charakters sofort
    und leert Trails/Streifen (`Trail:Clear()`); die Effekt-Tasks rufen das bei der Art `Teleport` (T-108) auf.
- Die Platzhalter aus T-013 (`FlightEffects.luau`, `FlightConfig.Effects.Boost/Dash/Assets`) bleiben in diesem Task
  unverändert; sie werden in T-117 ersetzt. Neue Effekt-Parameter kommen ausschliesslich in `VfxConfig`.
- **Platzhalter-Bausteine** (`src/client/Vfx/Primitives/`):
  - `Puff` („Comic-Wolke“): `BillboardGui` mit 3–5 runden `Frame`s (`UICorner` 0.5) in `NeutralLight` und dahinter
    leicht versetzt dieselben Formen in `NeutralShadow` → zweitönig mit harter Kante. Ablauf über `PuffLifeTicks`:
    wächst pro Takt um `PuffGrowPerTick`, zerfällt im letzten Drittel in einzelne Fetzen, die nach aussen driften
    und im Takt verschwinden (kein weiches Ausblenden).
  - `Jet` („Stossflamme“): 2–3 flache, gedrehte, spitz zulaufende Formen (BillboardGui-Frames oder flache Parts aus
    SmoothPlastic, kein Neon) in Kern-Weiss + Teamfarbe; Länge und Richtung als Parameter; lebt `JetLifeTicks`.
  - `Streak` („Streifen“): `Beam` ohne Textur zwischen zwei Attachments, Volltonfarbe, Breite/Lebensdauer als Parameter.
  - Alle Grössen auf `MaxEffectSize` begrenzt.
- `src/shared/Data/VfxConfig.luau` (neu, shared): Budget, Stufen, Distanzen, Farben (`NeutralLight`, `NeutralShadow`,
  `NeutralSmallest` aus STYLE.md-Vorschlag), `PuffLifeTicks`, `PuffFragments`, `PuffGrowPerTick`, `JetLifeTicks`,
  `MaxEffectSize`, Schwellen der Qualitätsstufen.
- **Debug (nur Studio):** Taste spawnt 50 `Puff` + 20 `Jet` um den eigenen Charakter; Overlay zeigt aktive
  Elemente, Pool-Grösse, Stufe.
- **Nicht** Teil dieses Tasks: konkrete Effekte an Zuständen/Manövern (T-116–T-121).

## Betroffene Dateien (geplant)
- `src/client/Vfx/VfxService.luau`, `src/client/Vfx/Primitives/*.luau` (neu), Start in `src/client/init.client.luau`
- `src/client/Movement/FlightDebugOverlay.luau` (Zeilen für VFX)
- `src/shared/Data/VfxConfig.luau` (neu, shared), `src/shared/Data/InputConfig.luau` (Debug-Taste, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Debug-Taste: Wolken und Stossflammen erscheinen, sind zweitönig (helle Fläche + versetzte graue Fläche mit harter Kante), haben keinen Glow, wachsen und zerfallen in Fetzen; Grösse/Sichtbarkeit ändert sich nur im Takt (Overlay „VFX-Updates/s“ 12 ±1).
- [ ] Stufe `High`: Debug-Taste 5× schnell → aktive Elemente nie > 160 (Overlay); Stufe `Low` (Override): nie > 50.
- [ ] Nach dem Aufwärmen bleibt die Pool-Grösse bei wiederholtem Drücken konstant (kein Wachstum über 10 Durchläufe).
- [ ] Teamfarbe: In Fabians Match (2 Clients, verschiedene Teams) sind die Stossflammen von A und B im jeweiligen Team-Hauptton; ohne Team neutral.
- [ ] Teamfarben lokal in `Teams.luau` vertauscht (nicht committen): Die Stossflammen folgen ohne Code-Änderung; Suche im PR-Diff nach festen Team-Farbwerten (Blau/Orange/Rot als Konstanten pro Team) findet nichts.
- [ ] Touch-Emulator: Debug-Taste-Test (Bildschirm-Ebene mit einem Test-Frame über dem ganzen Bild) → alle Touch-Buttons und der Joystick bleiben sichtbar und bedienbar, Kamera-Ziehen funktioniert.
- [ ] Ein Effekt-Element ist nie grösser als 10 Studs (Debug-Prüfung).
- [ ] Im Touch-Emulator von Studio startet die Stufe auf `Low`.
- [ ] FPS im Studio-Test mit 50 Wolken sinkt um höchstens 5 % gegenüber ohne Effekte (Stats-Overlay/MicroProfiler).
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/VfxConfig.luau`:
| Wert | Start | Quelle |
|---|---|---|
| Budget.High/Medium/Low.MaxActiveElements | 160 / 100 / 50 | Planner |
| Budget.High/Medium/Low.MaxPerCharacter | 24 / 16 / 8 | Planner |
| EffectsMaxDistance / ReducedDistance | 300 / 150 Studs | Planner |
| PuffLifeTicks / PuffFragments / PuffGrowPerTick | 4 / 3–5 / × 1,3 | Planner |
| JetLifeTicks | 3 | Planner |
| NeutralLight / NeutralShadow / NeutralSmallest | #FFFFFF / #C9CED6 / #8A909C | STYLE.md (Vorschlag) |
| TeamLightFactor / TeamDarkFactor | +45 % Richtung Weiss / −40 % Richtung Schwarz | Planner |
| MaxEffectSize | 10 Studs | Planner |
| ScreenDisplayOrder | 1 (unter Touch-Steuerung 2 und HUD 3–6) | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
