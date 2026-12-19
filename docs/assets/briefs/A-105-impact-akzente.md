# A-105: Impact-Burst und Bild-Akzente (Halftone, Tusche-Striche)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-121 (harte Landung; später Kick-Treffer im Kampf-Feature); eingebaut in T-123.
- **Stil-Rahmen:** `docs/design/STYLE.md` und GDD „Movement-Animation & VFX“, Stilregeln (Impact-Takt) und
  Lesbarkeitsregeln

## Spielfunktion
1. **Impact-Burst (Welt):** Ein gezeichneter Aufprall-Stern an der Stelle eines harten Aufpralls (Landung aus dem
   Sturzflug, später ein Treffer). Für alle Spieler sichtbar, 3 Bilder lang (ca. 0,25 s).
2. **Bild-Akzent (Bildschirm, nur eigener Spieler):** Für 2 Bilder erscheinen kräftige Tusche-Striche vom Bildrand
   zur Mitte, die den Aufprall betonen. Kein grelles Aufblitzen.
3. **Halftone-Raster:** kleines, kachelbares Punktraster, das sparsam als Akzent in Schattenflächen anderer
   Effekte genutzt werden kann.

## Lesbarkeit im Spiel
- **Teamneutral:** nur Schwarz und Weiss, damit ein Treffer nicht nach einem Team aussieht.
- Impact-Burst: auf 50+ Studs als „hier hat es gekracht“ lesbar, aber höchstens 10 Studs gross, damit er die
  beteiligten Figuren nicht verdeckt; die Mitte des Sterns ist offen (die Figur bleibt sichtbar).
- Bild-Akzent: freie Bildmitte (Kreis mit ca. 45 % der halben Bilddiagonale komplett transparent). Keine
  vollflächige helle Fläche – Rücksicht auf lichtempfindliche Spieler.

## Stil
- Strahlenkranz aus spitzen, unregelmässig langen Zacken; zweitönig: weisse Zacken mit schwarzem Rand, dahinter
  versetzt schwarze Zacken. Harte Kanten, kein Glühen, keine Verläufe.
- Bild-Akzent: dicke, nach innen spitz zulaufende Tusche-Striche, unregelmässig.
- Halftone: gleichmässige runde Punkte, Raster ohne erkennbares Muster oder Motiv.
- Keine Schrift (auch keine Lautmalerei), keine Symbole.

## Unser Name
„Impact-Burst“, „Bild-Akzent“, „Halftone-Raster“; Assetnamen `ImpactBurst`, `ImpactScreenAccent`, `HalftoneTile`.

## Farben und Thema (entschieden 2026-12-17)
- Effekt-Palette „Impact“ in STYLE.md gilt: `#FFFFFF` und `#111216`, teamneutral. Schwarzer Rand ausdrücklich verlangt.

**Prompt-Ergänzung** (direkt nach dem Stil-Prompt aus STYLE.md, hat Vorrang, siehe STYLE.md S8): `flat 2D effect sprite sheet, straight front view, transparent background instead of grey, no ink outline unless this brief asks for one, no three-quarter view`.

## Technische Vorgaben
- `ImpactBurst`: Flipbook **2 × 2** (4 Bilder, das Spiel nutzt 3 + leer), 1024 × 1024 px (Bild 512 × 512), Farben
  `#FFFFFF` und `#111216`, nicht eingefärbt.
- `ImpactScreenAccent`: 2 Varianten als 2 Dateien je 1024 × 1024 px (Roblox-Obergrenze 1024), schwarz auf
  transparent, freie Mitte wie oben; muss auf 16:9 und Hochformat gestreckt funktionieren.
- `HalftoneTile`: 128 × 128 px, nahtlos kachelbar, schwarz auf transparent.
- Harte Alphakanten.
- Ablage: `assets/pending/A-105/` mit Notiz und Vorschau vor hellem und dunklem Hintergrund.
- Kein Upload zu Roblox (macht ein Mensch nach ip-checker-Prüfung und Freigabe). Moderation beachten: Der
  Strahlenkranz darf nicht wie ein bekanntes Symbol wirken.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
