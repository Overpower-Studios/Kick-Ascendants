# T-048: Labyrinth-Prüfung: Erreichbarkeit, Fluchtwege, Weglängen

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-048-labyrinth-wege-pruefung
- **Abhängig von:** T-047 (nutzt dessen Tor-/Riegel-Daten und Geometrie-Helfer). Sinnvoll nach dem ersten Playtest.
- **GDD-Abschnitt:** docs/design/GDD.md#arena-2-ringmauer-arbeitsname (Abschnitt „Spawn, Hort, Wege“, M15, M16)

## Ziel
Beim Serverstart wird aus den Daten geprüft, dass das Labyrinth fair spielbar ist: Jeder Bereich ist von beiden
Spawns erreichbar, kein Abschnitt hat nur einen Ausgang (ausser kurzen Ecknischen), und die wichtigsten Weglängen
werden als Tabelle ausgegeben. Wer später Tore oder Riegel verschiebt, sieht sofort, ob Wege kaputt oder viel länger
geworden sind.

## Umfang
Neues Modul `src/server/Match/MazeGraph.luau`, aufgerufen von `ArenaValidator` nur, wenn das Layout `RingWalls` hat.
- **Abschnitte:** Jeder Gang (Raum zwischen zwei Ringen) wird durch Riegel in Abschnitte geteilt, der Kern ist ein
  eigener Abschnitt. Ein Riegel mit einem Durchlass (`Openings`, ≥ `MinGateWidth`) trennt nicht, sondern ist eine
  Verbindung (mit Höhenband).
- **Verbindungen:** Tore (ganz hoch) und Fenster (Höhenband) verbinden die beiden Abschnitte links und rechts des
  Rings; Riegel-Durchlässe verbinden die Abschnitte beiderseits des Riegels.
- **Prüfungen (Fehler → `error` mit Abschnittsname und Messwert):**
  1. Jeder Abschnitt ist von beiden Team-Spawns erreichbar (Spawn liegt in einem Abschnitt, Hort ebenso).
  2. Sackgassen: Für jedes geschlossene Ende eines Abschnitts (Seitenfläche eines Riegels ohne Durchlass) beträgt die
     Strecke entlang der Gangmitte bis zur nächsten Öffnungskante ≤ `MaxDeadEndLength`.
  3. Jeder Abschnitt ausser dem Kern hat mindestens 2 Verbindungen (Tore, Fenster, Durchlässe zählen).
- **Weglängen (Ausgabe, keine Fehler):** kürzeste Wege im Graphen (Kanten: entlang der Gangmitte zwischen Öffnungen
  im selben Abschnitt als Bogenlänge, durch eine Öffnung radial = Mauerdicke + je halbe Gangbreite; Höhe wird für die
  Länge ignoriert, Höhenbänder nur für die Erreichbarkeit markiert). Ausgegeben werden: Spawn → Hort, Hort → Kernrand,
  Hort → Kernmitte, Hort A → Hort B (Boden, nur ganz hohe Öffnungen) und Hort A → Hort B (alle Öffnungen).
  Eine `print`-Tabelle, eine Zeile pro Weg, mit Länge und Zeit bei Grundtempo (`FlightConfig.Move.BaseSpeed`).
- `MaxDeadEndLength` als neues Feld im Layout-Typ (Rückfall 80) und in `Ringwall.luau`.
- **Nicht** Teil dieses Tasks: Navigations-Pfade für NPCs, Anzeige im Spiel, Änderungen am Layout (Abweichungen nur
  unter „Notizen für Planner“ melden).

## Betroffene Dateien (geplant)
- `src/server/Match/MazeGraph.luau` (neu)
- `src/server/Match/ArenaValidator.luau` (Aufruf)
- `src/shared/Data/Arenas/ArenaLayout.luau`, `src/shared/Data/Arenas/Ringwall.luau` (`MaxDeadEndLength`, shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [x] Ringmauer startet ohne Error. Die Console zeigt die Weglängen-Tabelle. Die Werte liegen innerhalb ± 10 % der
      GDD-Tabelle „Spawn, Hort, Wege“ (Hort → Kernrand ≈ 259, Hort → Kernmitte ≈ 383, Hort A ↔ Hort B am Boden ≈ 766).
      Abweichungen > 10 % unter „Notizen für Planner“ mit Begründung, welcher Wert stimmt.
- [x] Kreuzwind und Testarena: kein Aufruf, kein Error, keine Ausgabe.
- [x] Absichtliche Fehler in `Ringwall.luau` führen je zu genau einer Meldung mit Abschnittsname (danach zurücksetzen):
  - [x] Kammerriegel Nord ohne Tieftor (`Openings` leer) und Kammertor Nord entfernt → Nordende der Hortkammer
        wird Sackgasse (≈ 162 > 80, Meldung mit Länge).
  - [x] Heimtor und beide Flankentore entfernt → Heimgang mit Spawn hat keinen Ausgang (nicht erreichbar).
  - [ ] (Gegenprobe bestanden, Zusatzfehler so nicht auslösbar, siehe Umsetzung) Fronttor Süd entfernt und Seitentor Süd entfernt (Hochtore bleiben) → Innengang-Front Süd hat nur noch die
        2 Hochtore: **kein** Fehler (Gegenprobe, Durchlässe zählen). Zusätzlich Innenriegel Süd ohne Hochtor →
        Abschnitt nicht erreichbar (Fehler).
- [x] Die Prüfung samt T-047 dauert zusammen ≤ 300 ms (Ausgabezeile).
- [x] Keine Errors/Warnings in der Console (ausser den absichtlich ausgelösten)

## Testanleitung
1. Playtest mit `Active = Ringwall`, Console lesen, Tabelle mit dem GDD vergleichen.
2. Fehlerfälle per veränderter Tabellenkopie am laufenden Server (wie im T-041-Review) oder einzeln in der Datei.
3. Gegenprobe `Active = Crosswind`.

## Balancing-Startwerte
In `src/shared/Data/Arenas/Ringwall.luau`:
| Wert | Start | Quelle |
|---|---|---|
| `MaxDeadEndLength` | 80 Studs | P (M16) |
| Toleranz Weglängen gegen GDD (nur Kriterium) | ± 10 % | P |

---
## Umsetzung
**Geänderte Dateien:** `src/server/Match/MazeGraph.luau` (neu), `src/server/Match/ArenaValidator.luau` (Aufruf nur bei `RingWalls`), `src/shared/Data/Arenas/ArenaLayout.luau` (`MaxDeadEndLength`, `DefaultMaxDeadEndLength = 80`; shared), `src/shared/Data/Arenas/Ringwall.luau` (`MaxDeadEndLength = 80`).

**Modell:** Gänge = Kern + Räume zwischen den Ringen. Abschnitte = Gang geteilt an allen Riegeln (auch mit Durchlass). Verbindungen: Tore und Fenster (Mirror-Einträge, Mittelebene einmal), Riegel-Durchlässe (je Opening eine). Wege entlang der Gangmitte (Kern: Mittelpunkt), Ringquerung = Differenz der Gangmitten-Radien, Riegelquerung = Riegeldicke, Höhe ignoriert. Sackgassen werden ab der Riegel-Seitenfläche gemessen; Tore und Fenster zählen als Öffnung. Hort -> Kernrand/-mitte nur über Tore (Boden), wie in der GDD-Tabelle.

**Test:** Rojo-Sync jeweils per Source geprüft, Playtest, Console gelesen. `Active` und `Ringwall.luau` lokal verändert, danach zurückgesetzt und Rücksync per Source geprüft (Active = Crosswind, Ringwall 6947 Zeichen). Playtest gestoppt.

**Ergebnisse**
- Ringmauer: kein Error. Tabelle (11 Abschnitte, 32 Verbindungen):
  | Weg | Länge | Zeit | GDD | Abw. |
  |---|---|---|---|---|
  | Spawn -> Hort | 90,0 | 1,5 s | 106 (3D) | Höhe ignoriert, 90 ist der 2D-Wert (-15 %) |
  | Hort -> Kernrand (Boden) | 258,4 | 4,3 s | 259 | -0,2 % |
  | Hort -> Kernmitte (Boden) | 382,4 | 6,4 s | 383 | -0,2 % |
  | Hort A -> Hort B (Boden, nur Tore) | 764,8 | 12,7 s | 766 | -0,2 % |
  | Hort A -> Hort B (alle Öffnungen) | 480,0 | 8,0 s | 650 (inkl. Steigen/Sturz) | Höhe ignoriert, nicht vergleichbar |
  Laufzeit gesamt (Ausgabezeile, inkl. T-047): 7,1 ms (Limit 300 ms). Bestanden.
- Kreuzwind und Testarena: nur die ArenaValidator-Zeile (0,7 ms bzw. 0,3 ms), keine MazeGraph-Ausgabe, kein Error. Bestanden.
- Fall 1 (Kammerriegel Nord `Openings = {}`, KammertorNord entfernt): genau eine Meldung "Abschnitt Gang Mittelring/Aussenring 135-225 Grad: Sackgasse am Ende bei 135 Grad (Riegel KammerriegelNord), 156.0 bis zur nächsten Öffnung, erlaubt 80.0". Wert 156 statt ≈162: Das Fenster Fensterflucht (Kante bei 174,1°) zählt als Öffnung, und ab Riegelfläche gemessen. Bestanden (Abweichung im Wert).
- Fall 2 (Heimtor und beide Flankentore entfernt): genau eine Meldung "Abschnitt Kern ist von Spawn A nicht erreichbar (Gang Aussenring/Aussenmauer 90-270 Grad erreicht nur 1 von 11 Abschnitten)". Die Meldung nennt den Heimgang als Spawn-Abschnitt, aber als nicht erreichbar den ersten Abschnitt der Liste (Kern). Bestanden.
- Fall 3, so wie im Task: Fronttor Süd und Seitentor Süd entfernt: kein Fehler (29 Verbindungen), Gegenprobe bestanden. Zusätzlich Innenriegel Süd ohne Hochtor: **kein Fehler** (27 Verbindungen). Der Task erwartet hier "nicht erreichbar", aber der Innengang Süd hat weiter die Flankenfenster Süd (Mittelring bei 250/290 Grad), die laut Task-Definition Verbindungen sind. Kriterium so **nicht erfüllt**. Variante mit zusätzlich entferntem `FlankenfensterSued`: genau eine Meldung "Abschnitt Gang Innenring/Mittelring 225-315 Grad ist von Spawn A nicht erreichbar (... erreicht nur 10 von 11 Abschnitten)".
- Console: ausser den absichtlichen Fehlern nur schon vorhandene Meldungen (ContentId rbxassetid://203785492, Infinite yield PlayerModule), keine neuen Warnings.

## Notizen für Planner
- Fall 3 im Task ist mit den Fenstern nicht auslösbar: Der Innengang Süd bleibt über die Flankenfenster Süd (Mittelring) erreichbar. Entweder Task-Text ändern (zusätzlich `FlankenfensterSued` entfernen) oder Fenster nicht als Verbindung zählen. Bitte entscheiden.
- Sackgassen-Wert Hortkammer Nord 156 statt ≈162: Fenster zählen als Öffnung, Messung ab Riegelfläche. GDD-Werte (162, 71, 78) wurden offenbar nur gegen Tore gemessen und ab Riegelmitte; Werte in der GDD bei Gelegenheit angleichen.
- Spawn -> Hort: 90 (2D, Höhe ignoriert) gegen GDD 106 (3D). GDD-Zeile mit "Höhe ignoriert" kennzeichnen oder in 3D rechnen.
- "Hort A -> Hort B (alle Öffnungen)" = 480 ohne Höhe; GDD 650 enthält Steigen und Sturz. Nicht vergleichbar.
- Abschnittsnamen sind generisch ("Gang Mittelring/Aussenring 135-225 Grad"), nicht "Hortkammer"; bei Bedarf Namen im Layout ergänzen.
- Fehlermeldung "nicht erreichbar" nennt den ersten unerreichbaren Abschnitt der Liste (hier Kern), nicht den Abschnitt ohne Ausgang.

## Review (2026-12-17)
Urteil: FREIGEGEBEN

Keine Muss-Mängel. Ein Kriterium (Fehlerfall 3, zweiter Teil) ist nicht erfüllt. Ursache ist der Task-Text, nicht der Code.

### Akzeptanzkriterien
- **Ringmauer startet ohne Error, Tabelle, ± 10 %:** erfüllt. Arena im Playtest mit `Ringwall` gebaut: 258,4 / 382,4 / 764,8
  (GDD 259 / 383 / 766). Spawn → Hort 90 statt 106 (−15 %) ist begründet: 2D nach Task-Definition, das GDD rechnet in 3D.
- **Kreuzwind und Testarena:** erfüllt, nur die ArenaValidator-Zeile (0,7 ms / 0,2 ms).
- **Fehlerfall 1:** erfüllt. Eine Meldung, 156,0 statt ≈ 162. 156 stimmt: die Fensterkante liegt näher, gemessen ab Riegelfläche.
- **Fehlerfall 2:** erfüllt. Eine Meldung, nennt den Heimgang samt "erreicht nur 1 von 11". Die Formulierung ist verbesserbar (unten).
- **Fehlerfall 3, Gegenprobe:** erfüllt, kein Fehler.
- **Fehlerfall 3, Zusatz (Innenriegel Süd ohne Hochtor):** nicht erfüllt, **Fehler im Task-Text**. `Ringwall.luau` hat im Mittelring
  `FlankenfensterSued` (250°, gespiegelt 290°). Beide öffnen in den Innengang Süd (225–315°), und der Umfang zählt Fenster als
  Verbindungen. Der Abschnitt ist also erreichbar. Ohne dieses Fenster kommt genau eine Meldung mit dem richtigen Abschnitt.
- **≤ 300 ms:** erfüllt, 7,9 ms samt T-047.
- **Console:** erfüllt. Nur schon bekannte Meldungen (ContentId, PlayerModule).

### Unabhängige Prüfung des Algorithmus
- Eigene Gegenrechnung (Raster 0,5°, ohne MazeGraph-Code) gegen 250 zufällig veränderte Layouts, je mit Grenze 80 und ohne
  Grenze = 500 Vergleiche (311 ok, 72 Sackgasse, 63 zu wenig Verbindungen, 54 nicht erreichbar). Ergebnis, Sackgassen-Wert und
  alle 5 Weglängen stimmen überein, bis auf 7 Fälle. In allen 7 steht ein Riegel mitten in einem Tor oder Fenster (nach den
  Winkeln nachgerechnet). Solche Layouts lehnt `ArenaValidator.checkSpokes` vorher ab.
- Um 90° gedrehte Ringmauer mit `MirrorPlane = "Z"` (Riegel auf 0/360°): gleiche Werte.
- Ohne Riegel (`nil` und leer) und mit nur einem geschlossenen Mittelriegel: plausible Ergebnisse, kein Absturz.

### Mängel (nach Schwere: kritisch / wichtig / klein)
Kritisch: keine. Wichtig: keine. Klein (kann, betrifft das aktuelle Layout nicht):
- `MazeGraph.luau:244-252, 281-287` – Gibt es in einem Gang nur **einen** Riegel und hat er einen Durchlass, verbindet dieser den
  Abschnitt mit sich selbst und zählt als 2 Verbindungen. Nachgestellt: nur Grenzriegel Nord mit Durchlass, Aussenring nur mit
  Tor bei 270° → kein Fehler, obwohl der Gang nur einen Ausgang hat. Vorschlag: bei `a == b` `Connections` und `Links` nicht ändern.
- `MazeGraph.luau:99-101, 281` – Höhenbänder werden nicht gegen Boden und Decke geprüft. Durchlass oder Fenster bei Y 400–440
  (über der Decke) zählt als Verbindung, und auch der ArenaValidator meldet nichts. Ein Tippfehler in `YMin`/`YMax` bleibt so
  unbemerkt. Vorschlag: im ArenaValidator prüfen, dass jedes Band zwischen `Floor.TopY` und Decke liegt (eigener kleiner Task).
- `MazeGraph.luau:106-108, 378` – `Spoke.YMin`/`YMax` werden ignoriert: ein halbhoher Riegel gilt als geschlossen (Fehlalarm
  möglich). Vorschlag: freien Raum darüber/darunter als Durchlass werten oder die Einschränkung im Kopfkommentar nennen.
- `MazeGraph.luau:341-348` – Hat der Spawn-Abschnitt selbst keinen Ausgang, beginnt die Meldung mit "Abschnitt Kern ist ... nicht
  erreichbar". Die Ursache steht erst in der Klammer. Vorschlag: bei `total == 1` melden "Abschnitt <Spawn-Abschnitt> mit Spawn A
  hat keinen Ausgang".

### Für den Planner
- Fehlerfall 3, Zusatz: im Text ergänzen "und `FlankenfensterSued` entfernt". Fenster sollen weiter als Verbindung zählen.

### Regeln
Ownership (Fabian, shared nur das geplante Feld), `--!strict`, Scope, IP: in Ordnung. Keine Remotes, keine Connections, nur Lesezugriff
auf das Layout. Nicht geprüft: echter Start mit umgestelltem `Active.luau` (stattdessen im Playtest ersetzt und die Arena neu gebaut).
