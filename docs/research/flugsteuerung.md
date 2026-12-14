# Flugsteuerung

Stand: 2026-12-14. Recherche-Tiefe: gering bis mittel. Es gibt keine offiziellen Control-Docs und kein Wiki; Zahlen (Geschwindigkeit, Dauer, Kosten) sind in **keiner** gefundenen Quelle genannt.

## Kurzfassung
Das Original wird per Touch mit einer Hand gesteuert. Ein Tipp startet den Flug bzw. löst einen Boost aus. Ein Joystick erscheint erst beim Berühren und Halten und steuert Links/Rechts/Hoch/Runter. Wischgesten erledigen Spezialmanöver: nach unten = schnell stoppen, hoch-dann-runter = Kehrtwende, seitliches Wischen = Ausweich-Boost. Ein gut getimter Ausweicher im Moment eines Treffers gibt einen "perfekten Ausweicher" mit kürzerer Erholung für einen Konter. Nahkampf-Angriffe laufen über Zielwahl (Gegner-Icon antippen) und Skill-Buttons; Nahkämpfer stürmen dann auf das Ziel zu. Zur Kamera, zu Arena-Grenzen/Höhe und zu Zahlen gibt es keine belegten Angaben.

## Mechanik im Detail

### Eingabe
- Joystick bewegt den Kämpfer links/rechts/hoch/runter; er erscheint erst, wenn man den Bildschirm berührt und hält — [Q3]
- Tipp auf den Bildschirm = Boost/Beschleunigung — [Q3]; Doppeltipp = Boost-Dash, verbraucht Energie, regeneriert langsam — [Q2] (Energiebalken, siehe Widerspruch unten)
- Ein kurzer Tipp lässt den Helden abheben (Flugstart) — [Q4]
- Freie Bewegung vorwärts, rückwärts, hoch, seitlich, scharfe Kurven — [Q4], [Q5]
- Spielbar mit einem Daumen; Gesten sollen unnötige Fingerwege sparen; langsame Lernkurve laut Reviewer — [Q4]
- Skill-/Ability-Buttons unten am Bildschirm; Aktivierung durch Darüberwischen bzw. Hochwischen — [Q4], [Q2]

### Bremsen, Wenden, Ausweichen
- Nach unten wischen während des Flugs = schnell anhalten — [Q2], [Q3]
- Hoch- dann Runterwischen (bzw. Hoch/Runter-Flick) = Kehrtwende um 180 Grad — [Q2], [Q3], [Q4]
- Seitliches Wischen = schnelle Seitwärtsbewegung — [Q4]; Wischen in beliebige Richtung = Ausweich-Boost in diese Richtung — [Q6]
- Perfekter Ausweicher: Ausweich-Boost genau beim Eintreffen eines Angriffs; kurzer visueller Blitz, verkürzte Erholung, sofortiger Konter möglich — [Q6]
- Frei "Schweben" als eigener Zustand: nicht belegt (Annahme: Loslassen = Gleiten/Abbremsen)

### Ausdauer / Energie
- Ein Guide beschreibt einen Energiebalken neben der HP-Anzeige, den Boost verbraucht und der sich langsam füllt — [Q2]
- Ein anderer Guide erwähnt keinen Energiebalken, nur einen Ring um den Spezial-Button, der sich beim Bewegen und Angreifen füllt — [Q3]. **Widerspruch/Unklarheit**: Der Ring ist die Ultimate-Ladung (füllt durch Bewegen, Angreifen, Besiegen — [Q2]); ob es zusätzlich Boost-Energie gibt, ist nur durch [Q2] belegt.
- Kicker-Skill (Standard-Fähigkeit) hat Abklingzeit statt Ladering — [Q2], [Q3]

### Geschwindigkeitsmodifikatoren
- Mehr getragene Kristalle = langsamer — [Q6]
- Flagge tragen = deutlich langsamer — [Q6]
- Knockdown/KO lässt Flagge fallen; KO schickt getragene Kristalle zurück — [Q6]
- Kämpfertypen: Speed, Support, Tank, Angriff — [Q3]
- Ein Speed-Skill: Dash auf Gegner, bricht dessen Guard — [Q2], [Q6]. Ein Ultimate erhöht kurz das Tempo und schleudert Nahe nach oben — [Q6]

### Übergang zum Kampf
- Gegner-Icon rechts am Bildschirm antippen = Ziel sperren; Fernkämpfer schiessen aus der Distanz, Nahkämpfer stürmen aufs Ziel zu — [Q3]
- Knockback kann Ball-Träger zum Fallenlassen bringen — [Q6]
- Erste Schläge zu setzen wird empfohlen — [Q6]
- Genaue Kick-Eingabe (Auto-Kick bei Nähe? eigener Button?): nicht belegt

### Arena / Kamera
- Freier Flug "überall im Feld"; 3 Minuten, 4v4 — [Q1], [Q3]
- Arena-Höhe, Grenzen, Out-of-Bounds-Verhalten: nicht belegt
- Kamera-Bezug der Steuerung (Verfolgerkamera, relative Richtung, Lock-on-Kamera): nicht belegt

### Vorschläge für unsere Umsetzung (Vorschlag, nicht aus dem Original)
- (Vorschlag) Steuerung relativ zur Kamera; Maus/Stick = Blickrichtung, Taste = Boost, mobil: Joystick links, Boost-Button rechts.
- (Vorschlag) Boost-Energie 100, Boost kostet ca. 25, Regeneration ca. 15/s nach 0,8 s Pause; Basisgeschwindigkeit ca. 60 Studs/s, Boost ca. 110 Studs/s.
- (Vorschlag) Bremsen = eigene Taste mit rascher Verzögerung (ca. 0,25 s bis Stillstand); Kehrtwende als schnelle 180-Grad-Drehung (ca. 0,2 s).
- (Vorschlag) Ausweich-Dash mit Kurz-Unverwundbarkeit; Perfect-Evade-Fenster ca. 0,15 s vor Treffer mit verkürztem Cooldown.
- (Vorschlag) Weiche Arena-Grenze: Höhenlimit und Rand drücken sanft zurück statt Tod.
- (Vorschlag) Lock-on-Taste: Ziel wählen, Kamera zieht sanft nach, Kick-Anflug mit Auto-Steuerung zum Ziel.
- Alle Zahlen oben sind Startwerte für Playtests und gehören nach `src/shared/Data/`.

## Spielgefühl / Feedback
- Gesten sollen schnelles, flüssiges Spiel mit einer Hand erlauben — [Q4]
- Perfekter Ausweicher: kurzer farbiger Blitz als Rückmeldung — [Q6]
- Countdown-Anzeige für Kicker-Skill, Ring für Ultimate — [Q2], [Q3]
- Zielanzeigen: Icons der Gegner am Rand; Minimap zeigt Ziele/Team/Gegner — [Q3], [Q6]
- (Vorschlag) Geschwindigkeitslinien und leichter FOV-Anstieg beim Boost, Sound-Cue beim perfekten Ausweichen.

## Offene Fragen
- Konkrete Geschwindigkeiten, Boost-Dauer/-Kosten, Cooldowns: keine Quelle. Videoanalyse (Gameplay-Videos) wäre nötig.
- Gibt es wirklich einen Boost-Energiebalken? Nur [Q2], andere Guides widersprechen indirekt.
- Wie wird ein normaler Kick ausgelöst und wie sieht der Anflug aus?
- Kamera: fix hinter dem Spieler, frei, oder Ziel-bezogen? Ist die Steuerung kamera- oder charakterrelativ?
- Arena: Höhengrenze, Ränder, Hindernisse, Out-of-Bounds-Verhalten.
- Gibt es Schweben im Stand oder Dauerbewegung?
- Hinweis: Zwei Quellen wurden nicht abgerufen (HTTP 403: MrGuider, GamerBraves-Volltext, TouchArcade, Medium); Aussagen dazu stammen aus Suchzusammenfassungen.

## Quellen
1. App-Store-/Händlerbeschreibung via Suchzusammenfassung (3 Minuten, 4v4, freier Flug) – https://toucharcade.com/games/kick-flight
2. Kick-Flight Guide (Boost-Energie, Gesten, Kicker-Skill) – https://www.touchtapplay.com/kick-flight-guide-tips-tricks-to-winning-all-game-modes/ (Details teils aus Suchzusammenfassung; zweite Abfrage lieferte Q6-Inhalt)
3. Beginner's Guide – https://gamingonphone.com/guides/kick-flight-beginners-guide/
4. Review (Gesten, Einhandsteuerung) – https://en.androidsis.com/kickflight/
5. First Impressions – https://www.gamerbraves.com/kick-flight-first-impressions/ (nur Suchzusammenfassung)
6. Tips-Guide (Ausweich-Boost, perfekter Ausweicher, Tempo-Abzüge, Modi) – https://www.touchtapplay.com/kick-flight-guide-tips-tricks-to-winning-all-game-modes/ (Abruf mit Detailauszug; Hinweis: eventuell dieselbe Seite wie Q2, daher faktisch unabhängige Quellen weniger)
7. Scramble-Tipps (nur Moduskontext, keine Steuerung) – https://www.pocketgamer.com/kick-flight/how-to-win-scramble-games-easily-kick-flight-tips
