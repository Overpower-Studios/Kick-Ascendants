# A-102: Comic-Wolken (Rauch, Staub, Stosswolken – Flipbook-Texturen)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-115 (Baustein „Puff“), T-116 (kleine Wolke beim Abheben), T-119 (Staub bei Landung, Rutschen,
  Boden-Schub), T-120 (Brems-Wolken); eingebaut in T-123.
- **Stil-Rahmen:** `docs/design/STYLE.md` (Effekt-Palette „Neutral“) und GDD „Movement-Animation & VFX“, Stilregeln

## Spielfunktion
Neutrale Wolken für alles, was aufwirbelt oder verpufft: Staub, wenn eine Figur landet oder über den Boden rutscht;
eine Wolke, wenn ein Stoss gezündet wird; eine nach vorn geblasene Wolke, wenn eine Figur voll bremst. Die Wolken
sind die „Basis“ fast aller Effekte und müssen deshalb in Serie, klein und gross funktionieren.

Vier Varianten:
1. **Puff:** runde Verpuffung, wächst kurz und zerfällt (4 Bilder).
2. **Stosswolke:** länglich, waagrecht ausgeblasen, wie ein gezeichneter Wind- oder Rauchstoss aus einer Hand oder
   einem Fuss; besteht aus mehreren einzelnen Wolkenfetzen, die nach aussen zerfallen (4 Bilder).
3. **Staubring-Segment:** flach, bodennah, wird im Kreis mehrfach angeordnet (4 Bilder).
4. **Fetzen:** 4 verschiedene einzelne kleine Wolkenfetzen als Standbilder (zufällige Auswahl im Spiel).

## Lesbarkeit im Spiel
- Neutral (weiss/hellgrau), **nie** in Teamfarbe – sie dürfen mit keinem Team verwechselt werden.
- Auf 50+ Studs muss eine Lande-Wolke erkennbar sein, ohne die Figur zu verdecken: Die Wolke sitzt unten und aussen.
- Vor hellem Himmel braucht die Wolke Kontrast: Die graue Schattenfläche und ein dünner, dunklerer Rand im
  Schatten sorgen dafür.

## Stil
- **Flächig, gezeichnet:** kein realistischer Partikelrauch, keine weichen Verläufe, kein Glühen.
- **Zweitönig mit harter Kante:** helle Weissfläche + hellgraue Schattenfläche, die Grenze ist eine harte Linie
  (Cel-Shading). Schatten auf einer Seite, durchgehend gleich (z. B. unten rechts).
- **Unruhige, handgezeichnete Ränder:** gezackt, bauschig-unregelmässig, nicht kreisrund, leicht asymmetrisch.
- **Zerfall in Fetzen:** Das letzte Bild besteht aus mehreren abgelösten, kleineren Fetzen, die nach aussen
  auseinandergehen. Es gibt kein langsames Ausblenden – die Fetzen sind im nächsten Bild einfach weg.
- Pose-zu-Pose: deutlich verschiedene Einzelbilder, kein Morphen.
- Optional sehr sparsam: ein paar Halftone-Punkte in der Schattenfläche (nur Variante 2).
- Keine Schrift, keine Symbole.

## Unser Name
„Comic-Wolke“; Assetnamen `CloudPuff`, `CloudBlast`, `CloudDustRing`, `CloudFragments`.

## Farben und Thema (entschieden 2026-12-17)
- Effekt-Palette „Neutral“ in STYLE.md gilt: `#FFFFFF`, `#C9CED6`, `#8A909C`. Flach und gezackt (STYLE.md S10).

**Prompt-Ergänzung** (direkt nach dem Stil-Prompt aus STYLE.md, hat Vorrang, siehe STYLE.md S8): `flat 2D effect sprite sheet, straight front view, transparent background instead of grey, no ink outline unless this brief asks for one, no three-quarter view`.

## Technische Vorgaben
- Farben: Hauptfläche `#FFFFFF`, Schattenfläche `#C9CED6`, kleinste Fetzen/Rand im Schatten `#8A909C`
  (STYLE.md). Werden im Spiel **nicht** eingefärbt.
- Flipbook-Raster: **2 × 2 (4 Bilder)**, 512 × 512 px (Bild 256 × 256); `CloudBlast` 1024 × 1024 px (Bild 512 × 512),
  Ausblasrichtung im Bild nach **rechts**, Ursprung am linken Bildrand mittig. `CloudFragments`: 2 × 2 Standbilder,
  512 × 512.
- Harte Alphakanten (höchstens 1–2 px Kantenglättung).
- Grösse im Spiel: Puff 1,5–3 Studs, Stosswolke 3–6 Studs lang, Staubring-Segment ca. 1,5 Studs, Fetzen 0,5–1 Stud.
- Ablage: `assets/pending/A-102/` mit Notiz und Vorschau vor hellblauem Himmel-Ton und vor dunkelgrauem Boden-Ton.
- Kein Upload zu Roblox (macht ein Mensch nach ip-checker-Prüfung und Freigabe).

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
