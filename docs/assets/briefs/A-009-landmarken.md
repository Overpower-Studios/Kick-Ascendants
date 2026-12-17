# A-009: Landmarken (Achsturm und Leuchtfeuer)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-040 (Achsturm), T-043 (Leuchtfeuer)

## Spielfunktion
In freiem 3D-Flug verliert man leicht die Orientierung. Drei grosse Landmarken zeigen jederzeit, wo man ist:
- **Achsturm** (einmal, genau in der Mitte der Arena): markiert die Mitte, um die herum gekämpft wird. Er ist Deckung
  für Kämpfe in der Mitte und hat oben eine kleine Landefläche, den höchsten Punkt der Arena für einen Sturzflug.
  Neutral.
- **Leuchtfeuer** (zwei, je eins hinter dem Spawn jedes Teams): ein hoher, schlanker Mast mit leuchtendem Kopf in
  Teamfarbe. Er zeigt aus der ganzen Arena: dort ist meine Seite, dort ist die gegnerische.

## Lesbarkeit im Spiel
- Achsturm: von **jeder** Stelle der Arena (bis 360 Studs) als Mitte erkennbar. Die Silhouette unterscheidet sich klar
  von Pfeilern (A-007): z. B. dicker, mit markanter Spitze oder Krone. Die Landefläche oben ist aus 100 Studs
  erkennbar. Gleich von allen Seiten (rotationssymmetrisch oder mindestens spiegelsymmetrisch in beide Richtungen),
  weil er für beide Teams gleich aussehen muss.
- Leuchtfeuer: Der Kopf ist aus **600 Studs** als heller Punkt in Teamfarbe erkennbar (flache Fläche, kein Neon im Asset). Den Mast liest
  man als dünne Linie. Den Kopf als eigenes Teil `TeamAccent` anlegen, die Farbe setzt der Code.
- Beide höher als alles andere in ihrer Umgebung. Sie dürfen Spieler nicht blenden (Leuchten nur am Kopf, kein
  grosser Lichtkegel).

## Name
Im Spiel: **Achsturm**, **Leuchtfeuer**. Assetnamen: `AxisTower`, `Beacon`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`. Thema/Formsprache: entschieden (GDD M4, siehe unten). Die Landmarken dürfen die stärksten Formen der
Karte sein, aber nichts darf an ein bestehendes Bauwerk oder Logo erinnern.

## Farben und Thema (entschieden 2026-12-17)
- **Thema „Windmühlen-Archipel“** (GDD M4): Windräder aus hellem Holz `#C9A27A` / `#946F4D` und Segeltuch `#F4EFE3` /
  `#CFC6B4` sind die Landmarken.
- **Achsturm:** als Windmühlenturm. Das Windrad muss die Symmetrie-Vorgabe oben halten (z. B. liegend oder mit
  senkrechter Achse) und darf die Landefläche nicht verdecken. Drehen per Code, Flügel ohne Kollision.
- **Leuchtfeuer:** kein Neon und keine Emission im Asset (STYLE.md). Der Kopf `TeamAccent` wirkt über Grösse und eine
  flache, zweitönige Fläche (im Modell Weiss, der Code setzt Team-Hell und Team-Hauptton). Ob der Code Neon behält,
  ist offen (STYLE.md S6).
- Ob es zusätzlich freistehende Windräder als dritte Landmarke gibt, ist offen (nicht im Layout).

## Technische Vorgaben
- `AxisTower`: Schaft Ø 20 Studs (max. 24 an einzelnen Stellen), Höhe 188 Studs (Y 40–228), obenauf Plattform
  Ø 36 Studs, 4 Studs dick, ebene Oberseite. Modular stapelbar wie die Pfeiler erlaubt (Segment-Höhe 20), gesamt
  ≤ 8'000 Tris (Ausnahme vom Prop-Budget, weil das Teil nur einmal vorkommt).
- `Beacon`: Mast Ø 6 Studs, 200 Studs hoch. Kopf 10 × 10 × 10 Studs (Bounding Box), benanntes Teil `TeamAccent`.
  ≤ 2'500 Tris.
- Kollision: Zylinder bzw. Box, ohne kleine Vorsprünge.
- Texturen 512 × 512 (max. 1024). Keine Schrift, keine Symbole mit Bedeutung.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
