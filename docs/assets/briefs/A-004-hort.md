# A-004: Hort (Team-Lager für Kristalle)

- **Status:** Brief fertig, Konzept offen
- **Verwendet in:** T-021, T-022, T-024, T-025 (ersetzt dort den Platzhalter)

## Spielfunktion
Der Hort ist ein stationäres Bauwerk, das einem Team gehört. **Jedes Team hat genau einen Hort**, er steht
nahe am Startpunkt des Teams. Die Arena ist zwischen den Teams gespiegelt; das gleiche Modell steht also
zweimal, nur die Teamfarbe unterscheidet sich.
Spieler fliegen mit ihren eingesammelten Kristallen dorthin und lagern sie in einer Zone um den Hort ein
(Halten einer Taste, ca. 1,5 s). Der Hort:
1. **lagert** Kristalle. Seine Widerstandskraft wächst mit dem Bestand: Je mehr eingelagert ist, desto
   länger muss man auf ihn einschlagen, um ihn zu leeren.
2. **verteidigt** sich: Er feuert in kurzen Abständen auf Gegner im Umkreis von ca. 25 Studs, auch wenn er leer ist.
3. **kann beschädigt werden**: Gegner treten auf ihn ein; mit jedem genügend starken Schaden fällt ein
   Kristall heraus. Ein leerer Hort kann nicht beschädigt werden und ist nie „zerstört“ oder abgeschaltet.

## Lesbarkeit im Spiel
- Auf **150+ Studs** eindeutig als Landmarke erkennbar; Teamzugehörigkeit auf einen Blick über eine
  grosse **Teamfarben-Akzentfläche** (Teamfarbe wird per Code gesetzt – diese Fläche als eigenes Teil/Material-Slot anlegen).
- Die **Einlagerzone** (Radius ca. 12 Studs um den Hort) muss erkennbar sein, z. B. durch eine Bodenplatte,
  einen Ring oder Markierungen – Gestaltung frei.
- Ein klar erkennbarer **Abwehr-Punkt**, von dem die Schüsse ausgehen (Attachment-Position mitliefern).
- **Füllstand ist der wichtigste Zustand:** ein Element, das per Code skaliert/eingefärbt werden kann und
  von „leer“ bis „sehr voll“ (ca. 0–50 Kristalle) stufenlos lesbar ist. Ein leerer Hort soll sichtbar leer
  wirken, aber weiterhin „in Betrieb“ (er schiesst ja noch).
- **Treffer-Feedback:** Eine Fläche oder ein Teil, das per Code kurz aufblitzen kann, wenn der Hort Schaden
  nimmt bzw. ein Kristall herausfällt. Keine eigenen Schadens- oder Zerstörungs-Varianten nötig.
- Darf im Kampf nicht mit Spielercharakteren oder Kristallen verwechselt werden.

## Name
Im Spiel: **Hort**. Assetname: `Vault`.

## Stil-Rahmen
Siehe `docs/design/STYLE.md`: stilisiert, Cel-Shading-artig, klare Formen, wenige grosse Farbflächen.
Form frei – eigener Entwurf, der zur Formsprache der Kristalle (A-003) passt.

## Technische Vorgaben
- Grösse im Spiel: ca. **16 Studs Durchmesser, 20 Studs Höhe** (ohne Einlagerzone); Einlagerzone als
  separates flaches Teil mit 24 Studs Durchmesser.
- Tri-Budget: **≤ 5'000 Tris** gesamt.
- Texturen 512×512 (max. 1024).
- Modell mit benannten Teilen: `TeamAccent`, `FillIndicator`, `HitFlash`, `DefensePoint` (Attachment), `DepositZone`.
- Kollision: einfache Hülle für Kick-Treffer (später T-026), Einlagerzone ohne Kollision.
- Keine Schrift, keine Symbole mit Bedeutung.
