# A-101: Antriebsstoss (Flipbook-Texturen für Stösse aus Füssen und Händen)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-116 (Lagedüsen, Fussstösse, Abheben, Ausklinken), T-117 (Schub-Stoss-Kette, Haken-Gegenstoss),
  T-120 (Brems-Gegenstösse); eingebaut in T-123. Ersetzt den Teil „Schubspur“ aus A-001.
- **Stil-Rahmen:** `docs/design/STYLE.md` (Effekt-Palette „Antrieb“) und GDD „Movement-Animation & VFX“, Stilregeln

## Spielfunktion
Unsere Figuren fliegen mit einem Antrieb, der aus Füssen (und zum Stabilisieren aus Händen) **stossweise** feuert –
explosive, kräftige Einzelstösse statt eines gleichmässigen Strahls. Der Effekt zeigt:
1. **Lagedüse** (klein): Die Figur schwebt und hält sich mit kurzen Stössen in der Luft. Sehr häufig, sehr klein.
2. **Fussstoss** (mittel): Die Figur fliegt oder steigt; rhythmische Stösse aus beiden Füssen.
3. **Grosser Stoss** (gross): Abheben vom Boden, Ausklinken aus dem Gleiten, Schub (Tempostoss). Selten, wuchtig.
Jeder Stoss lebt nur 3–4 Bilder lang (bei 12 Bildern pro Sekunde also ca. 0,25–0,33 s).

## Lesbarkeit im Spiel
- Auf 50+ Studs muss erkennbar sein: „Diese Figur stösst gerade in diese Richtung“ – die Form braucht eine klare
  Richtung (breite Basis an der Düse, ausfransendes Ende in Stossrichtung oder umgekehrt, eindeutig).
- Klein, mittel und gross unterscheiden sich in der **Form** (nicht nur skaliert): klein = kompakter Knall,
  gross = langer, sich aufspaltender Stoss mit Fetzen.
- **Teamfarbe** muss einfärbbar sein, der Kern bleibt hell. Deshalb zwei Ebenen pro Variante (siehe Technik).
- Darf die Sicht nicht versperren: schmal, eher länglich als breit.

## Stil
- **Flächig, gezeichnet, kein Glühen:** keine weichen Verläufe, kein Leuchtschein, kein realistischer Feuer- oder
  Plasmalook.
- **Zweitönig mit harter Kante:** helle Hauptfläche + eine dunklere Schattenfläche, scharf getrennt.
- **Unruhige, handgezeichnete Ränder:** gezackt, unregelmässig, leicht asymmetrisch, wie mit dem Pinsel gesetzt.
- **Zerfall:** Im letzten Bild spaltet sich der Stoss in 2–4 einzelne Fetzen, die nach aussen auseinandergehen.
- Pose-zu-Pose: Die Bilder sind deutlich verschieden (Zündung → voll → aufbrechen → Fetzen), kein weiches Morphen.
- Keine Schrift, keine Symbole, keine Logos.

## Unser Name
„Antriebsstoss“; Varianten „Lagedüse“, „Fussstoss“, „Grosser Stoss“. Assetnamen: `JetPulseSmall`, `JetPulseMedium`,
`JetPulseLarge`, jeweils `_Core` und `_Body`.

## Farben und Thema (entschieden 2026-12-17)
- Teamfarben: Team A Blau `#2F80FF` / hell `#9CC4FF` / dunkel `#1B4699`, Team B Orange `#FF8A1E` / `#FFC48A` / `#A34E00`.
- Effekt-Palette „Antrieb“ in STYLE.md gilt. Team-Hellblau verschwindet vor dem Himmel: der dunkle Rand ist Pflicht.

**Prompt-Ergänzung** (direkt nach dem Stil-Prompt aus STYLE.md, hat Vorrang, siehe STYLE.md S8): `flat 2D effect sprite sheet, straight front view, transparent background instead of grey, no ink outline unless this brief asks for one, no three-quarter view`.

## Technische Vorgaben
- Pro Variante **zwei Ebenen** als getrennte Texturen mit identischem Raster und deckungsgleicher Form:
  - `_Core`: nur die innere, helle Kernform, reines Weiss auf transparent (wird nicht eingefärbt).
  - `_Body`: die ganze Stossform in **Weiss + mittlerem Grau** (Schattenfläche) mit dunkelgrauem Rand, auf
    transparent – wird im Spiel per `ParticleEmitter.Color` in die Teamfarbe eingefärbt (Weiss → Teamfarbe,
    Grau → dunklere Teamfarbe).
- Flipbook-Raster: **2 × 2 (4 Bilder)**, 512 × 512 px (Bild 256 × 256) für klein und mittel; **2 × 2** in
  1024 × 1024 px (Bild 512 × 512) für gross. Reihenfolge links oben → rechts oben → links unten → rechts unten.
- Ausrichtung: Stossrichtung im Bild **nach oben**, Düsenansatz am unteren Bildrand mittig.
- Harte Alphakanten (höchstens 1–2 px Kantenglättung), keine halbtransparenten Nebelflächen.
- Grösse im Spiel: klein ca. 1,2 Studs, mittel ca. 2 Studs, gross ca. 3–3,5 Studs lang.
- Ablage: `assets/pending/A-101/` mit kurzer Notiz (welche Datei welche Variante/Ebene ist) und einer Vorschau
  aller Bilder nebeneinander vor hellem **und** dunklem Hintergrund, einmal in Blau und einmal in Orange eingefärbt.
- Kein Upload zu Roblox (macht ein Mensch nach ip-checker-Prüfung und Freigabe).

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
