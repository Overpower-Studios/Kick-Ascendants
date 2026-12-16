# A-012: Ringmauer – Mauer- und Bodenoberfläche (Material-Set)

- **Status:** Brief fertig (Funktion und Technik). **Konzeptstart wartet auf Stil-Entscheidung**: Name und Thema der
  Karte (GDD M19), Palette (GDD M5/F8) und Formsprache in `docs/design/STYLE.md`. Die Grundoptik (verwitterter
  Beton, siehe unten) hat Fabian vorgegeben.
- **Verwendet in:** T-046 (ersetzt das graue Platzhalter-Material der Mauern und des Bodens), später alle Bauteile
  aus A-013
- **Zugehörig:** A-013 (Bauteile: Stosspfeiler, Laibungen, Krone), A-014 (Bewuchs- und Verwitterungs-Overlays)

## Spielfunktion
Die Karte „Ringmauer“ ist ein rundes Labyrinth. Drei Mauerringe und eine Aussenmauer umschliessen eine offene Mitte.
Die Mauern sind 220 Studs hoch, 16 Studs dick und reichen bis an die Decke der Arena. Zwischen ihnen liegen
56 Studs breite, gebogene Gänge. Die Spieler fliegen schnell (bis 150 Studs/s) durch die Gänge und durch 40 Studs
breite Tore und Fenster. Die Mauerfläche ist das, was man in dieser Karte fast immer im Bild hat. Sie muss Tempo und
Richtung lesbar machen und darf den Kampf nicht übertönen.

Benötigt werden kachelnde Oberflächen-Materialien, die direkt auf die (einfachen, quaderförmigen) Mauerteile gelegt
werden. Die Mauern selbst bleiben einfache Parts. So bleibt die Kollision exakt, und es gibt kaum Polygone.

## Gewünschte Anmutung (eigene Beschreibung, Vorgabe Fabian)
- Monumentale Mauern aus **grossen, gegossenen Betonplatten**, sichtbar gefügt: waagrechte und senkrechte Fugen,
  Platten gegeneinander versetzt.
- **Verwittert:** abgestumpfte Kanten, leichte Abplatzungen, Poren, Farbunterschiede zwischen den Platten.
- **Feuchtigkeit:** dunklere, senkrecht herablaufende Spuren unter Fugen und Kanten.
- **Moos und Flechten:** in Fugen und auf waagrechten Kanten, unten (Fusszone) dichter als oben.
- Herabhängende Ranken, grössere Moosflächen, Nischen und Vorsprünge sind **nicht** Teil dieses Materials, sie kommen
  als eigene Teile (A-013, A-014).
- Stilisiert nach `STYLE.md`: klare, ruhige Farbflächen, gemalt wirkend, **nicht fotorealistisch**.

## Lesbarkeit im Spiel
- **Grössenwirkung:** Eine Platte ist deutlich grösser als ein Spieler (Charakter ≈ 5 Studs hoch). Vorschlag: Platten
  ≈ 12 × 6 Studs. Man soll an der Fugenrasterung Tempo und Abstand zur Wand ablesen können.
- **Ruhig und entsättigt.** Spieler, Kristalle, Horte und Teamfarben müssen sich überall klar abheben. Keine starken
  Hell-Dunkel-Muster, kein Schachbrett, keine grellen Farbflecken.
- **Einfärbbar:** Das Material wird pro Ring per Part-Farbe leicht getönt (Innenring dunkler, Aussenmauer heller),
  damit man den Ring erkennt. Die Grundtextur muss deshalb ein neutrales, mittelhelles Grau sein, das Tönung
  verträgt.
- **Nichts darf wie eine Öffnung aussehen.** Keine gemalten Löcher, dunklen Rechtecke, Pfeile oder torähnlichen Formen.
  Nur echte Tore und Fenster sind Öffnungen.
- **Keine Teamfarbe**, keine Schrift, keine Zeichen, Symbole oder Muster, die als Zeichen gelesen werden können.
- **Kachelung unauffällig:** Bei 220 Studs Höhe und Gängen von mehreren hundert Studs Länge darf kein sich
  wiederholendes Einzelmerkmal (auffälliger Fleck, markante Abplatzung) erkennbar sein.
- **Boden der Gänge:** eigenes Material, klar von der Mauer unterscheidbar (waagrechte Lauffläche, eher dunkler
  und gröber), damit man beim Landen Höhe und Boden liest.

## Name
Im Spiel: **Ringmauer** (Arbeitsname, M19). Assetnamen: `RingwallConcrete` (Grundmaterial), `RingwallConcreteDamp`
(Fusszone, mehr Feuchte und Moos), `RingwallFloor` (Gangboden).

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen. Palette und
Formsprache sind **offen (GDD M5, M19)**. Eigener Entwurf ausschliesslich aus diesem Brief, keine Referenzbilder.

## Technische Vorgaben
- Lieferung als Roblox-`MaterialVariant`-Sets: Farbe (Albedo), Normal, Roughness (Metalness = 0). Je Karte
  1024 × 1024 (lieber 512 × 512, wenn es reicht).
- Nahtlos kachelnd in **beiden** Richtungen. Vorschlag `StudsPerTile` 24 (Kachel = 2 × 4 Platten mit Versatz).
  Wert und Plattenraster werden mitgeliefert.
- `RingwallConcreteDamp` kachelt ebenfalls und passt am Plattenraster nahtlos an `RingwallConcrete` an (gleiches
  Raster, gleiche Fugenbreite). Eingesetzt wird es auf eigenen Teilen in den unteren ≈ 30 Studs der Mauer.
- Fugen: 0,3–0,5 Studs breit, über die Normal-Map vertieft wirkend.
- Die Teile sind bis zu 44 Studs breit und 220 Studs hoch. Auf beiden Seiten sichtbar (Gang links und rechts), auch
  die 16 Studs breiten Stirnseiten an Toren.
- Graybox-Masse (aus T-046) ändern sich durch das Material nicht.
- Keine Schrift, keine Logos, keine Symbole mit Bedeutung. Roblox-Moderation beachten (keine hautähnlichen Töne).

## Hinweis für den ip-checker
Zusätzlich zum üblichen Vergleich: Bitte auch auf Ähnlichkeit zu bekannten Labyrinth-Kulissen aus Film und Fernsehen
prüfen (Gesamteindruck aus Plattenstruktur, Bewuchs, Farbstimmung). Der asset-designer muss dazu nichts nachsehen.
