# Stil-Bibel (Assets und UI)

Von den Menschen festgelegt. Beschreibt **unseren** Look, ohne Bezug auf andere Spiele.
Gilt für alle Assets, Effekte und die gesamte UI. Verbindlich ist zusätzlich `docs/IP-RICHTLINIE.md`.
Offene Punkte sind als **offen** markiert und stehen gesammelt unter [Offene Entscheidungen](#offene-entscheidungen).

## Kurzrahmen

- **Grundstil:** stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen
- **Lesbarkeit:** Silhouette muss auf 50+ Studs Distanz eindeutig sein; Fähigkeit an der Form erkennbar
- **Teamfarben (entschieden):** Team A Blau `#2F80FF`, Team B Orange `#FF8A1E` – als Akzentfläche an jedem
  Charakter/Equipment
- **Kristall (entschieden):** helles Violett `#B48CFF`, Schatten `#7A55D6`
- **Palette (entschieden):** Effekte, Umgebung und UI, siehe [Farben](#teamfarben-und-effekt-palette)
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

1. **Teamfarben** (Team A Blau, Team B Orange, entschieden): nur an Spielern, Team-Effekten, Horten, Team-UI.
2. **Kristallfarbe** (helles Violett `#B48CFF` / `#7A55D6`, entschieden): nur an Kristallen und kristallbezogener UI. Muss neutral zu beiden Teams sein.
3. **Gefahr/Warnung:** ein einziges Signal-Magenta `#FF3D7F` für Schaden, Warnungen, „Hort wird angegriffen“.
   (**Vorschlag, offen** – siehe S3; Ergebnis der Simulation unter [Farbprüfung](#farbprüfung).)
4. **Umgebung:** entsättigt, hell, kühl – Himmel, Weiss, Kühlgrau, gedämpftes Grün/Sand/Stein. Die Umgebung ist nie
   gesättigter als Teamfarben oder Kristall. Paletten je Karte: [Umgebungspaletten](#umgebungspaletten).

## Teamfarben und Effekt-Palette

> **Status: entschieden** (Fabian, 2026-12-17; GDD F8, M5). Der frühere Widerspruch zu M5 ist aufgelöst.

### Teamfarben

| Team | Farbe | Hauptton | Hell (Kern/Glanz) | Dunkel (Schatten) |
|---|---|---|---|---|
| A | Blau | `#2F80FF` (47, 128, 255) | `#9CC4FF` | `#1B4699` |
| B | Orange | `#FF8A1E` (255, 138, 30) | `#FFC48A` | `#A34E00` |

Code und Effekte lesen die Farbe weiterhin aus dem Team und legen selbst keine Zuordnung fest.

Warum diese zwei:
- **Blau gegen Orange** bleibt bei den häufigen Farbsehschwächen (Rot-Grün, auch Blau-Gelb leicht eingeschränkt)
  unterscheidbar. Rot gegen Grün oder Rot gegen Blau (dunkles Rot wirkt bei Protanopie fast schwarz) ist schlechter.
- **Helligkeit unterscheidet zusätzlich:** Orange ist heller als Blau. Auch in Graustufen bleiben die Teams
  unterscheidbar. Simulation siehe [Farbprüfung](#farbprüfung).
- Beide sind kräftig genug, um vor blauem Himmel bzw. grau-grünen Inseln zu stehen. Blau vor Himmel ist die
  kritischere Kombination: Effekte des blauen Teams deshalb immer mit hellem Kern **und** dunklem Rand (gilt
  sinnvollerweise für beide Teams gleich).

### Kristallfarbe

| Licht | Schatten | Kontur |
|---|---|---|
| `#B48CFF` (180, 140, 255) | `#7A55D6` (122, 85, 214) | `#1E1F24` |

Violett kippt bei Rot-Grün-Schwäche Richtung Blau. Der Kristall muss deshalb **an Form und Kontur** erkennbar sein, nie
nur an der Farbe (siehe [Farbprüfung](#farbprüfung) und Brief A-003).

Der Code nutzt noch Platzhalter (Teams Rot/Blau, Kristall Cyan). Die Umstellung macht Task T-053.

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

## Umgebungspaletten

> **Status: entschieden** (Fabian, 2026-12-17). Je Farbe genau zwei Stufen (Licht / Schatten) mit harter Kante.

### Kreuzwind – Thema „Windmühlen-Archipel“
Grüne Inseln, Windräder aus hellem Holz und Segeltuch als Landmarken. Sonniger Mittag, Sonne steil von schräg oben.

| Element | Licht | Schatten |
|---|---|---|
| Gras | `#9FD67A` | `#6FA857` |
| Erde, Wege | `#D9C7A3` | `#A8936E` |
| Fels, Inselunterseite | `#8C8579` | `#6B655C` |
| Holz | `#C9A27A` | `#946F4D` |
| Segeltuch | `#F4EFE3` | `#CFC6B4` |
| Wolken | `#FFFFFF` | `#C9CED6` |

Himmel oben `#7EC8F2`, Horizont `#D8EEF8`, Sonnenlicht `#FFF6E0`.

### Himmelskrone – Thema „Steinruine“
Code-ID `SkyCrown`, früherer Arbeitsname „Ringmauer“. Alte, verwitterte Steinruine mit Moos und Ranken,
Spätnachmittag. Bewusster Kontrast zur grünen, hellen Kreuzwind-Karte.

| Element | Licht | Schatten |
|---|---|---|
| Heller Stein | `#E3DED3` | `#B3AC9E` |
| Dunkler Stein, Fundament | `#8A8478` | `#66615A` |
| Moos | `#8DB86A` | `#5F8A48` |
| Ranken | `#4E7240` | `#36532C` |
| Wolken | `#FFFFFF` | `#C9CED6` |

Himmel oben `#A9C9E8`, Horizont `#F1E6D6`, Sonnenlicht `#FFE9C7` (warm, aber blasser als Team-Orange).

### Regel für beide Karten
- Keine Umgebungsfarbe ist gesättigter als Teamfarben oder Kristall.
- Kein Orange-, Blau- oder Violett-Ton in grossen Umgebungsflächen. Der Himmel ist mit den Werten oben festgelegt.

## Umgebung (Inseln, Himmelskrone, Landmarken)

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

### UI-Palette

> **Status: entschieden** (Fabian, 2026-12-17), ausser der Warnfarbe.

| Zweck | Farbe |
|---|---|
| Panel | `#1E1F24`, 85–90 % Deckkraft |
| Text, Kontur | `#FFFFFF` |
| Sekundär | `#C9CED6` |
| Teamscores, eigene Leisten, Team-Markierungen | Teamfarben (A Blau, B Orange) |
| Kristall-UI | Kristall-Violett `#B48CFF` / `#7A55D6` |
| Warnung | Signal-Magenta `#FF3D7F` – **Vorschlag, offen** (S3) |

### Regeln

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

## Farbprüfung

Gerechnet am 2026-12-17 mit simulierter Farbsehschwäche (Modell Machado 2009, volle Ausprägung). Erste Zahl:
Farbabstand CIE76 (grösser = besser, unter etwa 20 in Bewegung kritisch – eigener Richtwert). In Klammern: Unterschied
der Helligkeit L*. Ersetzt den Blick auf das fertige Asset im Spiel nicht.

| Paar | normal | Protanopie | Deuteranopie | Tritanopie |
|---|---|---|---|---|
| Team-Blau / Team-Orange | 141 | 131 | 146 | 93 |
| Kristall `#B48CFF` / Team-Blau | 27 (11) | **14 (7)** | 27 (13) | 35 (7) |
| Kristall-Schatten / Team-Blau | 27 (9) | **12 (11)** | **15 (7)** | 30 (12) |
| Kristall / Team-Hellblau `#9CC4FF` | 44 (12) | 26 (14) | 20 (11) | 32 (12) |
| Signal-Magenta / Kristall | 72 (8) | 48 (17) | 69 (3) | 86 (13) |
| Signal-Magenta / Team-Orange | 72 (11) | 76 (14) | 54 (10) | 29 (11) |
| Signal-Magenta / Team-Blau | 96 (3) | 58 (10) | 93 (10) | 119 (6) |
| Team-Hellblau / Himmel Kreuzwind | **14 (1)** | **6 (0)** | **5 (1)** | **12 (1)** |

Folgen:
- **Kristall gegen Team-Blau:** Bei Protanopie wird Violett blau, und der Kristall ist nur wenig heller. Die Forderung
  „deutlich heller als `#2F80FF`“ ist **nicht erfüllt**. Ein helleres Violett löst es nicht: `#D6B8FF` hat zwar Abstand
  38 zu Team-Blau, aber nur noch 2 zu Team-Hellblau und 7 zum Himmel. Form und Kontur müssen den Unterschied tragen.
- **Signal-Magenta:** zu Kristall und Team-Orange gut trennbar, am knappsten gegen Orange bei Tritanopie. Bei
  Protanopie und Deuteranopie wird es aber grau bis oliv und verliert die Signalwirkung. Warnungen brauchen deshalb
  immer zusätzlich Symbol, Form oder Bewegung.
- **Team-Hellblau vor Himmel:** ohne dunklen Rand fast unsichtbar. Effekte und Markierungen des blauen Teams brauchen
  immer Team-Dunkel oder die Tusche-Kontur.

## Offene Entscheidungen

**Entschieden am 2026-12-17 (Fabian):**
- [x] **S1 – Teamzuordnung (GDD F8/M5):** Team A Blau, Team B Orange.
- [x] **S2 – Kristallfarbe (A-003):** helles Violett `#B48CFF` / `#7A55D6`.
- [x] **Themen und Umgebungspaletten (GDD M4/M19):** Windmühlen-Archipel und Steinruine „Himmelskrone“.
- [x] **UI-Palette** ausser Warnfarbe.

**Noch offen:**
- [ ] **S3 – Signal-Magenta `#FF3D7F`:** als einzige Warnfarbe bestätigen. Ergebnis der Simulation oben.
- [ ] **S4 – Schriften:** Variante 1, 2 oder 3 aus dem Schrift-Vorschlag.
- [ ] **S5 – Querformat:** nur quer, oder weiterhin auch hochkant prüfen? Der GDD enthält beides.
- [ ] **S6 – Leuchten im Code:** Assets werden nach „kein Neon, kein Glühen“ entworfen. Im Code nutzen Kristalle,
      Leuchtfeuer, Hort-Abwehr und die Torzeichen mit Kernfeuer (T-052) heute Neon. Ausnahmen zulassen oder umbauen?
- [ ] **S7 – Teamfarbe in der Umgebung:** Leuchtfeuer (T-043), Spawn-Plattform (A-008) und Torzeichen (T-052) tragen
      Teamfarbe zur Orientierung, stehen aber nicht in der Farb-Hierarchie. Als Ausnahme aufnehmen?
- [ ] **S8 – Stil-Prompt für Texturen, Icons und Umgebung:** Kontur, grauer Hintergrund und Dreiviertel-Ansicht passen
      nur zu Einzelobjekten. Übergangslösung: Der Block bleibt wörtlich, die betroffenen Briefs nennen eine
      **Prompt-Ergänzung**, die direkt dahinter steht und Vorrang hat. Eigene Prompt-Varianten anlegen?
- [ ] **S9 – Himmelskrone, Grad der Vereinfachung:** Fugen, Moos, Ranken und Feuchtespuren gegen „hell, ruhig, höchstens
      eine dezente Pinsel-Struktur“. Am ersten Konzept von A-012 entscheiden.
- [ ] **S10 – Wolken:** „gross und weich“ (Formsprache) oder „flach und gezackt“ (Umgebung, Effekte)? Die Briefs folgen
      vorerst „flach und gezackt“.
- [ ] **S11 – Warnfarbe in Effekten:** Gilt Signal-Magenta für Schaden nur in der UI oder auch in Welt-Effekten? Die
      Effekt-Palette hält Impact schwarz/weiss.
