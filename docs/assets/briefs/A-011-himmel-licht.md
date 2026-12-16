# A-011: Himmel und Licht der Arena „Kreuzwind“

- **Status:** Brief fertig (Funktion und Technik). **Konzeptstart wartet auf Stil-Entscheidung** (GDD M4 Thema,
  M5 Palette, `docs/design/STYLE.md`). Ein Umsetzungs-Task (Lighting-Werte als Daten) wird erst danach geschnitten.
- **Verwendet in:** späterer Task „Licht und Himmel“ (noch nicht geschnitten)

## Spielfunktion
Himmel und Licht geben der Arena Weite und helfen bei der Orientierung im 3D-Flug: Man soll ohne Nachdenken wissen,
wo oben und unten ist und in welche Richtung man fliegt. Unter der Arena ist offener Abgrund, also kein Boden in
Sicht.

## Lesbarkeit im Spiel
- **Oben/unten:** Der Himmel ist oben deutlich heller bzw. anders gefärbt als unten. Der Abgrund unten wirkt tief
  (dunkler, dunstig), aber nicht schwarz.
- **Keine Blendung für ein Team:** Die beiden Teams greifen entlang einer Achse aufeinander an. Die Sonne bzw.
  hellste Stelle steht seitlich dazu, quer zur Angriffsachse und hoch. Kein Team fliegt beim Angriff in die Sonne.
- **Ein klarer Lichtwinkel** (Hauptlicht von schräg oben), damit Schatten auf Inseln die Höhe von Spielern verraten.
- **Ruhiger Hintergrund:** Der Himmel ist weniger gesättigt als Teamfarben, Kristalle und Horte. Keine starken
  Muster in Teamfarben-Tönen.
- Optional: ein ferner, grosser Orientierungspunkt am Horizont auf einer der beiden Seiten quer zur Angriffsachse
  (für beide Teams gleich nützlich).

## Name
Im Spiel ohne eigenen Namen. Assetnamen: `Sky_Crosswind`, Licht-Werte als Datensatz `Lighting_Crosswind`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, wenige grosse Farbflächen. Gemalt bzw. generiert im
eigenen Stil, **keine Fotos**, keine fremden Himmel-Texturen. Tageszeit und Stimmung: **offen (GDD M4)**.

## Technische Vorgaben
- Skybox: 6 Seiten je 1024 × 1024, nahtlos an den Kanten.
- Dazu ein Vorschlag als Text (keine Studio-Änderung): Sonnenrichtung, Umgebungslicht, Nebelfarbe und
  Nebeldistanz (Nebel nicht näher als 600 Studs, damit die Leuchtfeuer sichtbar bleiben), Farbkorrektur.
- Keine Schrift, keine Symbole, keine realen Orte oder Gebäude.
