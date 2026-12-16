# Maps und Arena-Assets (abstrahiert)

## Kurzfassung
Die Quellenlage zu den Maps des Originals ist sehr dünn. Belegt ist nur: Der Sammelmodus läuft auf "fliegenden Stages", es gibt mehrere Stages mit eigenem Layout (Guides raten, sie vorher zu lernen), Kristalle liegen oft in Reihen, jedes Team hat ein grosses Depot, und eine Minimap oben im Bild zeigt Kristallträger. Der Gesamtstil wird als farbenfroher Anime-3D-Look beschrieben. Zu Grösse, Flugzeit, Höhenschichten, Symmetrie, Spawns, Grenzen, Deckung und Map-Rotation fand ich **keine Belege**; alles dazu ist unten als Annahme oder Vorschlag markiert. Für die erste Arena ist das unkritisch, weil die IP-Richtlinie Layouts 1:1 ohnehin verbietet: Wir leiten die Arena aus unseren eigenen Flugwerten ab, nicht aus dem Original.

## Mechanik im Detail

### Maps, Zuordnung, Rotation
- Der Sammelmodus (4v4, 3 min) wird auf "fliegenden Stages" gespielt; es gibt mehrere Stages — [2][3]
- Guides empfehlen, die Layouts der einzelnen Stages vorher zu lernen und zu wissen, wo Kristalle gehäuft liegen — [1][2]
- Ein Review erwähnt "etwas Variation" bei den Maps — [4] (nur Suchsnippet, nicht vollständig geprüft)
- Ein zweiter Modus ist ähnlich einem Flaggen-Modus mit weniger Zielen auf dem Feld — [5] (nur Snippet)
- Anzahl der Maps, Zuordnung Map → Modus, Rotation pro Match: **nicht belegt**. (Annahme) Maps wechseln pro Match zufällig oder per Rotation, wie in vielen Team-Mobilespielen.

### Grösse, Aufbau, Symmetrie
- Alles hier **nicht belegt**. Keine Quelle nennt Abmessungen, Flugzeit, Höhenschichten, Symmetrie oder Spawn-Lage.
- (Annahme) Die Arena ist ein offenes Luftvolumen mit Bodenstrukturen und Hindernissen; der 3D-Flug ist laut Reviews das Hauptmerkmal ([6], Snippet), also muss vertikal viel Raum sein.
- (Annahme) Teams starten an gegenüberliegenden Seiten, die Depots liegen nahe der Start-Seiten, Kristalle verteilt dazwischen; Layouts sind meist spiegelsymmetrisch (üblich bei Team-Arenen, nicht belegt).
- Depot: grosse Kugel pro Team, man landet darunter und hält eine Taste — [1][2]; mehrere Depots auf der Karte — [2] (siehe `kristall-modus.md`).
- Kristalle: oft in Reihen, im Durchflug einsammelbar — [1]. Dies ist das einzige belegte Platzierungsmuster.
- Vorschlag Dimensionierung, abgeleitet aus unseren Werten (Grundtempo 60 Studs/s, Schub bis 115, Sturz bis 100; GDD, Platzhalter-Arena Radius 400 Studs um (0,150,0)):
  - (Vorschlag) Seite-zu-Seite-Flugzeit mit Grundtempo etwa 8–10 s, das sind ca. 480–600 Studs zwischen den Depots. Kurz genug für ständigen Kontakt bei 3 min Matchdauer, lang genug für Aufbau von Schwung.
  - (Vorschlag) Spielhöhe etwa 200–250 Studs in drei Schichten: untere Schicht (Boden/Inseln, Landeplätze, Depots), mittlere Schicht (Hauptkampfzone, Kristallreihen), obere Schicht (schnelle Überflugroute, Sturzflug zum Schwungaufbau). Der Schwung-Mechanismus (Höhe → Tempo) macht Höhenunterschiede spielwirksam; ca. 80 Studs Höhe reichen für Sturz-Höchsttempo.
  - (Vorschlag) Depots auf mittlerer bis unterer Höhe, damit Angreifer von oben anstürzen können und Verteidiger Überblick haben.
  - (Vorschlag) Team-Spawn: erhöhte, geschützte Plattform hinter dem Depot (passt zu F33: 20 × 20 Studs).

### Deckung und Hindernisse
- Nicht belegt. Alles Annahme/Vorschlag:
  - (Vorschlag) Säulen und grosse Felsbrocken: brechen Sichtlinien und erzwingen Kurven; sinnvoll sind Abstände von 60–120 Studs (1–2 s Flug), damit man dazwischen durchfliegen kann, ohne an Ecken zu hängen.
  - (Vorschlag) Schwebende Inseln als Landeplätze und Deckung gegen Lock-on (Lock-on-Linie wird verdeckt, falls das Lock-on Sichtlinie prüft; offen für Patrick).
  - (Vorschlag) Tunnel/Durchgänge: höchstens 1–2 pro Arena, Breite mind. 25–30 Studs (Charaktergrösse + Kehre), sonst frustrierend bei Schub-Tempo.
  - (Vorschlag) Keine engen Röhren auf der Hauptroute: Der Haken und die Kehre brauchen Platz. Enge Stellen dienen nur als Abkürzung/Risikoroute.
  - (Vorschlag) Hindernisse bleiben kollisionsarm: abgerundete Formen, keine spitzen Winkel, an denen der Spieler hängen bleibt.

### Grenzen
- Original: nicht belegt.
- Bei uns schon entschieden (GDD, Arena-Grenzen): weicher Rückdruck oben und seitlich, Boden ist echte Geometrie, Abgrund unter `ArenaConfig.MinHeight` führt zum Zurücksetzen ohne Tod. Das passt zu einer Arena aus Inseln mit offenen Rändern ins Leere.
- (Vorschlag) Die Randzone visuell lesbar machen (Nebel/Wolkenband/Farbverlauf an der Randzone), damit der Rückdruck nicht überraschend wirkt. Kein sichtbares "Wand-Gitter".

### Orientierung und Minimap
- Minimap oben im Bild; zeigt, wo gegnerische Träger Kristalle haben — [3]; hebt Gegner mit den meisten Kristallen hervor — [2] (siehe `kristall-modus.md`).
- Teamfarben, Landmarken, Lesbarkeit: nicht belegt.
- (Vorschlag) Jede Team-Seite hat eine eigene Farbe an Depot, Spawn und Randmarkierungen; Farben laut `STYLE.md` (noch offen, GDD F8).
- (Vorschlag) 2–3 grosse, weithin sichtbare Landmarken (z. B. ein zentraler Turm, ein grosser Ring), damit man in Wolken/Weite die Richtung kennt. Eigene Formen wählen.
- (Vorschlag) Minimap als Draufsicht auf den Kreis/Rechteck der Spielfläche, Höhe über kleine Pfeile/Größe angeben, weil 3D-Flug in 2D schwer zu lesen ist.

### Visueller Stil (nur abstrahiert)
- Original: bunter, lebhafter Anime-Look in 3D, Kampf im Luftraum — [3][4] ; Spieler-Feedback nennt die Grafik teils als etwas veraltet — [4] (Snippet).
- Genaue Szenerie der Stages: **nicht belegt**. Wir beschreiben sie bewusst nicht weiter.
- Das erlaubte Genre-Muster laut IP-Richtlinie: bunte Himmelsarenen mit Cel-Shading.
- Eigener Stil: siehe Abschnitt "Was wir bewusst anders machen".

### Asset-Kategorien einer Map (Funktionsliste, ohne Original-Aussehen)
| Kategorie | Funktion | Hinweis |
|---|---|---|
| Terrain / Inseln | Bodenflächen zum Landen und Laufen, Deckung | Kollision einfach (Hitbox getrennt vom Mesh); modular für Wiederverwendung |
| Hindernisse (Säulen, Felsen, Ringe) | Sichtlinien brechen, Flugbahnen formen | Abgerundet, mehrere Grössen (S/M/L) |
| Plattformen | Spawn, Depot-Standplatz | Spawn 20 × 20 Studs (F33) |
| Depot-Umgebung | Sockel/Träger für das Depot-Asset (Brief A-004) | Teamfarbe austauschbar |
| Landmarken | Orientierung aus der Luft | 2–3 pro Arena, aus 500 Studs erkennbar |
| Randmarkierung | Zeigt die weiche Grenze | Nebel/Wolkenband, keine harte Wand |
| Kristall-Anker/-Reihen | Visuelle Anker, wo Kristalle liegen | Reine Platzmarker, Kristall selbst separates Asset |
| Effekte | Ambient-Partikel (Wolken, Funken), Windlinien | Sparsam: Lesbarkeit der Kämpfer geht vor |
| Skybox | Weite, Tiefe, Richtungshinweis | Eigene Erstellung, kein Foto/Original |
| Licht | Tageszeit, Farbgrading, Schatten | Ein klarer Lichtwinkel, damit Höhe lesbar ist |
| Audio (optional) | Ambiente, Windrauschen | Eigene Produktion |

## Spielgefühl / Feedback
- Belegt nur indirekt: Spieler sollen Layouts lernen und Kristallreihen im Durchflug nutzen [1][2]. Die Map ist also kein Zufallsfeld, sondern hat Routen, die man meistert.
- (Vorschlag) Gutes Gefühl durch: Kristallreihen als "Rennstrecke", Sturzflug-Abkürzungen von oben, Schlüsselstellen mit Deckung zum Ausweichen, ein Rand, der sanft zurückschiebt.
- (Vorschlag) Wiedererkennung nach 1–2 Matches: feste Landmarken, feste Kristallreihen, damit "Routen lernen" ein Fortschrittsgefühl gibt.
- (Vorschlag) Lesbarkeit: Helle Kämpfer vor ruhigerem Hintergrund; kein starkes Muster direkt in den Teamfarben hinter dem Spielfeld.

## Offene Fragen
- Wie gross sind die Original-Stages und wie viele gibt es? (Vermutlich nur per eigenem Videoansehen klärbar; nicht nötig für unser Design.)
- Rotieren Maps pro Match, werden sie gewählt oder per Modus fest vergeben?
- Gibt es Hindernisse/Deckung/Tunnel im Original? Wie wird die Arena begrenzt?
- Für den planner (unsere Entscheidungen):
  1. Arena-Form: Zylinder (wie `ArenaConfig`-Platzhalter) oder Rechteck mit Längsachse zwischen den Teams? Ein Zylinder passt zur vorhandenen Grenze, ein längliches Feld gibt klare Fronten.
  2. Zielgrösse und Flugzeit (Vorschlag 480–600 Studs zwischen Depots) im Playtest absichern; `ArenaConfig`-Radius 400 würde bei Durchmesser 800 passen.
  3. Anzahl Depots pro Team und Lage (offen schon in `kristall-modus.md`).
  4. Prüft Lock-on Sichtlinie (Deckung wirksam) oder nicht? Entscheidung bei Patrick.
  5. Symmetrie: Spiegel- oder Rotationssymmetrie? (Vorschlag Spiegelung an der Mittelebene, einfacher zu balancieren.)
  6. Erste Arena nur Kristall-Modus, oder modulare Teile für spätere Modi?
  7. Teamfarben und Palette (GDD F8, `STYLE.md`) müssen vor den Asset-Briefs stehen.
  8. Minimap-Form und Höhendarstellung.
  9. Anzahl Kristallreihen und Kristallwerte (50 Kristalle laut [2], unsicher).
  10. Rotation: erst eine Arena, später 2–3 Varianten?

## Was wir bewusst anders machen (Vorschläge)
- (Vorschlag) **Eigenes Thema statt Standard-Himmelsinseln:** z. B. ein Archipel aus aufgespannten Ringen und Kristallkristall-Kolonnen, ein verlassener Orbital-Hafen, ein Canyon mit Wasserfällen, die in den Abgrund fallen, oder eine Wolken-Werkstatt. Wir entscheiden uns im `STYLE.md`; wichtig ist, dass die Silhouetten der Hauptformen (Insel, Säule, Landmarke) nicht an die Original-Stages erinnern.
- (Vorschlag) **Eigene Palette:** Wir wählen ein Farbschema, das zu den Teamfarben passt, und lassen uns nicht vom Original leiten. Ruhige Grundtöne für Umgebung, gesättigte Farben nur für Teams, Kristalle, Depots.
- (Vorschlag) **Eigener Layout-Ansatz:** Konstruktion aus unseren Flugwerten (Schwung durch Höhe) statt aus Original-Layouts. Layout zuerst als Graybox, dann Brief.
- (Vorschlag) **Sichtbare Höhenlesbarkeit:** Bodenringe, Höhenmarken an Landmarken, Schatten-Blobs auf dem Boden. Das hilft im 3D-Kampf besonders bei Lock-on.
- (Vorschlag) **Modular bauen:** Wenige Bausteine (Insel S/M/L, Säule, Ring, Brücke, Landmarke) → mehrere Arenen aus denselben Teilen, spart Assets und erleichtert IP-Prüfung.

## Quellen
1. Sammelmodus-Guide (PocketGamer) – https://www.pocketgamer.com/kick-flight/how-to-win-scramble-games-easily-kick-flight-tips (gelesen: Kristallreihen, Depot, Stages nicht beschrieben)
2. Guide Tipps zu allen Spielmodi (TouchTapPlay) – https://www.touchtapplay.com/kick-flight-guide-tips-tricks-to-winning-all-game-modes/ (nur über Suchsnippet und `kristall-modus.md`; Seite war per Abruf gesperrt)
3. Einsteiger-Guide (GamingOnPhone) – https://gamingonphone.com/guides/kick-flight-beginners-guide (gelesen: fliegende Stages, Layouts lernen, Minimap oben)
4. Analyse (Androidsis) – https://en.androidsis.com/kickflight/ (gelesen: farbenfrohe Umgebung, Anime-Look, Kristalle zur zentralen Basis) und Erste Eindrücke (GamerBraves) – https://www.gamerbraves.com/kick-flight-first-impressions/ (nur Suchsnippet: etwas Map-Variation; Seite gesperrt)
5. Spielmodus-Zusammenfassung (TouchTapPlay-Suchsnippet, siehe 2) – https://www.touchtapplay.com/?p=46155 (gesperrt, nur Snippet)
6. Review (Mobile Mode Gaming) – https://mobilemodegaming.com/2020/05/15/kick-flight-game-review-a-game-where-you-are-free-to-fly/ (nur Suchsnippet: 360-Grad-Flug als Stärke; Seite gesperrt)
7. Store-/Katalogseiten (TouchArcade, TapTap) – https://toucharcade.com/games/kick-flight (gesperrt, nur Snippet)
