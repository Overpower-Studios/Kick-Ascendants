# A-003: Kristall (sammelbares Objekt)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-019, T-023, T-025 (ersetzt dort den Platzhalter-Part)

## Spielfunktion
Der Kristall ist das zentrale Sammelobjekt des Modus „Kristallhatz“. Er schwebt frei in einer
Himmelsarena, oft in Reihen hintereinander, und wird eingesammelt, indem ein Spieler im schnellen Flug
hindurch- oder daran vorbeifliegt. Er gehört keinem Team. Bis zu 50 Stück sind gleichzeitig sichtbar,
ausserdem fallen Kristalle verstreut zu Boden bzw. schweben frei, wenn ein Spieler besiegt wird.

## Lesbarkeit im Spiel
- Muss auf **50+ Studs** vor wechselndem Himmel- und Insel-Hintergrund sofort als „einsammelbar“ erkennbar sein.
- Eine Reihe aus mehreren Kristallen soll als Flugpfad lesbar sein (Form wirkt auch klein und in Serie).
- **Neutral:** darf keiner Teamfarbe ähneln (Teamfarben siehe `docs/design/STYLE.md`, sobald festgelegt).
- Kein Leuchten und keine Emissionsfläche (siehe „Farben und Thema“). Animation (langsames Drehen, sanftes Auf-und-Ab) wird per Code gemacht, nicht im Modell.
- Optional: zweite Variante „fallen gelassen“, die sich nur dezent unterscheidet (z. B. etwas andere Facettierung oder Kontur, kein Glanz), damit Drops erkennbar sind.

## Name
Im Spiel: **Kristall**. Assetname: `Crystal`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen.
Form und Farbe frei – eigener Entwurf.

## Farben und Thema (entschieden 2026-12-17)
- **Licht `#B48CFF`, Schatten `#7A55D6`, Kontur `#1E1F24`.** Genau zwei Stufen, harte Kante.
- **Kein Leuchten, keine Emission, kein Neon** im Asset (STYLE.md). Ob der Code den Kristall trotzdem hervorhebt,
  ist offen (STYLE.md S6).
- **Prüfergebnis Farbsehschwäche (2026-12-17):** Bei Protanopie kippt das Violett nach Blau. Der Abstand zu Team-Blau
  `#2F80FF` fällt auf 14 (CIE76), der Helligkeitsunterschied auf nur 7 L* (normal 11). Bei Deuteranopie liegt der
  Schatten mit 15 nah an Team-Blau. „Deutlich heller als `#2F80FF`“ ist mit dieser Farbe **nicht** erfüllt. Ein
  helleres Violett hilft nicht: Es fällt dann mit Team-Hellblau `#9CC4FF` und dem Himmel zusammen (Tabelle in
  STYLE.md „Farbprüfung“).
- **Folge für den Entwurf:** Der Kristall muss **an der Form** erkennbar sein, nicht an der Farbe. Eine eigene,
  unverwechselbare Silhouette (Keil oder Pfeilspitze, nie Kugel oder Tropfen wie Teameffekte), immer mit Tusche-Kontur
  und einer weissen Kante oder Facette als hellster Punkt. Teameffekte (Antrieb, Smear) sind weiche, gezackte Flächen,
  der Kristall dagegen hart und facettiert.
- Vorschau im Bericht: der Kristall neben einem Team-Blau-Quader, in Farbe und in Graustufen.

## Technische Vorgaben
- Grösse im Spiel: ca. **2 × 2 × 2 Studs** (Bounding Box).
- Tri-Budget: **≤ 300 Tris** (bis zu 50+ Instanzen gleichzeitig).
- Textur: max. 256×256 oder nur Vertex-/Materialfarben.
- Ein einziges MeshPart, Pivot in der Mitte, keine Kollision nötig.
- Keine Schrift, keine Symbole.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
