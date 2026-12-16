# A-006: Insel-Baukasten (schwebende Spielflächen)

- **Status:** Brief fertig (Funktion und Technik). **Konzeptstart wartet auf Stil-Entscheidung**: Thema und
  Formsprache der Karte (GDD M4) sowie Palette (GDD M5/F8) müssen in `docs/design/STYLE.md` stehen.
- **Verwendet in:** T-040 (ersetzt dort die grauen Quader), später weitere Karten

## Spielfunktion
Inseln sind die festen Flächen der Arena „Kreuzwind“. Sie schweben frei im Luftraum, darunter ist nichts als
Abgrund. Spieler landen auf ihnen, laufen, lagern Kristalle ein (auf der Hortinsel) und nutzen sie als Deckung im
Luftkampf. Eine Karte setzt sich aus wenigen Inseltypen in drei Grössen zusammen, die mehrfach vorkommen. Die Arena
ist zwischen zwei Teams gespiegelt, jede Insel gibt es also mindestens zweimal.

## Lesbarkeit im Spiel
- Die **begehbare Oberseite** muss klar als Landefläche erkennbar sein, auch von schräg oben aus 150 Studs: helle,
  ruhige Fläche mit sichtbarer Kante.
- Die **Unterseite** darf frei gestaltet sein (hängende Formen, Gerüst, Masse), soll aber zeigen: hier geht es nach
  unten weg. Dunkler als die Oberseite, damit man Höhe liest.
- Keine Teamfarbe auf den Inseln. Ausnahme: Die Hortinsel bekommt einen optionalen Akzent-Slot `TeamAccent` (Kante
  oder Markierung), der per Code eingefärbt wird.
- Ruhige, entsättigte Oberflächen. Spieler, Kristalle und Horte müssen sich davor deutlich abheben.
- Kanten abgerundet bzw. ohne spitze Vorsprünge. Ein schnell fliegender Spieler soll nicht an Ecken hängen bleiben.

## Name
Im Spiel: **Insel** (Hortinsel, Deckungsinsel, Tiefbahn-Insel). Assetnamen: `Island_S`, `Island_M`, `Island_L`,
`Island_Vault`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen. Thema und
Formsprache der Karte: **noch offen (GDD M4)**. Eigener Entwurf, keine allgemeinen Vorlagen „Felsinsel mit Gras“
übernehmen, sondern eine Silhouette, die zum gewählten Thema passt.

## Technische Vorgaben
| Variante | Begehbare Oberseite (X × Z) | Max. Tiefe der Unterseite | Tri-Budget |
|---|---|---|---|
| `Island_S` | 20 × 20 Studs | 15 Studs | ≤ 1'500 |
| `Island_M` | 30 × 30 Studs | 20 Studs | ≤ 3'000 |
| `Island_L` | 60 × 40 Studs | 30 Studs | ≤ 5'000 |
| `Island_Vault` (Hortinsel) | 80 × 80 Studs | 35 Studs | ≤ 5'000 |
- Die Oberseite ist **eben** (Höhenabweichung ≤ 0,5 Studs) und deckt die Fläche aus der Tabelle vollständig ab.
  Der Blockout rechnet mit genau diesen Massen, sie dürfen nicht überschritten werden.
- Die Oberkante liegt auf dem Pivot-Y + 2 Studs (wie die 4 Studs hohen Blockout-Quader mit Pivot in der Mitte).
- Kollision: eine einfache Hülle (Box oder wenige konvexe Teile), getrennt vom sichtbaren Mesh
  (`CollisionFidelity = Box` bzw. eigene unsichtbare Kollisionsteile).
- Texturen 512 × 512 (max. 1024), gern nur Material- oder Vertexfarben.
- Keine Schrift, keine Symbole mit Bedeutung, keine realen Logos.
