# A-005: UI-Icons Kristall-Modus

- **Status:** Brief fertig, Konzept offen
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

## Technische Vorgaben
- PNG mit Transparenz, je 128×128 px (wird herunterskaliert), alternativ ein Sprite-Sheet 512×512.
- Keine Schrift, keine Buchstaben/Zahlen im Bild, keine Symbole mit politischer/religiöser Bedeutung,
  nichts, was als Warn-/Gefahrensymbol realer Normen oder als Marke gelesen werden könnte.
