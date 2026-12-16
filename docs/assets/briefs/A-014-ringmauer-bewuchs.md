# A-014: Ringmauer – Bewuchs und Verwitterung (Overlays)

- **Status:** Brief fertig (Funktion und Technik). **Konzeptstart wartet auf Stil-Entscheidung** (GDD M19, M5/F8,
  `docs/design/STYLE.md`) und auf ein erstes Konzept von A-012 (Oberfläche).
- **Verwendet in:** T-046 bzw. ein späterer Optik-Task für die Ringmauer
- **Zugehörig:** A-012 (Oberfläche), A-013 (Bauteile)

## Spielfunktion
Die Mauern der „Ringmauer“ sind 220 Studs hoch und viele hundert Studs lang. Damit sie nicht wie eine endlose,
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
Im Spiel: kein eigener Begriff. Assetnamen: `Ringwall_Vines_S`, `Ringwall_Vines_M`, `Ringwall_Vines_L`,
`Ringwall_Moss_Patch`, `Ringwall_Moss_Band`, `Ringwall_Damp_Streak`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, wenige grosse Farbflächen. Palette **offen (GDD M5,
M19)**. Eigener Entwurf ausschliesslich aus diesem Brief, keine Referenzbilder.

## Technische Vorgaben
| Asset | Form | Grösse (Studs) | Budget |
|---|---|---|---|
| `Ringwall_Vines_S/M/L` | Mesh-Karten (wenige gebogene Flächen mit Alpha) | Breite 6–14, Länge 20 / 45 / 75 | ≤ 120 Tris je Stück |
| `Ringwall_Moss_Patch` | Decal (Alpha) | Fläche ≈ 10 × 10 bis 20 × 20 | Textur ≤ 512 × 512 |
| `Ringwall_Moss_Band` | Decal, waagrecht kachelnd | Höhe ≈ 8–15, Länge kachelnd | Textur ≤ 512 × 256 |
| `Ringwall_Damp_Streak` | Decal (Alpha) | Breite 2–6, Länge 15–60 | Textur ≤ 256 × 512 |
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
