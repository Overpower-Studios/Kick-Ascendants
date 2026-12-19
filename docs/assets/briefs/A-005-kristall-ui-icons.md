# A-005: UI-Icons Kristall-Modus

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-028 (HUD), T-029 (Anzeige über Spielern), T-030 (Minimap)

## Spielfunktion
Kleine 2D-Icons für die Oberfläche des Modus „Kristallhatz“:
1. **Kristall-Icon** – neben Zahlen (z. B. „3“ oder „24“) im HUD und über Spielern, die Kristalle tragen; auch als Minimap-Marker für Kristalle im Feld.
2. **Hort-Icon** – Minimap-Marker und Teamscore-Anzeige; wird per Code in Teamfarbe eingefärbt. Ein leerer Hort wird per Code blasser dargestellt – die Form muss auch mit reduzierter Deckkraft erkennbar bleiben.
3. **Top-Träger-Markierung** – Minimap-Marker für den gegnerischen Spieler mit den meisten Kristallen („Kopfgeld“-Ziel); muss sich klar von normalen Spieler-Markern abheben.
4. **Spieler-Marker** – einfacher Richtungspfeil/Punkt für Teamkameraden auf der Minimap (per Code eingefärbt).
5. **Warnsymbol „Hort wird angegriffen“** für das HUD-Banner.

## Lesbarkeit im Spiel
- Müssen bei **24×24 px** (Minimap) und **48×48 px** (HUD) eindeutig unterscheidbar sein.
- Kristall-Icon muss zur Form des 3D-Kristalls (A-003) passen, sobald dieser freigegeben ist.
- Einfärbbare Icons (Hort, Spieler-Marker) weiss/graustufig anlegen, damit `ImageColor3` die Teamfarbe setzt.
- Gute Lesbarkeit vor hellem Himmel und dunklen Flächen: Kontur oder Schatten einplanen.

## Name
Assetnamen: `Icon_Crystal`, `Icon_Vault`, `Icon_TopCarrier`, `Icon_Teammate`, `Icon_VaultAlert`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: klare Formen, wenige Flächen, passend zum Cel-Shading-Look.

## Farben und Thema (entschieden 2026-12-17)
- **Kristall-Icon:** Kristall-Violett `#B48CFF` / `#7A55D6` mit Kontur `#1E1F24`, gleiche Form wie A-003.
- **Hort, Spieler-Marker, Top-Träger:** Weiss (+ `#C9CED6`) mit dunkler Kontur, der Code färbt in Teamfarbe (Team A Blau
  `#2F80FF`, Team B Orange `#FF8A1E`).
- **Warnsymbol:** Weiss mit dunkler Kontur anlegen. Die Warnfarbe (Signal-Magenta `#FF3D7F`) ist noch offen (STYLE.md
  S3) und kommt per Code. Das Symbol muss ohne Farbe als Warnung lesbar sein: Bei Rot-Grün-Schwäche wird Magenta grau.

**Prompt-Ergänzung** (direkt nach dem Stil-Prompt aus STYLE.md, hat Vorrang, siehe STYLE.md S8): `flat 2D icon, straight front view, transparent background instead of grey, white pictogram with dark outline, no three-quarter view`.

## Technische Vorgaben
- PNG mit Transparenz, je 128×128 px (wird herunterskaliert), alternativ ein Sprite-Sheet 512×512.
- Keine Schrift, keine Buchstaben/Zahlen im Bild, keine Symbole mit politischer/religiöser Bedeutung,
  nichts, was als Warn-/Gefahrensymbol realer Normen oder als Marke gelesen werden könnte.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
