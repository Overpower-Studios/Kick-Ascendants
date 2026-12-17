# A-012: Himmelskrone – Mauer- und Bodenoberfläche (Material-Set)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-046 (ersetzt das graue Platzhalter-Material der Mauern und des Bodens), später alle Bauteile
  aus A-013
- **Zugehörig:** A-013 (Bauteile: Stosspfeiler, Laibungen, Krone), A-014 (Bewuchs- und Verwitterungs-Overlays)

## Spielfunktion
Die Karte „Himmelskrone“ ist ein rundes Labyrinth. Drei Mauerringe und eine Aussenmauer umschliessen eine offene Mitte.
Die Mauern sind 220 Studs hoch, 16 Studs dick und reichen bis an die Decke der Arena. Zwischen ihnen liegen
56 Studs breite, gebogene Gänge. Die Spieler fliegen schnell (bis 150 Studs/s) durch die Gänge und durch 40 Studs
breite Tore und Fenster. Die Mauerfläche ist das, was man in dieser Karte fast immer im Bild hat. Sie muss Tempo und
Richtung lesbar machen und darf den Kampf nicht übertönen.

Benötigt werden kachelnde Oberflächen-Materialien, die direkt auf die (einfachen, quaderförmigen) Mauerteile gelegt
werden. Die Mauern selbst bleiben einfache Parts. So bleibt die Kollision exakt, und es gibt kaum Polygone.

## Gewünschte Anmutung (eigene Beschreibung, Vorgabe Fabian, Stand 2026-12-17)
- Alte, verwitterte **Steinruine**: monumentale Mauern aus **grossen, behauenen Steinblöcken**, sichtbar gefügt:
  waagrechte und senkrechte Fugen, Blöcke gegeneinander versetzt. (Ersetzt die frühere Vorgabe „Betonplatten“.)
- **Verwittert:** abgestumpfte Kanten, leichte Abplatzungen, wenige Farbunterschiede zwischen den Blöcken.
- **Feuchtigkeit:** dunklere, senkrecht herablaufende Spuren unter Fugen und Kanten.
- **Moos und Flechten:** in Fugen und auf waagrechten Kanten, unten (Fusszone) dichter als oben.
- Herabhängende Ranken, grössere Moosflächen, Nischen und Vorsprünge sind **nicht** Teil dieses Materials, sie kommen
  als eigene Teile (A-013, A-014).
- Stilisiert nach `STYLE.md`: klare, ruhige Farbflächen, gemalt wirkend, **nicht fotorealistisch**.

## Lesbarkeit im Spiel
- **Grössenwirkung:** Ein Block ist deutlich grösser als ein Spieler (Charakter ≈ 5 Studs hoch). Vorschlag: Blöcke
  ≈ 12 × 6 Studs. Man soll an der Fugenrasterung Tempo und Abstand zur Wand ablesen können.
- **Ruhig und entsättigt.** Spieler, Kristalle, Horte und Teamfarben müssen sich überall klar abheben. Keine starken
  Hell-Dunkel-Muster, kein Schachbrett, keine grellen Farbflecken.
- **Einfärbbar:** Das Material wird pro Ring per Part-Farbe leicht getönt (Innenring dunkler, Aussenmauer heller),
  damit man den Ring erkennt. Die Grundtextur muss deshalb der helle Stein `#E3DED3` sein, der Tönung
  verträgt.
- **Nichts darf wie eine Öffnung aussehen.** Keine gemalten Löcher, dunklen Rechtecke, Pfeile oder torähnlichen Formen.
  Nur echte Tore und Fenster sind Öffnungen.
- **Keine Teamfarbe**, keine Schrift, keine Zeichen, Symbole oder Muster, die als Zeichen gelesen werden können.
- **Kachelung unauffällig:** Bei 220 Studs Höhe und Gängen von mehreren hundert Studs Länge darf kein sich
  wiederholendes Einzelmerkmal (auffälliger Fleck, markante Abplatzung) erkennbar sein.
- **Boden der Gänge:** eigenes Material, klar von der Mauer unterscheidbar (waagrechte Lauffläche, eher dunkler
  und gröber), damit man beim Landen Höhe und Boden liest.

## Name
Im Spiel: **Himmelskrone** (Code-ID `SkyCrown`, früher „Himmelskrone“). Assetnamen: `SkyCrownStone` (Grundmaterial), `SkyCrownStoneDamp`
(Fusszone, mehr Feuchte und Moos), `SkyCrownFloor` (Gangboden).

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen. Palette entschieden (siehe unten). Eigener Entwurf ausschliesslich aus diesem Brief, keine Referenzbilder.

## Farben und Thema (entschieden 2026-12-17)
- **Thema „Steinruine“, Spätnachmittag** (Karte Himmelskrone, GDD M19).
- Mauer: heller Stein `#E3DED3` / `#B3AC9E`. Fusszone (`SkyCrownStoneDamp`) und Gangboden: dunkler Stein `#8A8478` /
  `#66615A`. Moos in Fugen `#8DB86A` / `#5F8A48`.
- Die Ringe werden per Part-Farbe getönt (innen dunkler). Der helle Stein verträgt das, weil Tönung nur abdunkelt.
- Wie viel Detail (Fugen, Feuchtespuren) bleiben darf, entscheidet ein Mensch am ersten Konzept (STYLE.md S9). Lieber
  wenige grosse Flächen als feine Struktur. Keine Kontur.

**Prompt-Ergänzung** (direkt nach dem Stil-Prompt aus STYLE.md, hat Vorrang, siehe STYLE.md S8): `flat 2D texture, straight front view, transparent background instead of grey, no ink outline, no three-quarter view, seamless where the brief asks for it`.

## Technische Vorgaben
- Lieferung als Roblox-`MaterialVariant`-Sets: Farbe (Albedo), Normal, Roughness (Metalness = 0). Je Karte
  1024 × 1024 (lieber 512 × 512, wenn es reicht).
- Nahtlos kachelnd in **beiden** Richtungen. Vorschlag `StudsPerTile` 24 (Kachel = 2 × 4 Blöcke mit Versatz).
  Wert und Blockraster werden mitgeliefert.
- `SkyCrownStoneDamp` kachelt ebenfalls und passt am Blockraster nahtlos an `SkyCrownStone` an (gleiches
  Raster, gleiche Fugenbreite). Eingesetzt wird es auf eigenen Teilen in den unteren ≈ 30 Studs der Mauer.
- Fugen: 0,3–0,5 Studs breit, über die Normal-Map vertieft wirkend.
- Die Teile sind bis zu 44 Studs breit und 220 Studs hoch. Auf beiden Seiten sichtbar (Gang links und rechts), auch
  die 16 Studs breiten Stirnseiten an Toren.
- Graybox-Masse (aus T-046) ändern sich durch das Material nicht.
- Keine Schrift, keine Logos, keine Symbole mit Bedeutung. Roblox-Moderation beachten (keine hautähnlichen Töne).

## Hinweis für den ip-checker
Zusätzlich zum üblichen Vergleich: Bitte auch auf Ähnlichkeit zu bekannten Labyrinth-Kulissen aus Film und Fernsehen
prüfen (Gesamteindruck aus Blockstruktur, Bewuchs, Farbstimmung). Der asset-designer muss dazu nichts nachsehen.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
