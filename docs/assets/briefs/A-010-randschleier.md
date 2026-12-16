# A-010: Randschleier (sichtbare Grenze der Arena)

- **Status:** Brief fertig (Funktion und Technik). **Konzeptstart wartet auf Stil-Entscheidung** (GDD M5 Palette,
  M11 Sichtbarkeit, `docs/design/STYLE.md`).
- **Verwendet in:** T-042 (ersetzt das Platzhalter-Material)

## Spielfunktion
Die Arena hat keine harte Wand. Am Rand und oben gibt es eine Zone, in der der Spieler sanft zurückgeschoben wird.
Der Randschleier zeigt, wo diese Zone beginnt, damit das Zurückschieben nicht überraschend wirkt. Er umschliesst
die Arena als hohe, runde Wand (Radius 360 Studs) und als Decke (in 260 Studs Höhe). Man kann ungehindert hindurch
fliegen.

## Lesbarkeit im Spiel
- Deutlich als **weiche Grenze** lesbar (Dunst, Wolkenband, Schimmer o. Ä.), **nicht** als Wand, Gitter oder
  Kraftfeld, an dem man abprallt.
- Sehr zurückhaltend: Er darf Spieler, Kristalle und Landmarken **dahinter** kaum verdecken. Spieler davor müssen
  klar erkennbar bleiben.
- Gleichmässig rundum, damit keine Richtung bevorzugt wirkt. Leichte Bewegung (z. B. langsam ziehende Struktur) ist
  erwünscht und wird per Code oder Textur-Scroll gemacht.
- Keine Teamfarbe.

## Name
Im Spiel: **Randschleier**. Assetname: `BoundaryVeil`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`. Farbe abgestimmt auf Himmel und Licht (A-011), Palette **offen (GDD M5)**.

## Technische Vorgaben
- Lieferung als **kachelbare Textur** (512 × 512, max. 1024, Alpha-Kanal), die auf 32 senkrechte Wandsegmente
  (je ca. 71 × 240 Studs) und eine runde Deckenscheibe gelegt wird. Nahtlos horizontal kachelbar, oben und unten
  weich auslaufend.
- Optional ein Partikel-Vorschlag (Textur + Werte als Text) für leichten Dunst entlang der Wand. Höchstens
  200 Partikel gleichzeitig für die ganze Arena.
- Kein eigenes Mesh nötig. Die Teile haben keine Kollision, keinen Raycast-Treffer und keinen Schatten.
- Keine Schrift, keine Symbole, keine Muster, die als Zeichen gelesen werden können.
