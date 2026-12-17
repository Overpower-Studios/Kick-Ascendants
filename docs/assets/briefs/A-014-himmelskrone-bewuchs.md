# A-014: Himmelskrone – Bewuchs und Verwitterung (Overlays)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-046 bzw. ein späterer Optik-Task für die Himmelskrone
- **Zugehörig:** A-012 (Oberfläche), A-013 (Bauteile)

## Spielfunktion
Die Mauern der „Himmelskrone“ sind 220 Studs hoch und viele hundert Studs lang. Damit sie nicht wie eine endlose,
gleichförmige Fläche wirken, kommen sparsam verteilte Overlays darauf: herabhängende Ranken, Moos- und
Flechtenflächen, Feuchtigkeitsspuren. Sie brechen die Kachelung des Materials (A-012), geben jedem Gangabschnitt
etwas Wiedererkennbares und erzählen „alt, feucht, verlassen“. Spielerisch haben sie **keine** Funktion: keine
Kollision, keine Deckung, kein Einfluss auf Kamera oder Zielerfassung.

## Gewünschte Anmutung (eigene Beschreibung, Vorgabe Fabian)
- **Ranken:** von der Mauerkrone oder von Vorsprüngen herabhängende Vorhänge aus Ranken und Blättern, unterschiedlich
  lang (kurz bis etwa ein Drittel der Mauerhöhe), unten ausfransend.
- **Moos und Flechten:** unregelmässige Flächen, die Fugen und Kanten folgen; in Bodennähe ein dichteres Band.
- **Feuchtigkeitsspuren:** dunkle, senkrechte Laufspuren unter Kanten, Fugen und Nischen.
- Stilisiert, gemalte Flächen statt Einzelblatt-Realismus.

## Lesbarkeit im Spiel
- **Tore und Fenster bleiben frei:** Overlays halten ≥ 4 Studs Abstand zu jeder Tor- und Fensterkante und decken
  keine Akzent-Slots/Torzeichen (A-013, T-052) ab.
- **Nichts darf wie eine Öffnung oder ein Weg aussehen:** keine dunklen, hochkant-rechteckigen Flecken, keine
  Pfeil- oder Linienformen, die eine Richtung vorgeben.
- **Ruhig:** Grün- und Brauntöne entsättigt, nie in der Nähe einer Teamfarbe, nicht heller als die Spieler.
  Spieler und Kristalle vor einer bewachsenen Fläche müssen klar erkennbar bleiben.
- **Ranken bewegen sich höchstens leicht** (optional, per Code), keine flackernden Effekte.
- Keine Formen, die als Zeichen, Buchstaben oder Symbole gelesen werden können.

## Name
Im Spiel: kein eigener Begriff. Assetnamen: `SkyCrown_Vines_S`, `SkyCrown_Vines_M`, `SkyCrown_Vines_L`,
`SkyCrown_Moss_Patch`, `SkyCrown_Moss_Band`, `SkyCrown_Damp_Streak`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, wenige grosse Farbflächen. Palette entschieden (siehe unten). Eigener Entwurf ausschliesslich aus diesem Brief, keine Referenzbilder.

## Farben und Thema (entschieden 2026-12-17)
- **Thema „Steinruine“** (GDD M19): Moos `#8DB86A` / `#5F8A48`, Ranken `#4E7240` / `#36532C`, Feuchtespuren im dunklen
  Stein `#8A8478` / `#66615A`.
- Flächige Blattgruppen in zwei Tönen, keine Einzelblätter, keine Kontur.
- **Reihenfolge:** erst nach einem ersten Konzept von A-012.

**Prompt-Ergänzung** (direkt nach dem Stil-Prompt aus STYLE.md, hat Vorrang, siehe STYLE.md S8): `flat 2D texture, straight front view, transparent background instead of grey, no ink outline, no three-quarter view, seamless where the brief asks for it`.

## Technische Vorgaben
| Asset | Form | Grösse (Studs) | Budget |
|---|---|---|---|
| `SkyCrown_Vines_S/M/L` | Mesh-Karten (wenige gebogene Flächen mit Alpha) | Breite 6–14, Länge 20 / 45 / 75 | ≤ 120 Tris je Stück |
| `SkyCrown_Moss_Patch` | Decal (Alpha) | Fläche ≈ 10 × 10 bis 20 × 20 | Textur ≤ 512 × 512 |
| `SkyCrown_Moss_Band` | Decal, waagrecht kachelnd | Höhe ≈ 8–15, Länge kachelnd | Textur ≤ 512 × 256 |
| `SkyCrown_Damp_Streak` | Decal (Alpha) | Breite 2–6, Länge 15–60 | Textur ≤ 256 × 512 |
- Alle Teile: `CanCollide`, `CanQuery`, `CanTouch` false, `CastShadow` false (Ranken optional mit Schatten, wenn das
  Budget es erlaubt).
- Mengen im Level (Höchstwerte): 60 Rankenstücke, 80 Moos-Decals, 120 Feuchte-Decals. Verteilt über beide
  Kartenhälften gespiegelt.
- Ranken-Mesh: Pivot oben am Aufhängepunkt, liegt ≤ 1 Stud vor der Mauerfläche.
- Texturen mit Alpha-Kanal, ohne harte Pixelkanten im Alpha, damit sie aus der Nähe nicht flimmern.
- Keine Schrift, keine Logos, keine Symbole mit Bedeutung. Roblox-Moderation beachten.

## Hinweis für den ip-checker
Zusätzlich zum üblichen Vergleich: Bitte auch auf Ähnlichkeit zu bekannten Labyrinth-Kulissen aus Film und Fernsehen
prüfen (Gesamteindruck aus Rankenvorhängen auf hohen Mauern). Der asset-designer muss dazu nichts nachsehen.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
