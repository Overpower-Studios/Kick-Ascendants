# A-007: Pfeiler und Windtor (Hindernisse)

- **Status:** bereit für asset-designer (2026-12-17). Stil, Farben und Thema: `docs/design/STYLE.md` (entschieden).
- **Verwendet in:** T-040 (Pfeiler), T-043 (Windtor)

## Spielfunktion
**Pfeiler** sind hohe, senkrechte Hindernisse im Luftraum. Sie unterbrechen Sichtlinien, erzwingen Kurven und
bieten Deckung im Luftkampf. Ein Pfeiler trägt oben die Hochwarte, einen Startpunkt für den Sturzflug.
Pfeiler stehen frei, ihr Fuss hängt im Leeren.

Das **Windtor** ist ein grosser Ring, durch den man hindurchfliegt. In seiner Mitte schwebt ein Kristall: Wer den
Umweg durchs Tor nimmt, wird belohnt. Es dient ausserdem als Orientierungspunkt auf einer Flanke der Arena.

## Lesbarkeit im Spiel
- Pfeiler: Auf 200+ Studs als **senkrechte, massive Säule** erkennbar. Man soll sofort sehen, dass man nicht
  hindurchfliegen kann. Die Silhouette bleibt rund bzw. ohne vorstehende Teile (keine Äste, keine Haken).
- Höhenlesbarkeit: Wiederkehrende waagrechte Markierungen (Ringe, Bänder, Absätze) etwa alle 20 Studs, damit man im
  Flug abschätzen kann, wie hoch man ist.
- Windtor: Die **Öffnung** muss aus 150 Studs eindeutig als „hier durch“ lesbar sein (heller Innenrand, kein
  Leuchten). Neutral, keine Teamfarbe.
- Beide entsättigt gegenüber Spielern, Kristallen und Horten.

## Name
Im Spiel: **Pfeiler**, **Windtor**. Assetnamen: `Pillar_Segment`, `Pillar_Foot`, `Pillar_Cap`, `WindGate`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`. Thema und Formsprache: entschieden (GDD M4, siehe unten). Eigener Entwurf, passend zum Insel-Baukasten
(A-006).

## Farben und Thema (entschieden 2026-12-17)
- **Thema „Windmühlen-Archipel“** (GDD M4). Pfeiler aus Fels `#8C8579` / `#6B655C` mit Bändern aus Holz `#C9A27A` /
  `#946F4D` als Höhenmarken. Windtor als Ring aus Holz mit Segeltuch `#F4EFE3` / `#CFC6B4`.
- **Statt „Leuchten innen“:** heller Innenrand aus Segeltuch gegen den dunkleren Holzrahmen. Kein Neon, kein Glühen.
- Neutral, keine Teamfarbe, keine Kontur.

## Technische Vorgaben
- **Pfeiler modular**, damit verschiedene Höhen (110–190 Studs) aus denselben Teilen entstehen:
  - `Pillar_Segment`: Ø 16 Studs, Höhe 20 Studs, oben und unten nahtlos stapelbar, ≤ 800 Tris.
  - `Pillar_Foot`: unteres Ende (hängt frei), Ø ≤ 16, Höhe ≤ 15, ≤ 1'200 Tris.
  - `Pillar_Cap`: oberes Ende ohne Plattform, Ø ≤ 18, Höhe ≤ 6, ≤ 800 Tris. (Die Hochwarte-Plattform obenauf ist
    A-008.)
  - Aussendurchmesser **höchstens 16 Studs** über die ganze Höhe (Ausnahme Cap ≤ 18). Der Blockout hält zu anderen
    Objekten genau 25 Studs frei; breitere Formen würden das unterschreiten.
  - Kollision: Zylinder bzw. Box je Segment.
- **Windtor:** Innendurchmesser **mindestens 30 Studs** (freie Öffnung, nichts ragt hinein), Ringdicke (radial)
  4 Studs, Tiefe in Flugrichtung ≤ 6 Studs. ≤ 3'000 Tris. Pivot in der Ringmitte, Durchflugachse = lokale X-Achse.
  Kollision nur am Ring, die Öffnung bleibt frei.
- Texturen 512 × 512 (max. 1024). Keine Schrift, keine Symbole mit Bedeutung.

## Prüfliste (aus `docs/design/STYLE.md`)
- [ ] Silhouette als schwarze Fläche eindeutig?
- [ ] Nur zwei Tonstufen pro Farbe, harte Kante?
- [ ] Farb-Hierarchie eingehalten (Umgebung leiser als Team- und Kristallfarbe)?
- [ ] Auf Handy-Grösse in Bewegung lesbar?
- [ ] Keine Schrift, Logos, Symbole mit Bedeutung?
- [ ] Kein Glühen, Neon, Verlauf?
