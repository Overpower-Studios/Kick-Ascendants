# Kick Ascendants – Game Design Document

Single Source of Truth fürs Design. Gepflegt vom `planner`, entschieden von den Menschen.
Eigene Namen überall – keine Namen aus dem Original (siehe `docs/IP-RICHTLINIE.md`).

## Pitch
Teambasierte Luftkämpfe: Zwei Teams à 4 Spieler fliegen frei durch eine Himmelsarena, kämpfen mit
Tritten und Spezialfähigkeiten und spielen um Ziele. Kurze Matches (~3 min), schneller Einstieg.

## Kernschleife
Lobby → Charakter wählen → Match (3 min) → Ergebnis → Belohnung → Lobby

## Systeme (Startstand – vom planner zu verfeinern)

### Flug
Grundlage: `docs/research/flugsteuerung.md` (Stand 2026-12-14). Die Recherche liefert **keine belegten
Zahlen**. Alle Zahlen unten sind **Tuning-Werte** (Startwerte für Playtests), stammen aus den markierten
Vorschlägen der Recherche oder sind eigene Annahmen des Planners. Sie leben ausschliesslich in
`src/shared/Data/` – im Code keine Magic Numbers.

#### Grundprinzip
- Der Spieler ist in der Arena **immer im Flug**. Keine Schwerkraft, kein Laufen (siehe Offene Entscheidung F1).
- Steuerung **relativ zur Kamera**: „Vorwärts“ fliegt in Blickrichtung der Kamera, inklusive Neigung
  (nach oben schauen + vorwärts = steigen). Zusätzlich gibt es eigene Eingaben für reines Steigen/Sinken.
- **Schweben:** Ohne Bewegungseingabe bremst der Spieler weich bis zum Stillstand ab und schwebt auf der Stelle.
- Technik (laut `CLAUDE.md`): clientseitig, Network Ownership beim Spieler, `LinearVelocity` + `AlignOrientation`
  am HumanoidRootPart. Der Charakter dreht sich zur Flugrichtung bzw. (im Stand) zur Kamera-Horizontalen.
  Der Server prüft nur Plausibilität (Max-Speed, Teleport, Arena-Grenze).

#### Manöver (unsere Namen)
| Manöver | Was es tut | Auslösung (Kurzform) |
|---|---|---|
| **Gleitflug** | Normale Bewegung in alle Richtungen mit Grundtempo | Bewegungseingabe |
| **Schub** | Kurzer Tempostoss in aktuelle Flugrichtung, kostet Schubenergie | Schub-Taste (Druck) |
| **Schubenergie** | Ressource für Schub, füllt sich nach kurzer Pause langsam wieder | – |
| **Vollbremsung** | Sehr schnelles Abbremsen bis zum Stillstand | Brems-Taste |
| **Kehre** | Schnelle 180°-Drehung von Charakter und Kamera um die Hochachse | Kehre-Taste |
| **Haken** | Kurzer, schneller Ausweich-Dash in Eingaberichtung (ohne Eingabe: nach hinten) | Haken-Taste |
| **Konter-Haken** | Haken genau beim Eintreffen eines Angriffs → Rückmeldung + verkürzte Abklingzeit | – (kommt mit Kampf-Feature) |

Der Konter-Haken und die kurze Unverwundbarkeit beim Haken brauchen das Kampfsystem und werden **nicht**
im Flug-Feature umgesetzt; die Werte stehen aber schon in den Daten (ungenutzt), damit das Kampf-Feature sie
übernehmen kann.

#### Tempo-Modifikatoren
Modi können das Flugtempo eines Spielers senken (z. B. beim Tragen von Kristallen oder eines Missionsobjekts –
Verhältnisse aus der Recherche: „mehr getragen = langsamer“). Umsetzung: Der **Server** setzt einen
Multiplikator als Player-Attribut, der Client wendet ihn auf alle Tempi an, die Server-Prüfung berücksichtigt ihn.
Konkrete Abzüge pro Modus legt das jeweilige Modus-Feature fest.

#### Kamera
- Verfolgerkamera über der Schulter, Abstand fix, weicht Hindernissen aus.
- PC: Mauszeiger im Flug gesperrt, Maus dreht die Kamera direkt (kein Rechtsklick-Halten nötig).
- Controller: rechter Stick dreht die Kamera.
- Touch: Ziehen auf der rechten Bildschirmhälfte (ausserhalb von Buttons) dreht die Kamera.
- Neigung begrenzt (kein Überschlag).
- Beim Schub: leichter FOV-Anstieg + Geschwindigkeitslinien (Platzhalter-Effekt, finales Asset per Brief A-001).
- Zielerfassung/Lock-on-Kamera gehört zum Kampf-Feature und ist hier **nicht** enthalten.

#### Steuerung pro Plattform (Vorschlag – siehe Offene Entscheidung F4)
Wir übersetzen die Funktionen auf Roblox-übliche Eingaben. Wischgesten des Originals werden **nicht**
übernommen; jedes Manöver hat auf Touch einen eigenen Button.

| Funktion | Tastatur/Maus | Controller | Touch |
|---|---|---|---|
| Bewegen (kamerarelativ) | W A S D | Linker Stick | Dynamischer Joystick, linke Bildschirmhälfte (erscheint am Daumen) |
| Kamera drehen | Maus (Zeiger gesperrt) | Rechter Stick | Ziehen auf rechter Hälfte |
| Steigen | Leertaste | A / Kreuz (unten) | Button „hoch“ |
| Sinken | Linke Strg | B / Kreis (rechts) | Button „runter“ |
| Schub | Linke Shift | R2 / RT | Grosser Button rechts unten |
| Haken | Q | R1 / RB | Button |
| Vollbremsung | X | L2 / LT | Button |
| Kehre | R | L1 / LB | Button |
| Reserviert für Kampf (nicht belegen!) | Linke/rechte Maustaste, E, F | X/Quadrat, Y/Dreieck, R3 | Platz für 2 Buttons |

#### Arena-Grenzen
- Weiche Grenze: In einer Randzone (oben, unten, seitlich) wird der Spieler sanft zurückgedrückt, kein Tod,
  kein Schaden.
- Harte Grenze nur serverseitig als Sicherheitsnetz: Wer deutlich ausserhalb ist (Exploit/Bug), wird zurückgesetzt.
- Bis es eine echte Arena gibt, gilt ein Platzhalter-Volumen (Zylinder um einen Mittelpunkt) aus `ArenaConfig`.

#### Balancing-Startwerte Flug (alle: Tuning-Werte)
Quelle „R“ = markierter Vorschlag in `docs/research/flugsteuerung.md`, „P“ = Annahme des Planners.

`src/shared/Data/FlightConfig.luau`
| Bereich | Wert | Start | Quelle |
|---|---|---|---|
| Gleitflug | Grundtempo | 60 Studs/s | R |
| Gleitflug | Steig-/Sinktempo (reine Hoch/Runter-Eingabe) | 45 Studs/s | P |
| Gleitflug | Zeit 0 → Grundtempo | 0,35 s | P |
| Gleitflug | Zeit Grundtempo → 0 ohne Eingabe (Schweben) | 0,6 s | P |
| Gleitflug | Vorwärts folgt Kamera-Neigung | ja | R (kamerarelativ) |
| Ausrichtung | AlignOrientation Responsiveness | 25 | P |
| Schub | Tempo während Schub | 110 Studs/s | R |
| Schub | Dauer eines Schubs | 0,6 s | P |
| Schub | Kosten | 25 Energie | R |
| Schubenergie | Maximum | 100 | R |
| Schubenergie | Regeneration | 15 / s | R |
| Schubenergie | Pause vor Regeneration | 0,8 s | R |
| Vollbremsung | Zeit bis Stillstand | 0,25 s | R |
| Kehre | Dauer der 180°-Drehung | 0,2 s | R |
| Kehre | Abklingzeit | 0,5 s | P |
| Haken | Tempo | 140 Studs/s | P |
| Haken | Dauer | 0,2 s (≈ 28 Studs) | P |
| Haken | Abklingzeit | 1,0 s | P |
| Haken | Energiekosten | 0 | P (siehe F3) |
| Haken | Unverwundbarkeit (für Kampf, ungenutzt) | 0,2 s | R |
| Konter-Haken | Zeitfenster vor Treffer (für Kampf, ungenutzt) | 0,15 s | R |
| Tempo-Modifikator | Untergrenze Multiplikator | 0,3 | P |
| Server-Prüfung | Toleranzfaktor auf Max-Tempo | 1,25 | P |
| Server-Prüfung | Prüfintervall | 0,25 s | P |
| Server-Prüfung | Zusatz-Toleranz Strecke pro Intervall | 10 Studs | P |
| Server-Prüfung | Verstösse in Folge bis Korrektur | 3 | P |

`src/shared/Data/CameraConfig.luau`
| Wert | Start | Quelle |
|---|---|---|
| Abstand Kamera–Charakter | 14 Studs | P |
| Schulter-Versatz (rechts, hoch) | 2 / 2 Studs | P |
| Neigungsgrenze | ±80° | P |
| Maus-Empfindlichkeit | 0,3 °/Pixel | P |
| Controller-Drehtempo (Stick voll) | 180 °/s | P |
| Touch-Empfindlichkeit | 0,4 °/Pixel | P |
| Grund-FOV | 70 | P |
| FOV bei Schub | 80 | R (leichter Anstieg) |
| FOV-Übergang | 0,15 s | P |

`src/shared/Data/ArenaConfig.luau` (Platzhalter bis zur echten Map)
| Wert | Start | Quelle |
|---|---|---|
| Mittelpunkt | (0, 150, 0) | P |
| Horizontaler Radius | 400 Studs | P |
| Min-/Max-Höhe | 10 / 300 Studs | P |
| Breite der Randzone | 40 Studs | P |
| Rückdruck-Beschleunigung (voll am Rand) | 320 Studs/s² (fängt Schub-Tempo in der Randzone ab) | P |
| Harte Grenze (Server) jenseits der weichen | 60 Studs | P |

`src/shared/Data/InputConfig.luau`: Tastenbelegung wie in der Tabelle oben, Stick-Totzone 0,15,
Touch-Joystick-Radius 60 px (P).

### Kampf
Nahkampf-Tritte mit Knockback, Spezialfähigkeit pro Charakter mit Cooldown.
Aus der Flug-Recherche für das spätere Kampf-Feature vorgemerkt: Zielerfassung mit Anflug aufs Ziel,
Konter-Haken (siehe Flug), Knockback lässt getragene Objekte fallen.

### Charaktere („Ascendants“ – Arbeitsname)
Mehrere spielbare Charaktere mit unterschiedlichen Werten (HP, Tempo, Schaden) und je einer Fähigkeit.
Rollen statt Kopien: z. B. Tank, Schneller Jäger, Unterstützer.
Charakterwerte für Tempo werden später als Multiplikatoren auf `FlightConfig` umgesetzt (nicht Teil des Flug-Features).

### Modi
1. **Kristall-Modus** (Arbeitsname): Teams sammeln Kristalle im Feld; mehr Kristalle bei Ende = Sieg.
   Getragene Kristalle senken das Flugtempo (über den Tempo-Modifikator, Werte TBD im Modus-Feature).
2. Weitere Modi später.

### Wächter
Starke neutrale NPCs im Feld, die man als Team besiegen kann; Belohnung TBD.

## Offene Entscheidungen
- [ ] Endgültiger Name für Charaktere / „Ascendants“-Begriff
- [ ] Steuerung PC vs. Mobile – beide von Anfang an? **Vorschlag Planner:** Ja, Tastatur/Maus, Controller
      und Touch von Anfang an (Tasks T-008, T-009, T-010). Bitte bestätigen.
- [ ] Matchmaking: eigener Lobby-Place oder alles in einem Place für den Prototyp?

### Flug (neu, 2026-12-14)
- [ ] **F1 – Immer fliegen oder auch Boden?** Annahme für die Tasks: immer im Flug, kein Laufen/Landen,
      kein eigener „Abheben“-Schritt. Wenn es einen Bodenzustand geben soll, braucht es einen Zusatz-Task.
- [ ] **F2 – Schub als Stoss oder Halten?** Annahme: Tastendruck = ein Stoss fester Dauer (0,6 s) gegen feste
      Kosten. Alternative: Halten mit Dauerverbrauch pro Sekunde. Die Recherche belegt nur „Tipp = Schub“
      und einen Energiebalken in einer einzigen Quelle.
- [ ] **F3 – Kostet der Haken Schubenergie?** Annahme: nein, nur eigene Abklingzeit (1,0 s). Alternative:
      Haken kostet Energie, keine Abklingzeit.
- [ ] **F4 – Endgültige Tastenbelegung**, v. a. Controller: Die Tabelle ist ein Vorschlag; sobald der Kampf
      geplant ist (Kick, Fähigkeit, Zielerfassung), muss sie gemeinsam festgezurrt werden. Freie
      Neubelegung durch Spieler: später.
- [ ] **F5 – Folgt „Vorwärts“ der Kamera-Neigung?** Annahme: ja (Blickrichtung = Flugrichtung). Alternative:
      Vorwärts bleibt horizontal, Höhe nur über Steigen/Sinken. Per Config-Schalter umstellbar, Entscheidung
      nach erstem Playtest.
- [ ] **F6 – Schubenergie wird nur am Client geführt.** Folge: Ein Cheater könnte dauerhaft mit Schub-Tempo
      fliegen (liegt unter der Max-Speed-Grenze des Servers). Für den Prototyp akzeptabel? Sonst
      Zusatz-Task „Schubenergie serverseitig nachrechnen“.
- [ ] **F7 – Arena-Grösse und -Form** sind Platzhalter. Echte Werte kommen mit dem Map-/Arena-Feature.
- [ ] **F8 – Teamfarben und Palette** in `docs/design/STYLE.md` sind noch leer; die Asset-Briefs A-001/A-002
      brauchen sie, bevor der asset-designer startet.
