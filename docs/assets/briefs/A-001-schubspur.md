# A-001: Schubspur und Hakenstoss (VFX-Texturen)

- **Status:** Brief – nicht blockierend (Platzhalter reichen für T-013)
- **Verwendet in:** T-013 (Flug-Feedback)
- **Stil-Rahmen:** `docs/design/STYLE.md` – Palette und Teamfarben dort sind **noch nicht ausgefüllt**;
  Start erst, wenn die Menschen sie festgelegt haben (GDD Offene Entscheidung F8).

## Spielfunktion
1. **Schubspur:** Erscheint, solange ein Spieler einen Schub (kurzer Tempostoss, ca. 0,6 s) ausführt.
   Sie soll Tempo vermitteln und Mitspielern/Gegnern zeigen: „Dieser Spieler beschleunigt gerade, und zwar
   in diese Richtung“.
2. **Hakenstoss:** Sehr kurzer Effekt (≤ 0,3 s) beim seitlichen Ausweich-Dash. Soll zeigen: „Dieser Spieler
   ist gerade ausgewichen“ und die Ausweichrichtung andeuten.

## Lesbarkeit im Spiel
- Auf 50+ Studs Distanz muss erkennbar sein, dass und in welche Richtung jemand beschleunigt.
- Schubspur und Hakenstoss müssen sich klar unterscheiden (Form/Rhythmus), nicht nur in der Farbe.
- Teamfarbe als Akzent, damit man Freund und Feind beim Schub sofort unterscheidet; der Grundton darf
  neutral/hell sein, damit die Teamfarbe einfärbbar bleibt (Textur möglichst graustufig, Färbung per
  `ParticleEmitter.Color` / `Trail.Color` im Spiel).
- Darf die Sicht des eigenen Spielers (Kamera hinter dem Charakter) nicht verdecken: eher schmal, nach hinten auslaufend.

## Unser Name
„Schubspur“ und „Hakenstoss“ (Arbeitsnamen aus dem GDD).

## Stil
Stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen (siehe STYLE.md). Keine Schrift,
keine Symbole mit Bedeutung, keine Logos.

## Technische Vorgaben
- Lieferumfang: 2–3 Texturen für `Trail` / `ParticleEmitter` (z. B. Streifen, Funken/Splitter), je 256×256
  oder 512×512 PNG mit Alpha, nahtlos wiederholbar in Längsrichtung (für Trail).
- Graustufen bzw. weiss auf transparent (Einfärbung im Spiel).
- Keine 3D-Modelle nötig.
- Ablage: `assets/pending/A-001/` mit kurzer Notiz, welche Textur wofür gedacht ist.
- Kein Upload zu Roblox (macht ein Mensch nach ip-checker-Prüfung und Freigabe).
