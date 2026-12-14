# A-001: Kristall (sammelbares Objekt)

- **Status:** Brief fertig, Konzept offen
- **Verwendet in:** T-005, T-009, T-011 (ersetzt dort den Platzhalter-Part)

## Spielfunktion
Der Kristall ist das zentrale Sammelobjekt des Modus „Kristallhatz“. Er schwebt frei in einer
Himmelsarena, oft in Reihen hintereinander, und wird eingesammelt, indem ein Spieler im schnellen Flug
hindurch- oder daran vorbeifliegt. Er gehört keinem Team. Bis zu 50 Stück sind gleichzeitig sichtbar,
ausserdem fallen Kristalle verstreut zu Boden bzw. schweben frei, wenn ein Spieler besiegt wird.

## Lesbarkeit im Spiel
- Muss auf **50+ Studs** vor wechselndem Himmel- und Insel-Hintergrund sofort als „einsammelbar“ erkennbar sein.
- Eine Reihe aus mehreren Kristallen soll als Flugpfad lesbar sein (Form wirkt auch klein und in Serie).
- **Neutral:** darf keiner Teamfarbe ähneln (Teamfarben siehe `docs/design/STYLE.md`, sobald festgelegt).
- Eine leichte Leucht-/Emissionsfläche ist erwünscht; Animation (langsames Drehen, sanftes Auf-und-Ab) wird per Code gemacht, nicht im Modell.
- Optional: zweite Variante „fallen gelassen“, die sich nur dezent unterscheidet (z. B. leicht anderer Glanz), damit Drops erkennbar sind.

## Name
Im Spiel: **Kristall**. Assetname: `Crystal`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen.
Form und Farbe frei – eigener Entwurf.

## Technische Vorgaben
- Grösse im Spiel: ca. **2 × 2 × 2 Studs** (Bounding Box).
- Tri-Budget: **≤ 300 Tris** (bis zu 50+ Instanzen gleichzeitig).
- Textur: max. 256×256 oder nur Vertex-/Materialfarben.
- Ein einziges MeshPart, Pivot in der Mitte, keine Kollision nötig.
- Keine Schrift, keine Symbole.
