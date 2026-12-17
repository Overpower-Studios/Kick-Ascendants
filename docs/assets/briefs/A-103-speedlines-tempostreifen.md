# A-103: Speedlines (Bildschirm) und Tempo-Streifen (Welt)

- **Status:** Brief fertig – Start erst nach Bestätigung der Palette (GDD F8, STYLE.md-Vorschlag „Speedlines“)
- **Verwendet in:** T-118 (Speedlines-Overlay), T-117 (Tempo-Streifen hinter Figuren); eingebaut in T-123.
  Ersetzt den Teil „Geschwindigkeitslinien“ aus A-001.
- **Stil-Rahmen:** `docs/design/STYLE.md` und GDD „Movement-Animation & VFX“, Stilregeln und Lesbarkeitsregeln

## Spielfunktion
1. **Speedlines-Overlay:** Liegt über dem Bild des eigenen Spielers, wenn er sehr schnell ist (Tempostoss,
   Sturzflug, viel Schwung). Gezeichnete Linien laufen vom Bildrand Richtung Mitte und vermitteln Tempo. Das Bild
   wechselt 12-mal pro Sekunde zwischen 4 Varianten (abgehackt, nicht fliessend).
2. **Tempo-Streifen:** Band, das in der Welt hinter schnellen Figuren hergezogen wird, damit andere Spieler sehen:
   „Diese Figur ist gerade sehr schnell, in diese Richtung“.

## Lesbarkeit im Spiel
- **Speedlines:** Die Bildmitte muss frei bleiben – ein Kreis mit ca. 45 % der halben Bilddiagonale ist komplett
  transparent (dort liegen später Fadenkreuz und Zielmarkierung). Linien werden zur Mitte hin dünner und enden
  spitz. Nicht zu dicht: der Hintergrund bleibt zwischen den Linien gut sichtbar.
- **Tempo-Streifen:** auf 50+ Studs als Richtung lesbar; schmal; in Teamfarbe einfärbbar.

## Stil
- Gezeichnete, leicht unregelmässige Striche mit spitzen Enden, wie mit Tusche gezogen – nicht perfekt gerade,
  verschiedene Längen und Dicken.
- Flächig, kein Glühen, keine Unschärfe.
- Tempo-Streifen: zweitönig (helle Mitte, etwas dunklere Kante) mit ausfransendem, unruhigem Rand.
- Keine Schrift, keine Symbole.

## Unser Name
„Speedlines“ und „Tempo-Streifen“; Assetnamen `SpeedlinesOverlay`, `SpeedStreak`.

## Technische Vorgaben
- `SpeedlinesOverlay`: 4 Varianten als **2 × 2 Sprite-Sheet**, 1024 × 1024 px (Variante 512 × 512), quadratisch,
  wird im Spiel auf den Bildschirm gestreckt (auch 16:9 und Hochformat-Handy prüfen – die freie Mitte muss rund
  bleiben, darum Linien nur in den Randbereichen). Weisse Linien auf transparent (Deckkraft regelt das Spiel);
  zusätzlich eine zweite Datei mit identischen Linien in `#1E1F24` für hellen Himmel.
- `SpeedStreak`: 256 × 64 px, Längsrichtung = Breite, **nahtlos wiederholbar in Längsrichtung** (für `Beam`/`Trail`),
  Weiss + Hellgrau auf transparent (wird eingefärbt).
- Harte Alphakanten.
- Ablage: `assets/pending/A-103/` mit Notiz und Vorschau des Overlays in 16:9 und 9:19,5 über einem Himmelsbild
  (eigenes, neutrales Testbild).
- Kein Upload zu Roblox (macht ein Mensch nach ip-checker-Prüfung und Freigabe).
