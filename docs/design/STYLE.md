# Stil-Bibel (Assets und UI)

Von den Menschen festgelegt. Beschreibt **unseren** Look, ohne Bezug auf andere Spiele.
Gilt für alle Assets, Effekte und die gesamte UI. Verbindlich ist zusätzlich `docs/IP-RICHTLINIE.md`.
Offene Punkte sind als **offen** markiert und stehen gesammelt unter [Offene Entscheidungen](#offene-entscheidungen).

## Kurzrahmen

- **Grundstil:** stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen
- **Lesbarkeit:** Silhouette muss auf 50+ Studs Distanz eindeutig sein; Fähigkeit an der Form erkennbar
- **Teamfarben:** siehe Vorschlag unten (noch nicht bestätigt) – als Akzentfläche an jedem Charakter/Equipment
- **Palette:** siehe Vorschlag unten (noch nicht bestätigt)
- **Formsprache:** Keile, Pfeilspitzen, gestreckte Tropfen – siehe [Formsprache](#formsprache-für-alle-assets)
- **Technik:** Waffen/Equipment ≤ 2'000 Tris, Props ≤ 5'000 Tris, Texturen 512×512 (max. 1024)
- **Verboten:** Schrift auf Texturen, reale Logos, Symbole mit politischer/religiöser Bedeutung

## Leitidee: „Comic im Wind“

Kick Ascendants sieht aus wie ein handgezeichneter Action-Comic, der sich bewegt: kräftige Formen, harte
Licht/Schatten-Kanten, Tusche als Akzent, viel Himmel und Luft. Alles soll auf einem Handy-Bildschirm in Bewegung in
unter einer halben Sekunde lesbar sein. **Lesbarkeit schlägt Detail, immer.**

## Formsprache (für alle Assets)

- **Grundformen:** Keile, Pfeilspitzen, gestreckte Tropfen. Die Richtung zeigt immer nach vorne oder oben (Thema
  Aufstieg, Tempo).
- **Kontrast der Formen:** grosse ruhige Flächen + wenige scharfe Spitzen. Keine gleichmässig verteilten Details.
- **Leichte Asymmetrie und Schräglage** (5–15°) statt perfekter Symmetrie, damit alles „im Wind“ wirkt.
- **Kanten:** harte Fasen statt Rundungen; wo rund, dann bewusst gross und weich (Wolken, Kristall-Fassungen).
- **Verhältnis 70/20/10:** 70 % Grundfarbe, 20 % Schattenton, 10 % Akzent (Teamfarbe oder Kristallfarbe).

## Material und Shading

- **Cel-Shading:** genau zwei Helligkeitsstufen pro Farbe (Licht, Schatten), harte Grenze, kein Verlauf.
- **Texturen:** Volltonflächen, höchstens eine dezente Pinsel-Struktur. Halftone-Punkte und Tusche-Striche nur als
  Akzent an Kanten oder in Schattenzonen, nie flächig.
- **Konturen:** dunkle Tusche-Kontur `#1E1F24` an Silhouetten wichtiger Objekte (Charaktere, Kristalle, Horte,
  interaktive Objekte). Umgebung ohne Kontur, damit Spielrelevantes heraussticht.
- **Verboten:** kein Neon, kein Glühen, kein Bloom, keine Reflexionen, kein Metall-Glanz.
- **Materialien in Studio:** SmoothPlastic oder flache SurfaceAppearance-Farbtexturen.
- **Licht:** eine klare Sonnenrichtung pro Karte, kräftige Schlagschatten, helle Atmosphäre.

## Farb-Hierarchie (wer darf wie laut sein)

1. **Teamfarben** (Blau/Orange, Zuordnung **offen**, GDD F8): nur an Spielern, Team-Effekten, Horten, Team-UI.
2. **Kristallfarbe** (**offen**, A-003): nur an Kristallen und kristallbezogener UI. Muss neutral zu beiden Teams sein.
3. **Gefahr/Warnung:** ein einziges Signal-Magenta `#FF3D7F` für Schaden, Warnungen, „Hort wird angegriffen“.
   (**Vorschlag, offen** – bitte bestätigen; im Farbsehschwäche-Simulator gegen Orange prüfen.)
4. **Umgebung:** entsättigt, hell, kühl – Himmel, Weiss, Kühlgrau, gedämpftes Grün/Sand/Stein. Die Umgebung ist nie
   gesättigter als die Teamfarben.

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

## Umgebung (Inseln, Ringmauer, Landmarken)

- **Schwebende Inseln:** flache Oberseite (spielbar), unten zerklüftet und spitz zulaufend. Oberseite hell und ruhig,
  Unterseite eine Stufe dunkler.
- **Landmarken:** je Karte 2–3 unverwechselbare Silhouetten, die man aus jeder Richtung erkennt (Orientierung beim
  Fliegen). Eigene Formen, keine realen Gebäude.
- **Wolken:** flache, gezackte Comic-Formen in Weiss/Kühlgrau (wie die Effekt-Palette), keine Volumenwolken.
- **Weite Sicht:** Hintergrund aufgehellt und blau gestaffelt, damit Spieler davor dunkel und klar stehen.

## Charaktere und Ausrüstung

- **Silhouette zuerst:** Jeder Charakter muss als schwarze Fläche auf 50 Studs erkennbar sein. Rolle an der Form: Tank
  breit und schwer, Jäger schmal und gestreckt, Unterstützer mit auffälligem Rücken-Element.
- **Antriebsquelle** sichtbar an Füssen/Unterschenkeln (das Spiel dreht sich um Tritte und Schub).
- **Teamfarbe** als klar abgegrenzte Akzentfläche an Torso und Antrieb, mindestens 15 % der sichtbaren Fläche.
- Keine Schrift, keine Zahlen, keine Embleme mit realer Bedeutung auf Kleidung oder Ausrüstung.

## UI-Stil

- **Grundform:** schräge Parallelogramme (Neigung 8–12°) statt Rechtecke – Leisten, Buttons, Panels.
- **Panels:** Vollton `#1E1F24` mit 85–90 % Deckkraft, 2–3 px Kontur in Weiss oder Teamfarbe, harter Schlagschatten
  4 px nach rechts unten. Kein Blur, keine Verläufe, keine Glas-Effekte.
- **Schrift:** Überschriften und grosse Zahlen in einer kräftigen, comic-artigen Display-Schrift aus den
  Roblox-Standardschriften; Fliesstext und kleine Zahlen in einer gut lesbaren fetten Sans-Schrift. Konkrete Schriften
  **offen**, siehe [Schrift-Vorschlag](#schrift-vorschlag-offen).
- **Zahlen** haben immer eine dunkle Kontur (`UIStroke`), damit sie auf hellem Himmel lesbar bleiben.
- **Teamfarbe in der UI** nur für Teamscores, eigene Leisten und Team-Markierungen. Warnungen in Signal-Magenta.
- **Animation:** UI folgt dem Pose-Takt. Einblenden mit kurzem Überschwingen (Skalierung 0 → 1,1 → 1 in 2–3 Takten),
  Zahlenwechsel mit kurzem „Punch“ (1,2 → 1). Kein weiches Faden über 0,2 s.
- **Treffer-Feedback:** kurzer Comic-Akzent (Halftone-Burst oder gezackter Rahmen). Text-Ausrufe nur als `TextLabel`,
  nie in Texturen eingebacken.
- **Icons:** flache zweitönige Piktogramme mit Tusche-Kontur, auf 48 px eindeutig lesbar, ein Motiv pro Icon, keine
  Schrift im Icon.
- **Mobile:** Touch-Ziele mindestens 44 × 44 px (bei `ReferenceHeight`), Abstand zwischen Buttons mindestens 12 px,
  Daumenzonen (links unten, rechts unten) frei von Info-UI. Querformat zuerst (Widerspruch zum Hochkant-Test in der
  UI-Leitlinie bleibt **offen**, siehe GDD).

### Schrift-Vorschlag (offen)

> **VORSCHLAG (2026-12-17) – ein Mensch entscheidet.** Alle genannten `Enum.Font`-Werte sind in unserem Studio
> vorhanden. Umlaute und Ziffern wurden mit einer Schriftprobe angesehen, noch nicht im HUD auf einem Handy.

| Variante | Überschriften, grosse Zahlen | Fliesstext, kleine Zahlen | Wirkung |
|---|---|---|---|
| **1 (empfohlen)** | `Enum.Font.Bangers` | `Enum.Font.BuilderSansBold` | schräg und schmal, passt zu Parallelogrammen und Tempo |
| 2 | `Enum.Font.LuckiestGuy` | `Enum.Font.BuilderSansBold` | sehr fett und breit, braucht mehr Platz; zeigt „ß“ als „SS“ |
| 3 | `Enum.Font.FredokaOne` | `Enum.Font.GothamBold` | rund und freundlich, passt weniger zu harten Kanten |

- `Bangers` und `LuckiestGuy` zeigen nur Grossbuchstaben: für kurze Überschriften gut, für Sätze nicht.
- Bei beiden sind die Ziffern verschieden breit. Timer und Punktestände brauchen eine feste Breite pro Feld, sonst
  springt der Text.
- Das bestehende HUD nutzt überall `GothamBold`. Die Umstellung wäre ein eigener Task.

## Stil-Prompt für Bildgenerierung (für den asset-designer)

Der asset-designer setzt diesen Block **wörtlich** vor jede Asset-Beschreibung:

```text
Stylized comic-book cel-shaded game asset, flat color fills with exactly two tones (light and shadow) separated by a hard edge, bold dark ink outline (#1E1F24), sparse halftone dot accents in shadow areas, wedge and arrowhead shapes leaning forward, slight asymmetry, clean readable silhouette, no gradients, no glow, no bloom, no metallic reflections, no text, no letters, no logos, plain light grey background, centered, orthographic three-quarter view.
```

- **Dazu immer:** Funktion des Assets, Teamfarbe nur falls im Brief verlangt, Hinweis „readable at small size“.
- **Verbot:** keine Namen von Spielen, Studios, Künstlern oder Franchises im Prompt.

## Prüfliste für jedes Asset und jede UI

Gehört in jeden Asset-Brief und in jedes Asset- oder UI-Review.

- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?

## Offene Entscheidungen

Entscheiden Patrick und Fabian. Bis dahin gelten die Werte oben nur als Vorschlag.

- [ ] **S1 – Teamzuordnung (GDD F8/M5):** Welches Team ist Blau, welches Orange?
- [ ] **S2 – Kristallfarbe (A-003):** neutral zu beiden Teams. Bisherige Vorschläge: Violett `#B48CFF`, Gold `#FFE07A`
      (oben) oder Magenta/Pink (GDD M5). Magenta/Pink würde mit dem Signal-Magenta (S3) kollidieren.
- [ ] **S3 – Signal-Magenta `#FF3D7F`:** als einzige Warnfarbe bestätigen, vorher im Simulator gegen Orange prüfen.
- [ ] **S4 – Schriften:** Variante 1, 2 oder 3 aus dem Schrift-Vorschlag.
- [ ] **S5 – Querformat:** nur quer, oder weiterhin auch hochkant prüfen? Der GDD enthält beides.

**Rechenhilfe zu S1–S3** (Farbabstand CIE76 mit simulierter Farbsehschwäche, grösser = besser unterscheidbar; ersetzt
die Sichtprüfung im Simulator nicht):

| Paar | normal | Protanopie | Deuteranopie | Tritanopie |
|---|---|---|---|---|
| Blau / Orange | 141 | 131 | 146 | 93 |
| Signal-Magenta / Orange | 72 | 76 | 54 | 29 |
| Signal-Magenta / Blau | 96 | 58 | 93 | 119 |
| Kristall Violett / Blau | 27 | 14 | 27 | 35 |
| Kristall Gold / Orange | 48 | 28 | 26 | 49 |

### Widersprüche zu bestehenden Briefs und Code (offen)

Beim Zusammenführen aufgefallen, hier bewusst **nicht** entschieden:

- [ ] **S6 – Leuchten:** „Kein Neon, kein Glühen“ widerspricht A-003 (Leuchtfläche erwünscht), A-007 (Leuchten innen)
      und A-009 (Leuchtfeuer-Kopf auf 600 Studs sichtbar, Neon). Im Code nutzen Kristalle, Leuchtfeuer, Hort-Abwehr
      und die Torzeichen mit Kernfeuer (T-052) heute Neon. Ausnahmen zulassen oder umbauen?
- [ ] **S7 – Teamfarbe in der Umgebung:** Leuchtfeuer (T-043) und Torzeichen (T-052) tragen Teamfarbe zur Orientierung,
      stehen aber nicht in der Farb-Hierarchie. Als Ausnahme aufnehmen?
- [ ] **S8 – Reichweite des Stil-Prompts:** Kontur, hellgrauer Hintergrund und Dreiviertel-Ansicht passen zu
      Einzelobjekten. Umgebung soll keine Kontur haben, und Icons, Flipbooks und Kacheltexturen brauchen transparenten
      Hintergrund bzw. gerade Ansicht. Eigene Prompt-Varianten anlegen?
- [ ] **S9 – Ringmauer:** Die Vorgabe „verwitterter Beton mit Moos, Flechten, Ranken, Feuchtespuren“ (GDD M19) ist
      detailreicher und dunkler als „hell, ruhig, höchstens eine dezente Pinsel-Struktur“. Wie stark vereinfachen?
- [ ] **S10 – Wolken:** „gross und weich“ (Formsprache) oder „flach und gezackt“ (Umgebung, Effekt-Palette)?
- [ ] **S11 – Warnfarbe in Effekten:** Die Effekt-Palette verbietet weitere Sättigungsspitzen und hält Impact
      schwarz/weiss. Gilt Signal-Magenta für Schaden nur in der UI oder auch in Welt-Effekten?
