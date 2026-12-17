# A-104: Smear und Nachbild (Haken-Streifen, Kehre-Bogen)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-117 (Haken-Nachbild), T-120 (Kehre-Bogen); eingebaut in T-123. Ersetzt den Teil „Hakenstoss“
  aus A-001.
- **Stil-Rahmen:** `docs/design/STYLE.md` und GDD „Movement-Animation & VFX“, Stilregeln (Smear-Takt)

## Spielfunktion
1. **Haken-Nachbild:** Eine Figur weicht blitzschnell zur Seite (oder nach vorn/hinten/oben/unten) aus. Für zwei
   Bilder (ca. 0,17 s) bleibt entlang des Wegs ein verwischter Streifen in Körperbreite stehen – als hätte der
   Zeichner die Bewegung mit einem trockenen Pinsel durchgezogen.
2. **Kehre-Bogen:** Eine Figur dreht sich in 0,2 s um 180°. Ein halbkreisförmiger Wisch-Streifen um die Figur zeigt
   die Drehung, ebenfalls zwei Bilder lang.

## Lesbarkeit im Spiel
- Auf 50+ Studs muss klar sein: „ausgewichen, und zwar dorthin“ bzw. „hat sich umgedreht“.
- Muss sich in der Form klar vom Tempo-Streifen (A-103) und vom Antriebsstoss (A-101) unterscheiden:
  breit, kurz, mit ausfasernden Pinselenden und Lücken (trockener Pinsel), statt schmal und lang.
- In Teamfarbe einfärbbar.
- Darf die Figur selbst nicht überdecken: der Streifen beginnt hinter der Figur.

## Stil
- Trockenpinsel-Wisch: dichte Fläche am Anfang, zum Ende hin in einzelne parallele Striche aufgefasert.
- Zweitönig: helle Fläche + dunklere Schattenkante entlang einer Seite, harte Grenze; optional ein dünner
  Tusche-Strich (`#1E1F24`) an der Vorderkante.
- Sparsamer Halftone-Akzent in der Schattenkante erlaubt.
- Kein Glühen, keine Unschärfe, keine Schrift, keine Symbole.

## Unser Name
„Nachbild“ und „Kehre-Bogen“; Assetnamen `DashSmear`, `TurnArc`.

## Farben und Thema (entschieden 2026-12-17)
- Teamfarben wie A-101, Effekt-Palette „Smear“ in STYLE.md gilt. Tusche-Strich `#1E1F24` ausdrücklich verlangt.

**Prompt-Ergänzung** (direkt nach dem Stil-Prompt aus STYLE.md, hat Vorrang, siehe STYLE.md S8): `flat 2D effect sprite sheet, straight front view, transparent background instead of grey, no ink outline unless this brief asks for one, no three-quarter view`.

## Technische Vorgaben
- `DashSmear`: 2 Bilder als 2 × 1 nebeneinander in 1024 × 512 px (Bild 512 × 512), Bewegungsrichtung im Bild nach
  **rechts** (Start links). Weiss + Grau auf transparent (wird eingefärbt), Tusche-Strich als **separate** Datei
  `DashSmear_Ink` (nicht eingefärbt), deckungsgleich.
- `TurnArc`: 2 Bilder als 2 × 1, 1024 × 512 px, Halbkreis mit Öffnung nach unten, Drehrichtung im Uhrzeigersinn
  (das Spiel spiegelt für die Gegenrichtung).
- Harte Alphakanten.
- Grösse im Spiel: Nachbild ca. 2 Studs breit, bis 28 Studs lang (wird gestreckt – Pinselstruktur muss das vertragen);
  Bogen ca. 6 Studs Durchmesser.
- Ablage: `assets/pending/A-104/` mit Notiz und Vorschau in Blau und Orange vor hellem und dunklem Hintergrund.
- Kein Upload zu Roblox (macht ein Mensch nach ip-checker-Prüfung und Freigabe).

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
