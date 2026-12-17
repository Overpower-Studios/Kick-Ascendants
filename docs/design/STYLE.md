# Stil-Rahmen (für asset-designer)

Von den Menschen festgelegt. Beschreibt **unseren** Look, ohne Bezug auf andere Spiele.

- **Grundstil:** stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen
- **Lesbarkeit:** Silhouette muss auf 50+ Studs Distanz eindeutig sein; Fähigkeit an der Form erkennbar
- **Teamfarben:** siehe Vorschlag unten (noch nicht bestätigt) – als Akzentfläche an jedem Charakter/Equipment
- **Palette:** siehe Vorschlag unten (noch nicht bestätigt)
- **Formsprache:** <z. B. Aerodynamik, Schwingen, Kristall-Elemente – selbst festlegen>
- **Technik:** Waffen/Equipment ≤ 2'000 Tris, Props ≤ 5'000 Tris, Texturen 512×512 (max. 1024)
- **Verboten:** Schrift auf Texturen, reale Logos, Symbole mit politischer/religiöser Bedeutung

---

## Vorschlag Teamfarben und Effekt-Palette

> **VORSCHLAG des Planners (2026-12-15) – Bestätigung durch Patrick und Fabian offen** (GDD F8).
> Bis zur Bestätigung dürfen Platzhalter diese Werte nutzen; der asset-designer startet erst nach Bestätigung.

### Teamfarben
> **Widerspruch, offen (2026-12-17):** GDD M5 (Arena-Plan, 2026-12-16) schlägt die **umgekehrte Zuordnung** vor:
> Team A warmes Orange, Team B kräftiges Blau (siehe GDD M5 und F8). Einig sind sich beide Vorschläge über Blau gegen
> Orange; welches Team welche Farbe bekommt, entscheiden Patrick und Fabian und tragen es hier ein. Bis dahin gilt
> die Spalte „Team“ unten nur als Beispiel. Code und Effekte (T-115 ff.) lesen die Farbe aus dem Team und legen
> keine Zuordnung fest.

| Team | Name (Arbeitsname) | Hauptton | Hell (Kern/Glanz) | Dunkel (Schatten) |
|---|---|---|---|---|
| A | Himmelblau | `#2F80FF` (47, 128, 255) | `#9CC4FF` | `#1B4699` |
| B | Glutorange | `#FF8A1E` (255, 138, 30) | `#FFC48A` | `#A34E00` |

Warum diese zwei:
- **Blau gegen Orange** bleibt bei den häufigen Farbsehschwächen (Rot-Grün, auch Blau-Gelb leicht eingeschränkt)
  unterscheidbar. Rot gegen Grün oder Rot gegen Blau (dunkles Rot wirkt bei Protanopie fast schwarz) ist schlechter.
- **Helligkeit unterscheidet zusätzlich:** Orange ist heller als Blau. Auch in Graustufen bleiben die Teams
  unterscheidbar. Prüfen mit einem Farbsehschwäche-Simulator (z. B. in einem Bildprogramm), bevor bestätigt wird.
- Beide sind kräftig genug, um vor blauem Himmel bzw. grau-grünen Inseln zu stehen. Blau vor Himmel ist die
  kritischere Kombination: Effekte des blauen Teams deshalb immer mit hellem Kern **und** dunklem Rand (gilt
  sinnvollerweise für beide Teams gleich).

Folgen für bestehende Daten (Fabian entscheidet):
- Fabians Testarena nutzt heute Rot `(200, 60, 60)` / Blau `(60, 100, 210)` – bei Bestätigung umstellen.
- Der Kristall ist heute helles Cyan `(190, 230, 235)` und damit nah an Team A. Der Kristall muss neutral wirken.
  *Vorschlag:* ein helles Violett wie `#B48CFF` oder ein helles Gold `#FFE07A` (Gold liegt nah an Orange – im
  Simulator prüfen). Entscheidung mit A-003.

### Effekt-Palette
Alle Effekte folgen dem Basis-Look aus GDD „Movement-Animation & VFX“: flächig, zweitönig mit harter Kante,
gezackte Ränder, Zerfall in Fetzen, kein Glühen.

| Gruppe | Helle Fläche | Schattenfläche | Akzent / Linie | Einfärbung |
|---|---|---|---|---|
| **Antrieb** (Stösse aus Füssen/Händen) | `#FFFFFF` Kern | Team-Hauptton | Team-Dunkel als Rand | Textur graustufig: Weiss bleibt Kern, Grau wird per `Color` zur Teamfarbe |
| **Neutral** (Rauch, Staub, Wolken, Gegenstösse) | `#FFFFFF` | `#C9CED6` (helles Kühlgrau) | `#8A909C` für die kleinsten Fetzen | nicht eingefärbt |
| **Speedlines** (Bildschirm) und Tempo-Streifen (Welt) | `#FFFFFF`, 35–70 % deckend | – | dunkle Variante `#1E1F24` vor hellem Himmel | nicht eingefärbt; Tempo-Streifen der Welt mit Team-Hell |
| **Smear / Nachbild** | Team-Hell | Team-Hauptton | Tusche-Strich `#1E1F24` | eingefärbt |
| **Impact** | `#FFFFFF` | `#111216` (fast Schwarz) | Halftone-Punkte in `#111216` | nicht eingefärbt (schwarz/weiss, teamneutral) |

Regeln:
- Teamfarbe nur auf **Antrieb, Smear, Tempo-Streifen**. Rauch/Staub und Impact bleiben neutral, damit die Teamfarbe
  Bedeutung behält.
- Keine weiteren Sättigungsspitzen in Effekten (kein Gelb, Grün, Rot), damit Team-Akzente nicht verwechselt werden.
- Schattenflächen sind immer **eine** Stufe dunkler, nie ein Verlauf.
