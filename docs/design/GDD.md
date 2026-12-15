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

**Lebenspunkte – keine Regeneration (entschieden, Fabian, 2026-12-15):** Spieler-HP regenerieren sich
nicht von selbst. Schaden bleibt bis zum Tod bzw. Respawn bestehen, damit Trefferzahlen planbar sind
(z. B. Hort-Abwehr: 4 Treffer à 25 = tot bei 100 HP). Das Roblox-Standardskript für Regeneration wird
abgeschaltet (Task T-031). Heilung gibt es nur, wenn ein Feature sie ausdrücklich vorsieht.

### Charaktere („Ascendants“ – Arbeitsname)
Mehrere spielbare Charaktere mit unterschiedlichen Werten (HP, Tempo, Schaden) und je einer Fähigkeit.
Rollen statt Kopien: z. B. Tank, Schneller Jäger, Unterstützer.
Charakterwerte für Tempo werden später als Multiplikatoren auf `FlightConfig` umgesetzt (nicht Teil des Flug-Features).

### Modi
1. **Kristall-Modus** (Arbeitsname „Kristallhatz“): Teams sammeln Kristalle im Feld und lagern sie
   in ihren Horten ein; mehr Kristalle bei Ende = Sieg. Getragene Kristalle senken das Flugtempo
   (über den Tempo-Modifikator). Details: [Kristall-Modus](#kristall-modus).
2. Weitere Modi später.

### Wächter
Starke neutrale NPCs im Feld, die man als Team besiegen kann; Belohnung TBD.
Im Kristall-Modus vorerst **nicht** vorgesehen (siehe Offene Entscheidung K-10).

## Kristall-Modus
Arbeitsname des Modus: **Kristallhatz**. Eigene Begriffe:
- **Kristall** – sammelbares Objekt im Feld (neutral, keine Teamfarbe).
- **Hort** – stationäres Team-Lager für Kristalle (Code: `Vault`), einer pro Team. Seine Lebenspunkte
  ergeben sich aus dem Bestand (Kristalle × 60); er hat eine Abwehr.
- **Einlagerzone** – Bereich um einen Hort, in dem man Kristalle einlagert.
- **Träger** – Spieler, der mindestens einen Kristall trägt.

Quelle der Mechanik: `docs/research/kristall-modus.md`. Werte mit „(V)“ sind Vorschläge ohne Beleg
und stehen zusätzlich unter [Offene Entscheidungen](#offene-entscheidungen-kristall-modus).
Alle Zahlen leben in `src/shared/Data/CrystalMode.luau` bzw. `src/shared/Data/Match.luau`.

### Ablauf
1. Zwei Teams à 4 Spieler, Matchdauer **180 s** (Einzelquelle, als Startwert übernommen).
2. Kristalle liegen zum Start im Feld, häufig in **Reihen**, damit man sie im Durchflug einsammelt.
3. Spieler sammeln Kristalle durch Berührung (server-autoritativ). Es gibt **kein Tragelimit**.
   Jeder getragene Kristall macht **langsamer** (bis zu einer Mindestgeschwindigkeit), und getragene
   Kristalle sind **nicht sicher**.
4. Jedes Team hat **genau einen Hort, nahe am eigenen Team-Spawn**. In seiner Einlagerzone lagert man
   per **Halte-Interaktion** alle getragenen Kristalle ein. Eingelagerte Kristalle sind sicher, solange
   der Hort nicht beschädigt wird.
5. Der Hort **beschiesst Gegner** in seiner Nähe.
6. Gegner können den Hort **angreifen**. Hort-HP = eingelagerte Kristalle × 60. Je 60 Schaden fällt
   genau ein Kristall als einsammelbarer Kristall neben dem Hort heraus. Ein leerer Hort hat 0 HP und
   kann nicht beschädigt werden.
7. Wer stirbt, verliert alle getragenen Kristalle (was mit ihnen passiert: K-1).
8. Bei Zeitablauf gewinnt das Team mit dem höheren **Teamscore** (Definition: K-3, Gleichstand: K-2).

**Karten:** Alle Karten des Modus sind zwischen den Teams **gespiegelt** (symmetrisch): Spawn, Hort und
Kristall-Fundorte der einen Hälfte entsprechen exakt denen der anderen.

### Spielgefühl (Ziel)
- Frühphase: Wettlauf ums Einsammeln, wenig Kampf.
- Mittelphase: Jagd auf Träger – Trage-Menge ist am Gegner und auf der Minimap sichtbar.
- Spätphase: Rückstand per Teamangriff auf einen gegnerischen Hort aufholen.
- Gier vs. Sicherheit: mehr tragen = langsamer und riskanter, aber weniger Wege zum Hort.

### Startwerte (Balancing)
| Wert | Start | Status / Quelle |
|---|---|---|
| Teamgrösse | 4 | belegt |
| Matchdauer | 180 s | eine Quelle |
| Kristalle im Umlauf | 50 | eine Quelle; Bedeutung offen (K-4) |
| Tragelimit | keins | entschieden, K-5 |
| Slowdown pro Kristall | -3 % Max-Speed je Kristall (linear) | entschieden (Prinzip), Wert (V), K-5 |
| Mindestgeschwindigkeit | 50 % Max-Speed (ab 17 Kristallen erreicht) | entschieden (Prinzip), Wert (V), K-5 |
| Hervorhebung „schwerer Träger“ (UI) | ab 10 Kristallen | (V) |
| Einsammel-Radius | 4 Studs | (V) |
| Einlager-Haltedauer | 1,5 s, Abbruch bei Schaden oder Verlassen der Zone | (V) |
| Radius Einlagerzone | 12 Studs um den Hort | (V) |
| Horte pro Team | 1, nahe am Team-Spawn | entschieden, K-11 |
| Hort-HP | eingelagerte Kristalle × 60 | entschieden, K-6 |
| Hort-Schadensschritt | 60 Schaden = 1 Kristall fällt heraus | entschieden, K-6 |
| Hort-Abwehr Reichweite | 25 Studs | (V), K-7 |
| Hort-Abwehr Schaden / Intervall | 25 Schaden pro Gegner alle 1,0 s (alle Gegner in Reichweite) | (V), K-7 |
| Respawn-Zeit | 5 s am Team-Spawn | (V), K-8 |
| Spawnschutz | 2 s | (V), K-8 |
| Drop beim Tod: Streuradius | 6 Studs | (V), K-1 |
| Drop beim Tod: Lebensdauer | 15 s, danach zurück zum Fundort | (V), K-1 |
| Sudden Death max. | 60 s | (V), K-2 |
| Zeitdruck-Hinweis | letzte 20 s | (V) |

Hinweis: Wie schnell ein Hort leer geprügelt wird (60 HP pro Kristall) und wie stark die Abwehr ist,
hängt von Spieler-HP und Kick-Schaden ab. Beides ist noch nicht festgelegt. Spieler-HP vorläufig =
Roblox-Standard 100, **ohne Lebensregeneration** (siehe [Kampf](#kampf), T-031).

### UI / Feedback
- HUD: Restzeit (rot in den letzten 20 s), Teamscore beider Teams, eigene Trage-Menge (nur Zahl, kein
  Maximum), ab 10 Kristallen ein Hinweis zum Einlagern.
- Über jedem Träger: Trage-Zähler (sichtbar für alle), ab 10 Kristallen hervorgehoben.
- Minimap: Kristalle im Feld, eigene Teamkameraden, beide Horte mit Teamfarbe und Bestand,
  Hervorhebung des gegnerischen Spielers mit der höchsten Trage-Menge.
- Einlagern: Fortschrittsanzeige der Halte-Interaktion.
- Warnung an das Team, wenn ein eigener Hort Schaden nimmt.

### Nicht im ersten Wurf
Wächter im Modus, Kristall-Nachschub über die 50 hinaus, rollenabhängiger Slowdown pro Charakter,
Partikel-/Sound-Politur, Karten-Variationen.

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
      brauchen sie, bevor der asset-designer startet. Ebenso Hort-Asset (A-004) und Minimap des
      Kristall-Modus.

### Offene Entscheidungen Kristall-Modus
Die Tasks setzen jeweils den **Vorschlag** um; alle Werte sind Daten und lassen sich ohne Codeänderung
anpassen. Bei abweichender Entscheidung bitte hier abhaken und Wert/Regel eintragen.

- [ ] **K-1 Tod mit getragenen Kristallen.** Quellen widersprechen sich (verloren vs. zurück zum Fundort;
  unklar, ob der Besieger etwas bekommt).
  *Vorschlag:* Kristalle fallen am Todesort verstreut (Radius 6) und sind für **alle** einsammelbar;
  nach 15 s unaufgesammelt kehren sie an ihren Fundort zurück. Verbindet beide Quellen und belohnt Kämpfe.
- [ ] **K-2 Gleichstand bei Zeitablauf.**
  *Vorschlag:* Sudden Death bis max. 60 s – das nächste Team, das seinen Teamscore erhöht oder den des
  Gegners senkt, gewinnt sofort. Danach immer noch gleich → Unentschieden.
- [ ] **K-3 Was zählt beim Abpfiff?** Quellen sagen nur „gehaltene“ Kristalle.
  *Vorschlag:* Teamscore = **nur eingelagerte** Kristalle (Summe aller Horte des Teams). Getragene zählen
  nicht – macht das Einlagern zur Pflicht und die Schlussphase spannend.
- [ ] **K-4 Bedeutung der „50“.**
  *Vorschlag:* 50 Kristalle sind fest **im Umlauf** (Feld + getragen + eingelagert + Drops = 50). Kein
  Nachschub; ein Kristall erscheint nur dann wieder an einem Fundort, wenn ein Drop abläuft.
- [x] **K-5 Tragelimit und Slowdown – ENTSCHIEDEN (Fabian).**
  Kein Tragelimit. Jeder getragene Kristall verlangsamt linear (`SlowdownPerCrystal`), nach unten begrenzt
  durch eine Mindestgeschwindigkeit (`MinSpeedMultiplier`), damit Träger nie stehen bleiben.
  Startwerte (anpassbar): -3 % pro Kristall, Untergrenze 50 %.
- [x] **K-6 Hort-HP und Schadensschritt – ENTSCHIEDEN (Fabian).**
  Hort-HP = eingelagerte Kristalle × 60 (`VaultHealthPerCrystal`). Einlagern erhöht die HP um 60 pro Kristall.
  Je 60 Schaden fällt genau ein Kristall als einsammelbarer Drop neben dem Hort heraus. Daraus folgt
  (Planner, konsequent abgeleitet):
  - Kein fixer HP-Pool, kein „0 HP → inaktiv“-Zustand. Ein leerer Hort hat 0 HP, nimmt keinen Schaden,
    bleibt aber aktiv (Einlagern und Abwehr funktionieren immer).
  - Keine Regeneration: Sie würde entweder Kristalle erzeugen oder wäre bedeutungslos. Angefangener
    Schaden (< 60) bleibt bis zum nächsten Treffer bestehen und verfällt nur, wenn der Hort leer wird.
- [ ] **K-7 Hort-Abwehr.** Quelle: „wenige Treffer töten, schneller bei mehreren Gegnern“ – mehrdeutig.
  *Vorschlag:* Hort trifft jeden Gegner in 25 Studs alle 1,0 s mit 25 Schaden (4 Treffer = tot bei 100 HP; setzt voraus, dass Spieler-HP nicht regenerieren, T-031).
  Kein Zusatzbonus pro weiterem Gegner. Spawnschutz wird respektiert. Die Abwehr feuert auch bei leerem Hort.
- [ ] **K-8 Respawn.** Nicht belegt.
  *Vorschlag:* 5 s Wartezeit, Respawn am eigenen Team-Spawn, 2 s Spawnschutz (kein Schaden). Schutz endet
  vorzeitig, wenn der Spieler selbst angreift (erst relevant mit Kick-Kampf).
- [ ] **K-9 Matchdauer.** Nur eine Quelle (180 s). *Vorschlag:* 180 s übernehmen, nach Playtests prüfen.
- [ ] **K-10 Wächter im Kristall-Modus.** Quellen sagen nichts.
  *Vorschlag:* Im ersten Wurf keine Wächter. Spätere Option: Ein besiegter Wächter lässt eine Handvoll
  Kristalle fallen (nur wenn K-4 dann Nachschub erlaubt).
- [x] **K-11 Anzahl und Platzierung der Horte – ENTSCHIEDEN (Fabian).**
  Genau ein Hort pro Team, fest platziert nahe am eigenen Team-Spawn und fest dem Team zugeordnet.
  Fremde Horte lassen sich nicht erobern. Karten sind zwischen den Teams gespiegelt (symmetrisch).
