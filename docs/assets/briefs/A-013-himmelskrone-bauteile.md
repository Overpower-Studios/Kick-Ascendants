# A-013: Himmelskrone – Bauteile (Stosspfeiler, Laibungen, Mauerkrone, Vorsprünge)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-046 (Mauern), T-052 (Akzent-Slot für Torzeichen)
- **Zugehörig:** A-012 (Oberfläche), A-014 (Overlays)

## Spielfunktion
Die Mauern der „Himmelskrone“ bestehen aus geraden, 16 Studs dicken Mauerteilen. Die Ringe entstehen, indem diese Teile
mit kleinen Knicken (höchstens 10°) aneinandergesetzt werden. Damit das wie eine durchgehende, gebogene Mauer wirkt und
die Mauern monumental aussehen, braucht es wenige wiederkehrende Bauteile:
1. **Stosspfeiler:** schlanke, senkrechte Pfeiler über jedem Stoss zweier Mauerteile. Sie verdecken den Knick und
   gliedern die Mauer in einen ruhigen Rhythmus.
2. **Torlaibung:** Einfassung der Tore (Durchgänge über die volle Höhe, 40 Studs breit, 16 Studs tief). Man soll ein
   Tor aus 150 Studs Entfernung im Gang erkennen.
3. **Fensterlaibung:** Einfassung der Fenster in den Ringmauern (40 × 40 Studs, 16 tief, 100–140 Studs über dem
   Gangboden). Dazu eine **Durchlass-Kante** für die Riegel: Dort ist die Öffnung so breit wie der Gang (56 Studs)
   und 40 hoch; eingefasst wird nur die waagrechte Ober- bzw. Unterkante.
4. **Mauerkrone:** oberer Abschluss jedes Mauerteils. Man sieht sie vom Gang aus gegen den Himmel. Sie zeigt: hier
   ist die Mauer zu Ende, darüber geht es nicht weiter.
5. **Vorsprünge und Nischen:** wenige kleine Unregelmässigkeiten in der Fläche, damit 220 Studs Mauer nicht leer
   wirken.

Ein Deckel-Asset ist **nicht** nötig: Über den Mauerkronen liegt ein unsichtbarer Deckel (GDD M12).

## Lesbarkeit im Spiel
- **Tore müssen auffallen**, Mauerflächen dürfen es nicht. Torlaibungen sind deutlich kräftiger geformt als
  Stosspfeiler (z. B. tiefere Kante, breitere Einfassung).
- **Akzent-Slot an Tor- und Fensterlaibungen:** ein schmaler, senkrechter Streifen (bei Fenstern waagrecht) als
  eigenes Teil, das per Code eingefärbt wird (Teamfarbe der Kartenhälfte oder neutral). Dort sitzen später die
  Torzeichen (1, 2 oder 3 Streifen je nach Ring). Keine Teamfarbe im Modell selbst.
- **Nichts darf wie eine Öffnung aussehen.** Nischen höchstens 2 Studs tief, nicht torähnlich (nicht hochkant und
  dunkel), keine Durchblicke.
- **Kein Hängenbleiben:** Alles, was aus der Mauerfläche ragt, steht höchstens 1,5 Studs vor und ist abgerundet oder
  abgeschrägt. Vorsprünge und Nischen haben **keine** Kollision (die Mauer-Parts darunter kollidieren).
- **Krone als Silhouette:** von unten aus 50–200 Studs gegen hellen Himmel klar lesbar. Ruhige, durchgehende Linie
  mit leichter Gliederung, kein Zinnenkranz mit Durchblicken, keine Spitzen.
- Entsättigt, gleiche Material-Familie wie A-012.

## Name
Im Spiel: **Himmelskrone** (Code-ID `SkyCrown`, früher „Himmelskrone“). Assetnamen: `SkyCrown_JointPillar`, `SkyCrown_GateJamb`,
`SkyCrown_WindowFrame`, `SkyCrown_PassageEdge`, `SkyCrown_Crown`, `SkyCrown_Ledge_S`, `SkyCrown_Niche_S`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen. Thema und Palette entschieden (siehe unten). Monumental und schlicht, eigene Formsprache, keine Referenzbilder.

## Farben und Thema (entschieden 2026-12-17)
- **Thema „Steinruine“** (GDD M19): heller Stein `#E3DED3` / `#B3AC9E`, Fundament und Laibungen dunkler Stein `#8A8478` /
  `#66615A`. Gleiche Material-Familie wie A-012.
- Akzent-Slot im Modell Weiss, der Code färbt ihn (Teamfarbe der Kartenhälfte oder neutral, STYLE.md S7).
- Keine Kontur.
- **Reihenfolge:** erst nach einem ersten Konzept von A-012.

## Technische Vorgaben
| Bauteil | Masse (Studs) | Tri-Budget | Kollision |
|---|---|---|---|
| `SkyCrown_JointPillar` | Breite 4–6, Vorstand ≤ 1,5, Höhe 220 (bzw. aus 2 stapelbaren Teilen) | ≤ 120 | keine |
| `SkyCrown_GateJamb` (eine Seite) | Tiefe 16 (Mauerdicke), Höhe 220, Einfassung ≤ 3 breit, Vorstand ≤ 1,5 | ≤ 400 | keine (Mauer kollidiert) |
| `SkyCrown_WindowFrame` | Öffnung 40 × 40, Tiefe 16, Einfassung ≤ 3 | ≤ 400 | keine |
| `SkyCrown_PassageEdge` | Länge 56, Tiefe 16 (Riegeldicke), Einfassung ≤ 3 | ≤ 150 | keine |
| `SkyCrown_Crown` | Dicke 16 (+ Überstand ≤ 1 je Seite), Höhe ≤ 6, Länge frei skalierbar 18–44 | ≤ 150 | keine |
| `SkyCrown_Ledge_S` / `SkyCrown_Niche_S` | Breite ≤ 8, Höhe ≤ 4, Vorstand ≤ 1,5 bzw. Tiefe ≤ 2 | ≤ 150 | keine |
- **Mauerkrone skalierbar:** Mauerteile sind je nach Ring 18–44 Studs lang. Die Krone muss sich entlang der Länge
  strecken lassen, ohne dass man es sieht (gleichförmiges Profil, keine wiederkehrenden Einzelformen in der Länge).
- Material: bevorzugt dieselben `MaterialVariant`s wie A-012 (kachelnd), sonst Textur ≤ 512 × 512.
- Mengen im fertigen Level (Schätzung): ≈ 360 Stosspfeiler (beidseitig), 36 Torlaibungen, 6 Fensterlaibungen,
  12 Durchlass-Kanten,
  ≈ 200 Kronenstücke, höchstens 60 Vorsprünge/Nischen. Ziel für alle Bauteile zusammen ≤ 120'000 Tris.
- Pivot: Stosspfeiler und Laibungen am Fusspunkt auf der Mauerfläche, Krone mittig auf der Mauer-Oberkante.
- Keine Schrift, keine Logos, keine Symbole mit Bedeutung.

## Hinweis für den ip-checker
Zusätzlich zum üblichen Vergleich: Bitte auch auf Ähnlichkeit zu bekannten Labyrinth-Kulissen aus Film und Fernsehen
prüfen (vor allem Proportion hoher Mauern zu schmalen Toren, Torform, Kronenabschluss). Der asset-designer muss dazu
nichts nachsehen.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
