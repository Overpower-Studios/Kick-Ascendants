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
- Beim Schub: leichter FOV-Anstieg (T-013). Speedlines und alle übrigen Effekte: siehe „Movement-Animation & VFX“
  (T-117, T-118; Briefs A-101–A-105 ersetzen A-001).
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
1. **Kristall-Modus** (Arbeitsname „Kristallhatz“): Teams sammeln Kristalle im Feld und lagern sie
   in ihren Horten ein; mehr Kristalle bei Ende = Sieg. Getragene Kristalle senken das Flugtempo
   (über den Tempo-Modifikator). Details: [Kristall-Modus](#kristall-modus).
2. Weitere Modi später.

### Wächter
Starke neutrale NPCs im Feld, die man als Team besiegen kann; Belohnung TBD.
Im Kristall-Modus vorerst **nicht** vorgesehen (siehe Offene Entscheidung K-10).

## Movement-Animation & VFX
**Status: Plan (2026-12-15), wartet auf Freigabe durch Patrick.** Baut auf den Bewegungszuständen und Manövern aus
„Flug“ auf (Stand PR #17: Bodengang, Flug, Segelabstieg mit Sturzflug/Anbremsen; Schub, Haken, Vollbremsung, Kehre,
Abheben, Ausklinken, Landung, Ausgleiten). Tasks T-107–T-123, Asset-Briefs A-101–A-105. Alle Zahlen sind
**Tuning-Startwerte des Planners** und leben in `src/shared/Data/AnimationConfig.luau`, `VfxConfig.luau` und
`Poses.luau`.

### Ziele
1. **Lesbarkeit zuerst:** Jeder Spieler sieht auf einen Blick, in welchem Zustand und Manöver ein anderer Spieler ist
   (schwebt, stürzt, schiebt an, weicht aus, bremst) – auch auf 50+ Studs und bei 8 Spielern gleichzeitig.
2. **Eigener, kräftiger Look:** Bewegung wirkt wie ein gezeichneter 2D-Actionfilm auf einer 3D-Bühne: harte
   Posen, getaktete Bewegung, flächige zweitönige Effekte.
3. **Ohne Upload lauffähig:** Alles läuft zuerst mit Code und Roblox-Bordmitteln. Finale Texturen kommen später über
   Asset-Briefs und einen Upload durch einen Menschen und ersetzen nur Platzhalter, ohne Logik-Änderung.
4. **Gameplay bleibt unberührt:** Animation und Effekte verändern nie Physik, Tempo, Trefferzonen oder Eingabe-Timing.

### Stilregeln (in eigenen Worten)
**Posen**
- **Getaktet statt flüssig:** Gelenk-Posen werden nur `AnimationConfig.PoseRate` mal pro Sekunde (Start 12) neu
  gesetzt und dazwischen eingefroren. Das ergibt den abgehackten Zeichentrick-Rhythmus. **Position, Drehung des
  Körpers (Physik) und Kamera bleiben flüssig**, nur die Gliedmassen-Posen und die Effekte springen im Takt.
- **Pose zu Pose:** Wechsel sind harte Schnitte. Höchstens eine Zwischenpose (`InbetweenCount`), und nur bei grossen
  Wechseln (Gelenk-Unterschied > `BigChangeAngle`).
- **Übertreibung:** Klare Silhouetten, starke Neigungen, gestreckte Linien. Gliedmassen dürfen sich für einen Takt
  sichtbar „dehnen“ (Versatz im Gelenk, `SmearStretch`) – das ist der **Smear-Takt**.
- **Smear-Takt:** Bei sehr schnellen Manövern (Schub-Start, Haken, Kehre) ein einzelner Takt mit gedehnter,
  verwischter Pose plus 2D-Streifen-Effekt, danach sofort die Zielpose.
- **Impact-Takt:** Bei harten Ereignissen (harte Landung, später Kick-Treffer) wird die Pose `ImpactHoldTicks`
  Takte lang gehalten, dazu ein Bild-Akzent (siehe VFX). Die Bewegung selbst friert **nicht** ein.
- **Keine Ausholbewegung, die verzögert:** Manöver wirken sofort (Impuls). Visuelle Vorbereitung gibt es nur, wo
  die Physik ohnehin Zeit hat (z. B. Abheb-Sprung). Sonst beginnt das Manöver direkt mit dem Smear-Takt.

**Effekte (Basis-Look, gilt für Stösse, Rauch, Staub, Smears)**
- **Flächig statt Partikelnebel:** Effekte sind gezeichnete Formen, kein realistischer Rauch, kein Glühen, kein Bloom.
- **Zweitönig mit harter Kante:** Eine helle Hauptfläche und eine etwas dunklere Schattenfläche, scharf getrennt
  (Cel-Shading). Neutral: Weiss + helles Kühlgrau. Antrieb: heller Kern + Teamfarbe.
- **Unruhige, handgezeichnete Ränder:** gezackt, unregelmässig, leicht asymmetrisch.
- **Zerfall in Fetzen:** Wolken und Stösse teilen sich nach aussen in mehrere einzelne Fetzen, die kleiner werden
  und im Takt verschwinden (Sprung von sichtbar zu weg oder in 2 Stufen, kein weiches Ausblenden).
- **Antrieb:** stossweise, explosive Ausstösse aus den Füssen (Schub, Steigen, Abheben). Zum Stabilisieren beim
  Schweben kleine, kurze Stösse abwechselnd aus Händen und Füssen, wie Lagedüsen.
- **Tempo:** Speedlines (Bildschirm, nur eigener Spieler) und Tempo-Streifen (Welt, für alle) ab Überschuss-Tempo
  und beim Schub.
- **Akzente:** Halftone-Punkte und Tusche-Striche nur als sparsame Akzente in finalen Texturen (Impact, Smear),
  nicht flächig.
- **Platzhalter ohne Upload** setzen denselben Look mit Bordmitteln um: `BillboardGui` mit runden/gedrehten
  `Frame`s in zwei Volltönen (helle Fläche vorne, Grau-Fläche leicht versetzt dahinter) als Wolken und Fetzen;
  flache Parts (SmoothPlastic, kein Neon) bzw. `Beam` ohne Textur als Stossflammen und Streifen; `ScreenGui`-Frames
  als Speedlines und Bild-Akzente. Alle Platzhalter wachsen, zerfallen und verschwinden **im Pose-Takt**.

### Posen und Effekte pro Zustand
Abkürzungen: T = Takt (1/`PoseRate` s, bei 12 → 0,083 s). „Alle“ = auch für andere Spieler sichtbar.

| Zustand / Unterzustand | Posen (Kurzbeschreibung) | Effekte | Task |
|---|---|---|---|
| **Bodengang – Stehen** | Standpose, 2 Posen im Wechsel alle `IdleSwapTime` (leichtes Federn) | – | T-109 |
| **Bodengang – Laufen** | 4 Posen pro Doppelschritt (Kontakt links, Durchgang, Kontakt rechts, Durchgang), Fortschritt nach gelaufener Strecke (`StrideLength`); bei 16 Studs/s 8 Wechsel/s | – | T-109 |
| **Bodengang – Sprung** | Steigen (Beine angezogen) → Scheitel → Fallen (Arme hoch) | – | T-109 |
| **Bodengang – Ausgleiten/Rutschen** (waagrecht > `SlideSpeedFactor` × Lauftempo) | Rutsch-Pose: Körper zurückgelehnt, ein Bein vorn, Arme zum Ausbalancieren | Staubspur am Boden (Fetzen alle 2 T) | T-112, T-119 |
| **Flug – Schweben** | aufrecht, Beine leicht angewinkelt, Hände seitlich; 2 Posen im Wechsel alle `HoverSwapTime` | kleine Lagedüsen-Stösse abwechselnd linke Hand / rechter Fuss / rechte Hand / linker Fuss alle `HoverPulseInterval` | T-110, T-116 |
| **Flug – Gleitflug** | Vorneigung in 3 Stufen nach Tempo (`LeanSteps`), Seitenneigung in Kurven (`MaxBankAngle`), Rückwärtsflug = Rücklage | Fussstösse in Flugrichtung nach hinten, `CruisePulseInterval` | T-110, T-116 |
| **Flug – Steigen / Sinken** | Steigen: gestreckt, Beine nach unten; Sinken: Beine angezogen, Arme hoch | Steigen: Fussstösse nach unten `ClimbPulseInterval` | T-110, T-116 |
| **Flug – Ausgleiten** (keine Eingabe, Tempo > 0) | Gleitflug-Pose, Neigung stuft sich mit dem Tempo zurück bis Schweben | keine Antriebsstösse (Antrieb „aus“) | T-110 |
| **Flug – Schwung** (Überschuss ≥ `MomentumPoseExcess`) | gestreckte Pfeil-Pose waagrecht in Flugrichtung, ein Arm vorn | Tempo-Streifen (alle), Speedlines (eigener Bildschirm) | T-111, T-117, T-118 |
| **Segelabstieg – Segeln** | Arme weit ausgebreitet, Körper leicht vorgeneigt, 2 Posen Wiegen; A/D: Seitenneigung | – (Antrieb aus) | T-111 |
| **Segelabstieg – Sturzflug** | Kopf voran entlang der Sturzbahn, Arme angelegt, Beine gestreckt | Tempo-Streifen ab Überschuss, Speedlines (eigener) | T-111, T-117, T-118 |
| **Segelabstieg – Anbremsen** | aufgerichtet, Arme und Beine gespreizt | – | T-111 |

### Posen und Effekte pro Manöver und Übergang
| Manöver / Übergang | Ablauf in Takten | Effekte | Task |
|---|---|---|---|
| **Abheben** (Doppeltipp) | 1 T Hocke (fällt in den Abheb-Sprung, keine Verzögerung) → Stoss-Pose (Beine gestreckt nach unten) bis Sprung-Ende → Schweben | grosser Antriebsstoss nach unten aus beiden Füssen; am Boden Staubring | T-110, T-116, T-119 |
| **Einklappen** (Flug → Segelabstieg) | 2 T Übergangspose (Arme öffnen) → Segeln | – | T-111 |
| **Flug → Bodengang** (knapp über Boden) | Fallen-Pose bis Landung | – | T-110 |
| **Auffangen** | 1 T „Fang“-Pose (Arme ruckartig aus) → Segeln | kleine Wolke an den Händen | T-111 |
| **Ausklinken** | 1 T Smear nach oben → Flug-Pose passend zum Tempo | Antriebsstoss nach unten aus beiden Füssen | T-111, T-116 |
| **Landung weich** (Aufprall < `HardLandSpeed`) | 2 T Stauch-Pose → Stehen/Laufen/Rutschen | Staub klein/mittel nach Aufprall-Tempo | T-109, T-112, T-119 |
| **Landung hart** (Aufprall ≥ `HardLandSpeed`, z. B. aus Sturzflug) | Impact-Takt: tiefe Lande-Pose `ImpactHoldTicks` T gehalten → Rutschen | grosser Staubring + Impact-Burst (alle), Bild-Akzent (nur eigener) | T-112, T-119, T-121 |
| **Schub** | 1 T Smear in Schubrichtung → Stoss-Pose (Körper gestreckt, Beine zurück) für die Schubdauer → Gleitflug | Stoss-Kette aus den Füssen: 3 Pulse (`BoostPulseTimes`), erster am grössten; Tempo-Streifen; Speedlines (eigener); FOV (T-013) | T-113, T-117, T-118 |
| **Schub am Boden / im Segelabstieg** | wie oben, aber Körper bleibt aufrechter (Boden: Sprint-Lehne) | Stoss-Kette waagrecht; am Boden zusätzlich Staub | T-113, T-117, T-119 |
| **Haken** | 1 T Smear in Haken-Richtung (Gliedmassen gedehnt) → 2 T Abfang-Pose → zurück | Nachbild-Streifen entlang des Wegs (2 T), kurzer Gegenstoss aus Hand/Fuss der Gegenseite | T-113, T-117 |
| **Vollbremsung** | Brems-Pose: aufgerichtet, Beine und Hände nach vorn, solange gebremst wird → Stillstand: 1 T Halt | Gegenstösse nach vorn aus Händen und Füssen, Wolken nach vorn | T-114, T-120 |
| **Kehre** | 2 T Dreh-Smear (Körper verwunden) → Pose der neuen Richtung | halbkreisförmiger Bogen-Streifen (2 T) | T-114, T-120 |

**Übergangsregel:** Ein neues Manöver oder ein Zustandswechsel unterbricht jede laufende Pose sofort (harter Schnitt).
Ein laufender Smear- oder Impact-Takt wird nur von einem neuen Smear/Impact unterbrochen. Effekte laufen nach einem
Abbruch zu Ende, starten aber keine neuen Pulse.

### Technik
- **Prozedurale Posen:** Der Standard-`Animate`-Skript des Charakters wird abgeschaltet. Posen sind Daten
  (`Poses.luau`: Gelenkname → Drehung in Grad, optional Versatz in Studs) und werden über `Motor6D.Transform`
  gesetzt (jeden Frame die gehaltenen Werte schreiben, neu berechnen nur im Takt). Rumpf-Neigung über das
  Wurzelgelenk – rein optisch, ändert die Physik nicht. Kein Animation-Asset, kein Upload.
- **Rig:** R15 (mehr Gelenke für klare Posen, siehe AV-1). Pose-Tabellen müssen mit unterschiedlichen Avatar-
  Proportionen funktionieren (nur Drehungen + kleine relative Versätze).
- **Takt-Uhr:** eine gemeinsame Uhr (`src/client/Animation/PoseClock.luau`) für Posen und Effekte, damit alles im
  selben Rhythmus springt.
- **Ordner (Vorschlag, Patrick-Bereich):** `src/client/Animation/` (Posen), `src/client/Vfx/` (Effekte),
  `src/server/Movement/MovementSignalRelay.luau` (Weiterleitung). `CLAUDE.md` wird dafür **nicht** geändert –
  bitte bei Freigabe in die Ownership-Tabelle übernehmen (AV-8).

### Replikation (wie andere Spieler die Animation sehen)
**Problem:** `Motor6D.Transform`, Gelenk-Änderungen und Attribute, die ein Client setzt, werden **nicht** zu anderen
Spielern repliziert. Auch das lokale Attribut `MovementState` sieht nur der eigene Client. Repliziert wird nur die
Physik des eigenen Charakters (Position, Drehung, Geschwindigkeit), weil der Spieler Network Owner ist.

**Geprüfte Wege**
| Weg | Vorteil | Nachteil |
|---|---|---|
| A: Client setzt Attribut | einfach | wird nicht repliziert – scheidet aus |
| B: Alles über Remote → Server-Attribut | eindeutig, auch Manöver | jede Pose-Änderung über das Netz, Verzögerung 2 × Ping, mehr Last |
| C: Jeder Client leitet alles aus der Physik ab | kein Netzverkehr, keine zusätzliche Verzögerung | Zustand und Manöver nicht sicher erkennbar (Segeln vs. langsames Sinken, Schub vs. Sturz-Tempo, Haken vs. Treffer) |

**Entscheidungsvorschlag: Hybrid aus B und C.**
1. **Fortlaufende Werte aus der Physik (C):** Jeder Client berechnet für jeden Charakter selbst Tempo, Waagrecht-/
   Vertikaltempo, Kurvenrate und Bodenkontakt (kurzer Raycast im Takt) aus der replizierten Bewegung. Daraus
   kommen Neigung, Lauf-Zyklus, Tempo-Stufen und Effekt-Stärke. Kostet kein Netz und ist so aktuell wie die Bewegung.
2. **Zustand und Manöver als Signale (B):** Der eigene Client meldet nur **Ereignisse** über ein Remote
   `MovementSignal` (Zustandswechsel inkl. Unterzustand Sturzflug/Anbremsen, Schub-Start, Haken-Start mit Richtung,
   Bremse an/aus, Kehre, Abheben, Ausklinken, Auffangen, Landung mit Aufprall-Tempo). Das sind wenige pro Sekunde.
   Der Server prüft (Code aus Liste, Werte endlich und begrenzt, Charakter lebt, höchstens `MaxSignalsPerSecond`)
   und
   - setzt den **Zustand** als Attribut am Charakter (`AnimationConfig.Attributes.ReplicatedState`), damit auch
     später beitretende oder neu gestreamte Spieler den richtigen Zustand sehen;
   - leitet **Manöver** an alle anderen Clients weiter (gleiches Remote, Server → Client).
3. **Eigener Spieler wartet nie:** Der eigene Client spielt alles sofort aus seinen lokalen Daten (`MovementState`,
   Manöver-Module); das Signal ist nur für die anderen.
4. **Sicherheit:** Die Signale sind reine Optik. Der Server nutzt sie **nicht** für Schaden, Prüfung oder Punkte
   (T-012 bleibt zustandsunabhängig). Das Rate-Limit verhindert, dass ein manipulierter Client andere mit
   Effekten überflutet.

Warum nicht nur C: Ein Haken und ein Schub sehen in der Physik ähnlich aus (beides plötzliches Tempo), und Segeln
ist von langsamem Sinken im Flug nicht zu unterscheiden. Warum nicht nur B: Neigung und Lauf-Zyklus würden mit
Netzverzögerung und hohem Verkehr laufen, obwohl die Physik sie ohnehin liefert.

### Performance- und Lesbarkeitsregeln
- **Budget (Config):** höchstens `VfxConfig.Budget[Stufe].MaxActiveElements` sichtbare Effekt-Elemente pro Client
  und `MaxPerCharacter` pro Charakter. Über dem Budget werden neue, unwichtige Effekte (Lagedüsen, Staub) weggelassen,
  wichtige (Haken, Schub, Impact) verdrängen die ältesten.
- **Qualitätsstufen** Hoch / Mittel / Niedrig, automatisch aus der Roblox-Grafikqualität; Touch-Geräte starten auf
  „Niedrig“ (AV-5). Alle Effekt-Instanzen kommen aus einem Pool (kein `Instance.new` pro Puls).
- **Distanz-LOD:** Posen anderer Spieler voll im Takt bis `FullRateDistance`, halber Takt bis `HalfRateDistance`,
  darüber nur Grundpose pro Zustand. Effekte anderer nur bis `EffectsMaxDistance`, ab `ReducedDistance` mit weniger Fetzen.
  Spieler ausserhalb des Kamerabilds: keine neuen Effekte, Pose nur bei Zustandswechsel.
- **Lesbarkeit im Kampf:**
  - Effekte dürfen Gegner nicht verdecken: maximale Grösse `MaxEffectSize` Studs, keine Effekte zwischen Kamera und
    eigenem Charakter (eigene Antriebsstösse zeigen nach hinten/unten und sind halbtransparent, wenn die Kamera
    näher als `OwnEffectFadeDistance` ist).
  - Speedlines lassen eine freie Mittelzone (`InnerClearRadius`), in der später Fadenkreuz und Lock-on liegen.
  - Bild-Akzente (Impact) höchstens alle `ImpactMinInterval` s, kein vollflächiger Weissblitz als Standard (AV-4).
  - Antrieb und Smears tragen die **Teamfarbe**, Rauch/Staub sind neutral, Impact ist schwarz/weiss. Freund/Feind
    soll am Effekt erkennbar sein, aber nicht nur an der Farbe: Teams unterscheiden sich zusätzlich über Helligkeit.
- **Prüfwerte (T-122):** 8 Spieler mit allen Effekten: Skriptzeit von Animation + VFX zusammen ≤ `PerfBudgetMs`
  (Start 1,5 ms pro Frame auf dem Studio-Client), Mobile-Emulator ohne Einbruch unter 30 FPS durch Effekte.

### Startwerte (alle Tuning, Planner)
`src/shared/Data/AnimationConfig.luau`
| Wert | Start | Bemerkung |
|---|---|---|
| `PoseRate` | 12 Posen/s | Kern des Choppy-Looks; 8–24 testen |
| `InbetweenCount` / `BigChangeAngle` | 0 / 60° | Zwischenpose nur bei grossem Wechsel (dann 1) |
| `SmearHoldTicks` / `SmearStretch` | 1 T / 0,6 Studs Versatz in Bewegungsrichtung | |
| `ImpactHoldTicks` | 2 T | |
| `IdleSwapTime` / `HoverSwapTime` | 0,5 s / 0,4 s | |
| `StrideLength` | 8 Studs pro Lauf-Zyklus (bei 16 Studs/s = 2 Zyklen/s) | |
| `LeanSteps` | 0° / 35° / 70° bei < 20 / < 45 / ≥ 45 Studs/s | Vorneigung im Flug |
| `MaxBankAngle` | 35° | Seitenneigung in Kurven |
| `MomentumPoseExcess` | 10 Studs/s Überschuss | ab hier Pfeil-Pose |
| `SlideSpeedFactor` | 1,5 × `Walk.Speed` (= 24 Studs/s) | ab hier Rutsch-Pose |
| `HardLandSpeed` | 70 Studs/s Aufprall-Tempo | normaler Sprung (≈ 53) bleibt weich, Sturzflug (100) ist hart |
| `FullRateDistance` / `HalfRateDistance` | 120 / 250 Studs | Pose-LOD |
| `MaxSignalsPerSecond` | 10 pro Spieler | Server-Rate-Limit |
| `Attributes.ReplicatedState` | `"AnimState"` | Server-Attribut am Charakter |

`src/shared/Data/VfxConfig.luau`
| Wert | Start | Bemerkung |
|---|---|---|
| `Budget.High/Medium/Low.MaxActiveElements` | 160 / 100 / 50 | sichtbare Elemente pro Client |
| `Budget.High/Medium/Low.MaxPerCharacter` | 24 / 16 / 8 | |
| `EffectsMaxDistance` / `ReducedDistance` | 300 / 150 Studs | |
| `HoverPulseInterval` / `CruisePulseInterval` / `ClimbPulseInterval` | 0,4 / 0,3 / 0,2 s | Antriebsstösse |
| `BoostPulseTimes` / `BoostPulseSizes` | 0 / 0,2 / 0,4 s; 3,0 / 2,0 / 2,0 Studs Länge | Stoss-Kette beim Schub |
| `PuffLifeTicks` / `PuffFragments` / `PuffGrowPerTick` | 4 T / 3–5 / × 1,3 | Comic-Wolke |
| `NeutralLight` / `NeutralShadow` | siehe STYLE.md | |
| `DustTiers` | ≥ 20 / ≥ 50 / ≥ 70 Studs/s Aufprall → klein / mittel / gross | |
| `SpeedlineCount` (Hoch/Niedrig) | 18 / 10 | |
| `SpeedlineMinSpeed` | `Move.BaseSpeed` + 10 = 70 Studs/s, oder Schub, oder Sturzflug | |
| `InnerClearRadius` | 45 % der halben Bildschirmdiagonale | freie Mittelzone |
| `StreakMinSpeed` | 70 Studs/s oder Schub | Tempo-Streifen (Welt) |
| `AfterimageTicks` | 2 T | Haken-Nachbild |
| `ImpactMinInterval` / `ImpactScreenHoldTicks` | 0,6 s / 2 T | |
| `MaxEffectSize` | 10 Studs | |
| `OwnEffectFadeDistance` | 8 Studs (Kamera → Effekt) | |
| `PerfBudgetMs` | 1,5 ms pro Frame | Abnahme T-122 |

### Offene Entscheidungen Animation & VFX
- [ ] **AV-1 Rig-Typ.** *Vorschlag:* R15 erzwingen (Spieleinstellung, macht ein Mensch in Studio). R15 hat Ellbogen und
      Knie, damit sehen Posen wie „Bein vorn, Arm gestreckt“ viel klarer aus. Alternative R6: blockiger, nur 6 Teile,
      Posen wirken steifer, aber billiger. Beispiel: Die Pfeil-Pose im Sturzflug mit angelegten Unterarmen geht nur mit R15.
- [ ] **AV-2 Avatar-Aussehen.** Sollen Spieler ihre eigenen Roblox-Avatare behalten oder alle einheitliche
      Platzhalter-Körper bekommen, bis eigene Charaktere kommen? *Vorschlag:* eigene Avatare behalten, aber
      Proportionen-Skalierung auf Standard. Beispiel: Ein sehr dünner Avatar verdeckt die Antriebsstösse weniger als ein
      breiter – mit Standardgrösse sehen alle Effekte gleich aus.
- [ ] **AV-3 Feste oder relative Teamfarben.** *Vorschlag:* fest (Team A immer Blau, Team B immer Orange), so wie Horte
      und Minimap. Alternative: relativ (eigenes Team immer Blau, Gegner immer Orange) – leichter zu lesen, aber Horte
      hätten dann für die zwei Teams verschiedene Farben. Beispiel: Du bist in Team B; bei „fest“ sind deine Stösse
      orange, bei „relativ“ blau.
- [ ] **AV-4 Bildschirm-Blitz beim Impact.** *Vorschlag:* Standard „sanft“ (kurzes Abdunkeln + Strich-Akzent, kein
      Weissblitz), plus Schalter „Blitze aus“ (die Einstellungs-UI wäre ein Task bei Fabian). Beispiel: Wer fünfmal
      schnell hintereinander hart landet, sieht wegen `ImpactMinInterval` höchstens alle 0,6 s einen Akzent.
- [ ] **AV-5 Qualität auf Mobile.** *Vorschlag:* Touch-Geräte starten auf „Niedrig“ (halbe Effekte, 10 Speedlines).
      Beispiel: Auf einem Handy siehst du beim Schub 1 statt 3 Pulse an weiter entfernten Gegnern.
- [ ] **AV-6 Pose-Takt für andere Spieler.** *Vorschlag:* gleicher Takt (12/s) für alle, alle springen gleichzeitig.
      Alternative: pro Charakter leicht versetzt, wirkt lebendiger, aber unruhiger. Beispiel: Vier schwebende
      Gegner wippen entweder alle exakt gleichzeitig oder versetzt.
- [ ] **AV-7 Laufen getaktet?** *Vorschlag:* ja, auch der Lauf-Zyklus springt im Takt. Alternative: Bodengang flüssig,
      nur Flug getaktet. Beispiel: Beim Laufen mit 16 Studs/s wechseln die Beine 8-mal pro Sekunde die Pose statt gleitend.
- [ ] **AV-8 Ownership neuer Ordner.** `src/client/Animation/`, `src/client/Vfx/` und
      `src/server/Movement/MovementSignalRelay.luau` als Patrick-Bereich in `CLAUDE.md` eintragen (macht ein Mensch).
- [ ] **AV-9 Teamfarbe im Code.** Fabians `MatchService` setzt `Team.TeamColor` als BrickColor (gerundet). *Vorschlag:*
      Effekte lesen bis zur Bestätigung der Palette `Player.Team.TeamColor.Color`; danach eine gemeinsame Farbtabelle
      in `src/shared/Data/` (Abstimmung mit Fabian, da seine Testarena heute Rot/Blau nutzt).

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
Roblox-Standard 100.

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
- [ ] Animation & VFX: AV-1 bis AV-9, siehe [Offene Entscheidungen Animation & VFX](#offene-entscheidungen-animation--vfx).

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
- [ ] **F8 – Teamfarben und Palette – Vorschlag liegt vor (2026-12-15).** In `docs/design/STYLE.md`:
      Team A Blau, Team B Orange (farbenblind-tauglich) plus Effekt-Palette. **Bestätigung durch Patrick und Fabian
      offen.** Gebraucht von A-002, A-004, A-101–A-105 und der Minimap des Kristall-Modus. Folgefrage an Fabian:
      Testarena von Rot/Blau umstellen, Kristall-Farbe (heute helles Cyan, nah an Blau) prüfen.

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
  *Vorschlag:* Hort trifft jeden Gegner in 25 Studs alle 1,0 s mit 25 Schaden (4 Treffer = tot bei 100 HP).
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
