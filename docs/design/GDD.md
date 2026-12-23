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

#### Oberstes Bewegungsprinzip: „Schwung bleibt erhalten“ (entschieden, Patrick 2026-12-14)
Die **gesamte** Bewegung ist schwungbasiert – in allen Zuständen (Bodengang, Flug, Segeln, Sturzflug, Anbremsen)
und bei allen Wechseln dazwischen, in jede Richtung, auch mitten in einer laufenden Rampe:
- Jede Änderung startet bei der **aktuellen** Geschwindigkeit und läuft mit begrenzter Änderungsrate auf das neue
  Ziel zu (Beschleunigen, Abbremsen, Richtungswechsel, Zustandswechsel). Keine festen Startwerte, kein harter Stopp,
  kein Tempo-Sprung.
- Technisch: **eine** Rampen-/Blend-Logik auf `currentVelocity` im `FlightController` für alle Zustände; auch der
  Bodengang wird horizontal über diese Logik gesteuert (nicht mehr über die Roblox-Laufbewegung), damit
  Lauf-Schwung, Lande-Schwung und Boden-Schub nahtlos zusammenpassen (T-104, T-105). Wie Schwung entsteht, hält
  und begrenzt wird, regelt der Abschnitt „Schwung-Modell & Balance“ (T-106).
- **Prüfwert:** Die Soll-Geschwindigkeit ändert sich höchstens um `Debug.MaxSmoothAcceleration` = 600 Studs/s²
  (≙ 10 Studs/s pro Frame bei 60 FPS). Das Debug-Overlay zählt Überschreitungen, die nicht als Impuls markiert sind.
  Der Wert liegt bewusst über allen regulären Raten, aber weit unter echten Sprüngen (z. B. 60 → 0 in einem
  Frame = 3600 Studs/s²). Höchste reguläre Rate laut T-011 (Orchestrator, Bestätigung Patrick offen): in der Regel
  ≤ 450 Studs/s², in einer Ecke der Randzone ≤ 509 Studs/s² (Rückdruck seitlich und oben
  zugleich, √2 · 360). Die frühere Angabe „171 + 360 ≈ 530“ ist damit ersetzt (korrigiert nach T-011).
- **Begründete Ausnahmen (Impulse)** – sie dürfen springen, müssen sich aber im Code als Impuls kennzeichnen,
  damit der Zähler sie ignoriert:
  | Impuls | Warum sofort | Ende |
  |---|---|---|
  | Start von Schub | Bewusster Tempostoss, Kern des Manövers | **weich** über die normale Rampe des Zustands |
  | Start von Haken | Ausweichen muss sofort greifen | **weich** über die normale Rampe des Zustands |
  | Sprung am Boden, Start des Abheb-Sprungs | Bewusster Impuls nach oben | Schwerkraft bzw. weich ins Schweben |
  | Kehre (Annahme F24) | Richtung dreht in 0,2 s um 180° – das ist das Manöver; der **Betrag** des Tempos bleibt erhalten, nur der Überschuss schrumpft (× 0,39) | – |
  | Aufsetzen am Boden | Nur der **Abwärtsanteil** wird verworfen (kein Zurückprallen); der waagrechte Schwung bleibt | – |
  | Server-Korrektur, Respawn, Zurücksetzen an der Absturzgrenze | Sicherheitsnetz | – |
- **Keine** Ausnahme mehr: Vollbremsung (starke, aber stetige Verzögerung, Annahme F23), Arena-Rückdruck und
  Auffangen (beide als Beschleunigung, stetig), Wechsel in den Bodengang (waagrechter Schwung bleibt, F22 entschieden).

#### Schwung-Modell & Balance (entschieden: Patrick 2026-12-14 – Zahlen und Details sind Tuning/Annahmen)
**Ziel:** Bewegung soll vor allem Spass machen. Wer lernt, Schwung aufzubauen und zu halten, bekommt einen kleinen,
lernbaren Vorteil – mit harten Grenzen, balanciert für 4v4-PvP. Gefühlsvorbild: schwungbasiertes Traversal (Fallen
macht schnell, Hochziehen kostet Tempo, Ketten halten das Tempo). Wir übernehmen nur dieses Prinzip, keine Inhalte.

**Modell in Kürze**
- **Grundtempo bleibt die Komfortzone.** Bis zum Grundtempo (60 Studs/s) fliegt sich alles wie bisher: schnelles
  Anfahren, enge Kurven, Steigen kostet nichts. Loslassen = langsam ausgleiten bis zum Schweben (F29); schnelles
  Anhalten per Vollbremsung oder Gegenrichtung. Anfänger brauchen kein Wissen über Schwung.
- **Überschuss = Tempo über Grundtempo.** Nur dieser Teil ist „Schwung“. Er entsteht **ausschliesslich durch
  Höhenverlust** (Sturzflug im Segelabstieg oder im Flug mit W/A/S/D nach unten fliegen) und verfällt langsam.
  Beim Ausgleiten (keine Eingabe) und beim Sinken nur mit Strg entsteht kein Überschuss (T-106 W2/W4).
- **Höhe ↔ Tempo (nur auf den Überschuss):** Abwärts gewinnt man Tempo mit `Momentum.HeightToSpeed` × Gefälle
  (energieartig: Δ(v²) = 2 · 40 · Höhenverlust). Aufwärts kostet Steigen zuerst Überschuss mit derselben Rate;
  ist der Überschuss aufgebraucht, steigt man normal mit Grundtempo weiter (Antrieb). So bleibt Steigen ohne
  Schwung frustfrei, und Schwung lässt sich in Höhe zurückwandeln.
- **Überschuss hält lange:** Bis zum Schwung-Deckel (85) verfällt er nur langsam (5 Studs/s²: 85 → 60 in 5 s).
  Darüber (bis 100, nur im Gefälle erreichbar) schnell (25 Studs/s²). Kurven kosten Überschuss (`TurnExcessLossPerRad`),
  Vollbremsung baut ihn bis zum Stillstand ab, Steigen wandelt ihn in Höhe um. Ohne Eingabe gleitet man in der
  bisherigen Richtung weiter: Der Überschuss verfällt mit `Momentum.IdleExcessDecay` (10 Studs/s²), danach das
  Grundtempo mit `Move.CoastDecel` (20 Studs/s²) bis zum Schweben (F29). Wer im Segelabstieg gleitet, wechselt mit
  **einem** Tipp Leertaste in den Flug („Ausklinken“, F16a) und behält dabei sein Tempo.
- **Manöver bauen keinen Schwung auf:** Schub hebt kurz an (Werte siehe „Schub“ unter „Manöver-Regeln“), pausiert
  währenddessen den Verfall und kehrt danach zum gemerkten Schwung-Tempo zurück, nie darüber. Haken ebenso
  (Impuls, danach zurück auf Schwung × 0,9). Boost-Spammen erzeugt also keinen dauerhaften Überschuss.

**Präzisierungen aus T-106 (Orchestrator, Bestätigung Patrick offen)**
- **W2 – kein Zugewinn beim Ausgleiten:** Ohne Bewegungseingabe bremst das Ausgleiten immer, auch im Sinkflug.
  Höhe → Tempo wirkt nur bei aktiver W/A/S/D-Eingabe und echtem Höhenverlust. *Grund:* Wer loslässt, soll sicher zum
  Schweben kommen; sonst würde man in steiler Neigung nie anhalten.
- **W3 – S bremst Überschuss:** Zeigt die Eingabe mehr als `Momentum.BrakeAngleDegrees` (120°) gegen die Flugrichtung,
  sinkt der Überschuss mit 171 Studs/s² (= Grundtempo / Anfahrzeit), ohne Kurve, danach greift die normale Rampe.
  Aus 85: 60 nach ≈ 0,15 s, Stillstand nach ≈ 0,52 s (≈ 21 Studs). *Grund:* Anfänger sollen auch mit Schwung per
  Gegenrichtung anhalten können, ohne eine weite Kehrtkurve zu fliegen.
- **W4 – Leertaste und Strg wirken nur vertikal:** Ohne W/A/S/D steuern sie nur die Senkrechte (Rampe auf ±45),
  waagrecht gleitet man aus. Keine Richtungsdrehung, kein Gewinn aus Sinken, Tempo höchstens max(Tempo davor, 60).
  *Grund:* exploitfrei und am einfachsten zu verstehen.
- **W5 – Prüfwerte:** Nach einer 90°-Kurve mit 85 bleiben ≈ 11,7 Studs/s Überschuss (statt 15,5), weil der langsame
  Verfall während der ≈ 0,77 s Kurve mitläuft. Das Ausklink-Kriterium bezieht sich auf das Tempo **im Moment des
  Ausklinkens** (nicht vor dem Einklappen). *Grund:* Die alten Werte waren mit Verfall bzw. Sperrzeit + Blend nicht
  erreichbar.
- **K1 – Diagonale gedeckelt:** W + Leertaste zusammen ergeben höchstens Grundtempo 60 (nicht 75). *Grund:* kein
  Sägezahn im Tempo, unabhängig von der Bildrate.

**Harte Grenzen**
| Grenze | Wert | Begründung |
|---|---|---|
| Grundtempo | 60 Studs/s | Komfort, unverändert |
| Schwung-Deckel (gehaltenes Tempo) | 85 Studs/s | Max. 29 % Zeitgewinn gegenüber Grundtempo (1 − 60/85), siehe Rechnung |
| Sturz-Höchsttempo (nur im Gefälle) | 100 Studs/s | Spürbarer Rausch beim Sturz, fällt ohne Gefälle in ≈ 0,6 s auf 85 zurück |
| Schub auf Schwung | Flug: max(110, gemerktes Schwung-Tempo + 15), höchstens 115; Boden 110; Segelabstieg waagrecht, gesamt höchstens 115 (T-004) | Schub bleibt nützlich, multipliziert aber keinen Vorteil |
| Absolutes Höchsttempo (Client-Klemme für den Gesamtvektor, inkl. Haken + Sinken) | 150 Studs/s | Ein einziger Wert für Server-Prüfung (T-012) und Lock-on-Tracking |
| Schubenergie | unverändert 100 / 25 pro Schub / 15 pro s | Begrenzt Schub-Uptime auf ≈ 36 % |
| Treffer/Knockback erhalten | Überschuss sofort 0 | Wer getroffen wird, verliert seinen Vorteil (Kampf-Leitplanke) |
| Eigener Kick | Überschuss halbiert | Angreifen kostet Schwung, Schwung ist kein Dauer-Schadensbonus |

**Rechnung Profi vs. Anfänger (Ziel: 15–30 % schneller, nicht 2×)** – Strecke 150 Studs zu einem Gegner:
- Anfänger fliegt mit Grundtempo: 150 / 60 = **2,50 s**.
- Profi mit gehaltenem Schwung (85, Verfall 5 Studs/s²): 85t − 2,5t² = 150 → **1,88 s** → **25 % schneller**.
- Profi direkt aus vollem Sturz (100 → 85 in 0,6 s, danach langsam): ≈ **1,75 s** → **30 % schneller**. Kostet
  vorher ≈ 80 Studs Höhe ((100² − 60²) / 80) und ist nur beim ersten Anflug verfügbar.
- Beide nutzen einen Schub: Anfänger ≈ 1,87 s, Profi ≈ 1,6 s → **≈ 15 % schneller** (Schub gleicht an).
- Mit voller Schub-Uptime, solange der Schwung hält: Anfänger ⌀ ≈ 79 Studs/s, Profi ⌀ ≈ 94 Studs/s → ≈ 16 %.
  Ohne neue Höhe ist der Schwung nach ≈ 5 s verbraucht, dann sind beide gleich schnell.
- Von einem Stillstand aus hat der Profi **keinen** Vorteil: Schwung muss man sich erst durch Höhe erarbeiten.

**Kampf-Leitplanken (Kampf kommt später, hier nur festgehalten)**
- Der Kampf wird Lock-on-basiert (Ziel aufschalten, Anflug zum Ziel, Ausweichen/Konter). Daraus folgt:
  - Hohes Tempo darf **nicht** unverwundbar oder untrackbar machen. Die Lock-on-Verfolgung muss jedes Tempo bis
    zum absoluten Höchsttempo (150) halten können; Unverwundbarkeit gibt es nur im kurzen Haken-Fenster.
  - Schwung verbessert **Positionierung, Initiative, Rückzug und Anflugzeit**, nicht direkt den Schaden
    (höchstens kleiner Bonus – offene Kampf-Entscheidung K1).
  - **Offene Schnittstelle K2:** Der Lock-on-Anflug („Rush“) bekommt ein eigenes Tempo-Verhalten (z. B. festes
    Anflug-Tempo, Umgang mit vorhandenem Überschuss). Er muss über die Schwung-Logik aus T-104/T-106 laufen.
  - Treffer nehmen den Überschuss, der eigene Kick halbiert ihn (Umsetzung im Kampf-Feature).

#### Grundprinzip
- Der Spieler kann **laufen und fliegen** (F1 entschieden von Patrick, 2026-12-14). Er wechselt per Doppeltipp
  der Sprung-/Steigen-Taste zwischen Boden und Luft. Details: „Bewegungszustände“.
- Steuerung **relativ zur Kamera**: „Vorwärts“ fliegt in Blickrichtung der Kamera, inklusive Neigung
  (nach oben schauen + vorwärts = steigen). Zusätzlich gibt es eigene Eingaben für reines Steigen/Sinken.
- **Ausgleiten und Schweben:** Ohne Bewegungseingabe gleitet der Spieler im Flug mit Schwung weiter und bremst langsam
  ab, bis er schwebt (F29). Schnell anhalten: Vollbremsung oder Gegenrichtung.
- Technik (laut `CLAUDE.md`): clientseitig, Network Ownership beim Spieler, `LinearVelocity` + `AlignOrientation`
  am HumanoidRootPart. Der Charakter dreht sich zur Flugrichtung bzw. (im Stand) zur Kamera-Horizontalen.
  Am Boden bleibt der Humanoid für Schwerkraft, Springen und Bodenkontakt zuständig, das **waagrechte** Tempo
  steuert aber unsere Schwung-Logik (z. B. `LinearVelocity` nur in der waagrechten Ebene; Weg legt T-105 fest).
  Der Server prüft nur Plausibilität (Max-Speed, Teleport, Arena-Grenze).

#### Bewegungszustände
| Zustand (unser Name) | Code-ID | Was passiert | Physik |
|---|---|---|---|
| **Bodengang** | `Ground` | Laufen und Springen am Boden, kamerarelativ, mit Trägheit | Humanoid für Schwerkraft/Sprung/Boden; waagrechtes Tempo über die Schwung-Logik (ab T-105) |
| **Flug** | `Flight` | Freier 3D-Flug mit allen Manövern (Gleitflug, Schub, Haken, Kehre, Vollbremsung) | `PlatformStand`, `LinearVelocity` + `AlignOrientation` aktiv |
| **Segelabstieg** | `Descent` | Herabsinken zum Boden wie an einem Schirm; W = Sturzflug, S = Anbremsen (siehe „Steuerung im Segelabstieg“) | Flug-Constraints aktiv, Sink- und Horizontaltempo je nach Eingabe |

Übergänge:
| Von → Nach | Auslöser | Ablauf |
|---|---|---|
| Bodengang → Flug („Abheben“) | Doppeltipp Leertaste (innerhalb `DoubleTapWindow`) | Kleiner Sprung nach oben (`Takeoff.HopHeight` in `Takeoff.HopDuration`); der waagrechte Lauf-Schwung wird mitgenommen und läuft über die Flug-Rampe weiter, danach Schweben bzw. Flug nach Eingabe. Gehaltenes X (Vollbremsung) bremst auch den Abheb-Sprung (T-006 Annahme 8, Orchestrator) |
| Flug → Segelabstieg („Einklappen“) | Doppeltipp Leertaste, Abstand zum Boden **≥** `Descent.MinHeight` | Mit Schwung (entschieden): Flug-Tempo, auch Schub-Tempo, wird übernommen und baut sich über `Descent.BlendTime` (1,0 s) weich auf die Segel-Werte ab – man „gleitet mit Flugtempo hinein“. Schub-Tempo wird dabei nicht zu Schwung (T-004, siehe „Manöver-Regeln“) |
| Flug → Bodengang | Doppeltipp Leertaste, Abstand zum Boden **<** `Descent.MinHeight` | Bodengang; der Rest fällt mit normaler Schwerkraft, waagrechter Schwung bleibt |
| Segelabstieg/Sturzflug/Fall → Bodengang („Aufsetzen“) | Bodenkontakt | Abwärtstempo wird verworfen (kein Zurückprallen); die waagrechte Komponente bleibt (T-105) und baut sich am Boden mit `Walk.OverspeedDecel` auf das Lauftempo ab (entschieden, F22). Ein laufender Schub zählt dabei nicht als Schwung (T-004) |
| Segelabstieg/Sturzflug → Flug („Ausklinken“) | **Einmal** Leertaste (A / „hoch“), frühestens `Descent.ExitLockTime` (0,35 s) nach Eintritt in den Segelabstieg | **Entschieden (Patrick):** mit Schwung. Die aktuelle Geschwindigkeit (auch Sturzflug-Tempo, auch abwärts) wird übernommen und geht innerhalb `Descent.ExitToFlightTime` weich in das normale Flug-Ziel über (Schweben oder Eingabe). Kein harter Stopp, kein Sprung. Sturz-Tempo bis höchstens 100 wird als Überschuss in den Flug übernommen (T-103, Orchestrator). Der Ausklink-Tipp lässt nicht steigen, auch wenn die Taste gehalten bleibt; erst nach Loslassen wirkt sie wieder als „Steigen“ (T-102 A1, Orchestrator, Code `SuppressAscendUntilRelease`) |
| (kein Wechsel) | Schub oder Haken im Bodengang/Segelabstieg | Horizontaler Stoss, Zustand bleibt (siehe „Manöver je Zustand“) || Bodengang → Segelabstieg („Auffangen“) | Freier Fall (z. B. über eine Kante) mit Bodenabstand ≥ `Descent.MinHeight` | Annahme, siehe F16 – verhindert harte Stürze aus grosser Höhe |

- Alle Übergänge folgen dem obersten Bewegungsprinzip „Schwung bleibt erhalten“ (siehe oben).
- Der aktuelle Zustand steht als lokales Attribut `MovementState` am LocalPlayer (Wert = Code-ID), damit
  HUD, Effekte und spätere Systeme ihn lesen können, ohne den Movement-Code zu kennen.
- Spawn erfolgt im **Bodengang** (entschieden, F14).
- Der Segelabstieg ist **lenkbar** (entschieden, F10).

#### Steuerung im Segelabstieg (entschieden: Patrick, 2026-12-14; Details als Annahmen markiert)
| Eingabe | Wirkung |
|---|---|
| keine W/S-Eingabe | **Segeln:** normale Werte (`Descent.HorizontalSpeed` 20, `Descent.SinkSpeed` 12). Annahme F19: Man gleitet dabei in horizontale Kamerarichtung vorwärts wie ein Gleitschirm, statt stehen zu bleiben |
| W halten | **Sturzflug:** steilere Bahn (fester Winkel `Dive.Angle` 40°), das Tempo wächst durch den Höhenverlust (Schwung-Modell: `HeightToSpeed` × sin 40° ≈ 26 Studs/s²) bis `Momentum.MaxDiveSpeed` (100). Loslassen: weich zurück zum Segeln mit `Dive.RecoverRate` (60 Studs/s²), der Schwung geht dabei verloren; wer ihn behalten will, klinkt sich stattdessen aus (ein Tipp Leertaste → Flug, Sturz-Tempo bis 100 als Überschuss; T-103, Orchestrator) |
| S halten | **Anbremsen:** Horizontaltempo sinkt weich (Rampe `Descent.SlowRampTime`) auf `Descent.MinHorizontalSpeed`; Annahme F20: die Sinkrate sinkt dabei ebenfalls auf `Descent.MinSinkSpeed` (wie ein Schirm, den man anbremst). Kein Rückwärtsfliegen |
| A / D | Seitlich lenken (Versatz quer zur Blickrichtung, bis `Descent.HorizontalSpeed`), kombinierbar mit W/S |
| Maus/Stick (Kamera) | Bestimmt die Vorwärtsrichtung. Annahme F21: Der Sturz-Winkel kommt aus der Config, nicht aus der Kamera-Neigung |

Richtwerte: Segeln ≈ 23 Studs/s bei ≈ 31° Neigung; Sturzflug bis 100 Studs/s bei 40° (77 waagrecht / 64 abwärts),
erreicht nach ≈ 3 s und ≈ 120 Studs Höhenverlust; Anbremsen ≈ 8 Studs/s.
Nach einem Schub im Segelabstieg geht das Tempo ebenfalls mit `Dive.RecoverRate` 60 zurück zum Segeln; das dauert
≈ 1,5 s statt bisher 1,2 s (T-103, Orchestrator).
- Tempo-Modifikatoren gelten in allen Zuständen (Annahme, F18).

#### Manöver je Zustand
| Manöver | Flug | Bodengang | Segelabstieg |
|---|---|---|---|
| Schub | ja, in Flugrichtung (3D), max(110, Schwung + 15) ≤ 115 | **ja (entschieden)**: horizontaler Stoss in Laufrichtung mit 110, bleibt am Boden | ja (Annahme F11): horizontaler Stoss, gesamt ≤ 115, sinkt dabei weiter |
| Haken | ja, in Eingaberichtung (3D), ohne Vorwärtsanteil (T-007) | **ja (entschieden)**: nur horizontal, bleibt am Boden | ja (Annahme F11): nur horizontal; die Gleitbewegung pausiert während des Impulses (T-007, Orchestrator) |
| Kehre | ja | ja (Annahme F11): Charakter + Kamera drehen 180° (T-006: Charakter dreht mit) | ja (Annahme F11); T-006: nur die Kamera dreht |
| Vollbremsung | ja, stetig (Annahme F23), Taste halten; bremst auch den Abheb-Sprung (T-006 Annahme 8, Orchestrator) | nein (Annahme F11): Loslassen bremst am Boden schon zügig (0,2 s) | nein (Annahme F11): dort bremst S (Anbremsen) |

Läuft man mit Schub oder Haken über eine Kante, greift das „Auffangen“ (F16b) wie beim normalen Herunterlaufen.

#### Manöver (unsere Namen)
| Manöver | Was es tut | Auslösung (Kurzform) |
|---|---|---|
| **Gleitflug** | Normale Bewegung in alle Richtungen mit Grundtempo | Bewegungseingabe |
| **Schub** | Kurzer Tempostoss in aktuelle Flugrichtung, kostet Schubenergie | Schub-Taste (Druck) |
| **Schubenergie** | Ressource für Schub, füllt sich nach kurzer Pause langsam wieder | – |
| **Vollbremsung** | Sehr schnelles, stetiges Abbremsen bis zum Stillstand (nur Flug) | Brems-Taste halten |
| **Kehre** | Schnelle 180°-Drehung um die Hochachse (Flug/Boden: Charakter + Kamera, Segelabstieg: nur Kamera) | Kehre-Taste |
| **Haken** | Kurzer, schneller Ausweich-Dash in Eingaberichtung (ohne Eingabe: nach hinten); reines Ausweichmanöver, kein Vorwärts-Haken (T-007) | Haken-Taste |
| **Konter-Haken** | Haken genau beim Eintreffen eines Angriffs → Rückmeldung + verkürzte Abklingzeit | – (kommt mit Kampf-Feature) |

Der Konter-Haken und die kurze Unverwundbarkeit beim Haken brauchen das Kampfsystem und werden **nicht**
im Flug-Feature umgesetzt; die Werte stehen aber schon in den Daten (ungenutzt), damit das Kampf-Feature sie
übernehmen kann.

#### Manöver-Regeln (Stand 2026-12-16, aus T-004, T-006, T-007)
Grundsatz (Patrick, bestätigt): **Manöver-Tempo wird nie zu Schwung.** Massgeblich ist immer der **gemerkte
Schwung vor dem Manöver**. Das gilt auch über Zustandswechsel, Landen und Abheben hinweg.

**Schub (T-004, Patrick bestätigt)**
- Flug: Tempo = max(110, 60 + Überschuss + 15), höchstens 115. Boden: 110. Segelabstieg: waagrecht, Gesamttempo
  höchstens 115.
- Nach dem Schub kehrt das Tempo zum gemerkten Schwung zurück, nie darüber.
- Zustandswechsel während Schub oder Auslauf (Einklappen, Ausklinken, Landen, Abheben) übernehmen nur den gemerkten
  Schwung von vor dem Stoss; der Schub-Anteil läuft stetig aus (T-004 Review Runde 1/2). Damit nimmt auch
  „Schub → Einklappen → Ausklinken“ kein Schub-Tempo als Überschuss mit.
- Technischer Vertrag (Review-Punkt K5 aus T-106): Schub beendet sein Tempo-Override immer mit `endRate` und gibt den
  gemerkten Überschuss als `endExcess` mit. Ohne `endRate` liefe der Schub über das Überschuss-Regime aus und würde
  Schwung erzeugen.

**Vollbremsung (T-006)**
- Nur im Flug, X halten, 240 Studs/s².
- Der gemerkte Schwung wird beim Bremsen nur verkleinert (nie vergrössert); wer bis zum Stillstand bremst, hat keinen
  mehr.
- Orchestrator (Annahme 8): Gehaltenes X bremst auch den Abheb-Sprung.

**Kehre (T-006)**
- 180° in 0,2 s, Überschuss × 0,39, Abklingzeit 0,5 s.
- Am Boden dreht der Charakter mit, im Segelabstieg dreht nur die Kamera.
- Orchestrator (Annahme 5): Eine Kehre während eines Schubs beendet den Schub.

**Haken (T-007, Patrick bestätigt)**
- Reines Ausweichmanöver, kein Vorwärts-Haken: Der Vorwärtsanteil der Eingaberichtung zählt nicht
  (`Dash.ForwardFactor` = 0). Q mit W allein (ohne Seiten-/Vertikalanteil) gibt einen Haken nach hinten, wie Q ohne
  Eingabe; Q+W+A/D gibt einen reinen Seiten-Haken.
- 140 Studs/s für 0,2 s, danach Auslauf mit 450 Studs/s² auf gemerkten Schwung × 0,9, in der Richtung vor dem Haken.
- Haken-Tempo wird nie zu Schwung und nie zu Schub-Tempo.
- Orchestrator (T-007 Review-Punkt K2): Im Segelabstieg pausiert die Gleitbewegung während des Impulses.
- Orchestrator: Kein Haken während der Vollbremsung oder einer Kehre. Eine Kehre beendet einen laufenden Haken.

#### Tempo-Modifikatoren
Modi können das Flugtempo eines Spielers senken (z. B. beim Tragen von Kristallen oder eines Missionsobjekts –
Verhältnisse aus der Recherche: „mehr getragen = langsamer“). Umsetzung: Der **Server** setzt einen
Multiplikator als Player-Attribut, der Client wendet ihn auf alle Tempi an, die Server-Prüfung berücksichtigt ihn.
Konkrete Abzüge pro Modus legt das jeweilige Modus-Feature fest. Modi setzen ihn nur über
`SpeedModifiers.SetModifier(player, sourceId, faktor)` (T-014); der Kristall-Modus nutzt dafür
`CrystalMode.getSpeedMultiplier` (siehe „Abgleich Flug ↔ Kristall-Modus“).

#### Kamera
- Verfolgerkamera über der rechten Schulter (Charakter links-unterhalb der Bildmitte), Abstand fix, weicht Hindernissen aus.
- Am Boden und im Segelabstieg dieselbe Kamera (Annahme, F12).
- PC: Mauszeiger gesperrt, Maus dreht die Kamera direkt (kein Rechtsklick-Halten nötig).
  Linke Alt schaltet die Maus frei/gesperrt (Änderungswunsch Patrick, umgesetzt in T-003).
- Controller: rechter Stick dreht die Kamera.
- Touch: Ziehen auf der rechten Bildschirmhälfte (ausserhalb von Buttons) dreht die Kamera.
- Neigung begrenzt (kein Überschlag).
- Beim Schub: FOV 70 → 80 + Geschwindigkeitslinien als Platzhalter (T-013). Die finalen Effekte: siehe
  „Movement-Animation & VFX“ (T-117, T-118; Briefs A-101–A-105 ersetzen A-001).
- Bewegungseffekte sind auch für andere Spieler sichtbar (T-013): Der Client meldet seinen Effekt-Zustand über das
  Remote `MovementFxState`, der Server setzt daraus Attribute am Character, die alle Clients lesen. Rein kosmetisch,
  der Server leitet daraus nichts ab (kein Schaden, keine Prüfung). Dieser Kanal ist auch der einzige Weg für
  Animation & VFX (T-108 erweitert ihn um Zustände und Manöver; kein zweites Remote).
- Zielerfassung/Lock-on-Kamera gehört zum Kampf-Feature und ist hier **nicht** enthalten (Entscheidung U1/U2 unter
  „UI & Menüs“).

#### Steuerung pro Plattform (Flug-Belegung aus T-008/T-009/T-010; Kampf-Belegung offen, F4)
Wir übersetzen die Funktionen auf Roblox-übliche Eingaben. Wischgesten des Originals werden **nicht**
übernommen; jedes Manöver hat auf Touch einen eigenen Button.
- **Eine aktive Eingabequelle** (T-008): Es ist immer genau eine Eingabequelle aktiv (Tastatur/Maus, Gamepad
  oder Touch); Details zum Wechsel regelt T-008.
- **Touch-Layout** (T-009/T-010): Joystick links (dynamisch, erscheint am Daumen), Kamera-Ziehen rechts. Rechts unten
  sechs Buttons: Schub, Haken, hoch, runter, Bremse, Kehre. Dazu zwei reservierte Plätze für Kampf-Buttons und ein
  Randstreifen für den Lock-Button und die Ziel-Icons (U2).
- **Mobil nur Querformat** (Orchestrator, Bestätigung Patrick offen): `StarterGui.ScreenOrientation = LandscapeSensor`.
  Betrifft auch Fabians HUD; die UI-Leitlinie „quer und hochkant prüfen“ unter „Game-UI im Match“ steht dazu im
  Widerspruch und ist mit Fabian abzustimmen.

| Funktion | Tastatur/Maus | Controller | Touch |
|---|---|---|---|
| Bewegen/Laufen (kamerarelativ) | W A S D | Linker Stick | Dynamischer Joystick, linke Bildschirmhälfte (erscheint am Daumen) |
| Kamera drehen | Maus (Zeiger gesperrt) | Rechter Stick | Ziehen auf rechter Hälfte |
| Maus frei/gesperrt | Linke Alt | – | – |
| Springen (Bodengang) / Steigen (Flug) | Leertaste | A / Kreuz (unten) | Button „hoch“ |
| Abheben (Boden → Flug) / Einklappen (Flug → Segelabstieg/Boden) | Leertaste doppelt | A doppelt (entschieden, F13) | Sprung-/„hoch“-Button doppelt (entschieden, F13) |
| Ausklinken (Segelabstieg/Sturzflug → Flug) | Leertaste **einmal** | A einmal | „hoch“ einmal |
| Sinken (Flug) | Linke Strg | B / Kreis (rechts) | Button „runter“ |
| Schub | Linke Shift | R2 / RT | Grosser Button rechts unten |
| Haken | Q | R1 / RB | Button „Haken“ |
| Vollbremsung (halten, nur Flug) | X | L2 / LT halten | Button „Bremse“ (halten) |
| Kehre | R | L1 / LB | Button „Kehre“ |
| Reserviert für Kampf (nicht belegen!) | Linke/rechte Maustaste, E, F | X/Quadrat, Y/Dreieck, R3 (R3 = Lock-on laut U2-Startvorschlag) | 2 reservierte Button-Plätze + Randstreifen für Lock-Button und Ziel-Icons |
| Interaktion halten (Modus, z. B. Einlagern – entschieden, F34; Werte `InputConfig.Keyboard.Interact` / `InputConfig.Gamepad.Interact`, T-032) | G | Steuerkreuz oben | Prompt antippen und halten |
| Punktetafel (Vorschlag U4, T-036; `InputConfig.Keyboard.Scoreboard` / `Gamepad.Scoreboard`) | Tab halten | Steuerkreuz unten halten | Tipp auf die Teamscores (umschalten) |

Belegungskonflikte mit dem U2-Startvorschlag (Lock-on, „UI & Menüs“) sind unter F35/F36 notiert und werden im
Kampf-Feature entschieden.

#### Arena-Grenzen
- Weiche Grenze: In einer Randzone (oben und seitlich) wird der Spieler im Flug und im Segelabstieg sanft
  zurückgedrückt, kein Tod, kein Schaden. **Unten gibt es keinen Rückdruck mehr** – der Boden ist echte
  Geometrie, auf der man landet und läuft. Im Bodengang begrenzt die Map-Geometrie.
- Rückdruck im Detail (T-011, Orchestrator, Bestätigung Patrick offen):
  - Der Rückdruck wächst linear über die Randzone bis 360 Studs/s² am Rand und wirkt nur seitlich und oben.
  - Ausflug-Deckel: Das Tempo nach aussen ist in Tiefe s der Randzone (Breite W, Rückdruck A) auf
    √(A · (W² − s²) / W) begrenzt. Am Zonenbeginn sind das √(360 · 40) = 120 Studs/s, am Rand 0.
  - `ReturnSpeed` 8 Studs/s als Rückkehrtempo nach innen; im Playtest gegen 15 vergleichen.
  - In der Randzone kostet die Richtungsänderung durch den Rückdruck keinen Überschuss (keine Kurvenkosten,
    T-011 Review-Punkt K4).
  - Höchster Wert für den Sprung-Zähler: in der Regel ≤ 450 Studs/s², an der Ecke ≤ 509 Studs/s² (siehe Prüfwert oben).
- `ArenaConfig.MinHeight` wird zur **Absturzgrenze**: Wer darunter fällt (kein Boden, Abgrund), wird vom Server
  zurückgesetzt (Verhalten siehe F17).
- Harte Grenze nur serverseitig als Sicherheitsnetz: Wer deutlich ausserhalb ist (Exploit/Bug), wird zurückgesetzt.
- Bis es eine echte Arena gibt, gilt ein Platzhalter-Volumen (Zylinder um einen Mittelpunkt) aus `ArenaConfig`.
  Fabians Testarena (`TestArena.Bounds`) liegt vollständig darin; Bounds begrenzen den Modus, nicht den Flug.
  **Stand 2026-12-16:** Die erste echte Karte „Kreuzwind“ behält diesen Zylinder als Flug-Grenze (Vorschlag M1).
  Ihre Bounds (X ±320, Z ±150, Y 40–250) liegen ebenfalls in der rückdruckfreien Zone. Siehe „Arena (erster Wurf)“.
- Absturz mit getragenen Kristallen (entschieden, F32): Die Kristalle fallen wie beim Tod an der letzten Position
  (geklemmt auf `TestArena.Bounds`), der Spieler wird weiter ohne Tod zurückgesetzt. Umsetzung T-033.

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
| Schub | Tempo während Schub im Bodengang/Segelabstieg (`Boost.GroundSpeed`, horizontal) | 110 Studs/s (eigener Wert zum Tunen); im Segelabstieg Gesamttempo höchstens 115 (T-004) | P |
| Schub | Höchsttempo im Flug mit Schwung | 115 Studs/s (max(110, 60 + Überschuss + 15)) | T-004, Patrick |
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
| Haken | Tempo im Bodengang/Segelabstieg (`Dash.GroundSpeed`, horizontal) | 140 Studs/s (eigener Wert zum Tunen) | P |
| Haken | Abklingzeit | 1,0 s | P |
| Haken | Gewicht des Vorwärtsanteils der Eingaberichtung (`Dash.ForwardFactor`) | 0 (kein Vorwärts-Haken) | T-007, Patrick |
| Haken | Auslauf-Verzögerung nach dem Impuls (`EndDecel`) | 450 Studs/s² (140 → 0 in ≈ 0,31 s, ≈ 22 Studs Zusatzweg) | P (Annahme F25) |
| Haken | Energiekosten | 0 | P (siehe F3) |
| Haken | Unverwundbarkeit (für Kampf, ungenutzt) | 0,2 s | R |
| Konter-Haken | Zeitfenster vor Treffer (für Kampf, ungenutzt) | 0,15 s | R |
| Bodengang (`Walk`) | Lauftempo (`WalkSpeed`) | 16 Studs/s | P (Roblox-Standard als Start) |
| Bodengang (`Walk`) | Sprunghöhe (`JumpHeight`) | 7,2 Studs | P (Roblox-Standard als Start) |
| Abheben (`Takeoff`) | Höhe des Abheb-Sprungs | 6 Studs | P |
| Abheben (`Takeoff`) | Dauer des Abheb-Sprungs | 0,25 s (≈ 24 Studs/s aufwärts) | P |
| Segelabstieg (`Descent`) | Sinkrate | 12 Studs/s | P |
| Segelabstieg (`Descent`) | Horizontaltempo (max.) | 20 Studs/s | P |
| Segelabstieg (`Descent`) | Übergangszeit Flug-Tempo → Segelabstieg-Tempo (`BlendTime`, mit Schwung) | 1,0 s (vorher 0,3 s; länger, damit man mit Flugtempo hineingleitet und auch aus Schub-Tempo 110 kein Sprung > 5 Studs/s pro Frame entsteht) | P |
| Debug (`Debug`) | Prüfwert „kein Tempo-Sprung“: max. Änderungsrate der Soll-Geschwindigkeit ausserhalb markierter Impulse (`MaxSmoothAcceleration`) | 600 Studs/s² (≙ 10 Studs/s pro Frame bei 60 FPS) | P |
| Bodengang (`Walk`) | Zeit 0 → Lauftempo (`AccelTime`) | 0,25 s (≙ 64 Studs/s²) | P |
| Bodengang (`Walk`) | Zeit Lauftempo → 0 ohne Eingabe (`DecelTime`) | 0,2 s (≙ 80 Studs/s²) | P |
| Bodengang (`Walk`) | Abbau von Überschuss-Tempo über Lauftempo (nach Landung, Boden-Schub, Boden-Haken) (`OverspeedDecel`) | 100 Studs/s² (65 → 16 in ≈ 0,5 s) | P |
| Bodengang (`Walk`) | Kraftgrenze der Boden-Constraint pro Masse (`MaxForce`) | 150 Studs/s² × `AssemblyMass` | P (T-105) |
| Bodengang (`Walk`) | Blockade an Wand/Stufe/Gegner: Lücke Soll − Ist (`BlockedSpeedGap`) / Wartezeit (`BlockedTime`) | 8 Studs/s / 0,15 s; danach Soll = Ist + 8 | P (T-105) |
| Bodengang (`Walk`) | Kraft-Spielraum `ExitForceHeadroom` (Faktor), wirkt nur beim Bremsen | 1,5 | P (T-105) |
| Vollbremsung | Verzögerung = `Move.BaseSpeed / Brake.TimeToStop` | 240 Studs/s² (60 → 0 in 0,25 s; aus Schub 110 → 0 in ≈ 0,46 s) | P (Annahme F23) |
| Segelabstieg (`Descent`) | Mindest-Horizontaltempo beim Anbremsen (S) | 5 Studs/s | P |
| Segelabstieg (`Descent`) | Mindest-Sinkrate beim Anbremsen (S) | 6 Studs/s | P (Annahme F20) |
| Segelabstieg (`Descent`) | Rampe Segeln → Anbrems-Minimum | 0,5 s | P |
| Segelabstieg (`Descent`) | Übergang Segelabstieg → Flug mit Schwung (`ExitToFlightTime`, Richtungs-/Ziel-Überblendung) | 0,8 s | P |
| Segelabstieg (`Descent`) | Sperrzeit für Einzeltipp-Ausklinken nach Eintritt (`ExitLockTime`) | 0,35 s (> Doppeltipp-Fenster 0,3 s) | P |
| Gleitflug (`Move`) | Ausgleiten des Grundtempo-Anteils ohne Eingabe (`CoastDecel`) | 20 Studs/s² (60 → 0 in 3 s, ≈ 90 Studs) | P (F29) |
| Schwung (`Momentum`) | Überschuss-Verfall ohne Eingabe (`IdleExcessDecay`) | 10 Studs/s² (doppelt so schnell wie mit W) | P (F29) |
| Sturzflug (`Dive`) | Neigung des Sturzflugs (`Angle`) | 40° | P (Annahme F21) |
| Sturzflug (`Dive`) | Rate zurück zum Segeln nach Loslassen von W und nach Segel-Schub (`RecoverRate`) | 60 Studs/s² (100 → 23 in ≈ 1,3 s; nach Segel-Schub ≈ 1,5 s) | P (T-103) |
| Schwung (`Momentum`) | Schwelle „S bremst Überschuss“ (`BrakeAngleDegrees`, Winkel Eingabe gegen Flugrichtung) | 120°, Abbau mit 171 Studs/s² | P (T-106 W3, Orchestrator) |
| Schwung (`Momentum`) | Höhe → Tempo (`HeightToSpeed`, wirkt wie Schwerkraft auf den Überschuss) | 40 Studs/s² (Roblox-Schwerkraft 196 wäre viel zu stark) | P |
| Schwung (`Momentum`) | Schwung-Deckel für gehaltenes Tempo (`CruiseCap`) | 85 Studs/s | P (Balance: max. 29 % Zeitgewinn) |
| Schwung (`Momentum`) | Sturz-Höchsttempo (`MaxDiveSpeed`, nur im Gefälle) | 100 Studs/s | P |
| Schwung (`Momentum`) | Verfall zwischen Grundtempo und Deckel (`SlowExcessDecay`) | 5 Studs/s² (85 → 60 in 5 s) | P |
| Schwung (`Momentum`) | Verfall über dem Deckel ohne Gefälle (`FastExcessDecay`) | 25 Studs/s² (100 → 85 in 0,6 s) | P |
| Schwung (`Momentum`) | Überschuss-Verlust pro Radiant Kurve (`TurnExcessLossPerRad`) | 0,3 (90°-Kurve: −38 %, 180°: −61 %) | P |
| Schwung (`Momentum`) | Seitliche Beschleunigung bei Überschuss (`MaxLateralAccel`, bestimmt Kurvenradius) | 171 Studs/s² (= Grundtempo/AccelTime; Radius bei 85: ≈ 42 Studs) | P |
| Schwung (`Momentum`) | Absolutes Höchsttempo, Klemme für den Gesamtvektor (`AbsoluteMaxSpeed`) | 150 Studs/s | P (Balance, T-012) |
| Schwung (`Momentum`) | Überschuss bei Treffer / eigenem Kick (`HitExcessFactor` / `KickExcessFactor`) | 0 / 0,5 (Kampf-Feature) | P (Kampf-Leitplanke) |
| Schub | Bonus auf Schwung-Tempo (`Boost.MomentumBonus`) | +15 Studs/s (Schub = max(110, Schwung + 15)) | P |
| Haken | Überschuss-Verlust pro Haken (`Dash.ExcessLoss`) | 10 % (Auslauf auf gemerkten Schwung × 0,9) | P (T-007) |
| Kehre | Überschuss-Verlust (`Turn.ExcessLoss`) | 61 % (Überschuss × 0,39, wie eine normale 180°-Kurve) | P (Annahme F24, T-006) |
| Segelabstieg (`Descent`) | Mindest-Bodenabstand für Segelabstieg / Auffangen | 8 Studs | P |
| Segelabstieg (`Descent`) | Max. Länge der Boden-Abfrage nach unten | 1000 Studs | P |
| Zustände (`States`) | Start-Zustand beim Spawn | `Ground` | entschieden (F14) |
| Zustände (`States`) | Auffangen beim freien Fall aktiv | ja | P (siehe F16) |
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
| FOV bei Schub | 80 | R (leichter Anstieg), T-013 |
| FOV-Übergang | 0,15 s | P |

`src/shared/Data/ArenaConfig.luau` (Platzhalter bis zur echten Map)
| Wert | Start | Quelle |
|---|---|---|
| Mittelpunkt | (0, 150, 0) | P |
| Horizontaler Radius | 400 Studs | P |
| Absturzgrenze (`MinHeight`) / Max-Höhe | −50 / 300 Studs | P (MinHeight ist seit dem Bodengang keine weiche Grenze mehr; −50, damit Laufen auf einer Baseplate bei Y ≈ 0 nicht zurücksetzt; Änderung in T-012) |
| Breite der Randzone | 40 Studs | P |
| Rückdruck-Beschleunigung (voll am Rand, linear ansteigend, nur seitlich und oben) | 360 Studs/s² (vorher 320; fängt √(360 · 40) = 120 Studs/s ab, also auch Schub auf Schwung bis 115) | P (T-011) |
| Rückkehrtempo nach innen (`ReturnSpeed`) | 8 Studs/s (im Playtest gegen 15 vergleichen) | P (T-011, Orchestrator) |
| Harte Grenze (Server) jenseits der weichen | 60 Studs | P |

`src/shared/Data/InputConfig.luau`: Tastenbelegung wie in der Tabelle oben, Stick-Totzone 0,15,
Touch-Joystick-Radius 60 px (P), Doppeltipp-Zeitfenster `DoubleTapWindow` 0,3 s (P; maximaler Abstand
zwischen dem Drücken des ersten und des zweiten Tipps).

### Kampf
Nahkampf-Tritte mit Knockback, Spezialfähigkeit pro Charakter mit Cooldown. Lock-on-basiert (Ziel aufschalten,
Anflug, Ausweichen/Konter) – Leitplanken fürs Movement siehe „Schwung-Modell & Balance“ und K1–K3.

#### Kampf – Ideen für später: Lock-on in Gruppenkämpfen (1v2, 1v3, 1v4)
**Status: nur Ideensammlung, offen, keine Werte, keine Tasks.** Problem: Lock-on-Kampf ist meist auf 1v1 ausgelegt,
wir spielen 4v4. Wird beim Kampf-Feature entschieden.
- [ ] **Zielwechsel:** schnell per Maus-/Stick-Wisch in Richtung des neuen Ziels oder per Taste durchschalten
      (nächstes bzw. bedrohlichstes Ziel); automatisch umschalten, wenn das Ziel ausgeschaltet ist oder lange ausser Sicht.
- [ ] **Soft-Lock vs. Hard-Lock:** fest auf ein Ziel aufgeschaltet, aber Angriffe und Ausweichen dürfen nahe Gegner
      automatisch mit erfassen.
- [ ] **Bedrohungsanzeige:** Randpfeile/Markierungen für Gegner, die auf dich aufgeschaltet sind oder gerade angreifen;
      die Kamera rahmt ggf. eine zweite Bedrohung mit ein.
- [ ] **Konter-Umschalten:** Wer einen Angreifer kontert oder ihm ausweicht, schaltet optional auf ihn um.
- [ ] **Schutz gegen Stunlock in Unterzahl:** Combo-/Trefferstopp-Skalierung über **alle** Angreifer hinweg (nicht pro
      Angreifer), Obergrenze für Treffer-Starre in Folge, Befreiungsmanöver mit Abklingzeit.
- [ ] **Abnehmender Nutzen bei Fokus:** Greifen mehrere dasselbe Ziel an, sinken Schaden/Knockback pro zusätzlichem
      Angreifer, damit 4-auf-1 nicht trivial ist, Überzahl aber ein Vorteil bleibt.
- [ ] **Flächenangriffe/Fähigkeiten** als Werkzeug gegen Gruppen.
- [ ] **Verbindung zum Movement:** Schwung hilft beim Lösen aus der Überzahl (Rückzug), Treffer kosten Schwung (K3).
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

## Movement-Animation & VFX
**Status: Plan (2026-12-15), freigegeben von Patrick am 2026-12-17; am 2026-12-17 an den gemergten Code angepasst**
(siehe „Zusammenspiel mit vorhandenem Code“). **Geändert am 2026-12-19 (Entscheidung Patrick, nach dem ersten Playtest
der Bodenposen):** Körper-Posen sind ab jetzt **flüssig und athletisch** statt getaktet (siehe „Stilregeln“, Task T-126).
Effekte bleiben vorerst getaktet; ob sie ebenfalls flüssiger werden, ist offen (AV-11).
Baut auf den Bewegungszuständen und Manövern aus „Flug“ auf (Bodengang,
Flug, Segelabstieg mit Sturzflug/Anbremsen; Schub, Haken, Vollbremsung, Kehre, Abheben, Ausklinken, Landung,
Ausgleiten). Tasks T-107–T-124 (T-124 „Physik-Körper unabhängig von Posen“, nachgetragen 2026-12-17, kommt vor
T-110/T-111) und T-126 „Flüssige, athletische Posen“ (nachgetragen 2026-12-19, kommt nach T-109 und vor T-110–T-114),
Asset-Briefs A-101–A-105. Alle Zahlen sind **Tuning-Startwerte des Planners** und
leben in `src/shared/Data/AnimationConfig.luau`, `VfxConfig.luau` und `Poses.luau`; Kanal-Werte in
`FlightConfig.Effects.Net`.

### Ziele
1. **Lesbarkeit zuerst:** Jeder Spieler sieht auf einen Blick, in welchem Zustand und Manöver ein anderer Spieler ist
   (schwebt, stürzt, schiebt an, weicht aus, bremst) – auch auf 50+ Studs und bei 8 Spielern gleichzeitig.
2. **Eigener, kräftiger Look:** Der Körper bewegt sich flüssig, geschmeidig und athletisch (Gewicht, Schwung,
   Nachschwingen), mit klaren, kräftigen Posen als Ziel. Die Effekte sind flächig und zweitönig, wie gezeichnet
   (Takt der Effekte: siehe AV-11).
3. **Ohne Upload lauffähig:** Alles läuft zuerst mit Code und Roblox-Bordmitteln. Finale Texturen kommen später über
   Asset-Briefs und einen Upload durch einen Menschen und ersetzen nur Platzhalter, ohne Logik-Änderung.
4. **Gameplay bleibt unberührt:** Animation und Effekte verändern nie Physik, Tempo, Trefferzonen oder Eingabe-Timing.

### Stilregeln (in eigenen Worten)
**Posen (entschieden: Patrick, 2026-12-19 – ersetzt die frühere Regel „Getaktet statt flüssig“)**
- **Flüssig statt getaktet:** Gelenk-Posen werden **jedes Frame** neu berechnet und geschrieben. Eine Zustandslogik
  gibt nur **Zielposen** und Gewichte vor; der Körper nähert sich ihnen weich an (Feder bzw. exponentielle Annäherung
  mit Zeitkonstanten aus `AnimationConfig.Smoothing`). Nichts friert zwischen zwei Takten ein, nichts springt. Ziel:
  Bei 60 FPS ändert sich kein Gelenk im normalen Bewegen um mehr als `MaxJointStepDeg` (Start 12°) pro Frame, bei
  Zustandswechseln um höchstens `TransitionStepDeg` (Start 20°); einzige Ausnahme ist der Teleport.
- **Kontinuierlich statt stufig:** Wo früher Stufen oder Wechsel standen, wird gemischt: Lauf-Zyklus als stetige Phase
  mit Interpolation zwischen Schlüsselposen, Stand als Atem-Bewegung, Sprung als Mischung nach Vertikaltempo, Flug-
  Neigung stufenlos nach Tempo, Landung als Einfedern.
- **Athletisch:** Der Körper hat Gewicht. Er neigt sich beim Beschleunigen nach vorn und beim Abbremsen zurück, die
  Hüfte wippt mit jedem Schritt, die Arme schwingen gegen die Beine, der Rumpf dreht leicht gegen die Hüfte, der Kopf
  bleibt ruhig und gerade (Kopf-Stabilisierung). Arme und Kopf folgen dem Rumpf mit kleiner Verzögerung und schwingen
  kurz nach (Überlappung), statt starr mitzugehen. Im Stand atmet die Figur und verlagert langsam das Gewicht. Alle
  Stärken sind Daten in `AnimationConfig.Athletic`.
- **Übertreibung bleibt:** Klare Silhouetten, starke Neigungen, gestreckte Linien. Die Schlüsselposen sind kräftig;
  die Weichheit kommt aus dem Übergang, nicht aus schwächeren Posen.
- **Smear-Übergang (früher „Smear-Takt“):** Bei sehr schnellen Manövern (Schub-Start, Haken, Kehre) wird der Körper
  für `SmearSeconds` (Start 0,06 s) gedehnt und über das Ziel hinaus gezogen (Overshoot, Versatz `SmearStretch`), dann
  federt er in die Zielpose zurück. Dazu der 2D-Streifen-Effekt (Effekte, getaktet).
- **Impact-Halt (früher „Impact-Takt“):** Bei harten Ereignissen (harte Landung, später Kick-Treffer) wird die Pose
  `ImpactHoldSeconds` (Start 0,17 s) gehalten (schnelles Einblenden, danach weiches Ausblenden), dazu ein Bild-Akzent
  (siehe VFX). Die Bewegung selbst friert **nicht** ein.
- **Keine Ausholbewegung, die verzögert:** Manöver wirken sofort (Impuls). Visuelle Vorbereitung gibt es nur, wo
  die Physik ohnehin Zeit hat (z. B. Abheb-Sprung). Sonst beginnt das Manöver direkt mit dem Smear-Übergang; die
  Einblendzeit einer Manöver-Pose ist darum kurz (`Smoothing.ManeuverBlendIn`, Start 0,04 s).
- **Zeitangaben in Sekunden:** Alle Dauern für Posen stehen in Sekunden, nicht in Takten. Takte (`PoseClock`) gelten
  nur noch für Effekte und die Abtastung in `MovementPresence`.

**Effekte (Basis-Look, gilt für Stösse, Rauch, Staub, Smears)** – Stand 2026-12-17, unverändert. Die Effekte bleiben
gezeichnet und im Takt der `PoseClock` (Pose zu Pose); ob das zu den jetzt flüssigen Körpern passt, ist offen (AV-11).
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
  als Speedlines und Bild-Akzente. Alle Platzhalter wachsen, zerfallen und verschwinden **im Effekt-Takt** (`PoseClock`).

### Posen und Effekte pro Zustand
Abkürzungen: T = Takt der Effekte (1/`PoseRate` s, bei 12 → 0,083 s) – gilt **nur** für Effekte. Posen-Dauern stehen
in Sekunden; Posen-Wechsel sind immer weiche Übergänge (Stand 2026-12-19). „Alle“ = auch für andere Spieler sichtbar.

| Zustand / Unterzustand | Posen (Kurzbeschreibung) | Effekte | Task |
|---|---|---|---|
| **Bodengang – Stehen** | Standpose mit Atmen (Sinus zwischen Aus- und Einatem-Pose, Periode `Athletic.BreathPeriod`) und langsamer Gewichtsverlagerung; pro Charakter versetzte Phase | – | T-109, T-126 |
| **Bodengang – Laufen** | stetige Phase 0..1 pro Doppelschritt (`StrideLength`), Pose = Interpolation zwischen Schlüsselposen (Kontakt, Tiefpunkt, Durchgang, Hochpunkt; Gegenseite gespiegelt); Hüft-Wippen, Arm-Gegenschwung, Vorneigung nach Tempo und Beschleunigung | – | T-109, T-126 |
| **Bodengang – Sprung** | Mischung Steigen / Scheitel / Fallen nach Vertikaltempo (stufenlos) | – | T-109, T-126 |
| **Bodengang – Ausgleiten/Rutschen** (waagrecht > `SlideSpeedFactor` × Lauftempo) | Rutsch-Pose: Körper zurückgelehnt, ein Bein vorn, Arme zum Ausbalancieren; weich ein- und ausgeblendet | Staubspur am Boden (Fetzen alle 2 T) | T-112, T-119 |
| **Flug – Schweben** | aufrecht, Beine leicht angewinkelt, Hände seitlich; langsames Wiegen als Sinus (Periode `Flight.HoverPeriod`) | kleine Lagedüsen-Stösse abwechselnd linke Hand / rechter Fuss / rechte Hand / linker Fuss alle `HoverPulseInterval` | T-110, T-116 |
| **Flug – Gleitflug** | Vorneigung stufenlos nach Tempo (Stützpunkte `LeanCurve`), Seitenneigung stufenlos nach Kurvenrate (`MaxBankAngle`), Rückwärtsflug = Rücklage | Fussstösse in Flugrichtung nach hinten, `CruisePulseInterval` | T-110, T-116 |
| **Flug – Steigen / Sinken** | Steigen: gestreckt, Beine nach unten; Sinken: Beine angezogen, Arme hoch; gemischt nach Verhältnis vertikal/waagrecht | Steigen: Fussstösse nach unten `ClimbPulseInterval` | T-110, T-116 |
| **Flug – Ausgleiten** (keine Eingabe, Tempo > 0) | Gleitflug-Pose, Neigung geht mit dem Tempo stetig zurück bis Schweben | keine Antriebsstösse (Antrieb „aus“) | T-110 |
| **Flug – Schwung** (Überschuss ≥ `MomentumPoseExcess`) | gestreckte Pfeil-Pose waagrecht in Flugrichtung, ein Arm vorn | Tempo-Streifen (alle), Speedlines (eigener Bildschirm) | T-111, T-117, T-118 |
| **Segelabstieg – Segeln** | Arme weit ausgebreitet, Körper leicht vorgeneigt, langsames Wiegen als Sinus; A/D: Seitenneigung | – (Antrieb aus) | T-111 |
| **Segelabstieg – Sturzflug** | Kopf voran entlang der Sturzbahn, Arme angelegt, Beine gestreckt | Tempo-Streifen ab Überschuss, Speedlines (eigener) | T-111, T-117, T-118 |
| **Segelabstieg – Anbremsen** | aufgerichtet, Arme und Beine gespreizt | – | T-111 |

### Posen und Effekte pro Manöver und Übergang
Posen-Dauern in Sekunden (Stand 2026-12-19; die Werte entsprechen ungefähr den früheren Takten bei 12/s). Jede
Manöver-Pose wird mit `Smoothing.ManeuverBlendIn` ein- und mit `Smoothing.ManeuverBlendOut` ausgeblendet.
| Manöver / Übergang | Posen-Ablauf | Effekte | Task |
|---|---|---|---|
| **Abheben** (Doppeltipp) | kurze Hocke 0,08 s (fällt in den Abheb-Sprung, keine Verzögerung) → Stoss-Pose (Beine gestreckt nach unten) bis Sprung-Ende → Schweben | grosser Antriebsstoss nach unten aus beiden Füssen; am Boden Staubring | T-110, T-116, T-119 |
| **Einklappen** (Flug → Segelabstieg) | Übergangspose (Arme öffnen) 0,17 s → Segeln | – | T-111 |
| **Flug → Bodengang** (knapp über Boden) | Fallen-Pose bis Landung | – | T-110 |
| **Auffangen** | „Fang“-Pose (Arme schnell aus, mit Nachschwingen) 0,08 s → Segeln | kleine Wolke an den Händen | T-111 |
| **Ausklinken** | Smear-Übergang nach oben → Flug-Pose passend zum Tempo | Antriebsstoss nach unten aus beiden Füssen | T-111, T-116 |
| **Landung weich** (Aufprall < `HardLandSpeed`) | Einfedern: Lande-Feder (Knie, Hüfte, Rumpf, leichte Absenkung) nach Aufprall-Tempo, federt in Stehen/Laufen/Rutschen zurück | Staub klein/mittel nach Aufprall-Tempo | T-109, T-126, T-112, T-119 |
| **Landung hart** (Aufprall ≥ `HardLandSpeed`, z. B. aus Sturzflug) | Impact-Halt: tiefe Lande-Pose `ImpactHoldSeconds` gehalten → weich ins Rutschen | grosser Staubring + Impact-Burst (alle), Bild-Akzent (nur eigener) | T-112, T-119, T-121 |
| **Schub** | Smear-Übergang in Schubrichtung (`SmearSeconds`) → Stoss-Pose (Körper gestreckt, Beine zurück) für die Schubdauer → Gleitflug | Stoss-Kette aus den Füssen: 3 Pulse (`BoostPulseTimes`), erster am grössten; Tempo-Streifen; Speedlines (eigener); FOV (T-013) | T-113, T-117, T-118 |
| **Schub am Boden / im Segelabstieg** | wie oben, aber Körper bleibt aufrechter (Boden: Sprint-Lehne) | Stoss-Kette waagrecht; am Boden zusätzlich Staub | T-113, T-117, T-119 |
| **Haken** | Smear-Übergang in Haken-Richtung (Gliedmassen gedehnt) → Abfang-Pose 0,17 s → zurück | Nachbild-Streifen entlang des Wegs (2 T), kurzer Gegenstoss aus Hand/Fuss der Gegenseite | T-113, T-117 |
| **Vollbremsung** | Brems-Pose: aufgerichtet, Beine und Hände nach vorn, solange gebremst wird → Stillstand: Halt-Pose 0,08 s | Gegenstösse nach vorn aus Händen und Füssen, Wolken nach vorn | T-114, T-120 |
| **Kehre** | Dreh-Smear 0,17 s (Körper verwunden, Arme ziehen nach) → Pose der neuen Richtung | halbkreisförmiger Bogen-Streifen (2 T) | T-114, T-120 |

**Übergangsregel (Stand 2026-12-19):** Ein neues Manöver oder ein Zustandswechsel löst die laufende Pose **sofort ab**,
aber nicht als harter Schnitt: Die neue Zielpose gilt ab demselben Frame, der Körper erreicht sie über die kurze
Einblendzeit. Ein laufender Smear-Übergang oder Impact-Halt wird nur von einem neuen Smear/Impact abgelöst. Einziger
harter Sprung: Teleport/Korrektur (T-012, `PosePlayer.Reset()`). Effekte laufen nach einem Abbruch zu Ende, starten
aber keine neuen Pulse.

### Technik
- **Prozedurale Posen:** Der Standard-`Animate`-Skript des Charakters wird abgeschaltet. Posen sind Daten
  (`Poses.luau`: Gelenkname → Drehung in Grad, optional Versatz in Studs) und werden über `Transform` am Gelenk (Motor6D oder AnimationConstraint)
  gesetzt. Seit T-126: **jedes Frame** neu berechnen und schreiben (Zielpose + Ebenen → Feder/Annäherung → `Transform`);
  bis T-126 wurde nur im Takt neu berechnet. Rumpf-Neigung über das
  Wurzelgelenk. **Achtung:** `Transform` an `Root`/`Waist`/`Neck` verschiebt bei R15 Torso und Kopf, die standardmässig
  Masse haben und mit der Welt kollidieren – Kollisionsform und Schwerpunkt ändern sich also mit. Damit die Neigung
  rein optisch bleibt, macht **T-124** die sichtbaren Körperteile `Massless` und legt sie in eine eigene
  Kollisionsgruppe ohne Welt-Kollision; die Welt-Kollision trägt dann nur der HumanoidRootPart. Bis dahin begrenzt
  T-107 die Rumpf-Gelenke (`AnimationConfig.TorsoJointMaxAngle`, Übergangslösung). Kein Animation-Asset, kein Upload.
- **Rig:** R15 (mehr Gelenke für klare Posen, siehe AV-1). Pose-Tabellen müssen mit unterschiedlichen Avatar-
  Proportionen funktionieren (nur Drehungen + kleine relative Versätze).
- **Takt-Uhr:** `src/client/Animation/PoseClock.luau` bleibt die gemeinsame Uhr für **Effekte** (VFX springen im Takt,
  AV-11) und für die Abtastung in `MovementPresence`. Der Name `PoseRate` bleibt aus Kompatibilität, bedeutet aber ab
  T-126 „Effekt- und Abtast-Takt“. Posen nutzen den Frame-Rückruf der Uhr (`OnFrame`, mit Priorität: Zustandslogik vor
  PosePlayer).
- **Flüssiges Posen-Modell (T-126):** Pro Gelenk eine Zielpose (Mischung aus Schlüsselposen + Ebenen), der gezeigte
  Wert folgt ihr jedes Frame über eine **kritisch gedämpfte Feder** (bzw. exponentielle Annäherung) mit Zeitkonstanten
  pro Ebene und Körpergruppe (`AnimationConfig.Smoothing`); Arme und Kopf dürfen leicht unterdämpft sein (Nachschwingen).
  Bildrate-unabhängig: Bei 30, 60 und 144 FPS sieht dieselbe Bewegung gleich aus. One-Shots haben Ein-/Ausblendzeiten
  in Sekunden. `Reset()` springt bewusst ohne Blende (Teleport).
- **Athletik-Schicht (T-126):** prozedurale Ebene über den Schlüsselposen: Vorneigung nach Tempo und Beschleunigung,
  Hüft-Wippen pro Schritt, Arm-Gegenschwung und Rumpf-Gegendrehung, Kopf-Stabilisierung, Atmen und Gewichtsverlagerung
  im Stand. Begrenzt durch `TorsoJointMaxAngle` (bis T-124) und `TorsoJointMaxOffset` (nur kleine Absenkung des
  Wurzelgelenks, siehe T-126).
- **Ordner (Vorschlag, Patrick-Bereich):** `src/client/Animation/` (Posen), `src/client/Vfx/` (Effekte). Der
  Signal-Kanal liegt in bereits eigenen Ordnern: `src/client/Movement/MovementSignals.luau`,
  `src/server/Movement/MovementFxService.luau` (aus T-013, erweitert in T-108). `CLAUDE.md` wird dafür **nicht**
  geändert – bitte in die Ownership-Tabelle übernehmen (AV-8).

### Replikation (wie andere Spieler die Animation sehen)
**Problem:** `Transform` am Gelenk (Motor6D oder AnimationConstraint), Gelenk-Änderungen und Attribute, die ein Client setzt, werden **nicht** zu anderen
Spielern repliziert. Auch das lokale Attribut `MovementState` sieht nur der eigene Client. Repliziert wird nur die
Physik des eigenen Charakters (Position, Drehung, Geschwindigkeit), weil der Spieler Network Owner ist.

**Geprüfte Wege**
| Weg | Vorteil | Nachteil |
|---|---|---|
| A: Client setzt Attribut | einfach | wird nicht repliziert – scheidet aus |
| B: Meldung über Remote → Server-Attribut | eindeutig, auch Manöver; seit T-013 vorhanden (`MovementFxState` → Fx-Attribute) | jede Pose-Änderung über das Netz wäre zu viel: Verzögerung 2 × Ping, mehr Last |
| C: Jeder Client leitet alles aus der Physik ab | kein Netzverkehr, keine zusätzliche Verzögerung | Zustand und Manöver nicht sicher erkennbar (Segeln vs. langsames Sinken, Schub vs. Sturz-Tempo, Haken vs. Treffer) |

**Entscheidung (mit der Plan-Freigabe, Patrick 2026-12-17): Hybrid aus B und C.**
1. **Fortlaufende Werte aus der Physik (C):** Jeder Client berechnet für jeden Charakter selbst Tempo, Waagrecht-/
   Vertikaltempo, Kurvenrate und Bodenkontakt (kurzer Raycast) aus der replizierten Bewegung. Daraus
   kommen Neigung, Lauf-Zyklus, Tempo-Stufen und Effekt-Stärke. Kostet kein Netz und ist so aktuell wie die Bewegung.
   Seit T-126 werden Tempo und Bodenkontakt im Nahbereich (`Lod.NearDistance`) jedes Frame abgetastet, weiter weg im
   Takt; die flüssigen Posen fremder Spieler laufen damit genauso weich wie die eigenen, ohne zusätzliches Netz.
2. **Zustand und Manöver als Signale (B) – über den vorhandenen Kanal aus T-013:** Der eigene Client meldet nur
   **Wechsel** über das bestehende Remote `MovementFxState` (Zustandswechsel inkl. Unterzustand Sturzflug/Anbremsen,
   Schub an/aus, Haken mit Richtung, Bremse an/aus, Kehre, Abheben, Einklappen, Ausklinken, Auffangen, Landung mit
   Aufprall-Tempo). Das sind wenige pro Sekunde. `MovementFxService` prüft (Art aus Liste, Werte endlich und
   begrenzt, Charakter lebt, Token-Bucket `FlightConfig.Effects.Net`) und setzt **alles als Attribut am Charakter**:
   - **Zustände und Schalter** als Wert (`FxState`, `FxBoosting`, `FxBraking`), damit auch später beitretende oder
     neu gestreamte Spieler den richtigen Stand sehen;
   - **Ereignisse** als Server-Zeitstempel (`FxDashAt` + `FxDashDir`, `FxLandAt` + `FxLandSpeed`, `FxTakeoffAt` …);
     Clients reagieren auf die Änderung.
   Es gibt **kein** zweites Remote und keine Weiterleitung Server → Client per Remote (früherer Plan `MovementSignal`
   / `MovementSignalRelay` verworfen am 2026-12-17, um nicht zwei Wege für dasselbe zu haben).
3. **Eigener Spieler wartet nie:** Der eigene Client spielt alles sofort aus seinen lokalen Daten (`MovementState`,
   Manöver-Module); das Signal ist nur für die anderen.
4. **Sicherheit:** Die Signale sind reine Optik. Der Server nutzt sie **nicht** für Schaden, Prüfung oder Punkte
   (T-012 bleibt zustandsunabhängig). Das Rate-Limit verhindert, dass ein manipulierter Client andere mit
   Effekten überflutet.

Warum nicht nur C: Ein Haken und ein Schub sehen in der Physik ähnlich aus (beides plötzliches Tempo), und Segeln
ist von langsamem Sinken im Flug nicht zu unterscheiden. Warum nicht nur B: Neigung und Lauf-Zyklus würden mit
Netzverzögerung und hohem Verkehr laufen, obwohl die Physik sie ohnehin liefert.

### Zusammenspiel mit vorhandenem Code (Stand 2026-12-17)
**T-013 (gemerged) bleibt die Grundlage.** FOV beim Schub und der Kanal bleiben; nur die Platzhalter-Optik wird ersetzt.
| Datei / Teil aus T-013 | Task | Was passiert |
|---|---|---|
| Remote `MovementFxState` (`src/shared/Remotes.luau`) | T-108 | erweitert (mehr Arten, optionale Nutzdaten) |
| `src/server/Movement/MovementFxService.luau` | T-108 | erweitert (Arten, Attribute, Teleport, Tod) |
| `src/client/Movement/FlightEffects.luau` – Kanal-Teil (`Observe`, `IsActive`, Melden, Attribute lesen) | T-108 | zieht um nach `src/client/Movement/MovementSignals.luau` (neu) und wird erweitert |
| `src/client/Movement/FlightEffects.luau` – Platzhalter `FlightBoostFx`/`FlightDashFx` | T-117 | ersetzt durch `src/client/Vfx/Effects/BoostDash.luau`, Datei gelöscht |
| `FlightConfig.Effects.Assets/Boost/Dash/MaxVisibleDashSeconds` | T-117 | entfernt (neue Werte in `VfxConfig`) |
| `FlightConfig.Effects.Net`, Attribute `FxBoosting`/`FxDashAt` | T-108 | bleiben, erweitert |
| FOV (`FlightCamera.luau`, `CameraConfig`) | – | bleibt unverändert; Bildschirm-Speedlines (T-118) kommen dazu |

**Server-Teleport und Korrektur (T-012, PR #65 offen).** `ServerTeleport` setzt den Zustand auf `Ground` und das Tempo
auf 0. Das ist **keine Landung**: kein `Land`-Ereignis, keine Lande-/Impact-Pose, kein Staub, kein Abheb-Stoss. Der
Server setzt dazu `FxTeleportAt`; der eigene Client erkennt es an `MovementCorrection`. Alle Posen werden hart
zurückgesetzt (`PosePlayer.Reset()`), alle Effekte des Charakters sofort geleert – insbesondere entstehen keine
Streifen/Trails quer über die Karte. Fremde Clients leiten Tempo aus `AssemblyLinearVelocity` ab, nicht aus der
Positions-Differenz.

**Tempo-Multiplikator (T-014, PR #66 offen; Quelle u. a. T-020, PR #67 offen).** Regel für die Optik:
- Schwellen, die „schnell für diesen Spieler“ bedeuten, werden mit dem Multiplikator skaliert: Tempo-Stufen der
  Flug-Neigung, Schwung-Pose (`MomentumPoseExcess`), Rutschen (`SlideSpeedFactor × Walk.Speed`), Tempo-Streifen
  (`StreakMinSpeed`), Speedlines (`SpeedlineMinSpeed` und Intensität), Grösse der Fussstösse. Der Überschuss
  (`excessSpeed`) ist immer relativ zum skalierten Grundtempo.
- Absolut bleiben Aufprall-Schwellen (`HardLandSpeed`, `DustTiers`), Stillstand (`Brake.StopSpeed`) und alles, was nicht
  vom Tempo abhängt (Takt, Effekt-Grössen von Schub/Haken/Kehre).
- Es gibt **keinen** eigenen „verlangsamt“-Effekt; das Tragen zeigt Fabians Trage-Anzeige (T-029).
- Fremde Clients lesen den Multiplikator aus dem Player-Attribut `FlightSpeedMultiplier` (vom Server gesetzt).

**Touch, Controller, Querformat (T-008–T-010, gemerged).** Bildschirm-Effekte (Speedlines, Impact-Bildakzent) liegen
unter Touch-Steuerung und HUD (`VfxConfig.ScreenDisplayOrder` 1) und fangen keine Eingabe ab. Touch-Geräte werden mit
derselben Erkennung wie die Touch-Steuerung erkannt (Qualitätsstufe `Low`, AV-5). Manöver per Controller und
Touch-Button erzeugen dieselben Signale wie die Tastatur.

**Arena-Grenzen (T-011, gemerged).** Der Rückdruck in der Randzone ändert nur die Physik; Posen leiten sich daraus ab
und dürfen dabei nicht flackern (T-110).

### Performance- und Lesbarkeitsregeln
- **Budget (Config):** höchstens `VfxConfig.Budget[Stufe].MaxActiveElements` sichtbare Effekt-Elemente pro Client
  und `MaxPerCharacter` pro Charakter. Über dem Budget werden neue, unwichtige Effekte (Lagedüsen, Staub) weggelassen,
  wichtige (Haken, Schub, Impact) verdrängen die ältesten.
- **Qualitätsstufen** Hoch / Mittel / Niedrig, automatisch aus der Roblox-Grafikqualität; Touch-Geräte starten auf
  „Niedrig“ (AV-5). Alle Effekt-Instanzen kommen aus einem Pool (kein `Instance.new` pro Puls).
- **Distanz-LOD Posen (Stand 2026-12-19, T-126):** Posen anderer Spieler jedes Frame bis `Lod.NearDistance`
  (= bisher `FullRateDistance`, 120 Studs), mit `Lod.MidRate` (30/s) bis `Lod.MidDistance` (= bisher
  `HalfRateDistance`, 250 Studs), darüber und ausserhalb des Kamerabilds mit `Lod.FarRate` (10/s) und ohne
  Athletik-Schicht. Auch mit niedrigerer Rate bleibt die Feder aktiv (kein Einfrieren, nur gröbere Schritte, die auf
  Distanz nicht auffallen). Budget: `PoseBudgetMs` pro Frame für alle Posen zusammen.
- **Distanz-LOD Effekte:** Effekte anderer nur bis `EffectsMaxDistance`, ab `ReducedDistance` mit weniger Fetzen.
  Spieler ausserhalb des Kamerabilds: keine neuen Effekte.
- **Lesbarkeit im Kampf:**
  - Effekte dürfen Gegner nicht verdecken: maximale Grösse `MaxEffectSize` Studs, keine Effekte zwischen Kamera und
    eigenem Charakter (eigene Antriebsstösse zeigen nach hinten/unten und sind halbtransparent, wenn die Kamera
    näher als `OwnEffectFadeDistance` ist).
  - Speedlines lassen eine freie Mittelzone (`InnerClearRadius`), in der später Fadenkreuz und Lock-on liegen.
  - Bild-Akzente (Impact) höchstens alle `ImpactMinInterval` s, kein vollflächiger Weissblitz als Standard (AV-4).
  - Antrieb und Smears tragen die **Teamfarbe**, Rauch/Staub sind neutral, Impact ist schwarz/weiss. Freund/Feind
    soll am Effekt erkennbar sein, aber nicht nur an der Farbe: Teams unterscheiden sich zusätzlich über Helligkeit.
    Die Effekte arbeiten nur mit „Team-Hauptton / Team-Hell / Team-Dunkel“ aus dem Team des Spielers; welches Team
    welche Farbe hat, legt der Code **nicht** fest (offen, siehe F8/M5).
  - Bildschirm-Effekte liegen unter Touch-Steuerung und HUD und fangen keine Eingabe ab (siehe „Zusammenspiel mit
    vorhandenem Code“).
- **Prüfwerte (T-122):** 8 Spieler mit allen Effekten: Skriptzeit von Animation + VFX zusammen ≤ `PerfBudgetMs`
  (Start 1,5 ms pro Frame auf dem Studio-Client), Mobile-Emulator ohne Einbruch unter 30 FPS durch Effekte.

### Startwerte (alle Tuning, Planner)
`src/shared/Data/AnimationConfig.luau`
| Wert | Start | Bemerkung |
|---|---|---|
| `PoseRate` | 12 /s | seit T-126 nur noch Effekt- und Abtast-Takt (`PoseClock`), nicht mehr für Posen |
| ~~`InbetweenCount` / `BigChangeAngle` / `InbetweenFactor`~~ | – | entfallen mit T-126 (Übergänge sind immer weich) |
| `Smoothing.Groups` (Feder: Frequenz / Dämpfung) | Beine 7 Hz / 1,0; Rumpf 5 Hz / 1,0; Arme 4,5 Hz / 0,7; Kopf 3,5 Hz / 0,8 | Dämpfung < 1 = leichtes Nachschwingen (T-126) |
| `Smoothing.StateBlend` / `AirBlend` | 0,15 s / 0,06 s | Mischzeit bei Zustandswechsel bzw. Boden ↔ Luft |
| `Smoothing.OneShotBlendIn` / `OneShotBlendOut` | 0,06 s / 0,15 s | Standard für One-Shots |
| `Smoothing.ManeuverBlendIn` / `ManeuverBlendOut` | 0,04 s / 0,12 s | Manöver-Posen (T-113/T-114) |
| `Debug.MaxJointStepDeg` / `Debug.TransitionStepDeg` | 12° / 20° pro Frame bei 60 FPS | Prüfwerte (Debug-Overlay), kein Begrenzer |
| `Ground.AirDelay` | 0,05 s | erst so lange ohne Bodenkontakt gilt „in der Luft“ (Entprellung an Kanten/Rampen) |
| `SmearSeconds` / `SmearStretch` / `SmearOvershoot` | 0,06 s / 0,6 Studs Versatz in Bewegungsrichtung / 15 % über das Ziel | ersetzt `SmearHoldTicks` |
| `ImpactHoldSeconds` | 0,17 s | ersetzt `ImpactHoldTicks` |
| `TorsoJointMaxOffset` | `Root` 0 bis T-124, danach ca. 0,4 Studs (nur senkrecht, nach unten), `Waist`/`Neck` 0 | AV-12 (Patrick, 2026-12-19): bis T-124 federt nur Knie/Hüfte/Rumpf |
| `StrideLength` | 8 Studs pro Doppelschritt (bei 16 Studs/s = 2 Doppelschritte/s) | Phase 0..1 |
| `Ground.MaxStrideRate` | 2,5 Doppelschritte/s | ersetzt `Ground.MaxCycleRate` (10 Posen/s) |
| `Ground.RunFullSpeed` | 8 Studs/s | darunter wird zwischen Stand und Lauf gemischt |
| `Ground.JumpBlendSpeed` | 25 Studs/s | Vertikaltempo, ab dem Steigen bzw. Fallen voll gilt (0 = Scheitel) |
| `Ground.Land` (Frequenz / Dämpfung / `FullSpeed` / `RootDrop` / `MinValue`) | 4 Hz / 0,5 / 60 Studs/s / 0,35 Studs / −0,2 | Lande-Feder (Einfedern); `RootDrop` wirkt erst ab T-124 (AV-12); `MinValue` = Untergrenze (Zurückfedern) |
| `Athletic.BreathPeriod` / `BreathWaistDeg` / `BreathShoulderDeg` | 3,5 s / 2° / 2° | Atmen im Stand |
| `Athletic.WeightShiftPeriod` / `WeightShiftRootRollDeg` | 7 s / 2° | Gewichtsverlagerung im Stand |
| `Athletic.RunLeanDeg` | 8° bei `Walk.Speed` | Vorneigung nach Tempo |
| `Athletic.AccelLeanDegPerStudsPerS2` / `AccelLeanMaxDeg` / `AccelSmoothTime` | 0,15 / 12° / 0,12 s | Vorneigung nach Beschleunigung (negativ = Rücklage) |
| `Athletic.HipBobStuds` / `HipRollDeg` / `TorsoTwistDeg` | 0,15 Studs / 4° / 8° | Hüft-Wippen, Hüft-Kippen, Rumpf-Gegendrehung |
| `Athletic.HipBobKneeDeg` / `HipBobHipShare` / `HipBobPhase` | 9° / 0,5 / π/2 | Ersatz-Wippen über Knie und Hüfte bis T-124 (Hüft-Anteil = Share × Knie-Winkel; Phase = tiefster Punkt an den Tiefpunkt-Schlüsseln) |
| `Athletic.LeanSoftMaxDeg` / `WaistLeanShare` | 30° / 0,7 | weiche Obergrenze der Gesamt-Vorneigung (tanh) / Anteil davon auf Waist, Rest Root |
| `Athletic.WeightShiftPhaseOffset` | 0,37 | Phasenversatz der Gewichtsverlagerung gegen den Atem |
| `Athletic.ArmSwingScaleMin` | 0,5 (bei `RunFullSpeed`) → 1,0 (bei `Walk.Speed`) | Arm-Gegenschwung nach Tempo |
| `Athletic.HeadStabilize` | 0,7 | Anteil der Rumpf-Neigung/-Rolle, den der Hals ausgleicht |
| `Lod.NearDistance` / `MidDistance` / `MidRate` / `FarRate` | 120 / 250 Studs / 30 /s / 10 /s | Posen-LOD (ersetzt `FullRateDistance` / `HalfRateDistance`) |
| `Lod.OffscreenMargin` | 0,15 (Anteil der Bildschirmgröße) | so weit außerhalb des Bilds gilt ein Charakter noch als sichtbar (sonst Stufe Far) |
| `FramePriority` | `Presence` 0 / `States` 50 / `Debug` 75 / `PosePlayer` 100 | Reihenfolge der Frame-Hörer (`PoseClock.OnFrame`) |
| `PoseBudgetMs` | 0,6 ms pro Frame (alle Charaktere) | Teil von `PerfBudgetMs` |
| `Flight.HoverPeriod` (statt `HoverSwapTime`) | 2,0 s | Wiegen im Schweben/Segeln (T-110/T-111) |
| `LeanCurve` (statt `LeanSteps`) | 0° / 35° / 70° bei ≤ 5 / 30 / ≥ 50 Studs/s, linear dazwischen (× Tempo-Multiplikator) | Vorneigung im Flug (T-110) |
| `MaxBankAngle` | 35°, stufenlos bis `Flight.BankFullTurnRate` 2,0 rad/s | Seitenneigung in Kurven |
| `MomentumPoseExcess` | 10 Studs/s Überschuss (× Tempo-Multiplikator) | ab hier Pfeil-Pose |
| `SlideSpeedFactor` | 1,5 × `Walk.Speed` (= 24 Studs/s; mit skaliertem `Walk.Speed`) | ab hier Rutsch-Pose |
| `HardLandSpeed` | 70 Studs/s Aufprall-Tempo (absolut) | normaler Sprung (≈ 53) bleibt weich, Sturzflug (100) ist hart |
| `FlightConfig.Effects.Net.BucketSize` / `RefillPerSecond` | 12 / 10 pro Spieler (bisher 6 / 4 aus T-013) | Server-Rate-Limit des Kanals (T-108) |
| `FlightConfig.Attributes.FxState` | `"FxState"` | Server-Attribut am Charakter (ersetzt das geplante `AnimState`) |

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
| `SpeedlineMinSpeed` | `Move.BaseSpeed` + 10 = 70 Studs/s (× Tempo-Multiplikator), oder Schub, oder Sturzflug | |
| `InnerClearRadius` | 45 % der halben Bildschirmdiagonale | freie Mittelzone |
| `StreakMinSpeed` | 70 Studs/s (× Tempo-Multiplikator) oder Schub | Tempo-Streifen (Welt) |
| `ScreenDisplayOrder` | 1 | Bildschirm-Effekte unter Touch-Steuerung (2) und HUD (3–6) |
| `AfterimageTicks` | 2 T | Haken-Nachbild |
| `ImpactMinInterval` / `ImpactScreenHoldTicks` | 0,6 s / 2 T | |
| `MaxEffectSize` | 10 Studs | |
| `OwnEffectFadeDistance` | 8 Studs (Kamera → Effekt) | |
| `PerfBudgetMs` | 1,5 ms pro Frame | Abnahme T-122 |

### Offene Entscheidungen Animation & VFX
Plan freigegeben (Patrick, 2026-12-17): Die Tasks T-107 bis T-123 setzen jeweils den **Vorschlag** um; alle Werte sind
Daten und lassen sich ohne Logik-Änderung umstellen. Endgültig entschieden ist damit keiner der Punkte; sie bleiben
offen, bis Patrick (bei AV-3/AV-9 zusammen mit Fabian) sie abhakt. AV-1 und AV-8 brauchen zusätzlich eine Handlung
eines Menschen (Studio-Einstellung bzw. `CLAUDE.md`).
- [ ] **AV-1 Rig-Typ.** *Vorschlag:* R15 erzwingen (Spieleinstellung, macht ein Mensch in Studio). R15 hat Ellbogen und
      Knie, damit sehen Posen wie „Bein vorn, Arm gestreckt“ viel klarer aus. Alternative R6: blockiger, nur 6 Teile,
      Posen wirken steifer, aber billiger. Beispiel: Die Pfeil-Pose im Sturzflug mit angelegten Unterarmen geht nur mit R15.
- [ ] **AV-2 Avatar-Aussehen.** Sollen Spieler ihre eigenen Roblox-Avatare behalten oder alle einheitliche
      Platzhalter-Körper bekommen, bis eigene Charaktere kommen? *Vorschlag:* eigene Avatare behalten, aber
      Proportionen-Skalierung auf Standard. Beispiel: Ein sehr dünner Avatar verdeckt die Antriebsstösse weniger als ein
      breiter – mit Standardgrösse sehen alle Effekte gleich aus.
- [ ] **AV-3 Feste oder relative Teamfarben.** *Vorschlag:* fest (jedes Team hat immer seine eigene Farbe), so wie
      Horte und Minimap. **Welches Team Blau und welches Orange bekommt, ist noch offen:** Der STYLE.md-Vorschlag sagt
      Team A Blau / Team B Orange, M5 sagt Team A Orange / Team B Blau (siehe F8). Alternative: relativ (das eigene Team
      sieht sich immer in derselben „eigenen“ Farbe, Gegner immer in der anderen) – leichter zu lesen, aber Horte
      hätten dann für die zwei Teams verschiedene Farben. Beispiel: Bei „fest“ haben deine Stösse immer die Farbe
      deines Teams, egal von wo du schaust; bei „relativ“ sind deine Stösse für dich immer in der „eigenen“ Farbe,
      für den Gegner aber in seiner „Gegner“-Farbe. Die VFX-Tasks arbeiten nur mit „Team-Hauptton“ und legen keine
      Zuordnung fest.
- [ ] **AV-4 Bildschirm-Blitz beim Impact.** *Vorschlag:* Standard „sanft“ (kurzes Abdunkeln + Strich-Akzent, kein
      Weissblitz), plus Schalter „Blitze aus“ (die Einstellungs-UI wäre ein Task bei Fabian). Beispiel: Wer fünfmal
      schnell hintereinander hart landet, sieht wegen `ImpactMinInterval` höchstens alle 0,6 s einen Akzent.
- [ ] **AV-5 Qualität auf Mobile.** *Vorschlag:* Touch-Geräte starten auf „Niedrig“ (halbe Effekte, 10 Speedlines).
      Beispiel: Auf einem Handy siehst du beim Schub 1 statt 3 Pulse an weiter entfernten Gegnern.
- [x] **AV-6 Pose-Takt für andere Spieler.** Für **Posen** erledigt durch die Entscheidung vom 2026-12-19 (Posen
      flüssig, kein Takt): Atmen und Wiegen laufen pro Charakter mit versetzter Phase, damit vier schwebende Gegner nicht
      im Gleichschritt wippen. Für Effekte gilt weiter ein gemeinsamer Takt, siehe AV-11.
- [x] **AV-7 Laufen getaktet?** **Entschieden (Patrick, 2026-12-19): nein.** Alle Körper-Posen sind flüssig, Bodengang
      und Flug. Grund: Im ersten Playtest wirkten die getakteten Posen wie eine stockende Bildrate statt wie ein Stil.
      Umsetzung T-126.
- [ ] **AV-8 Ownership neuer Ordner.** `src/client/Animation/` und `src/client/Vfx/` als Patrick-Bereich in `CLAUDE.md`
      eintragen (macht ein Mensch). Der Signal-Kanal liegt in den bestehenden Patrick-Ordnern `src/client/Movement/`
      und `src/server/Movement/` (der früher geplante `MovementSignalRelay` entfällt).
- [ ] **AV-9 Teamfarbe im Code.** Fabians `MatchService` setzt `Team.TeamColor` als BrickColor (gerundet). *Vorschlag:*
      Effekte lesen bis zur Bestätigung der Palette `Player.Team.TeamColor.Color`; danach eine gemeinsame Farbtabelle
      in `src/shared/Data/` (Abstimmung mit Fabian, da seine Testarena heute Rot/Blau nutzt).
- [ ] **AV-10 Kopffreiheit nach T-124.** Ab T-124 trägt nur der HumanoidRootPart (2 × 2 × 1 Studs) die Welt-Kollision;
      der Kopf ragt ~1,5 Studs darüber hinaus und kann optisch in niedrige Decken ragen. *Vorschlag:* HRP-Grösse
      unverändert lassen (sonst verschieben sich Standhöhe und Abheb-/Lande-Werte). Falls es im Playtest stört: eine
      unsichtbare, gewichtslose Kollisionsbox fest am HRP (dreht sich nicht mit der Pose). Beispiel: Unter einem
      Überhang mit 5 Studs lichter Höhe passt der Spieler durch, sein Kopf schneidet aber evtl. kurz in die Decke.
- [ ] **AV-11 Effekte weiter getaktet?** (neu 2026-12-19, nach der Entscheidung „Posen flüssig“) Die Entscheidung vom
      2026-12-19 betrifft nur Körper-Posen. Offen ist, ob die Effekte (Briefs A-101–A-105, Tasks T-115–T-121, T-123)
      gezeichnet und Pose zu Pose im Takt (12/s) bleiben oder ebenfalls flüssiger werden. *Vorschlag des Planners:*
      vorerst getaktet lassen, wie in den Tasks geplant, und nach T-116/T-117 im Playtest mit flüssigen Körpern
      vergleichen; der Wechsel ist dann nur ein Config-Wert (`PoseRate` bzw. ein eigener Effekt-Takt). Alternative:
      Effekte ab sofort flüssig (weiches Wachsen und Ausblenden), dann ändern sich Brief-Vorgaben („kein weiches
      Ausblenden“, Flipbook im Takt) und die Kriterien „VFX-Updates/s 12 ±1“. Beispiel: Ein Schub-Stoss wächst entweder
      in 3–4 sichtbaren Sprüngen (gezeichneter Look, Kontrast zum weichen Körper) oder gleitend.
- [x] **AV-12 Rumpf-Absenkung vor T-124 – entschieden (Patrick, 2026-12-19): Root-Versatz 0 bis T-124, danach ca. 0,4.**
      Bis T-124 federt der Körper nur über Knie, Hüfte und Oberkörper (`TorsoJointMaxOffset.Root` = 0; `Athletic.HipBobStuds`
      und `Ground.Land.RootDrop` bleiben als angeforderte Werte stehen, wirken aber erst nach T-124). Danach kommt das Absenken
      per Config (`TorsoJointMaxOffset.Root` ca. 0,4; Standhöhe des HumanoidRootPart dann im Playtest prüfen). Bisher galt bis
      T-124 „kein Versatz an Rumpf-Gelenken“ (T-107, K6).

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
| Matchdauer | 180 s | eine Quelle, entschieden (K-9) |
| Kristalle im Umlauf | 50 | eine Quelle; Bedeutung entschieden (K-4) |
| Tragelimit | keins | entschieden, K-5 |
| Slowdown pro Kristall | -3 % Max-Speed je Kristall (linear) | entschieden (Prinzip), Wert (V), K-5 |
| Mindestgeschwindigkeit | 50 % Max-Speed (ab 17 Kristallen erreicht) | entschieden (Prinzip), Wert (V), K-5 |
| Hervorhebung „schwerer Träger“ (UI) | ab 10 Kristallen | (V) |
| Einsammel-Radius | 4 Studs | (V) |
| Einlager-Haltedauer | 1,5 s, Abbruch bei Schaden oder Verlassen der Zone | (V) |
| Radius Einlagerzone | 12 Studs um den Hort | (V); nach erstem Playtest mit Bodengang/Schwung neu bewerten (F34) |
| Einlager-Taste | G / Steuerkreuz oben, Prompt-Hinweis „Zum Einlagern abbremsen“ | entschieden, F34 |
| Spawn-Plattform (Testarena) | 20 × 20 Studs | entschieden, F33 |
| Absturz mit Kristallen | Kristalle fallen wie beim Tod, kein Tod | entschieden, F32 |
| Horte pro Team | 1, nahe am Team-Spawn | entschieden, K-11 |
| Hort-HP | eingelagerte Kristalle × 60 | entschieden, K-6 |
| Hort-Schadensschritt | 60 Schaden = 1 Kristall fällt heraus | entschieden, K-6 |
| Hort-Abwehr Reichweite | 25 Studs | Startwert, Regel entschieden (K-7) |
| Hort-Abwehr Schaden / Intervall | 25 Schaden pro Gegner alle 1,0 s (alle Gegner in Reichweite) | Startwert, Regel entschieden (K-7) |
| Respawn-Zeit | 10 s am Team-Spawn | entschieden, K-8 |
| Spawnschutz | 2 s | Startwert, Regel entschieden (K-8) |
| Drop beim Tod: Streuradius | 6 Studs | Startwert, Regel entschieden (K-1) |
| Drop beim Tod: Lebensdauer | 15 s, danach zurück zum Fundort | Startwert, Regel entschieden (K-1) |
| Sudden Death max. | 60 s | Startwert, Regel entschieden (K-2) |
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
- Geplant (2026-12-15): eigene Lebensleiste, Punktetafel, Ergebnis mit bestem Spieler und Statistik,
  überarbeitete Respawn-Anzeige, Lebensleisten über Teammitgliedern – siehe
  [Game-UI im Match (Prototyp)](#game-ui-im-match-prototyp).

### Nicht im ersten Wurf
Wächter im Modus, Kristall-Nachschub über die 50 hinaus, rollenabhängiger Slowdown pro Charakter,
Partikel-/Sound-Politur, Karten-Variationen.

## Arena (erster Wurf)
Stand 2026-12-16, geplant vom planner. Erste echte Karte für die Kristallhatz. Sie ersetzt die Graybox-Testarena
aus T-016 als Standardkarte; die Testarena bleibt als umschaltbare Testkarte erhalten.

**Arbeitsname der Karte: „Kreuzwind“** (Code-ID `Crosswind`). Thema und endgültiger Name: M4.

**Quellenlage:** Die Recherche (`docs/research/maps-und-arena-assets.md`) belegt nur wenig: Die Karten sind
schwebende Spielflächen, es gibt mehrere Karten mit festem Layout, Kristalle liegen oft in Reihen, und jedes Team
hat ein Lager. Grösse, Höhen, Symmetrie, Deckung und Grenzen sind **nicht belegt**. Alle Zahlen in diesem Abschnitt
sind deshalb **Annahmen des Planners (P)**. Sie sind aus unseren Flugwerten abgeleitet (Grundtempo 60, Schub bis 115,
Sturz bis 100, Höhe → Tempo) und werden im Playtest getunt. Ein Original-Layout bauen wir nicht nach (IP-Richtlinie).
Das Layout wurde aus den Flugwerten neu entworfen.

### Grundgedanken
- **Begegnung statt Wanderung:** Von Hort zu Hort sind es mit Grundtempo etwa 8 s, von Spawn zu Spawn etwa 10 s.
  Bei 180 s Matchdauer kommt es so ständig zu Kontakt, und es bleibt trotzdem Strecke, um Schwung aufzubauen.
- **Höhe ist eine Ressource:** Drei Höhenschichten, dazu hohe Startpunkte für den Sturz (Hochwarte, Achsturm). Wer
  nach oben steigt, kann mit Schwung angreifen (Schwung-Modell).
- **Routen lernen:** Feste Kristallreihen und feste Landmarken. Nach 1–2 Matches kennt man die eigene Route.
- **Platz zum Manövrieren:** Zwischen festen Hindernissen bleiben mindestens 25 Studs frei. Haken (≈ 50 Studs Weg),
  Kehre und Schub sollen nicht an Kanten hängen bleiben. Enge Stellen gibt es im ersten Wurf nicht.
- **Graybox zuerst:** Alles wird erst aus Platzhalter-Parts gebaut, die aus Daten erzeugt werden. Finale Assets
  kommen später über die Briefs A-006 bis A-011 und ersetzen die Platzhalter, ohne die Masse zu ändern.

### Form und Masse
- **Flug-Grenze bleibt der Zylinder aus `ArenaConfig`** (Radius 400 um (0, 150, 0), Obergrenze 300, Randzone 40,
  T-011). Frei fliegbar ohne Rückdruck: horizontal bis 360, Höhe bis 260. Für die Karte ist **keine
  Movement-Änderung** nötig (M1).
- **Spielfläche des Modus (`Bounds`) ist ein längliches Rechteck** mit der Längsachse zwischen den Teams (X):
  X −320 … 320, Z −150 … 150, Y 40 … 250. Die Ecke liegt horizontal bei √(320² + 150²) ≈ 353 Studs, also innerhalb
  der rückdruckfreien Zone (≤ 360). Ausserhalb der Bounds ist freier Luftraum zum Ausholen und Kurven. Dort liegen
  keine Kristalle, und Drops werden in die Bounds geklemmt.
- **Symmetrie:** Spiegelung an der Ebene x = 0 (K-11, `MirrorPlane = "X"`, wie in T-016). Hälfte A (Team A) liegt
  bei x < 0. Beschrieben wird nur Hälfte A, Hälfte B erzeugt der Builder. Objekte **auf** der Mittelebene
  („Mittelstücke“, z. B. der Achsturm) werden nicht gespiegelt und müssen selbst symmetrisch sein. Alternative: M2.
- **Unten offen (Abgrund):** Die Karte besteht aus schwebenden Inseln mit offenen Rändern. Wer unter die
  Absturzgrenze (`ArenaConfig.MinHeight`) fällt, wird ohne Tod zurückgesetzt (F17), getragene Kristalle fallen (F32).
  Solange T-012/T-033 nicht gemerged sind, fängt ein **Sicherheitsboden** auf Y 20 alle Stürze auf (M3, T-045).

### Höhenschichten
| Schicht | Höhe (Y) | Inhalt |
|---|---|---|
| Unten | 40–100 | Hortinseln (Oberkante 72), Tiefbahn-Insel (88), Tiefbahn-Kristalle (100). Landen, Einlagern, Verteidigen |
| Mitte | 100–170 | Team-Spawns (110), Deckungsinseln (122 / 142), Scheitelreihe (130), Hochbahn (160), Pfeiler. Hauptkampfzone |
| Oben | 170–250 | Windtor (190), Steilreihe (215 → 196), Hochwarte (226), Achsturm-Spitze (232), Höhenkristall (240), Leuchtfeuer-Spitzen (250). Überflug und Sturz-Start |

Prüfwerte Schwung: Von der Hochwarte (226) bis zur Hortinsel (72) sind es 154 Studs Fallhöhe. Im Flug senkrecht
nach unten reichen 80 Studs für das Sturz-Höchsttempo 100, im Segel-Sturzflug (40°) etwa 120 Studs. Beides passt
in die Karte.

### Lage von Spawn, Hort und Landmarken (Hälfte A, Hälfte B gespiegelt)
| Objekt (unser Name) | Code | Position / Masse | Begründung |
|---|---|---|---|
| Team-Spawn | `SpawnPosition` | (−300, 110, 0), Plattform 20 × 20 (F33) | Erhöht und **hinter** dem Hort, weit weg von der Mitte. Wer von der Kante läuft, wird nach 8 Studs aufgefangen und segelt zum Hort |
| Hort | `VaultOffset` | Hort-Mitte (−250, 76, 0), also Versatz (50, −34, 0) zum Spawn, Länge ≈ 60 Studs | Nahe am Spawn (K-11), aber weiter weg als Einlagerzone (12) und Hort-Abwehr (25). Hort zu Hort 500 Studs ≈ 8,3 s mit Grundtempo |
| Hortinsel | Insel | Mitte (−250, 70, 0), 80 × 4 × 80, Oberkante 72 | Boden in der Einlagerzone: Man kann zum Einlagern landen (Problem aus F34) |
| Hochwarte | Pfeiler mit Plattform | Pfeiler bei (−140, z 40), Ø 16, Y 50–224; Plattform 20 × 2 × 20 obenauf (Oberkante 226) | Startpunkt für den Sturz, Beginn der Steilreihe |
| Achsturm (Landmarke 1, neutral) | Mittelstück | (0, z 0), Ø 20, Y 40–228; Plattform Ø 36 × 4 obenauf (Oberkante 232) | Sichtbar von überall, zeigt „Mitte“, Deckung für Kämpfe in der Mitte. Liegt auf der Mittelebene, ist selbst symmetrisch |
| Leuchtfeuer (Landmarke 2/3, Teamfarbe) | `Beacons` | (−345, z 0), Ø 6, Y 40–240; Kopf 10 × 10 × 10 in Teamfarbe (Oberkante 250) | Zeigt aus der ganzen Karte, wo die eigene Seite ist. Horizontal ≈ 350 ≤ 360, 30 Studs hinter der Spawn-Plattform |
| Windtor (Durchflugring) | `Rings` | Mitte (−120, 190, 110), Durchflug in X-Richtung, Innendurchmesser 30, Ringdicke 4 | Lohnender Umweg auf der Hochbahn (Kristall in der Mitte), Landmarke für die Nordseite |

### Kristall-Fundorte (Kristall-Anker)
25 pro Hälfte, gespiegelt sind es 50 = `CrystalsInCirculation` (K-4). Abstand in Reihen: `CrystalSpacing` 6 Studs.
| Name | Lage (Hälfte A) | Anzahl | Spielidee |
|---|---|---|---|
| Scheitelreihe | Start (−24, 130, −12), Richtung +Z | 5 | Umkämpfte Mitte. Liegt 24 Studs vor dem Achsturm, die Reihe der Gegner 48 Studs daneben |
| Hochbahn | Start (−190, 160, 110), Richtung +X | 6 | Nordflanke oben, führt zum Windtor |
| Tiefbahn | Start (−170, 100, −110), Richtung +X | 6 | Südflanke unten, über der Tiefbahn-Insel, schnell vom Hort aus erreichbar |
| Steilreihe | Start (−120, 215, 40), Richtung (0,6; −0,8; 0) | 5 | Sammeln im Sturz von der Hochwarte (Schwung aufbauen) |
| Windtor-Kristall | (−120, 190, 110) | 1 | Belohnt den Flug durchs Windtor |
| Deckungs-Kristall | (−100, 148, −75), 6 Studs über Deckungsinsel Süd | 1 | Zum Einsammeln landen, oder im Tiefflug mitnehmen |
| Höhenkristall | (−60, 240, 0) | 1 | Belohnt den Aufstieg in die oberste Schicht |

Alle Fundorte liegen in den Bounds, keiner auf der Mittelebene. Jeder ist mindestens 6 Studs von fester Geometrie
entfernt (Einsammel-Radius 4 + Rand). Verteilung und Anzahl: M8.

### Hindernisse und Deckung (Hälfte A)
| Objekt | Code | Position / Masse |
|---|---|---|
| Deckungsinsel Nord | Insel | Mitte (−70, 120, 70), 30 × 4 × 30 |
| Deckungsinsel Süd | Insel | Mitte (−100, 140, −75), 30 × 4 × 30 |
| Tiefbahn-Insel | Insel | Mitte (−135, 86, −110), 60 × 4 × 40 |
| Pfeiler Nord | Pfeiler | (−180, z 65), Ø 16, Y 50–190 |
| Pfeiler Süd | Pfeiler | (−200, z −90), Ø 16, Y 50–170 |
| Pfeiler Mitte | Pfeiler | (−60, z −20), Ø 16, Y 60–170 |
| Hochwarte, Windtor, Achsturm | siehe oben | |

- **Freier Abstand ≥ 25 Studs** zwischen zwei festen Objekten (Quader-zu-Quader gemessen, auch über die Mittelebene
  hinweg). Ausnahme: Teile, die zusammengehören (Pfeiler + seine Plattform). Der Builder prüft das (T-041).
- Formen im Blockout: Quader (Inseln, Plattformen), Zylinder (Pfeiler, Achsturm), Ring aus 8 Segmenten (Windtor).
  Die finalen Assets sollen abgerundet sein, damit man nicht an Kanten hängen bleibt (A-006, A-007).
- **Sichtlinie / Lock-on:** Alle festen Teile der Karte liegen unter `Workspace.Arena.Geometry` und tragen den Tag
  `ArenaSolid`. Ob Deckung das Aufschalten blockiert, entscheidet Patrick im Kampf-Feature (M7). Mit dem Tag kann
  er gezielt nur gegen die Karte raycasten. Unsichtbare Marker und Effekte haben `CanQuery = false`.

### Sichtbare Randzone („Randschleier“)
- Ein blasser, halbtransparenter Schleier am **Beginn** der Randzone: als Wand bei Radius `Radius − SoftZoneWidth`
  (360) und als Decke bei `MaxHeight − SoftZoneWidth` (260). Der Spieler sieht so, wo der Rückdruck anfängt, bevor
  er wirkt. Kein Gitter, keine harte Wand.
- Die Lage wird **aus `ArenaConfig` berechnet** (nur lesen, keine eigenen Zahlen). Ändert Patrick die Grenze, zieht
  der Schleier mit.
- Keine Kollision, kein Raycast-Treffer, kein Schatten (`CanCollide`/`CanQuery`/`CanTouch` = false,
  `CastShadow` = false). So weicht die Kamera nicht aus, und Lock-on und Pickup werden nicht gestört.
- Blockout: 32 Wandsegmente + eine Deckenscheibe. Finale Optik: Brief A-010. Ob er nur in der Nähe sichtbar sein
  soll: M11.

### Modulare Bausteine
Die Karte besteht aus wenigen, modus-neutralen Bausteinen: **Insel** (Quader S/M/L), **Pfeiler** (optional mit
Plattform obenauf), **Windtor**, **Leuchtfeuer**, **Mittelstück**. Die Modus-Objekte (Team-Spawn, Hort, Fundorte)
sind eine eigene Schicht in den Daten. Spätere Modi können dieselben Bausteine nutzen und eigene Modus-Objekte
setzen (M6). Im ersten Wurf gibt es keine Vorarbeit für weitere Modi.

### Daten und Code (Schnittstelle)
- `src/shared/Data/Arenas/Crosswind.luau` (neu): Layout „Kreuzwind“ für Hälfte A. Felder wie `TestArena`, dazu
  `Pillars`, `CenterPieces`, `Rings`, `Beacons`, `SafetyFloor`, `BoundaryVisual`, `Colors`.
- `src/shared/Data/Arenas/Active.luau` (neu): liefert das aktive Layout (Start: `Crosswind`). Alle Verbraucher
  (`ArenaBuilder`, `MatchService`, `CrystalDrops`, `CrystalHud`, `Minimap`) lesen nur noch hier. Zurück zur
  Testarena kommt man mit einer geänderten Zeile.
- `src/shared/Data/Teams.luau` (neu): Teamnamen und -farben (bisher in `TestArena.Teams`). Bleiben Platzhalter, bis
  M5/F8 entschieden ist.
- `src/server/Match/ArenaBuilder.luau`: baut alle Bausteine aus Daten und prüft das Layout beim Start (T-041).
- `ArenaConfig.luau` (Patrick) bleibt unverändert und wird nur gelesen.

### Balancing-Startwerte Arena (alle: Annahmen P)
`src/shared/Data/Arenas/Crosswind.luau`
| Wert | Start | Quelle |
|---|---|---|
| `MirrorPlane` | "X" | K-11, T-016 |
| `Bounds` | Min (−320, 40, −150), Max (320, 250, 150) | P (Ecke ≈ 353 ≤ 360) |
| `SpawnPosition` / `SpawnMarkerSize` | (−300, 110, 0) / 20 × 1 × 20 | P / F33 |
| `VaultOffset` / `VaultSize` | (50, −34, 0) (≈ 60 Studs) / 10 × 8 × 10 (Platzhalter) | P |
| Abstand Hort ↔ Hort / Spawn ↔ Spawn | 500 / 600 Studs (≈ 8,3 s / 10 s mit Grundtempo) | P (Recherche-Vorschlag 480–600) |
| `CrystalSpacing` | 6 Studs | T-016 |
| Kristall-Fundorte | 25 pro Hälfte (4 Reihen 5/6/6/5 + 3 Einzelne), Lage siehe Tabelle | P |
| Freier Mindestabstand zwischen Hindernissen (`MinObstacleGap`) | 25 Studs | P (Recherche: Durchgänge ≥ 25–30) |
| Mindestabstand Fundort ↔ Geometrie (`MinCrystalClearance`) | 6 Studs | P (Einsammel-Radius 4 + 2) |
| Pfeiler-Durchmesser | 16 Studs | P |
| Windtor Innendurchmesser / Dicke / Segmente | 30 / 4 / 8 | P |
| Achsturm Ø / Höhe / Plattform | 20 / Y 40–228 / Ø 36 × 4 | P |
| Leuchtfeuer Ø / Höhe / Kopf | 6 / Y 40–240 / 10 × 10 × 10 | P |
| `SafetyFloor` | Enabled = true, Y = 20, 820 × 2 × 820 | P (bis T-045) |
| `BoundaryVisual` | 32 Segmente, Transparenz 0,85, Decke an | P (M11) |
| Farben Blockout | Geometrie grau, Plattformen heller grau, Sicherheitsboden weiss, Teamfarben aus `Teams.luau` | P (Platzhalter bis M5) |

### Geplante Tasks (Owner Fabian)
| Task | Inhalt | Abhängig von |
|---|---|---|
| T-040 | Graybox-Blockout „Kreuzwind“: Daten, `Active.luau`, `Teams.luau`, Builder für Inseln/Pfeiler/Mittelstück/Sicherheitsboden, Tag `ArenaSolid` | – (baut auf T-016) |
| T-041 | Layout-Prüfung im Builder: Abstände, Flug-Zone, Mittelebene mit Toleranz, Fundort-Namen (T-016 K1–K5) | T-040 |
| T-042 | Sichtbarer Randschleier (Platzhalter) aus `ArenaConfig` | T-040 |
| T-043 | Landmarken und Windtor (Platzhalter): Leuchtfeuer in Teamfarbe, Windtor aus Segmenten | T-041 |
| T-044 | Minimap: Umrisse der Karte (statische Ebene, Helligkeit nach Höhe) | T-040 (T-043 für Windtor/Leuchtfeuer) |
| T-045 | Abgrund aktivieren: Sicherheitsboden aus, Absturz-Test mit Kristallen | T-040, T-012 (Patrick), T-033 |

Empfohlene Reihenfolge: T-040 → T-041 und T-042 (parallel) → T-043 → T-044. T-045, sobald T-012 und T-033
gemerged sind. Für Patrick gibt es im ersten Wurf **keinen** Task. Nur M7 (Deckung und Lock-on) braucht seine
Entscheidung im Kampf-Feature.

**Später (nicht jetzt planen):** Licht/Himmel/Farbgrading und finale Assets (nach M4/M5 und den Briefs), Tunnel
bzw. Risiko-Abkürzungen, Rotation (M9), Wind-/Ambient-Effekte, Ton. Die zweite Karte ist inzwischen geplant, siehe
„Arena 2: Ringmauer (Arbeitsname)“.

## Arena 2: Ringmauer (Arbeitsname)
Stand 2026-12-16, geplant vom planner auf Wunsch von Fabian. Zweite Karte für die Kristallhatz. „Kreuzwind“ bleibt
unverändert erhalten und vorerst Standardkarte. Gewählt wird über `src/shared/Data/Arenas/Active.luau` (eine Zeile, M18).
Rotation und Auswahl kommen später mit dem Lobby-Place (U3, M9).

**Arbeitsname: „Ringmauer“** (Code-ID `Ringwall`, Datei `src/shared/Data/Arenas/Ringwall.luau`). Endgültiger Name: M19.

**Von Fabian entschieden:** neue zweite Karte; Rund-Labyrinth aus konzentrischen Mauerringen um eine offene Mitte, mit
Lücken (Tore) und kurzen radialen Mauerstücken (Riegel); riesige, massive Mauern bis zur Decke (Überfliegen nicht
möglich); gespiegelt wie Kreuzwind; Optik monumentale, verwitterte Betonmauern (nur für die Asset-Briefs).

**Quellenlage:** Die Recherche (`docs/research/maps-und-arena-assets.md`) belegt zu Karten fast nichts (siehe „Arena
(erster Wurf)“). Alle Zahlen hier sind **Annahmen des Planners (P)**. Sie sind aus unseren Flugwerten abgeleitet und
werden im Playtest getunt. Rechenweg jeweils in der Begründung.

### Was heute die Obergrenze durchsetzt (geprüft auf dem Branch, Stand T-044)
- `ArenaConfig` (Patrick): Radius 400, `MaxHeight` 300, Randzone 40. **Im Code steht noch** `PushbackAcceleration` 320
  und `MinHeight` 10. T-011 (Rückdruck) und T-012 (Server-Grenze) sind auf diesem Branch **nicht** umgesetzt.
- Es gibt deshalb **heute keine wirksame Obergrenze**. Der Randschleier aus T-042 ist rein optisch, ohne Kollision.
  Nach T-011 drückt die Randzone ab Y 260 nach unten. Man kann dann bis etwa Y 280 waagrecht fliegen (Gleichgewicht
  Eingabe 171 Studs/s² gegen Rückdruck 360 · s / 40, also s ≈ 19), und höchstens auf 305 kommen (T-011-Kriterium).
- **Folge für die Ringmauer:** Mauern, die nur bis 260 reichen, könnte man in der Randzone überfliegen. Deshalb:
  - Alle Mauern reichen bis `ArenaConfig.MaxHeight + CeilingClearance` = 300 + 20 = **320**. Der Wert wird aus
    `ArenaConfig` gerechnet (nur lesen). Ändert Patrick `MaxHeight`, wachsen die Mauern mit.
  - Auf den Mauerkronen liegt ein **unsichtbarer Deckel** (Scheibe, kollidiert, `Transparency` 1, `CanQuery` false,
    `CastShadow` false, kein Tag `ArenaSolid`). Er ist Teil der Karte (Fabians Bereich) und wirkt **unabhängig von
    T-011**: Auch ohne Rückdruck kommt niemand über die Mauern. Nach T-011 erreicht ihn im Normalfall niemand mehr.
  - Weil die Mauer bis 360 Studs Radius reicht, wird die seitliche Randzone nie erreicht. Die Aussenmauer ist die
    echte Grenze.
- **Keine Änderung in Patricks Bereich nötig.** Eine niedrigere Decke nur für diese Karte wäre ein Patrick-Task
  (`ArenaConfig` pro Karte), siehe M12.
- `ArenaValidator` verbietet heute feste Teile über 260. Für Mauern „bis zur Decke“ kommt eine eigene Regel (T-047).

### Grundform und Masse
Draufsicht: Winkel θ in Grad in der X/Z-Ebene, 0° = +X, 90° = +Z („Nord“). Hälfte A (Team A) liegt bei x < 0, also
θ 90°–270°, Heimrichtung θ = 180° (West). Spiegelung an x = 0 (`MirrorPlane = "X"`): θ wird zu 180° − θ.

| Ring / Gang (unser Name) | Radius innen–aussen (Mittellinie) | Inhalt |
|---|---|---|
| **Kern** (offene Mitte) | 0–124 | Kernsäule, Kernreihe, Kernsturz. Hauptkampfplatz |
| **Innenring** (Mauer) | 124–140 (132) | 6 Tore |
| **Innengang** | 140–196 (168) | Innenriegel mit Hochtor, Innenbogen |
| **Mittelring** (Mauer) | 196–212 (204) | 6 Tore, 6 Fenster |
| **Mittelgang** | 212–268 (240) | Hort (in der Hortkammer), Kammerriegel mit Tieftor, Tief- und Hochbogen, Frontkanzeln |
| **Aussenring** (Mauer) | 268–284 (276) | 6 Tore |
| **Aussengang** („Heimgang“) | 284–340 (312) | Spawn-Balkon, Grenzriegel, Heimbrücken, Eckkristalle |
| **Aussenmauer** | 340–356 (348) | geschlossen, echte Grenze (≤ 360 = rückdruckfreie Zone) |

Höhe: Boden der Gänge Oberkante **Y 100** (Scheibe Ø 712, 4 dick). Frei fliegbar bis 260, Randzone 260–300, Mauerkrone
und Deckel bei **Y 320**. Kein Abgrund (M3 spielt hier keine Rolle, kein Sicherheitsboden, F32 tritt nicht auf).

**Begründung der Masse (Annahmen, aus `FlightConfig`)**
- **Gangbreite 56:** Der Haken-Impuls legt 28 Studs zurück (140 × 0,2 s). Aus der Gangmitte passt er bis zur Wand,
  nur der Auslauf (≈ 22) stösst an. Eine Kehrtkurve braucht bei Grundtempo 2 × 21 = 42 Studs und passt. Mit
  Schwung 85 braucht sie 2 × 42 = 84 und passt **nicht**: Wer im Gang mit Schwung umdrehen will, nutzt Kehre oder
  Bremse. Das ist gewollt und lernbar. Die Kamera (14 + 2 Studs hinter dem Spieler) bleibt in der Gangmitte frei.
  Die Recherche nennt 25–30 als Minimum für Engstellen; Gänge sind hier die Hauptroute, also etwa das Doppelte.
- **Krümmung:** Ein Gang mit Mittellinie r verlangt beim Folgen v² / r Querbeschleunigung. Engster Gang (Innengang,
  r 168): Schub 110 → 72, absolutes Höchsttempo 150 → 134 Studs/s², beides unter `MaxLateralAccel` 171. Mit Schub
  folgt man also jedem Gang ohne Wandkontakt. Kleinster sinnvoller Radius wäre 115² / 171 ≈ 77.
- **Mauerdicke 16:** massiv lesbar, Tore wirken wie 16 Studs tiefe Durchgänge, kein Durchsehen.
- **Torbreite 40** (an der schmalsten Stelle, der Innenseite des Rings): deutlich über 25–30. Bei 110 Studs/s dauert
  die Durchfahrt ≈ 0,15 s, seitlicher Spielraum ≈ ±18 Studs. Fenster und Riegel-Durchlässe sind 40 hoch.
- **Drei Ringe plus Aussenmauer:** Platz radial 356 = Kern + n · (16 + 56) + 16. Bei n = 3 hat der Kern Radius 124
  (Ø 248, Platz für einen 4v4-Kampf). Bei n = 4 wäre der Kern nur Ø 104, bei n = 2 wäre er Ø 392 und das Labyrinth
  hätte nur zwei Schichten.
- **Boden auf Y 100:** 160 Studs freie Höhe = zweimal die 80 Studs, die für das Sturz-Höchsttempo reichen. Steigen
  über die ganze Höhe dauert 160 / 45 ≈ 3,6 s.

### Tore, Fenster, Riegel (Hälfte A; Hälfte B gespiegelt, „Mitte“ = liegt auf der Mittelebene)
Alle Durchgänge: Breite 40 an der Ring-Innenseite, Kanten radial. Fenster und Durchlässe: nur in dem genannten
Höhenband offen, darüber und darunter ist Mauer.
| Bauteil | Ring/Gang | θ | Höhe | Zweck |
|---|---|---|---|---|
| Kerntor | Innenring | 180 | ganz | Hortseite ↔ Kern |
| Seitentor Nord / Süd | Innenring | 110 / 250 | ganz | Innengang-Front ↔ Kern |
| Kammertor Nord / Süd | Mittelring | 160 / 200 | ganz | Hortkammer ↔ Innengang |
| Fronttor Nord / Süd (Mitte) | Mittelring | 90 / 270 | ganz | Front: Mittelgang ↔ Innengang |
| Fensterflucht | Mittelring | 180 | Y 200–240 | gerader Hochweg Kern → Hort → Spawn |
| Flankenfenster Nord / Süd | Mittelring | 110 / 250 | Y 200–240 | gerader Hochweg Aussengang → Kern |
| Heimtor | Aussenring | 180 | ganz | Spawn ↔ Hortkammer |
| Flankentor Nord / Süd | Aussenring | 110 / 250 | ganz | Heimgang ↔ Mittelgang-Front |
| Grenzriegel Nord / Süd (Mitte) | Aussengang | 90 / 270 | ganz, geschlossen | trennt die beiden Heimgänge |
| Kammerriegel Nord / Süd | Mittelgang | 135 / 225 | Mauer ab Y 140, darunter **Tieftor** Y 100–140 | Hortkammer ↔ Front nur unten |
| Innenriegel Nord / Süd | Innengang | 135 / 225 | Mauer Y 100–200 und 240–320, **Hochtor** Y 200–240 | Innengang-Abschnitte nur oben verbunden |

Riegel: 16 dick, reichen von Wand zu Wand (je 1 Stud in die Ringmauern hinein, keine Lichtspalte). Kleinster
Abstand Riegel ↔ Torkante: 25,9 Studs (Kammerriegel ↔ Kammertor, gemessen an der Ringaussenseite) – knapp über 25,
bei Änderungen dort zuerst nachmessen.

**Designidee: „Unten windet es sich, oben ist es gerade.“** Am Boden führt jeder Weg über mehrere Knicke. Im oberen
Band (Y 200–240) liegen Tore und Fenster in einer radialen Linie (θ 180 und θ 110/250). Wer Höhe investiert, fliegt
gerade und stürzt mit Schwung auf den Hort. Er ist dort aber auch auf langer Sichtlinie sichtbar (M15).

### Spawn, Hort, Wege
| Objekt | Code | Lage | Begründung |
|---|---|---|---|
| Team-Spawn („Spawn-Balkon“) | `SpawnPosition` | (−330, 160, 0), Plattform 20 × 1 × 20 an der Aussenmauer | Erhöht, im eigenen Heimgang, Blick durchs Heimtor auf Hort und Fensterflucht |
| Hort | `VaultOffset` | (90, −56, 0) → Hort-Mitte (−240, 104, 0), steht auf dem Gangboden | In der Hortkammer des Mittelgangs, direkt hinter dem Heimtor. Abstand 106 > Einlagerzone 12 und Abwehr 25 |
| Hortkammer | – | Mittelgang zwischen den Kammerriegeln (θ 135–225, ≈ 377 lang) | Zugänge: Heimtor, 2 Kammertore, 2 Tieftore (unten), Fensterflucht (oben) |

Weglängen (entlang der Gangmitten, Annahme, Grundtempo 60 ohne Schub/Schwung):
| Weg | Länge | Zeit | Vergleich Kreuzwind |
|---|---|---|---|
| Spawn → Hort (Flug durchs Heimtor) | ≈ 106 | ≈ 1,8 s | ≈ 60 |
| Hort → Rand des Kerns (Kammertor, Innengang, Kerntor) | ≈ 259 | ≈ 4,3 s | – |
| Hort → Kernmitte | ≈ 383 | ≈ 6,4 s | Hort → Achsturm ≈ 250 (4,2 s) |
| Hort → Kern über die Fensterflucht (schräg steigen) | ≈ 157 | ≈ 2,6 s | – |
| Hort → Tiefbogen (durch das Tieftor) | ≈ 235 | ≈ 3,9 s | – |
| Hort → Fronttor (Mittelgang, durch das Tieftor) | ≈ 377 | ≈ 6,3 s | – |
| Spawn → Mittelgang-Front (Heimgang, Flankentor) | ≈ 453 | ≈ 7,5 s | – |
| Hort A ↔ Hort B am Boden (über den Kern) | ≈ 766 | ≈ 12,8 s | 500 (8,3 s) |
| Hort A ↔ Hort B oben (Fensterfluchten, inkl. Steigen und Sturz) | ≈ 650 | ≈ 10–11 s | – |

Die Karte ist damit **langsamer als Kreuzwind** (Hort zu Hort etwa +50 %). Das ist bei einem Labyrinth erwartbar.
Ob das Spieltempo reicht, zeigt der Playtest (M15).

**Fluchtwege:** Jeder Abschnitt hat mindestens zwei Ausgänge. Sackgassen gibt es nur als kurze Ecknischen,
höchstens **80 Studs** vom geschlossenen Ende bis zur nächsten Öffnung (Heimgang-Ecken an den Grenzriegeln: 77).
Werte: Hortkammer-Ecken 71, Innengang-Ecken 38–48, Mittelgang-Front-Ecken 78. Geprüft wird das in T-048 (M16).

### Höhenschichten
| Schicht | Höhe (Y) | Inhalt |
|---|---|---|
| Unten | 100–150 | Gangböden (Laufen, Landen), Hort (104), Tieftore (100–140), Eckkristalle (120), Tiefbogen (135), Innenbogen und Heimbrücken (150) |
| Mitte | 150–200 | Spawn-Balkon (160), Frontkanzeln (166–170), Kernreihe (180) |
| Oben | 200–260 | Fenster und Hochtore (200–240), Hochbogen (215), Fensterkristall (220), Kernsäule-Plattform (234), Kernsturz (240 → 226) |
| Randzone | 260–300 | nach T-011 Rückdruck nach unten. Schleier-Decke bei 260 bleibt sichtbar |
| Krone | 300–320 | Mauerkrone, unsichtbarer Deckel bei 320 |

Zusätzliche Ebenen in den Gängen (T-050):
| Bauteil | Lage (Hälfte A) | Masse | Zweck |
|---|---|---|---|
| Heimbrücke Nord / Süd | Aussengang, θ 145 / 215, von Wand zu Wand | 20 breit, Y 150–154 | Landeplatz, Deckung gegen Stürze, Unter-/Überflug |
| Frontkanzel Nord / Süd (Mitte) | Mittelgang, θ 90 / 270, an der Innenseite des Aussenrings | Bogen 40 lang, 12 tief (r 256–268), Y 166–170 | Aussichtspunkt vor dem Fronttor, Landeplatz. Abstand zum Mittelring 44 |
| Kernsäule (Mittelstück) | (0, 100, 0) | Ø 24, Y 100–230, Plattform Ø 40 × 4 (Oberkante 234) | Deckung im Kern, Sturz-Start, Orientierung (T-046) |

### Kristall-Fundorte (Hälfte A, 25 pro Hälfte)
| Name | Lage | Anzahl | Spielidee |
|---|---|---|---|
| Kernreihe | Start (−30, 180, −9), Richtung +Z | 4 | Umkämpfte Mitte, Reihe der Gegner 60 Studs daneben |
| Kernsturz | Start (−40, 240, 0), Richtung (−0,6; −0,8; 0) | 4 | Sammeln im Sturz von der Kernsäule Richtung Kerntor |
| Tiefbogen | Start (−144,1; 135; −191,9), Richtung (0,829; 0; −0,559) | 5 | Mittelgang Süd, tief, direkt hinter dem Tieftor |
| Hochbogen | Start (−124,0; 215; 205,5), Richtung (−0,829; 0; −0,559) | 5 | Mittelgang Nord, hoch, vor dem Flankenfenster |
| Innenbogen | Start (−79,1; 150; −148,2), Richtung (0,906; 0; −0,423) | 4 | Innengang Süd vor dem Seitentor |
| Eckkristall Nord / Süd | (−43,4; 120; ±309,0) | 2 | Belohnung in den Heimgang-Ecken (Sackgasse) |
| Fensterkristall | (−204, 220, 0) | 1 | Mitten im Fenster der Fensterflucht |

Reihen sind gerade Sehnen der Gangkrümmung (Abweichung vom Bogen < 0,5 Studs), ein neuer Reihentyp ist nicht nötig.
Verteilung: Kern 32 %, Front-Gänge 56 %, Heimgang 8 %, Fenster 4 % (M17). Alle Fundorte liegen in `BoundsRadius` 334,
mindestens 6 Studs von Geometrie und mindestens 26 Studs von Riegeln.

### Sichtlinien und Deckung (M7)
Alle Mauern, Riegel, Boden und Plattformen tragen den Tag `ArenaSolid`. Längste gerade Sicht innerhalb eines Gangs
(Linie tangential an die Innenwand, 2 · √(r_aussen² − r_innen²)): Innengang ≈ 274, Mittelgang ≈ 328, Aussengang
≈ 374; Riegel kürzen das weiter. Kern ≈ 248. Nur die Hochwege (Fensterflucht, Flankenfenster) erlauben lange
Sichtlinien bis ≈ 660 (Spawn zu Spawn). Wenn das Lock-on Sichtlinie verlangt (M7), ist Deckung hier überall. Der
Deckel hat `CanQuery` false und blockiert nichts.

### Performance (Graybox)
Gebogene Mauern bestehen wie das Windtor aus geraden Segmenten (Erweiterung von `RingGeometry`). Segmentlänge
höchstens 40 Studs und höchstens 10° pro Segment. Das gibt einen Knick von höchstens 10° und eine Abweichung vom
Kreis ≤ 1,3 Studs. Bögen werden an Toren und an der Mittelebene geteilt, damit beide Hälften exakt gespiegelt sind.
Schätzung: Aussenmauer 56, Aussenring 40, Mittelring 48 (inkl. Fensterstücke), Innenring 30, Riegel 14, Boden,
Deckel, Kernsäule 2, Spawns 2, Horte 2 → **≈ 200 Teile**, nach T-050 ≈ 206 (Kreuzwind ≈ 40). Grenze für die
Prüfung: ≤ 300 Teile in `Workspace.Arena.Geometry`. Finale Optik bevorzugt über ein kachelndes Material auf den
Parts statt einzelner Meshes (A-012), Bauteile als wenige Meshes (A-013, A-014).

### Orientierung
In 160 Studs tiefen, 56 Studs breiten Gängen sieht man vom Boden nur einen Himmelsstreifen direkt über sich.
Landmarken über den Mauern helfen deshalb kaum. Orientierung kommt aus: (1) der Krümmung (innen/aussen), (2)
Torzeichen an beiden Seiten jedes Tors (Teamfarbe der Hälfte, Anzahl Streifen = Ring: 1 Innen, 2 Mittel, 3 Aussen;
Mitte neutral), (3) einem eigenen Grauton pro Ring im Blockout, (4) der Kernsäule mit einer hohen Lichtsäule
(„Kernfeuer“), die durch Tore und von oben sichtbar ist, (5) der Minimap mit Ringen (T-049). Umsetzung T-052.

### Daten und Code (Schnittstelle)
- `src/shared/Data/Arenas/ArenaLayout.luau`: neue optionale Felder (alte Layouts bleiben gültig):
  - `RingWalls: { RingWall }` – `{ Name, Radius (Mittellinie), Thickness, Gaps: {{ Name, Angle, Width }},
    Windows: {{ Name, Angle, Width, YMin, YMax }} }`, Höhe immer Boden bis Decke. Winkel nur für Hälfte A
    (90–270); Tore genau auf 90/270 sind Mitteltore. Der Builder spiegelt die Liste.
  - `Spokes` (gespiegelt) / `CenterSpokes` (auf der Ebene): `{ Name, Angle, RadiusFrom, RadiusTo, Thickness, YMin?,
    YMax?, Openings: {{ YMin, YMax }}? }`. Ohne YMin/YMax: Boden bis Decke. Auch Brücken sind Spokes (mit YMin/YMax).
  - `Ledges` / `CenterLedges` (T-050): Bogen-Plattform `{ Name, Angle, ArcLength, RadiusFrom, RadiusTo, YMin, YMax }`.
  - `Floor: { Radius, TopY, Thickness }`, `Lid: { Enabled, Thickness }`, `CeilingClearance`, `BoundsRadius`
    (horizontaler Radius des Modus-Bereichs; die Bounds-Box ist dann nur das umschliessende Quadrat),
    `SegmentMaxLength`, `SegmentMaxAngle`, `MinGateWidth`, `ContactTolerance`, `MaxDeadEndLength`.
- `src/server/Match/RingGeometry.luau`: zusätzlich waagrechte Bögen (Segmente um die Hochachse).
- `ArenaBuilder`, `ArenaValidator`, `BoundaryVisual` (neuer Schalter `ShowWalls`), `Minimap`, `CrystalDrops` lesen
  nur `Active`. `ArenaConfig` (Patrick) wird nur gelesen.

### Balancing-Startwerte Ringmauer (alle: Annahmen P)
`src/shared/Data/Arenas/Ringwall.luau`
| Wert | Start | Quelle |
|---|---|---|
| `MirrorPlane` | "X" | K-11 |
| `Bounds` / `BoundsRadius` | Min (−340, 102, −340), Max (340, 255, 340) / 334 | P (Innenseite Aussenmauer 340 − 6) |
| `Floor` | Radius 356, TopY 100, Thickness 4 | P |
| `Lid` / `CeilingClearance` | Enabled, Thickness 2 / 20 (Decke = 300 + 20 = 320) | P (M12) |
| Ringe (Mittellinie, Dicke) | Innenring 132, Mittelring 204, Aussenring 276, Aussenmauer 348; Dicke je 16 | P |
| Gangbreite (abgeleitet) | 56 | P |
| `MinGateWidth` (Tore, Fenster, Durchlässe) | 40 | P |
| Fenster / Hochtor / Tieftor | Y 200–240 / Y 200–240 / Y 100–140 | P |
| Riegel-Dicke | 16 (Brücken 20) | P |
| `SpawnPosition` / `SpawnMarkerSize` | (−330, 160, 0) / 20 × 1 × 20 | P / F33 |
| `VaultOffset` / `VaultSize` | (90, −56, 0) / 10 × 8 × 10 | P |
| `CenterPieces` Kernsäule | Ø 24, Y 100–230, Plattform Ø 40 × 4 | P |
| `CrystalSpacing` | 6 | T-016 |
| Kristall-Fundorte | 25 pro Hälfte (5 Reihen 4/4/5/5/4 + 3 Einzelne) | P (M17) |
| `SegmentMaxLength` / `SegmentMaxAngle` | 40 Studs / 10° | P |
| `MinObstacleGap` / `MinCrystalClearance` | 25 / 6 | wie Kreuzwind |
| `ContactTolerance` (Teile gelten als „verbunden“) | 1,0 Studs | P |
| `HoardWallMinGap` (Hort gegen Mauer: Kontakt oder mindestens) | 15 Studs | P (M22) |
| `MaxDeadEndLength` | 80 Studs | P (M16) |
| `SafetyFloor` | fehlt (echter Boden) | – |
| `BoundaryVisual` | Enabled, `ShowWalls` false, `ShowCeiling` true, Transparenz 0,85 | P (Wand läge hinter der Aussenmauer) |
| Farben Blockout | Ringe abgestuft grau (innen dunkler, aussen heller), Boden mittelgrau | P (bis M19/M5) |

### Geplante Tasks (Owner Fabian)
| Task | Inhalt | Abhängig von |
|---|---|---|
| T-046 | Graybox-Blockout „Ringmauer“: Datentypen, Bögen in `RingGeometry`, Builder für Ringe/Tore/Fenster/Riegel/Boden/Deckel, `BoundsRadius`, Daten, `ShowWalls` | T-040–T-044 (auf dem Branch) |
| T-047 | Layout-Prüfung für Mauern: genaue Abstände gedrehter Teile, Spalt-Regel, Torregeln, Decken-Regel, Horte in der Prüfung | T-046 |
| T-048 | Labyrinth-Prüfung: Erreichbarkeit, Fluchtwege, Sackgassen, Ausgabe der Weglängen | T-047 |
| T-049 | Minimap: Ringe, Tore, Fenster und Riegel zeichnen | T-046 |
| T-050 | Höhenschichten: Heimbrücken, Frontkanzeln (Bogen-Plattformen) | T-047 |
| T-051 | Kristall-Drops in der Ringmauer: Kreis-Bounds, nicht in Mauern | T-046 |
| T-052 | Orientierung: Torzeichen, Ring-Grautöne, Kernfeuer | T-046 |

Empfohlene Reihenfolge: T-046 → T-047 und T-049 und T-051 (parallel) → T-050, T-052 → T-048. Spielbar (ohne
Prüfung) ist die Karte nach T-046. **Für Patrick gibt es keinen Task.** Ihn betreffen nur M12 (Decke pro Karte,
optional), M20 (Kamera in Gängen, Beobachtung im Playtest) und M7 (Lock-on und Deckung).

**Später (nicht jetzt planen):** finale Assets (A-012 bis A-014, nach M19/M5 und ip-checker), Licht pro Karte (M21),
Assets für Brücken/Kanzeln/Spawn-Balkon (neue Briefs oder A-008 erweitern), Rotation (M9), Ambient/Ton.

## Game-UI im Match (Prototyp)
Stand 2026-12-15, geplant vom planner. Grundlage: `docs/research/game-ui-und-menues.md`, Entscheidungen U1–U3.
Ziel: Fabian kann die Match-UI fertigstellen, **ohne** auf das Kampf-Feature (Patrick) oder den Lobby-Place (U3) zu
warten. Alle Werte in `src/shared/Data/HudConfig.luau` (neu, ab T-034), `Match.luau` und `InputConfig.luau`.

**Bereits vorhanden** (nicht neu planen): Restzeit/Teamscores/Status/Hort-Warnbanner/Trage-Menge/Respawn-Countdown/
Ergebnis-Overlay (CrystalHud, T-028), Trage-Zähler über Spielern (T-029), Minimap (T-030), Schubenergie (T-005),
Einlager-Prompt-Sichtbarkeit (T-032).

**Leitlinien für alle UI-Tasks**
- Mobile zuerst prüfen: Device-Simulator **quer und hochkant**; nichts ausserhalb des Bildes (Lehre aus T-028).
- Skalierung über `CrystalHud.Layout` (ReferenceHeight/MinScale/MaxScale); keine Suche nach fremden GUI-Namen,
  sondern exportierte Layout-Werte bzw. kleine Schnittstellen.
- **Untere Mittelspalte** (von unten nach oben): Trage-Anzeige → Einlager-Hinweis → Schubenergie → Lebensleiste.
  Joystick links unten und Aktionsknöpfe rechts unten bleiben frei.
- Roblox-Standard-UI, die mit eigener UI doppelt wäre, wird abgeschaltet: Lebensanzeige (T-034), Spielerliste auf Tab
  (T-036), Standard-Lebensleisten über anderen Charakteren (T-039). Siehe U7.
- Server bleibt autoritativ: Statistikwerte und „Bester Spieler“ berechnet nur der Server.

**Geplante Tasks (Owner Fabian)**
| Task | Inhalt | Abhängig von | Spieler für Test |
|---|---|---|---|
| T-034 | Eigene Lebensleiste im HUD (Zahl, Warnfarbe < 30 %, Schadens-Nachlauf), Roblox-Lebensanzeige aus, legt `HudConfig.luau` an | – | 1 |
| T-035 | Spieler-Statistik pro Match (Server, `MatchStats`): Eingelagert, Eingesammelt, Herausgeschlagen, Tode; K.O./Kicks als Schnittstelle fürs Kampf-Feature | – | 1 |
| T-036 | Punktetafel-Overlay (Tab / Steuerkreuz unten halten / Tipp auf Teamscores): beide Teams, HP bzw. Respawn, Getragen, Eingelagert, Tode | T-035, T-034 | 1 (+ 2 Clients für Fremdwerte) |
| T-037 | Ergebnis-Bildschirm mit Statistik-Tabelle und „Bester Spieler“ (eigenes Modul `ResultScreen`) | T-035, T-036 | 1 (+ 2 Clients für Bester-Spieler-Vergleich) |
| T-038 | Respawn-Anzeige: Abdunkelung, Balken, „N Kristalle verloren“, kein vorzeitiges Ausblenden | T-034 (nach T-037, beide ändern CrystalHud) | 1 |
| T-039 | Lebensleisten über Teammitgliedern (im Overhead-Billboard), Gegner-HP per Schalter | T-034 | 2 Clients |

Empfohlene Reihenfolge: T-034 und T-035 (parallel möglich) → T-036 → T-037 → T-038 → T-039.

**Schnittstelle für das Kampf-Feature (Patrick):** Kampf-Code meldet Ausschaltungen und Kicks serverseitig über
`MatchStats.add(player, "Knockouts", 1)` bzw. `MatchStats.add(player, "Kicks", 1)` (T-035). Ausschaltung zählt für den
Spieler mit dem letzten Treffer (Recherche). Danach `HudConfig.Scoreboard.ShowCombatColumns = true`.

**Spätere UI-Tasks (nicht jetzt planen)**
- Kampf (Patrick bzw. nach Kampf-Feature): Lock-on- und Ziel-Icons am Rand (U1/U2), Bedrohungsanzeige bei 1vX,
  Schadensrichtung, Kill-Feed (Vorschlag Recherche: oben links, 4 Zeilen, je 4 s, Teamfarben, plus Meldung
  „Träger ausgeschaltet, N Kristalle gefallen“), „ausgeschaltet von …“ in der Respawn-Anzeige, Spalten K.O./Kicks.
- Skills/Charaktere: Fähigkeits-Knöpfe mit Abklingzeit, Spezial-Ring, Charaktersymbol neben der Lebensleiste.
- Lobby-Place (U3): Charakterwahl, Matchsuche, Shop, Fortschritt/Rang, Belohnungen und „Zur Lobby“ im Ergebnis,
  dauerhafte Statistik (DataStore).
- Sonstiges: Spawnschutz-Anzeige, Einstellungen (Empfindlichkeit, Ton), Onboarding-Hinweis Vollbremsung (F29),
  gemeinsame HUD-Layout-Tabelle mit Patrick (Debug-Overlay, Review T-028), Debugbefehl für Schaden am eigenen Hort.

## Offene Entscheidungen
- [ ] Endgültiger Name für Charaktere / „Ascendants“-Begriff
- [ ] Steuerung PC vs. Mobile – beide von Anfang an? **Vorschlag Planner:** Ja, Tastatur/Maus, Controller
      und Touch von Anfang an (Tasks T-008, T-009, T-010). Bitte bestätigen.
- [x] Matchmaking: eigener Lobby-Place oder alles in einem Place für den Prototyp? **Entschieden (Fabian, 2026-12-15):**
      eigener Lobby-Place, siehe „UI & Menüs (entschieden, 2026-12-15)“.
- [ ] Animation & VFX: AV-1 bis AV-9, siehe [Offene Entscheidungen Animation & VFX](#offene-entscheidungen-animation--vfx).

### Flug (neu, 2026-12-14)
- [x] **F1 – Immer fliegen oder auch Boden?** **Entschieden (Patrick, 2026-12-14):** Laufen am Boden +
      Flug + Segelabstieg, Umschalten per Doppeltipp Leertaste. Umsetzung: T-101, T-102, T-103.
- [ ] **F2 – Schub als Stoss oder Halten?** Annahme: Tastendruck = ein Stoss fester Dauer (0,6 s) gegen feste
      Kosten. Alternative: Halten mit Dauerverbrauch pro Sekunde. Die Recherche belegt nur „Tipp = Schub“
      und einen Energiebalken in einer einzigen Quelle.
- [ ] **F3 – Kostet der Haken Schubenergie?** Annahme: nein, nur eigene Abklingzeit (1,0 s). Alternative:
      Haken kostet Energie, keine Abklingzeit.
- [ ] **F4 – Endgültige Tastenbelegung**, v. a. Controller: Die Tabelle ist ein Vorschlag; sobald der Kampf
      geplant ist (Kick, Fähigkeit, Zielerfassung), muss sie gemeinsam festgezurrt werden. Freie
      Neubelegung durch Spieler: später. Stand 2026-12-16: Die Flug-Belegung für Controller und Touch ist mit
      T-008/T-009/T-010 umgesetzt (Tabelle „Steuerung pro Plattform“); offen bleibt die Kampf-Belegung (F35, F36).
- [ ] **F35 – Zielwechsel per Stick-Flick kollidiert mit der Kamera.** U2 schlägt vor, das Lock-on-Ziel durch kurzes
      Schnippen des rechten Sticks zu wechseln. Der rechte Stick dreht aber die Kamera (T-008). Entscheidung im
      Kampf-Feature (z. B. Flick nur bei aktivem Lock-on, eigene Taste oder Schwellwert).
- [ ] **F36 – Lock-Taste Q kollidiert mit dem Haken.** Der U2-Startvorschlag nennt Q/Mittelklick fürs Aufschalten;
      Q ist der Haken. Entscheidung im Kampf-Feature (z. B. nur Mittelklick oder eine andere freie Taste).
- [ ] **F5 – Folgt „Vorwärts“ der Kamera-Neigung?** Annahme: ja (Blickrichtung = Flugrichtung). Alternative:
      Vorwärts bleibt horizontal, Höhe nur über Steigen/Sinken. Per Config-Schalter umstellbar, Entscheidung
      nach erstem Playtest.
- [ ] **F6 – Schubenergie wird nur am Client geführt.** Folge: Ein Cheater könnte dauerhaft mit Schub-Tempo
      fliegen (liegt unter der Max-Speed-Grenze des Servers). Für den Prototyp akzeptabel? Sonst
      Zusatz-Task „Schubenergie serverseitig nachrechnen“.
- [ ] **F7 – Arena-Grösse und -Form** sind Platzhalter. Echte Werte kommen mit dem Map-/Arena-Feature.
      **Stand 2026-12-16:** wird durch M1 (Form) und den Abschnitt „Arena (erster Wurf)“ abgelöst. Mit M1 abhaken.
- [ ] **F8 – Teamfarben und Palette** in `docs/design/STYLE.md` sind noch leer; die Asset-Briefs A-001/A-002
      brauchen sie, bevor der asset-designer startet. Ebenso Hort-Asset (A-004) und Minimap des
      Kristall-Modus. **Stand 2026-12-16:** Auch die Karten-Briefs A-006 bis A-011 warten darauf. Vorschlag
      siehe M5. **Achtung Widerspruch (2026-12-17):** Der Effekt-Plan (`STYLE.md`, „Vorschlag Teamfarben und
      Effekt-Palette“, 2026-12-15) schlägt Team A **Blau** / Team B **Orange** vor, M5 umgekehrt Team A Orange /
      Team B Blau. Beide Vorschläge sind sich einig über Blau gegen Orange; Patrick und Fabian legen nur die
      Zuordnung fest und tragen sie in `STYLE.md` ein.

### Arena (neu, 2026-12-16)
Die Tasks T-040 bis T-045 setzen jeweils den **Vorschlag** um. Alle Werte sind Daten in
`src/shared/Data/Arenas/Crosswind.luau`.
- [ ] **M1 – Form der Arena.** *Vorschlag:* Die Flug-Grenze bleibt der Zylinder aus `ArenaConfig` (R 400). Die
      Spielfläche des Modus ist ein längliches Rechteck 640 × 300 Studs (Längsachse zwischen den Teams) innerhalb
      der rückdruckfreien Zone. Vorteil: keine Movement-Änderung, klare Fronten, freier Luftraum an den Seiten zum
      Ausholen. *Alternative:* quaderförmige Flug-Grenze passend zum Rechteck. Das wäre ein Patrick-Task in
      `ArenaBounds`/`FlightValidator`, und der Rückdruck an Ecken müsste neu bewertet werden (heute ≤ 509 Studs/s²).
- [ ] **M2 – Symmetrie.** *Vorschlag:* Spiegelung an x = 0 beibehalten (K-11, Code aus T-016). *Alternative:*
      Drehsymmetrie (180° um die Hochachse). Dann hätten beide Teams exakt dieselbe Karte aus eigener Sicht, auch
      links und rechts. Bei Spiegelung liegt die Hochbahn für Team A links vom Weg zur Mitte, für Team B rechts.
      Die Minimap wird für Team B um 180° gedreht (T-030) und zeigt deshalb bei Spiegelung die Hochbahn unten, bei
      Drehsymmetrie für beide oben. Nach dem ersten Playtest neu bewerten. Ein Umbau wäre eine kleine Erweiterung
      im Builder.
- [ ] **M3 – Abgrund oder Boden.** *Vorschlag:* Unten offen. Wer unter die Absturzgrenze fällt, wird
      zurückgesetzt (F17/F32), das passt zu schwebenden Inseln und macht Ränder spannend. Bis T-012 und T-033
      gemerged sind, fängt ein Sicherheitsboden auf Y 20 auf (`SafetyFloor.Enabled`, T-045 schaltet ihn ab).
      Folgefrage an Patrick: Mit `ArenaConfig.MinHeight` = −50 (T-012) dauert ein Absturz von der Hortinsel ohne
      Eingabe etwa 10 s bis zur Rücksetzung ((72 + 50) / 12). Vorschlag: `MinHeight` ≈ 0 (≈ 6 s), sobald
      „Kreuzwind“ die Standardkarte ist. T-045 misst das zuerst.
      *Alternative:* dauerhafter begehbarer Boden (z. B. Wolkendecke). Dann wäre die untere Schicht
      Laufgelände, und der Absturz-Exploit-Schutz (F32) wäre unnötig.
- [ ] **M4 – Thema und Name der Karte.** Arbeitsname „Kreuzwind“. *Vorschlag Thema:* eine „Windwerft“, also
      schwebende Werkstatt-Inseln mit Gerüsten, Segeltuch, Windrädern und Seilen. Das ergibt eigene
      Silhouetten statt allgemeiner Felsinseln. Ein Mensch legt Thema, Formsprache und Namen in
      `docs/design/STYLE.md` fest. **Die Karten-Briefs A-006 bis A-011 gehen erst danach an den asset-designer.**
- [ ] **M5 – Teamfarben und Palette (konkretisiert F8).** *Vorschlag:* Team A warmes Orange, Team B kräftiges Blau
      (gut unterscheidbar, auch bei Rot-Grün-Schwäche). Kristalle neutral in Magenta/Pink mit hellem Leuchten
      (darf keiner Teamfarbe ähneln, A-003). Umgebung entsättigt (Stein, Holz, helle Stoffe), gesättigte Farben
      nur für Teams, Kristalle und Horte. Bitte in `STYLE.md` eintragen. Danach ersetzt `Teams.luau` die
      Platzhalter Rot/Blau (Teamnamen ebenfalls offen). **Widerspruch (2026-12-17):** Der STYLE.md-Vorschlag
      „Vorschlag Teamfarben und Effekt-Palette“ (2026-12-15) ordnet umgekehrt zu: Team A Blau, Team B Orange (siehe F8).
      Patrick und Fabian entscheiden die Zuordnung; die VFX-Tasks (T-115 ff.) sind davon unabhängig.
- [ ] **M6 – Modulare Teile für spätere Modi.** *Vorschlag:* Die Karte besteht aus modus-neutralen Bausteinen
      (Insel, Pfeiler, Windtor, Leuchtfeuer, Mittelstück). Die Modus-Objekte (Spawn, Hort, Fundorte) bilden eine
      eigene Datenschicht. Für weitere Modi bauen wir jetzt **nichts** vor. *Alternative:* sofort ein
      allgemeines Modus-Objekt-System (zu früh, kein zweiter Modus geplant).
- [ ] **M7 – Wirkt Deckung auf das Lock-on? (Patrick, Kampf-Feature).** *Vorschlag:* Ja. Aufschalten nur bei freier
      Sichtlinie (Raycast nur gegen Teile mit Tag `ArenaSolid`). Ein bestehender Lock hält hinter Deckung noch
      1,0 s und bricht dann. Dadurch haben Pfeiler, Inseln und Achsturm eine Funktion im Kampf. Die Arena liefert
      den Tag ab T-040; ohne Entscheidung bleibt er ungenutzt. *Alternative:* Deckung bricht nur die Sicht, nicht
      den Lock.
- [ ] **M8 – Kristall-Verteilung.** *Vorschlag:* 25 pro Hälfte: Scheitelreihe 5 (Mitte, umkämpft), Hochbahn 6,
      Tiefbahn 6, Steilreihe 5, dazu 3 Einzelne (Windtor, Deckungsinsel, Höhenkristall). Etwa 20 % liegen nahe der
      Mitte. *Alternative:* mehr Kristalle in die Mitte (mehr Kampf früh), weniger in die Nähe des eigenen Horts.
- [ ] **M9 – Kartenwahl und Rotation.** *Vorschlag:* vorerst eine Karte. `Arenas/Active.luau` wählt fest
      „Kreuzwind“, die Testarena bleibt per Ein-Zeilen-Änderung verfügbar. Rotation und Auswahl kommen später mit
      dem Lobby-Place (U3) und einer zweiten Karte. **Stand 2026-12-16:** Die zweite Karte „Ringmauer“ ist geplant
      (T-046 ff.), Umschalten vorerst manuell, siehe M18.
- [ ] **M10 – Höhe auf der Minimap.** *Vorschlag:* Karten-Umrisse werden nach Höhe abgestuft (höher = heller,
      T-044). Marker von Spielern und Kristallen bleiben ohne Höhe (wie T-030). *Alternative:* Pfeil hoch/runter
      an Markern relativ zur eigenen Höhe (später, falls im Playtest nötig).
- [ ] **M11 – Sichtbarkeit des Randschleiers.** *Vorschlag Blockout:* immer sichtbar, sehr blass (Transparenz
      0,85). *Alternative für die finale Optik (A-010):* nur sichtbar, wenn der Spieler näher als ca. 80 Studs ist
      (clientseitig, eigener Task).

### Arena 2: Ringmauer (neu, 2026-12-16)
Die Tasks T-046 bis T-052 setzen jeweils den **Vorschlag** um. Alle Werte sind Daten in
`src/shared/Data/Arenas/Ringwall.luau`. Begründungen im Abschnitt „Arena 2: Ringmauer (Arbeitsname)“.
- [ ] **M12 – Obergrenze im Labyrinth.** Heute setzt nichts eine Obergrenze durch (T-011 nicht umgesetzt, Randschleier
      nur optisch). *Vorschlag:* Mauern bis `ArenaConfig.MaxHeight` + 20 = 320, darauf ein unsichtbarer, kollidierender
      Deckel als Teil der Karte (Fabian). Wirkt sofort und auch nach T-011, ohne Movement-Änderung. *Alternative A:*
      niedrigere Decke nur für diese Karte (z. B. `MaxHeight` 220 über eine Karten-Überschreibung in `ArenaConfig`).
      Das wäre ein Patrick-Task in `ArenaBounds`/`FlightValidator`, spart 100 Studs Mauerhöhe und macht die Gänge
      weniger schluchtartig. *Alternative B:* sichtbarer Deckel (überdachtes Labyrinth). Nicht empfohlen: dunkel,
      und das Kamera-/Schattenverhalten ändert sich.
- [ ] **M13 – Grundmasse.** *Vorschlag:* 3 Ringe + Aussenmauer, Gang 56, Mauer 16, Tor 40, Boden Y 100 (Rechnung im
      Abschnitt). *Alternativen:* Gang 48 (enger, mehr Wandkontakt bei Haken) oder 64 (Kehrtkurve mit Schwung passt
      fast); 2 Ringe mit grösserem Kern. Nach dem ersten Playtest von T-046 bewerten (Wandkontakte zählen).
- [ ] **M14 – Lage von Hort und Spawn.** *Vorschlag:* Spawn als Balkon im Heimgang (Aussengang), Hort in der
      Hortkammer des Mittelgangs direkt hinter dem Heimtor (Spawn → Hort ≈ 1,8 s). *Alternative:* Hort im Aussengang
      unter dem Spawn. Er wäre sicherer, aber gegnerische Angriffswege würden ≈ 16 s lang (Halbkreis im Aussengang),
      Hort-Angriffe in der Spätphase kaum möglich.
- [ ] **M15 – Spieltempo und gerade Hochwege.** Hort ↔ Hort ≈ 12,8 s am Boden und ≈ 10–11 s oben (Kreuzwind 8,3 s).
      *Vorschlag:* so lassen und im Playtest messen. Gerade Hochwege (Fensterflucht θ 180, Flankenfenster θ 110/250)
      bleiben als schnelle, aber gut sichtbare Route. *Alternative:* Fenster versetzen (reines Labyrinth, noch
      langsamer) oder zusätzliche Tore (schneller, weniger Labyrinth).
- [ ] **M16 – Sackgassen und Fluchtwege.** *Vorschlag:* Jeder Abschnitt hat ≥ 2 Ausgänge. Sackgassen nur als Ecknischen
      ≤ 80 Studs, dort liegt ein Kristall als Belohnung (Heimgang-Ecken an den Grenzriegeln). *Alternative:* keine
      Grenzriegel, der Aussengang läuft ganz herum. Dann gibt es keine Sackgassen, aber eine offene Ringstrasse zum
      gegnerischen Spawn.
- [ ] **M17 – Kristall-Verteilung Ringmauer.** *Vorschlag:* Kern 8, Front-Gänge 14, Heimgang-Ecken 2, Fenster 1 pro
      Hälfte (Kern 32 %). Kein Kristall in der Hortkammer selbst. *Alternative:* weniger im Kern, mehr in den
      Front-Gängen (mehr Labyrinth-Jagd, weniger Mitte-Kampf).
- [ ] **M18 – Standardkarte und Umschalten.** *Vorschlag:* `Active.luau` bleibt auf „Kreuzwind“. Die Ringmauer wird zum
      Testen per Zeile umgestellt. Nach dem ersten Playtest mit 4+ Spielern entscheidet Fabian. Rotation weiterhin mit
      U3 (M9). *Alternative:* Ringmauer sofort Standard, sobald T-046 gemerged ist.
- [ ] **M19 – Thema, Name und Optik der Ringmauer (Mensch).** Fabian hat die Optik vorgegeben (monumentale,
      verwitterte Betonplatten mit Fugen, Moos, Flechten, Ranken, Feuchtespuren). Offen: endgültiger Name, Palette
      (M5), und wie sich das mit dem Thema von Kreuzwind (M4) verträgt; beides gehört in `STYLE.md`. **IP-Hinweis:**
      Hohe, bewachsene Labyrinthmauern sind ein bekanntes Motiv aus Film und Fernsehen. Der ip-checker prüft die
      Entwürfe ausdrücklich auch darauf (Briefs A-012 bis A-014). Bei „mittel“ entscheidet ein Mensch. *Vorschlag:*
      eigene, wiedererkennbare Elemente einplanen (z. B. Torzeichen, Ringfarben, Stosspfeiler), damit die Karte nicht
      nur „Betonmauer mit Efeu“ ist.
- [ ] **M20 – Kamera in engen Gängen (Patrick).** Die Kamera weicht Mauern per Spherecast aus (`FlightCamera`). In
      56 Studs breiten Gängen erwarten wir keine Probleme. An Toren (16 tief) und bei Rücken zur Wand kann sie kurz
      heranziehen. *Vorschlag:* keine Änderung, Beobachtung im Playtest von T-046 (Kriterium dort). Falls es stört:
      Patrick-Task (z. B. weicheres Heranziehen oder Mauern nahe der Kamera ausblenden).
- [ ] **M21 – Licht in tiefen Gängen.** 220 Studs hohe Mauern werfen bei normalem Sonnenstand lange Schatten, die
      Gangböden liegen meist im Schatten (Sonne 60° hoch → Schatten ≈ 127 Studs, Gang 56). *Vorschlag:* später Licht
      pro Karte (Sonne fast senkrecht, aufgehellte Umgebung), zusammen mit A-011. Im Blockout bleibt das Standardlicht.

- [ ] **M22 – Mindestabstand Hort zu Mauer (T-047-Review W1).** Der Hort ist ein kollidierender Quader. Die
      Spalt-Regel (`MinObstacleGap` 25) passt nicht auf ihn: Hortmitte liegt 23 Studs von beiden Mauern, ein Gang
      von 56 Studs neben einem 10 breiten Hort. *Vorschlag (Hauptsession):* Hort-gegen-Mauer-Paare werden geprüft, mit
      eigenem Datenwert `HoardWallMinGap` (Start 15 Studs, Annahme: genug, dass eine Spielfigur seitlich
      vorbeifliegen kann, ohne hängenzubleiben). Erlaubt: Kontakt (≤ `ContactTolerance`) oder Abstand ≥
      `HoardWallMinGap`. Heutiger Abstand Hort↔Mauer ca. 23 Studs, besteht. Umgesetzt in T-047 Runde 2.

### Offene Entscheidungen Kristall-Modus
Die Tasks setzen jeweils den **Vorschlag** um; alle Werte sind Daten und lassen sich ohne Codeänderung
anpassen. Bei abweichender Entscheidung bitte hier abhaken und Wert/Regel eintragen.

- [x] **K-1 Tod mit getragenen Kristallen – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.** Quellen widersprechen sich (verloren vs. zurück zum Fundort;
  unklar, ob der Besieger etwas bekommt).
  *Vorschlag:* Kristalle fallen am Todesort verstreut (Radius 6) und sind für **alle** einsammelbar;
  nach 15 s unaufgesammelt kehren sie an ihren Fundort zurück. Verbindet beide Quellen und belohnt Kämpfe.
- [x] **K-2 Gleichstand bei Zeitablauf – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen; Hort-Schaden kann entscheiden.**
  *Vorschlag:* Sudden Death bis max. 60 s – das nächste Team, das seinen Teamscore erhöht oder den des
  Gegners senkt, gewinnt sofort. Danach immer noch gleich → Unentschieden.
- [x] **K-3 Was zählt beim Abpfiff? – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.** Quellen sagen nur „gehaltene“ Kristalle.
  *Vorschlag:* Teamscore = **nur eingelagerte** Kristalle (Summe aller Horte des Teams). Getragene zählen
  nicht – macht das Einlagern zur Pflicht und die Schlussphase spannend.
- [x] **K-4 Bedeutung der „50“ – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.**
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
- [x] **K-7 Hort-Abwehr – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.** Quelle: „wenige Treffer töten, schneller bei mehreren Gegnern“ – mehrdeutig.
  *Vorschlag:* Hort trifft jeden Gegner in 25 Studs alle 1,0 s mit 25 Schaden (4 Treffer = tot bei 100 HP; setzt voraus, dass Spieler-HP nicht regenerieren, T-031).
  Kein Zusatzbonus pro weiterem Gegner. Spawnschutz wird respektiert. Die Abwehr feuert auch bei leerem Hort.
- [x] **K-8 Respawn – ENTSCHIEDEN (Fabian, 2026-12-15): 10 s Wartezeit (wie im Original laut Recherche), 2 s Spawnschutz.** Ursprünglich ohne Beleg.
  *Vorschlag:* 5 s Wartezeit, Respawn am eigenen Team-Spawn, 2 s Spawnschutz (kein Schaden). Schutz endet
  vorzeitig, wenn der Spieler selbst angreift (erst relevant mit Kick-Kampf).
- [x] **K-9 Matchdauer – ENTSCHIEDEN (Fabian, 2026-12-15): 180 s.** Nur eine Quelle (180 s). *Vorschlag:* 180 s übernehmen, nach Playtests prüfen.
- [x] **K-10 Wächter im Kristall-Modus – ENTSCHIEDEN (Fabian, 2026-12-15): im ersten Wurf keine Wächter.** Quellen sagen nichts.
  *Vorschlag:* Im ersten Wurf keine Wächter. Spätere Option: Ein besiegter Wächter lässt eine Handvoll
  Kristalle fallen (nur wenn K-4 dann Nachschub erlaubt).
- [x] **K-11 Anzahl und Platzierung der Horte – ENTSCHIEDEN (Fabian).**
  Genau ein Hort pro Team, fest platziert nahe am eigenen Team-Spawn und fest dem Team zugeordnet.
  Fremde Horte lassen sich nicht erobern. Karten sind zwischen den Teams gespiegelt (symmetrisch).


### Bodengang / Segelabstieg (neu, 2026-12-14, aus F1)
- [x] **F9 – Einzeltipp vs. Doppeltipp auf der Sprung-Taste.** **Entschieden (Patrick, Freigabe 2026-12-14):** Der erste Tipp
      wirkt sofort wie gewohnt, es gibt keine Verzögerung. Am Boden springt man also schon beim ersten Tipp, der
      zweite Tipp hebt dann aus dem Sprung heraus ab. Im Flug steigt man beim ersten Tipp kurz (≈ 1–3 Studs), bevor
      der Segelabstieg beginnt. Alternative: Die Einzelfunktion wartet das Zeitfenster ab (dann reagiert *jeder*
      Sprung 0,3 s verzögert) – nicht empfohlen.
- [x] **F10 – Steuern im Segelabstieg?** **Entschieden (Patrick):** lenkbar; W = Sturzflug (schneller und steiler),
      S = Anbremsen bis auf ein Minimum, A/D lenken, Details in „Steuerung im Segelabstieg“. Steigen/Sinken-Eingaben
      (Leertaste halten, Strg) wirken im Segelabstieg nicht (Annahme).
- [x] **F22 – Schwung beim Aufsetzen.** **Entschieden (Patrick):** Der waagrechte Schwung bleibt beim Landen
      erhalten und baut sich am Boden ab (`Walk.OverspeedDecel`), das Abwärtstempo wird verworfen. Umsetzung T-105.
- [x] **F23 – Vollbremsung stetig.** **Entschieden (Patrick, Freigabe 2026-12-14):** Die Vollbremsung ist eine starke, aber stetige
      Verzögerung (240 Studs/s²), kein Sofort-Stopp. Beispiel: Aus 60 Studs/s steht man nach 0,25 s (ca. 7,5 Studs
      Bremsweg), aus vollem Schub (110) nach ca. 0,46 s (ca. 25 Studs). Sie vernichtet den gesamten Schwung.
      Alternative: feste Bremszeit unabhängig vom Tempo (aus Schub dann ein härterer Ruck).
- [x] **F24 – Kehre als Impuls.** **Entschieden (Patrick, Freigabe 2026-12-14):** Die Kehre dreht die Flugrichtung in 0,2 s um
      180°, der Betrag des Tempos bleibt. Beispiel: Man fliegt mit 60 nach Norden, drückt R und fliegt 0,2 s später
      mit 60 nach Süden – ohne abzubremsen. Das ist der Sinn des Manövers, deshalb eine Ausnahme vom Prüfwert.
      Schwung-Modell: Der Überschuss über 60 schrumpft dabei wie bei einer normalen 180°-Kurve um 61 %
      (mit 85 rein → ca. 70 raus), damit die Kehre kein Trick zum Umgehen der Kurvenkosten ist.
      Alternative: Kehre dreht nur Blick + Charakter, das Tempo baut sich über die normale Rampe um (dauert dann ca. 0,7 s).
- [x] **F25 – Impuls-Start, weiches Ende bei Schub/Haken.** **Entschieden (Patrick, Freigabe 2026-12-14):** Schub und Haken
      setzen ihr Tempo sofort (Impuls), am Ende geht es weich zurück. Schub läuft über die normale Rampe des
      Zustands aus; der Haken hat eine eigene, schnellere Auslauf-Verzögerung (`Dash.EndDecel` 450 Studs/s²), damit
      er kurz und knackig bleibt. Beispiel: Haken nach rechts – man ist sofort mit 140 unterwegs, nach 0,2 s läuft es
      in ca. 0,3 s aus; Gesamtweg ca. 50 statt bisher 28 Studs. Nach einem Schub am Boden rollt man ca. 1 s mit
      Überschuss-Tempo aus. Schwung-Modell: Beide kehren zum vorherigen Schwung-Tempo zurück (nicht auf 60), bauen
      aber keinen neuen auf; der Schub hebt auf max(110, Schwung + 15). Alternative: auch der Start mit kurzer Rampe
      (Ausweichen würde sich träger anfühlen).
- [x] **F26 – Trägheit am Boden.** **Entschieden (Patrick, Freigabe 2026-12-14):** Laufen braucht 0,25 s bis zum vollen Tempo,
      Anhalten 0,2 s; ein Richtungswechsel um 180° dauert dadurch ca. 0,5 s. Beispiel: Man läuft nach vorne, drückt
      S und rutscht kurz weiter, bevor man zurückläuft. Gilt auch in der Luft nach einem normalen Sprung. Wird im
      ersten Playtest getunt; Alternative: Richtungswechsel schneller als Anfahren (eigene Rate).
- [x] **F19 – Segeln ohne Eingabe.** **Entschieden (Patrick, Freigabe 2026-12-14):** Ohne W/S gleitet man mit 20 Studs/s in
      Blickrichtung vorwärts, wie ein Gleitschirm. Beispiel: Man klinkt sich in 100 Studs Höhe aus, lässt alle
      Tasten los und gleitet in einer flachen Bahn ca. 160 Studs weit in Blickrichtung, bevor man landet. Mit S
      kommt man fast senkrecht herunter. Alternative: Ohne Eingabe bleibt man waagrecht stehen und sinkt senkrecht.
- [x] **F20 – S bremst auch das Sinken.** **Entschieden (Patrick, Freigabe 2026-12-14):** S senkt das Sinktempo von 12 auf 6 Studs/s.
      Beispiel: Man will auf einer kleinen Plattform landen, hält S und schwebt langsam und kontrolliert darauf.
      Alternative: S bremst nur waagrecht, das Sinktempo bleibt 12.
- [x] **F21 – Sturz-Winkel fest.** **Entschieden (Patrick, Freigabe 2026-12-14):** Der Sturzflug geht immer im gleichen Winkel
      (ca. 40°) nach vorne-unten, egal wohin man mit der Kamera nach oben/unten schaut; die Kamera bestimmt nur
      die Himmelsrichtung. Beispiel: Man schaut auf ein Ziel tief unten und hält W – man stürzt im 40°-Winkel,
      nicht senkrecht. Wer steiler will, nutzt den Flug. Alternative: Der Winkel folgt der Kamera-Neigung.
- [x] **F11 – Manöver ausserhalb des Flugs.** **Entschieden (Patrick):** Schub und Haken gehen auch im Bodengang.
      **Ebenfalls entschieden (Freigabe 2026-12-14):** (a) Schub und Haken gehen auch im Segelabstieg, horizontal, man sinkt dabei
      weiter und bleibt im Segelabstieg. (b) Am Boden und im Segelabstieg sind Schub und Haken nur horizontal und
      ändern den Zustand nicht (kein Abheben durch Schub). (c) Die Kehre geht überall (dreht nur Charakter + Kamera).
      Präzisiert in T-006: im Segelabstieg dreht nur die Kamera, am Boden dreht der Charakter mit.
      (d) Die Vollbremsung geht nur im Flug.
- [x] **F12 – Kamera am Boden.** **Entschieden (Patrick, Freigabe 2026-12-14):** dieselbe Schulterkamera mit gleichem Abstand in
      allen Zuständen. Laufrichtung folgt nur der horizontalen Kamerarichtung (Neigung egal). Alternative:
      näherer Abstand am Boden (wäre ein eigener kleiner Task).
- [x] **F13 – Doppeltipp auf Controller und Touch.** **Entschieden (Patrick):** gleiche Logik wie die Leertaste –
      Controller: A doppelt; Touch: unser Sprung-/„hoch“-Button doppelt. Kein eigener Flug-Button.
- [x] **F14 – Spawn-Zustand.** **Entschieden (Patrick):** Spawn im Bodengang (`States.StartState = "Ground"`).
- [x] **F15 – Schaden/Knockback je Zustand.** **Entschieden (Patrick, Freigabe 2026-12-14):** Ein Treffer ändert den Zustand nicht
      direkt. Wirft ein Knockback einen Spieler am Boden hoch oder über eine Kante, greift automatisch das
      Auffangen (F16b) und er segelt herunter; im Flug bleibt er im Flug und wird nur weggestossen. Ergänzt durch
      das Schwung-Modell: Ein Treffer nimmt immer den gesamten Überschuss (K3). Wird im Kampf-Feature final
      festgelegt; im Flug-Feature gibt es noch keine Treffer.
- [x] **F16 – Weitere Übergänge.** **Entschieden (Patrick, Freigabe 2026-12-14):** (a) **Einmal** Leertaste
      (bzw. A / „hoch“) im Segelabstieg oder Sturzflug → sofort zurück in den Flug, mit Schwung (geändert, vorher
      Doppeltipp); Sperrzeit `Descent.ExitLockTime` nach Eintritt, siehe „Doppeltipp-Kollision“. (b) freier
      Fall im Bodengang mit Bodenabstand ≥ 8 Studs → automatisch Segelabstieg („Auffangen“). (b) begrenzt
      auch die Fallgeschwindigkeit, was die Server-Prüfung (T-012) einfacher macht. Alternative zu (b):
      normaler Fall, Spieler muss selbst abheben.
- [x] **F17 – Abgrund / kein Boden.** Was passiert unter der Absturzgrenze (`ArenaConfig.MinHeight`)?
      **Entschieden (Freigabe 2026-12-14):** Server setzt den Spieler auf einen Spawnpunkt zurück, ohne Tod. Alternative: Tod/Respawn
      (würde getragene Objekte fallen lassen – Modus-Thema, Fabian). Hängt an der Arena-Gestaltung (F7).
      Zurückgesetzt wird an den eigenen Team-Spawn (`MatchService.moveToSpawn`). Getragene Kristalle: F32 (entschieden, fallen wie beim Tod).
- [x] **F18 – Tempo-Modifikator überall?** **Entschieden (Freigabe 2026-12-14):** Er skaliert alle Tempi
      **und alle Schwung-Grenzen** (Grundtempo, Lauftempo, Segel-Horizontaltempo, Schwung-Deckel, Sturz-Höchsttempo,
      Schub, Haken, absolutes Höchsttempo). Sprunghöhe und Segel-Sinkrate bleiben gleich. Beispiel: Ein Kristallträger
      mit Faktor 0,5 fliegt 30, hält Schwung bis höchstens 42,5 und stürzt höchstens mit 50 – er kann den Abzug
      durch Schwung nicht umgehen.

### Schwung-Modell (neu, 2026-12-14)
- [x] **F27 – Schwung entsteht nur aus Höhe.** **Entschieden (Patrick, Freigabe 2026-12-14):** Überschuss über Grundtempo gibt es
      nur durch Höhenverlust (Sturzflug, im Flug nach unten fliegen). Schub und Haken heben nur kurz an. Beispiel:
      Wer viermal hintereinander Schub drückt, ist danach wieder bei 60. Wer 80 Studs tief stürzt, fliegt danach
      ca. 5 s lang mit 85 → 60 weiter.
- [x] **F28 – Steigen kostet zuerst Schwung.** **Entschieden (Patrick, Freigabe 2026-12-14):** Beim Steigen wird zuerst der
      Überschuss in Höhe umgewandelt; ohne Überschuss steigt man wie bisher kostenlos mit Grundtempo. Beispiel: Mit 85
      kann man ohne Tempoverlust unter 60 etwa 45 Studs „gratis“ hochziehen ((85² − 60²) / 80) und hat dann
      wieder 60. Danach steigt man normal weiter.
- [x] **F29 – Loslassen = Ausgleiten mit Schwung.** **Entschieden (Patrick, geändert bei Freigabe 2026-12-14):**
      Lässt man im Flug alle Tasten los, gleitet man in der bisherigen Richtung weiter und bremst nur langsam ab:
      Überschuss mit `Momentum.IdleExcessDecay` (10 Studs/s², doppelt so schnell wie mit W gehalten – Halten bleibt
      die bessere Technik), danach das Grundtempo mit `Move.CoastDecel` (20 Studs/s²) bis zum Schweben.
      Beispiel: Aus 60 losgelassen gleitet man ca. 3 s und ca. 90 Studs weit aus; aus 85 ca. 5,5 s und ca. 270 Studs.
      Schnelles Anhalten: Vollbremsung (X, 0,25 s) oder Gegenrichtung drücken (S bremst mit der normalen Rate,
      60 → 0 in ca. 0,35 s). **Bewusste Änderung** gegenüber T-002 („W loslassen → < 1 Stud/s in 0,7 s“), umgesetzt
      in T-106. Anfänger-Komfort: Die Vollbremsung wird im Onboarding/HUD früh erklärt (Hinweis für UI/Tutorial
      später); die Randzone fängt Ausgleiten ab.
- [x] **F30 – Kurven kosten Schwung, Bremse vernichtet ihn.** **Entschieden (Patrick, Freigabe 2026-12-14):** Pro 90° Kurve gehen
      ca. 38 % des Überschusses verloren, bei Überschuss sind die Kurven etwas weiter (Radius bei 85 ≈ 42 Studs statt
      ≈ 21 Studs bei 60). Unter Grundtempo bleiben Kurven so eng wie bisher. Beispiel: Mit 85 um eine Säule
      kurven kostet ca. 10 Studs/s; eine Kehrtwende kostet den Grossteil des Überschusses.
- [x] **F31 – Sturz-Ausklinken als Lerntechnik.** **Entschieden (Freigabe 2026-12-14, angepasst):** Lässt man im
      Sturzflug W los, segelt man mit 60 Studs/s² Abbau zurück (Schwung weg); klinkt man sich stattdessen mit
      **einem** Tipp auf Leertaste (A / „hoch“) aus, behält man ihn im Flug. Das ist gewollt die wichtigste lernbare Technik.

### Doppeltipp-Kollision (entschieden, 2026-12-14)
Problem: Flug → Segelabstieg braucht einen Doppeltipp, Segelabstieg → Flug jetzt nur einen Tipp. Ein dritter Tipp
(Gewohnheit, schnelles Hämmern, Tastenprellen) würde sofort wieder ausklinken. **Lösung:**
1. Nach jedem Eintritt in den Segelabstieg (Einklappen **und** Auffangen) ignoriert der Segelabstieg Tipps für
   `Descent.ExitLockTime` = **0,35 s** (etwas länger als das Doppeltipp-Fenster 0,3 s, damit ein Dreifach-Tipp
   innerhalb des Fensters nichts auslöst).
2. Ausgelöst wird nur durch ein **neues Drücken** (Taste geht runter); der noch gehaltene zweite Tipp des Doppeltipps
   zählt nicht.
3. Nach dem Ausklinken gilt die Taste im Flug wieder als „Steigen“, solange sie gehalten wird; der Doppeltipp-Zähler
   startet mit dem Ausklinken neu (das Ausklink-Tippen ist nicht der erste Tipp eines neuen Doppeltipps).
   **Hinweis 2026-12-16:** T-102 A1 (Orchestrator, Bestätigung Patrick offen) legt fest, dass der Ausklink-Tipp
   **nicht** steigen lässt, bis die Taste losgelassen wird (`SuppressAscendUntilRelease`). Das widerspricht dem ersten
   Halbsatz von Punkt 3. Im Code umgesetzt ist A1; welche Fassung gilt, entscheidet Patrick.
Beispiel: Man tippt dreimal schnell – Tipp 1 und 2 klappen ein, Tipp 3 (nach 0,2 s) wird ignoriert, man segelt.
Ein bewusster Tipp 0,5 s später klinkt aus.

### Abgleich Flug ↔ Kristall-Modus (2026-12-14)
Stand: Fabians T-015–T-018 sind gemerged (Remotes, Testarena, Match, Respawn). Festgelegte Schnittstellen:
- **Remotes:** Flug-Remotes kommen in das bestehende `src/shared/Remotes.luau` (Muster: Feld in `RemotesMap` +
  Eintrag im Literal). Neu durch T-012: `MovementCorrection` (Server → Client, CFrame + Grund).
- **Spieler versetzen:** Server-Code versetzt Spieler über `ServerTeleport.teleport` (T-012), damit Server-Prüfung
  und Client-Schwung zurückgesetzt werden. **Entschieden (Fabian, 2026-12-15):** T-012 ersetzt in Fabians
  `MatchService.moveToSpawn` die Zeile `character:PivotTo(...)` durch `ServerTeleport.teleport(player, ...)`
  (ausdrückliche Erlaubnis für diese eine Zeile in `src/server/Match/`). Neuer Server-Code versetzt Spieler nur
  noch über `ServerTeleport`.
- **Spawn:** Team-Spawns der Testarena sind begehbare Plattformen in der Luft (20 × 20 Studs, F33); Spieler stehen
  dort im Bodengang (F14).
- **Tempo-Abzug:** Der Kristall-Modus setzt den Trage-Abzug serverseitig über `SpeedModifiers.SetModifier(player,
  "CrystalCarry", CrystalMode.getSpeedMultiplier(n))` (T-014). Attribut `FlightSpeedMultiplier` liest der Client.
  **Entschieden (Fabian, 2026-12-15):** T-020 (Owner Patrick) ist darauf umgeschnitten – nur dieser Server-Aufruf
  bei jeder Änderung von `CarriedCrystals`, abhängig von T-014. Der früher geplante client-seitige Mechanismus und
  die Übergangslösung über `Humanoid.WalkSpeed` entfallen.
- **Grenzen:** `ArenaConfig` = Flug-Grenzen (Rückdruck, Absturzgrenze); `TestArena.Bounds` = Spielbereich des Modus
  (Kristalle, Drops, Minimap). Bounds liegen innerhalb der Flug-Grenzen.
- **Attribute für UI:** `BoostEnergy`, `IsBoosting`, `IsDashing`, `MovementState` setzt der Client – sie sind nur
  lokal sichtbar (nicht beim Server, nicht bei anderen Spielern). `FlightSpeedMultiplier` setzt der Server (für alle sichtbar).
  Ergänzung T-013: Für Effekte, die andere sehen sollen, meldet der Client seinen Effekt-Zustand über das neue Remote
  `MovementFxState`; der Server spiegelt ihn als Attribute am Character (für alle sichtbar, rein kosmetisch, nie Grundlage
  für Spiellogik).
- **Kristall-Pickup bei hohem Tempo:** Höchsttempo des Clients ist 150 Studs/s (`Momentum.AbsoluteMaxSpeed`, gilt
  für alles inkl. Haken und Schub auf Schwung); der Server toleriert bis 187,5 Studs/s. Fabians Segment-Abstandstest
  (T-019) muss deshalb Segmente bis 187,5 × Prüfintervall (+ Toleranz) normal auswerten – bei 10 Hz also mindestens
  ca. 19 Studs, aus denselben Config-Werten abgeleitet, nicht fest codiert. Nach Teleports (`ServerTeleport.Teleported`,
  Respawn, Korrektur) wird der Segment-Start neu gesetzt. Kurven sind unkritisch: Bei 85 Studs/s (Radius ≈ 42 Studs)
  weicht ein 15-Studs-Segment höchstens ≈ 0,7 Studs vom echten Bogen ab – deutlich unter dem Einsammel-Radius von 4.
  Stand 2026-12-15: Die Grenze in `CrystalField` rechnet noch mit `Dash.Speed` (140 × 1,25 × 0,1 s + 10 ≈ 27,5 Studs
  bei 10 Hz) – reicht, wird aber auf `Momentum.AbsoluteMaxSpeed` umgestellt (150 × 1,25 × 0,1 s + 10 ≈ 28,75 Studs),
  Test auf 150 Studs/s (T-032). Segment-Reset bei `ServerTeleport.Teleported`: T-033 (nach T-012).
  Der Tempo-Multiplikator (T-014) wird dabei bewusst **nicht** eingerechnet (höhere Grenze = kein verpasster Pickup;
  Teleports erkennt T-012).

- [x] **F32 – Absturz mit getragenen Kristallen.** F17 setzt Abgestürzte ohne Tod an den **eigenen** Team-Spawn.
      Der Hort steht nur 30 Studs neben dem Spawn – ein Träger könnte sich absichtlich fallen lassen, um mit allen
      Kristallen nach Hause „teleportiert“ zu werden.
      **Entschieden (Fabian, 2026-12-15) – Vorschlag 1:** Beim Absturz (Signal `FlightValidator.FellOut`, T-012)
      fallen die getragenen Kristalle wie beim Tod (T-023): Drop an der letzten Position, geklemmt auf
      `TestArena.Bounds`. Der Spieler wird weiter ohne Tod zurückgesetzt. Begründung: kein Heimweg-Exploit, kein
      zusätzlicher Strafen-Respawn. Verworfen: Absturz = Tod. Umsetzung: T-033.
- [x] **F33 – Spawn-Plattform.** Die Team-Spawns (10 × 10 Studs) sind die einzige Fläche in Spawn-Höhe; wer sie
      verlässt, wird nach ca. 8 Studs Fall aufgefangen und segelt (gewollt). Reicht 10 × 10 zum Stehen für 4 Spieler
      gleichzeitig (Spawnschutz, Überlappung)?
      **Entschieden (Fabian, 2026-12-15):** auf 20 × 20 Studs vergrössern (`TestArena.SpawnMarkerSize`). Umsetzung: T-032.
- [x] **F34 – Taste für Halte-Interaktionen (Einlagern).** Ein `ProximityPrompt` nutzt standardmässig E bzw.
      Controller-X – beides ist für den Kampf reserviert. Ausserdem: Wer im Flug alle Tasten loslässt, gleitet aus
      (F29) und verlässt die 12-Studs-Einlagerzone in unter 1 s.
      **Entschieden (Fabian, 2026-12-15):** Prompt-Taste **G** (Tastatur) bzw. **Steuerkreuz oben** (Controller), Werte
      in `InputConfig` (`Keyboard.Interact`, `Gamepad.Interact`; Tabelle „Steuerung pro Plattform“). Einlagerzone
      bleibt vorerst 12 Studs; der Prompt bekommt den Hinweis „Zum Einlagern abbremsen“. Nach dem ersten Playtest
      mit Bodengang/Schwung neu bewerten (Zonengrösse). Umsetzung: T-032. Die übrige Tastenbelegung bleibt offen (F4).

### UI & Menüs (entschieden, 2026-12-15)
Grundlage: `docs/research/game-ui-und-menues.md`. Entschieden von Fabian:
- **U1 – Lock-on: ja.** Der Kampf bekommt eine Zielaufschaltung (passt zu „Lock-on-basiert“ unter Kampf, K1–K3).
- **U2 – Zielen über Lock-on** (Fabian, 2026-12-15; geändert auf Vorschlag von Patrick in PR #33). Zielen über
  Lock-on mit automatischer Zielwahl (Bildmitte/Distanz) und Zielwechsel per Flick; die Ziel-Icons am Rand zeigen
  Gegner außerhalb des Bildes und sind auf Touch zusätzlich antippbar. Details legt das Kampf-Feature fest (Patrick).
  Grund: Antippen am Rand zieht den Blick vom Kampf weg und verdeckt auf dem Handy das Bild.
  - Startvorschlag Belegung (Kampf-Feature entscheidet): Lock Q/Mittelklick, Controller R3, Touch Lock-Button;
    Wechsel per Mausrad/Wechsel-Taste, rechter Stick kurz schnippen, Wisch über den Lock-Button.
  - Hilfen bei 1vX (siehe „Kampf – Ideen für später“): Hinweis, wer mich angreift; optional Lock springt bei
    Treffer auf den Angreifer; Randsymbol blinkt bei Treffern von außerhalb des Bildes.
  - Eigenes Layout und eigene Optik.
- **U3 – Eigener Lobby-Place.** Die Lobby (Charakterwahl, Matchsuche, später Shop/Fortschritt) läuft in einem eigenen
  Place, das Match in einem Arena-Place, Wechsel per Teleport. Offen für den planner: Reihenfolge (Lobby-Place erst
  nach spielbarem Kampf?), Datenübergabe Lobby → Match (Team, Charakter) und Testbarkeit des Match-Place in Studio
  ohne Lobby.

Neu offen (planner, 2026-12-15, Game-UI im Match). Die Tasks setzen jeweils den **Vorschlag** um; alles sind Datenwerte.
- [x] **U4 – Bedienung der Punktetafel – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.** *Vorschlag:* Tab **halten** (Tastatur), Steuerkreuz unten **halten**
      (Controller), Tipp auf die Teamscores **umschalten** (Touch). Alternative: überall Umschalten statt Halten.
      Select/View-Taste am Controller wird gemieden (Roblox nutzt sie für UI-Navigation). Gesamtbelegung bleibt F4.
- [x] **U5 – Regel „Bester Spieler“ – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.** *Vorschlag:* Punkte = Eingelagert × 1 + aus gegnerischem Hort Herausgeschlagen × 1
      + K.O. × 2 (ab Kampf). Kandidaten: nur Siegerteam (wie in der Recherche), bei Unentschieden alle. Gleichstand:
      mehr Eingelagert, dann weniger Tode. 0 Punkte → kein bester Spieler. (Entschieden: Herausschlagen zählt gleich viel
      wie Einlagern; bei Unentschieden kommen alle in Frage.)
- [x] **U6 – Lebensleisten über anderen Spielern – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.** *Vorschlag:* über Teammitgliedern ja, bei voller HP ausgeblendet;
      über Gegnern nein (Schalter `ShowEnemyHealth`, endgültig im Kampf-Feature mit Patrick, weil es Lock-on/Fokus
      beeinflusst).
- [x] **U7 – Roblox-Standard-UI abschalten – ENTSCHIEDEN (Fabian, 2026-12-15): Vorschlag übernommen.** *Vorschlag:* Standard-Lebensanzeige und Standard-Spielerliste aus, weil
      eigene UI dasselbe zeigt und Tab sonst doppelt belegt ist. Melden/Stummschalten bleibt über das Roblox-Menü (Esc)
      erreichbar. Bitte bestätigen.

### Kampf (Leitplanken, 2026-12-14)
- [ ] **K1 – Schadensbonus durch Tempo?** Vorschlag: keiner, höchstens klein (z. B. +10 % Knockback ab Schwung-Deckel).
      Schwung soll Positionierung und Initiative verbessern, nicht Schaden. Entscheidung im Kampf-Feature.
- [ ] **K2 – Tempo-Verhalten des Lock-on-Anflugs.** Offene Schnittstelle: festes Anflug-Tempo oder vorhandener
      Überschuss wird genutzt/verbraucht? Muss über die Schwung-Logik (T-104/T-106) laufen und die Grenzen
      (absolutes Höchsttempo 150) einhalten.
- [ ] **K3 – Treffer/Kick und Schwung.** Annahme: Treffer setzen den Überschuss auf 0, der eigene Kick halbiert ihn
      (Werte `HitExcessFactor`/`KickExcessFactor` liegen schon in der Config). Umsetzung im Kampf-Feature.
- **Leitplanke Treffer-Erkennung (aus T-124, 2026-12-17):** Ab T-124 kollidieren die sichtbaren Körperteile mit nichts
      (eigene Kollisionsgruppe, nur der HumanoidRootPart trägt die Welt-Kollision). Kick-Treffer dürfen darum nicht auf
      `Touched` beruhen, sondern laufen über eine eigene Hitbox (Overlap-Abfrage/Raycast mit eigenen Params, die die
      Körper-Gruppe treffen können). Die gepostete Gliedmasse ist nur Optik, die Trefferzone ist Daten.

## Offene Bestätigungen (Patrick)
Stand 2026-12-16. Diese Movement-Entscheidungen hat der Orchestrator vorläufig getroffen. Sie sind so umgesetzt bzw.
geplant und im GDD eingetragen. Bitte abhaken oder Änderung notieren. Die Kürzel (A1, W2, K5 …) sind Review-Punkte
aus der jeweiligen Task-Datei, nicht die Kampf-Entscheidungen K1–K3 dieses GDD.

**T-102 Segelabstieg**
- [ ] A1: Der Ausklink-Tipp lässt nicht steigen, bis die Taste losgelassen wird. Widerspricht Punkt 3 unter
      „Doppeltipp-Kollision“, siehe dort.

**T-106 Schwung-Modell**
- [ ] W2: Kein Zugewinn beim Ausgleiten; Höhe → Tempo nur mit W/A/S/D-Eingabe und echtem Höhenverlust.
- [ ] W3: S bremst Überschuss im Flug mit 171 Studs/s² (Schwelle `BrakeAngleDegrees` 120°).
- [ ] W4: Leertaste und Strg wirken ohne W/A/S/D nur vertikal, kein Gewinn aus Sinken.
- [ ] W5: Kurven-Prüfwert 11,7 statt 15,5; Ausklink-Prüfwert bezogen auf den Moment des Ausklinkens.
- [ ] K1: Diagonale W + Leertaste auf 60 gedeckelt.

**T-103 Sturzflug/Anbremsen (F31)**
- [ ] Ausklinken übernimmt das Sturz-Tempo bis 100 als Überschuss in den Flug.
- [ ] W loslassen im Sturz: Schwung geht mit `RecoverRate` 60 verloren.
- [ ] Rückkehr nach Segel-Schub ≈ 1,5 s statt 1,2 s (`RecoverRate` 60).

**T-006 Bremse/Kehre**
- [ ] Annahme 5: Eine Kehre während eines Schubs beendet den Schub.
- [ ] Annahme 8: Gehaltenes X bremst auch den Abheb-Sprung.

**T-007 Haken**
- [ ] K2: Im Segelabstieg pausiert die Gleitbewegung während des Haken-Impulses.
- [ ] Kein Haken während Vollbremsung oder Kehre; eine Kehre beendet den Haken.

**T-011 Arena-Grenzen**
- [ ] Rückdruck linear bis 360 Studs/s², nur seitlich und oben.
- [ ] Ausflug-Deckel √(A · (W² − s²) / W).
- [ ] `ReturnSpeed` 8 Studs/s (im Playtest gegen 15 vergleichen).
- [ ] K4: Am Rand keine Kurvenkosten.
- [ ] Höchster Wert für den Sprung-Zähler: in der Regel ≤ 450, an der Ecke ≤ 509 Studs/s².

**T-009/T-010 Touch**
- [ ] Mobil nur Querformat (`StarterGui.ScreenOrientation = LandscapeSensor`). Betrifft Fabians HUD und
      widerspricht der UI-Leitlinie „quer und hochkant prüfen“; braucht zusätzlich Fabians Zustimmung.
