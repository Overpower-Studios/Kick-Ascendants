# A-008: Plattformen (Team-Spawn und Hochwarte)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-040 (ersetzt die Platzhalter-Plattformen)

## Spielfunktion
- **Team-Spawn-Plattform:** Hier erscheinen die vier Spieler eines Teams zu Matchbeginn und nach jedem Respawn. Sie
  liegt erhöht hinter dem eigenen Hort, am äusseren Ende der Teamseite. Von ihrer Kante läuft man ab und gleitet zum
  Hort hinunter. Es gibt eine Plattform pro Team, gespiegelt.
- **Hochwarte:** kleine, hoch gelegene Plattform auf einem Pfeiler (A-007), die höchste Landefläche der Teamseite.
  Spieler landen dort, um von oben im Sturzflug Tempo aufzubauen. Neutral, eine pro Teamseite.

## Lesbarkeit im Spiel
- Spawn-Plattform: **Teamfarbe** auf einen Blick, auch von der gegnerischen Seite aus 300+ Studs. Dafür eine grosse
  Akzentfläche `TeamAccent`, die per Code eingefärbt wird. Wer auf ihr steht, soll sehen: hier bin ich sicher, dort
  vorne geht es los (Blickrichtung zur Arenamitte kenntlich machen, z. B. durch eine offene Vorderkante).
- Hochwarte: aus 200 Studs als Landepunkt erkennbar (helle Oberseite, deutliche Kante). Neutral, keine Teamfarbe.
- Beide: Kanten flach gefast statt gerundet, keine Geländer, die beim Abheben im Weg sind (höchstens 1 Stud hohe Kante).

## Name
Im Spiel: **Team-Spawn**, **Hochwarte**. Assetnamen: `SpawnDeck`, `LookoutTop`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`. Thema/Formsprache: entschieden (GDD M4, siehe unten). Passend zu A-006 und A-007.

## Farben und Thema (entschieden 2026-12-17)
- **Thema „Windmühlen-Archipel“** (GDD M4). Plattformen als Holzdeck `#C9A27A` / `#946F4D` auf Fels `#8C8579` /
  `#6B655C`.
- `SpawnDeck`: `TeamAccent` als grosse Segeltuch- oder Wimpelfläche, im Modell Weiss; der Code setzt Team A Blau
  `#2F80FF` oder Team B Orange `#FF8A1E`. Teamfarbe in der Umgebung ist eine offene Ausnahme (STYLE.md S7).
- `LookoutTop`: neutral, helle Oberseite aus Segeltuch- oder Holzton.

## Technische Vorgaben
- `SpawnDeck`: begehbare, ebene Oberseite **20 × 20 Studs** (vier Spieler stehen nebeneinander), Gesamthöhe ≤ 8 Studs
  (Unterseite frei gestaltet), ≤ 3'000 Tris. Benannte Teile: `TeamAccent`, `Surface` (Kollision).
- `LookoutTop`: ebene Oberseite **20 × 20 Studs**, Höhe 2 Studs über dem Pfeiler-Ende, Unterseite schliesst an einen
  Pfeiler mit Ø 16 an (Pfeiler-Mitte = Plattform-Mitte). ≤ 2'000 Tris.
- Oberseite eben (≤ 0,5 Studs Abweichung), einfache Box-Kollision.
- Texturen 512 × 512 (max. 1024). Keine Schrift, keine Symbole mit Bedeutung.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
