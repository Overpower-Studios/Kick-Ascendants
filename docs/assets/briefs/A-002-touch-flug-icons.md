# A-002: Icons für die Touch-Flugsteuerung

- **Status:** Brief – nicht blockierend (Platzhalter reichen für T-009/T-010)
- **Verwendet in:** T-009 (Joystick), T-010 (Aktions-Buttons)
- **Stil-Rahmen:** `docs/design/STYLE.md` – Palette dort ist **noch nicht ausgefüllt**; Start erst nach
  Festlegung (GDD Offene Entscheidung F8).

## Spielfunktion
Auf Handys und Tablets löst der Spieler jedes Manöver über einen runden Button rechts unten aus;
links steuert er mit einem Joystick, der dort erscheint, wo der Daumen aufsetzt. Der Spieler kann am Boden laufen
und in die Luft wechseln; manche Buttons sind am Boden abgedunkelt. Benötigte Icons:

| Icon | Manöver (unser Name) | Was der Spieler verstehen muss |
|---|---|---|
| Schub | Schub | „Kurz stark beschleunigen“ – wichtigster Button, wird am häufigsten gedrückt |
| Haken | Haken | „Schnell zur Seite ausweichen“ |
| Bremse | Vollbremsung | „Sofort anhalten“ |
| Kehre | Kehre | „Um 180° umdrehen“ |
| Hoch | Springen / Steigen | „Am Boden springen, in der Luft nach oben fliegen; zweimal schnell tippen = abheben bzw. Flug beenden“ – muss beide Bedeutungen tragen |
| Runter | Sinken | „Nach unten fliegen“ |
| Joystick-Ring + Knopf | Bewegen | Basisring und beweglicher Knopf des Joysticks |

## Lesbarkeit im Spiel
- Auf einem kleinen Handy-Display bei ca. 44–64 pt Buttongrösse eindeutig unterscheidbar, auch im Augenwinkel.
- Jedes Icon an der Form allein erkennbar (nicht nur über Farbe) – Farbschwäche beachten.
- Zustand „nicht verfügbar“ (Abklingzeit / zu wenig Energie) wird im Spiel durch Abdunkeln dargestellt;
  Icons müssen auch abgedunkelt noch erkennbar sein.
- Halbtransparent über der 3D-Szene (Himmel, Wolken, Charaktere) gut lesbar: klare Kontur.
- Keine Teamfarbe (Steuerelemente sind für alle gleich).

## Unser Name
Icon-Set „Flugsteuerung Touch“.

## Stil
Stilisiert, klare Formen, wenige Farbflächen (siehe STYLE.md). Keine Schrift/Buchstaben auf den Icons,
keine Symbole mit politischer/religiöser Bedeutung, keine Logos.

## Technische Vorgaben
- Je Icon ein PNG mit Alpha, 256×256, einfarbig weiss (Einfärbung per `ImageColor3` im Spiel), Motiv mit
  ca. 15 % Innenabstand.
- Joystick: zwei PNGs (Ring, Knopf), 256×256.
- Ablage: `assets/pending/A-002/` mit Dateinamen nach Manöver (z. B. `schub.png`).
- Kein Upload zu Roblox (macht ein Mensch nach ip-checker-Prüfung und Freigabe).
