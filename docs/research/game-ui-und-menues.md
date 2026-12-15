# Game-UI und Menüs
Stand: 2026-12-15. Alles funktional abstrahiert, in eigenen Worten. Keine Original-Namen für unsere Vorschläge.
Markierung: [n] = Quelle n, (A) = Annahme ohne Quelle, (Vorschlag) = unser Entwurf.
Hinweis: Alle Quellen stammen aus der Startphase 2020/21; der aktuelle Stand des Originals kann abweichen.
Viele Details stützen sich nur auf Quelle 1 (einzelne Quelle = geringere Sicherheit).

## Kurzfassung
Das Original ist eine klassische Mobile-Meta: Startbildschirm mit Match-Auswahl, unten eine Leiste zu den
Untermenüs (Fähigkeiten-Sammlung, Charakter-Sammlung, Shop), dazu Aufgaben, Tutorial und Übungsmodus.
Fortschritt läuft über Rang (Siegpunkte, kein Abstieg), Spielerlevel und zwei Sammelsysteme (Charaktere
per Ticket, Fähigkeits-Scheiben per Kapsel/Zufall). Im Match zeigt das HUD Lebensleiste, Element,
Skill-Buttons, eine Minimap oben und pro Gegner die Kristall-Anzahl. Nach dem Match gibt es Belohnungen
(Kapsel für Gewinner, Level-/Upgrade-Punkte für alle). Für uns relevant: das Match-HUD und die
Informationsregeln; die Gacha-/Monetarisierungsschicht ist für den Prototyp nicht nötig.

## Mechanik im Detail

### Hauptmenü / Lobby
- Startbildschirm mit Match-Typ-Fenster; darüber ein Symbol für Aufgaben (Challenges) — [1]
- Untere Leiste: Button 1 = Fähigkeiten-Sammlung, Button 2 = Charakter-Sammlung — [1]
- Charakter-Menü erreichbar per Kapsel-Icon oder Wischen nach links vom Startbildschirm — [2]
- Shop-Menü: Ausgabe der Basiswährung für Zufalls-Kapseln — [1]
- Tutorial im Hauptmenü jederzeit wiederholbar (Flugsteuerung) — [1]
- Übungsmodus ist über einen Reiter im Fähigkeiten-Menü erreichbar: kleine Bühne, 4 stehende
  Ziele mit voller HP, keine Kristalle, gleiche Cooldowns wie im echten Modus — [1][3]

### Charakter-/Kicker-Auswahl
- 12 Charaktere, 4 Klassen: Angriff, Tank, Speed, Support — [1][3]
- Pro Charakter Infoseite: Werte (Skala 0–5 für Angriff/Leben/Speed), Kurzbeschreibung, Klasse, Spezial-Skill — [1]
- Info-Tab zeigt außerdem, welche Fähigkeits-Typen mit dem Charakter kompatibel sind — [2][3]
- Neue Charaktere werden mit Tickets freigeschaltet (Ticket-Quellen: Tagesaufgaben, Login, Level-Ups) — [1][2]
- Reiter für rein kosmetische Anpassung getrennt von der Freischaltung — [2]
- Standard-Charakter zu Beginn ist ein Speed-Typ — [1]
- Auswahl direkt vor dem Match ist nicht belegt (A): Es wird vermutlich der zuletzt gewählte Charakter genommen.

### Ausrüstung / Skills
- Skills sind sammelbare "Scheiben" mit Raritätsstufen N, R, SR, UR — [1][2][3]
- Typen: Angriff, Heilung, Buff, Bewegung, Falle, Warp; Angriffsstile: Fern, Nah, Rundum, Ansturm — [1][3]
- Antippen einer Scheibe zeigt Schaden und Angriffsstil — [1]
- Upgrade mit einer Verbrauchswährung (Upgrade-Material) und Duplikaten — [1][2]
- Manche Scheiben sind rang-gebunden — [1]
- Ein Set fasst 4 Scheiben (Leserkommentar, schwach belegt) — [1]
- Elemente: Rot schlägt Grün, Grün schlägt Blau, Blau schlägt Rot; Wechsel im Kampf per Wisch nach unten
  auf einer Scheibe der Zielfarbe — [2] (Leserkommentar in [1] nennt Wind/Feuer/Wasser)
- Im Match liegen die Skills als Scheiben-Buttons unten; Cooldown als Countdown — [1][2]

### Shop / Währung
- Basiswährung: Standardwährung, kauft Kapseln, kann Kapsel-Wartezeit überspringen — [1][3]
- Upgrade-Material:, bekommen alle 8 Spieler pro Match (Sieg und Niederlage) — [1]
- Freischalt-Tickets: schalten Charaktere frei — [1][2]
- Zusatz-Marken: aktivieren Effekte außerhalb der normalen Ausrüstung — [1]
- Gratis-Kapsel alle 4 Stunden, mindestens 5 Scheiben, Menge/Rarität abhängig vom Rang — [1]
- Tägliche Login-Belohnung (zufällig aus Coins / Upgrade-Material / Tickets) — [1][3]
- Gewinn-Kapseln: max. 3 gleichzeitig in der Freischalt-Warteschlange, Überschuss verfällt; Freischaltung
  läuft automatisch über Zeit — [1]
- Ein 28-Tage-Pass mit Bezahlinhalt existiert laut einer Quelle — [6] (nur aus Suchtreffer, nicht geprüft)
- Aufgaben: täglich (24 h), zeitlich begrenzt (Ablaufdatum), Abzeichen (dauerhaft, an Karrierewerte
  gebunden, größtenteils kosmetisch, geben insgesamt viel Upgrade-Material) — [1]

### Matchmaking / Modusauswahl
- Mehrere Regelsätze; zu Beginn nur der Kristall-Modus, 4v4 mit zufälligen Mitspielern — [1][3][4]
- Bis etwa Rang A+ nur dieser Modus; ab Rang S alle drei Modi plus Ranglisten-Match — [2][3][6]
- Mehrere Arenen, jeweils eigenes Layout (z. B. Schulhof, Wald) — [1]
- Gegnerstärke steigt mit dem Rang — [1]
- Matchzeit 3 Minuten, bei Gleichstand Verlängerung — [1][5]
- Suchdauer, Backfill, Bots: nicht belegt (A) — vermutlich Zufallszuteilung ohne Lobby-Warteraum.

### Einstellungen
- Keine Quelle beschreibt Einstellungen (Ton, Grafik, Steuerung). Alles (A).

### In-Match-HUD
- Lebensleiste, daneben Element-Symbol (Dreieck); Gegner zeigen ihr Element in Farbe — [2]
- Minimap oben am Bildschirm: Verbündete/Gegner nur als blaue/rote Punkte, keine Identität; beide
  Hort-Punkte als große Marker in Teamfarbe — [1]
- In Kristall-Modus hebt die Minimap die Spieler mit den meisten Kristallen hervor — [2]
- Kristall-Anzahl jedes Spielers ist sichtbar; neben dem Gegner-Icon steht eine Zahl — [1][4]
- Warnmeldung, wenn der eigene Hort angegriffen wird — [1]
- Einlagern: Knopf erscheint unter dem Hort, gehalten — [4]
- Spezial-Skill-Button: Ring füllt sich durch Bewegen und Angreifen, bei voll drücken (Ultimate-Prinzip) — [2]
- Skill-Button mit Cooldown-Countdown darüber/daneben — [2]
- Ziel-Icons der Gegner rechts am Bildschirm: Antippen = Lock-on, Charakter fliegt hin und greift an — [2]
- Respawn 10 s — [1]
- Kill-Feed, Scoreboard während des Matches, Chat: nicht belegt (A). Nur die Kristall-Zahl pro Spieler ist belegt.

### Touch-Steuerung
- Bildschirm berühren und halten erzeugt einen Joystick an der Berührstelle (dynamischer Joystick) — [2]
- Kurzes Tippen = Schub — [2]
- Wisch nach unten = schnelles Abbremsen — [2]
- Wisch hoch/runter = Wenden; Wisch links/rechts = Ausweichen — [2][3]
- Skills zielen/auslösen per Wisch zum Ziel — [1]
- Konflikt: [1] und [2] beschreiben Zielen unterschiedlich (Wisch zum Ziel vs. Tippen auf Ziel-Icon rechts).
  Wahrscheinlich Versions-/Interpretationsunterschied; offen.

### Ergebnis-/Belohnungsbildschirm
- Gewinner: jeder bekommt eine Kapsel (Angriffs-, Heil-, Buff- oder Warp-Scheibe möglich) — [1]
- Alle 8 Spieler: Level-Punkte und Upgrade-Material, auch bei Niederlage — [1]
- Der beste Punktesammler des Siegerteams (Kristalle + Kills) ist "MVP" — [1]
- Kills zählen nur für den Spieler mit dem letzten Treffer, Assists nichts — [1]
- Layout, Animation, Reihenfolge des Ergebnisbildschirms: nicht belegt (A).

### Fortschritt / Level
- Rang: Start C, dann C+, B, B+ usw. bis S; Sieg +50 Punkte, Niederlage −10 — [2]; kein Abstieg — [1]
  (Widerspruch-frei, aber −10 nur aus einer Quelle; Schwellen pro Rang unbekannt)
- Spielerlevel: Level-Ups schenken Scheiben, Tickets oder Zusatz-Marken — [1]
- Rang schaltet Modi, Scheiben und Kapsel-Qualität frei — [1][2][3]

## Vergleich mit unserem Stand (GDD / src/client/UI)
| Funktion | Original | Bei uns | Bewertung |
|---|---|---|---|
| Restzeit, Teamscores | Zeit 3 min; Team-Stand über Kristallzahlen (A genaue Anordnung) | CrystalHud: oben mittig, Rot letzte 20 s | passt |
| Eigene Trage-Menge | Sichtbar je Spieler [1] | CrystalHud unten mittig + Einlager-Hinweis ab 10 | passt; Original-Quelle nennt Verlangsamung ab ca. 4–5 Kristallen, wir 10 (Design bewusst anders, siehe kristall-modus.md) |
| Trage-Menge über Gegnern | Zahl neben Gegner-Icon [4] | CarryOverhead (Billboard, Teamfarbe, Hervorhebung) | passt |
| Minimap | oben, nur Punkte, Horte, Top-Träger markiert [1][2] | Minimap oben rechts, Kristalle im Feld, Teamkameraden, Horte, Top-Träger | wir zeigen zusätzlich Kristalle im Feld; im Original nicht belegt, eher Mehrinfo = ok |
| Hort-Warnung | Meldung bei Angriff [1] | Hort-Warnbanner | passt |
| Schub-Energie | Nicht belegt ob Leiste existiert (A) | BoostEnergyBar, Segmente | eigene Entscheidung (siehe flugsteuerung.md) |
| Lebensleiste | ja, mit Element [2] | Roblox-Standard 100 HP, keine Regeneration; eigene Leiste im HUD: nicht in der Liste | Lücke prüfen |
| Skill-Buttons + Ultimate-Ring | ja [2] | noch keine UI | Lücke, kommt mit Skills |
| Lock-on-Ziel-Icons | ja [2] | nicht geplant | entschieden: ja, Lock-on mit automatischer Zielwahl; Icons zeigen Gegner außerhalb, auf Touch antippbar (GDD „UI & Menüs“, U2) |
| Ergebnis-Overlay | Belohnungen, MVP [1] | Ergebnis-Overlay in CrystalHud (ohne Belohnungen) | MVP-Anzeige wäre billig |
| Respawn-Countdown | 10 s [1] | CrystalHud hat Countdown | passt |
| Kill-Feed / Scoreboard | nicht belegt | nicht geplant | Vorschlag unten |
| Lobby, Charakterwahl, Shop, Fortschritt | vorhanden | nur GDD-Ablauf "Lobby → Charakter wählen" | Prototyp: minimal |

## Vorschläge für uns (Vorschlag)
- Charakterwahl (Vorschlag): einfacher Bildschirm mit 4 Klassen-Karten, Werte als 3 Balken (Angriff, Leben,
  Tempo), Kurzbeschreibung des Skills; Auswahl bis Matchstart änderbar.
- Ergebnis (Vorschlag): Sieg/Niederlage, beide Teamstände, eigene Stats (Kristalle eingelagert, Kicks,
  Ausschaltungen), bester Spieler des Siegerteams hervorgehoben, Belohnungsanzeige, Button "Zur Lobby".
- Kill-Feed (Vorschlag): oben links unter dem Debug-Bereich, 4 Zeilen, je 4 s sichtbar, Teamfarben.
  Wichtiger Zusatz: Meldung "Träger ausgeschaltet, X Kristalle gefallen".
- Scoreboard (Vorschlag): Tab/Langdruck-Overlay mit beiden Teams, Name, Kristalle getragen/eingelagert, Kicks.
- Währung (Vorschlag): eine einzige Soft-Währung für den Prototyp; kein Gacha, keine Wartezeit-Kapseln.
- Touch (Vorschlag): Dynamischer Joystick links, Schub/Kick/Skill rechts, Mittelzone frei lassen
  (wie bereits für BoostEnergyBar angenommen).
- Lock-on (Vorschlag): optionaler Halbautomatik-Zielassistent auf Mobile; auf PC Maus-Zielen.

## Spielgefühl / Feedback
- Der Spieler sieht ständig, wer gefährlich ist (Kristallzahl am Gegner, Minimap-Hervorhebung): Jagd-Anreiz. [1][2][4]
- Zeitlich verteilte Belohnungen (Kapseln, Login, 4-h-Gratis) erzeugen Wiederkehr-Schleife. [1]
- Niederlagen bestrafen kaum (kein Abstieg, Belohnung für alle): schont Anfänger. [1]
- Warnung beim Hort-Angriff gibt dem Team ein klares Verteidigungs-Signal. [1]
- Ultimate-Ring, der sich durch Aktion füllt, belohnt aktives Spiel statt Warten. [2]

## Offene Fragen
1. Gibt es im Match ein Scoreboard oder einen Kill-Feed? Nicht belegt; Videoanalyse nötig.
2. Aufbau des Ergebnisbildschirms (Reihenfolge, Animation, Dauer)?
3. Rang-Schwellen und genaue Zahl der Ränge; −10 pro Niederlage nur aus einer Quelle.
4. Einstellungsmenü (Steuerung, Empfindlichkeit, Ton)?
5. ~~Wie wird gezielt?~~ **Entschieden (Fabian, 2026-12-15):** Lock-on mit automatischer Zielwahl und Zielwechsel per Flick; Antippen der Ziel-Icons als Zweitweg auf Touch. Siehe GDD „UI & Menüs“, U2.
6. Wie sieht die Matchsuche aus (Wartezeit, Auffüllen mit Bots)?
7. Zeigt die HUD einen Schub-Energiebalken? Keine Quelle.
8. ~~Wollen wir Lock-on?~~ **Entschieden (Fabian, 2026-12-15):** Ja.
9. ~~Ein Place oder Lobby-Place?~~ **Entschieden (Fabian, 2026-12-15):** eigener Lobby-Place.

## Quellen
1. Level Winner – Beginner's Guide Scramble Mode – https://www.levelwinner.com/kick-flight-beginners-guide-tips-cheats-strategies-to-improve-your-rank-and-score-more-points-in-scramble-mode/ (ältere Kurz-URL: https://www.levelwinner.com/?p=31710)
2. GamingonPhone – Beginner's Guide – https://gamingonphone.com/guides/kick-flight-beginners-guide/
3. The Digital Crowns – How to Get S Rank – https://thedigitalcrowns.com/kick-flight-how-to-get-s-rank/
4. PocketGamer – How to win Scramble games – https://www.pocketgamer.com/kick-flight/how-to-win-scramble-games-easily-kick-flight-tips
5. TouchArcade – Store-Eintrag (3 min, 4v4, Release 31.01.2020) – https://toucharcade.com/games/kick-flight
6. GamerBraves – First Impressions – https://www.gamerbraves.com/kick-flight-first-impressions/ (nur Suchtreffer-Zusammenfassung, Seite selbst 403)
7. MrGuider – Guide/Cheats – https://www.mrguider.org/cheats/kick-flight-guide-tips-cheats-strategies/ (nur Suchtreffer, Seite 403; nicht als Beleg einzelner Zahlen verwendet)
