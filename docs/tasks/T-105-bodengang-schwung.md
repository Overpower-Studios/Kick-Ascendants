# T-105: Bodengang mit Schwung (Trägheit, Lande-Schwung, Boden-Überschuss)

- **Status:** freigegeben
- **Owner:** Patrick
- **Branch:** feature/T-105-bodengang-schwung
- **Abhängig von:** T-103 (Sturzflug zum Testen der Landung; bringt T-101/T-102/T-104/T-106 mit)
- **GDD-Abschnitt:** docs/design/GDD.md#oberstes-bewegungsprinzip-schwung-bleibt-erhalten-entschieden-patrick-2026-12-14

## Ziel
Auch am Boden ist die Bewegung schwungbasiert: Anlaufen, Anhalten und Richtungswechsel haben Trägheit, und wer
mit Tempo landet (aus Segeln, Sturzflug, Fall oder Flug), behält seinen waagrechten Schwung und läuft aus.

## Umfang
- **Waagrechtes Boden-Tempo über die Schwung-Logik (T-104)** statt über die Roblox-Laufbewegung (`Humanoid:Move`
  aus T-101 wird ersetzt). Der Humanoid bleibt im normalen Zustand und zuständig für Schwerkraft, Springen,
  Treppen/Stufen und Bodenkontakt. Technischer Weg wählt der implementer (Vorschlag: `LinearVelocity` mit
  `VelocityConstraintMode.Plane` in der Waagrechten, vertikal frei) und dokumentiert ihn unter „Umsetzung“,
  inkl. Verhalten an Stufen/Rampen.
- **Trägheit:** Ziel = Eingaberichtung (horizontal, kamerarelativ) × `Walk.Speed`; Rate `Walk.Speed / Walk.AccelTime`
  beim Beschleunigen und bei Richtungswechseln, `Walk.Speed / Walk.DecelTime` ohne Eingabe (Annahme GDD F26).
  Gilt auch in der Luft nach einem normalen Sprung.
- **Überschuss-Tempo:** Liegt das waagrechte Tempo über `Walk.Speed` (nach Landung, Flug → Bodengang, Boden-Schub/
  -Haken), baut es sich mit `Walk.OverspeedDecel` ab; die Eingabe lenkt dabei weiter (Betrag sinkt, Richtung folgt
  mit der normalen Rate).
- **Landen** (entschieden GDD F22): Beim Wechsel `Descent`/Fall/`Flight` → `Ground` bleibt der waagrechte Anteil von
  `currentVelocity` erhalten, der Abwärtsanteil wird verworfen (als Impuls markiert, kein Zurückprallen).
- **Abheben:** der waagrechte Boden-Schwung geht unverändert in den Flug über (prüfen, dass T-101 das mit der
  neuen Boden-Logik weiter tut).
- **Schnittstelle für T-004/T-007:** waagrechter Impuls am Boden (Tempo + Richtung + Dauer), danach Abbau über
  `Walk.OverspeedDecel` bzw. eine übergebene Auslauf-Rate.
- Tempo-Modifikator (T-014) später: Ziel `Walk.Speed` muss an einer Stelle multiplizierbar sein.
- Neue Config-Werte (shared, im PR erwähnen): `Walk.AccelTime`, `Walk.DecelTime`, `Walk.OverspeedDecel`.
- **Nicht** Teil dieses Tasks: Ausrutschen/Rutsch-Animationen, Boden-Schub/-Haken selbst (T-004/T-007).

## Betroffene Dateien (geplant)
- `src/client/Movement/GroundMovement.luau` (neu)
- `src/client/Movement/FlightController.luau`
- `src/client/Movement/MovementState.luau`
- `src/shared/Data/FlightConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar; Baseplate, eine Treppe/Rampe, 60-Studs-Turm)
- [ ] W am Boden: 16 ±1 Studs/s nach 0,25 ±0,05 s; Loslassen: < 0,5 Studs/s nach 0,2 ±0,05 s. Sprung-Zähler bleibt 0.
- [ ] W gehalten, dann S: Spieler läuft kurz weiter, kehrt stetig um, nach 0,5 ±0,1 s 16 Studs/s rückwärts; Zähler 0.
- [ ] Normaler Sprung mit W: waagrechtes Tempo bleibt in der Luft erhalten (16 ±1), Richtungswechsel in der Luft mit derselben Trägheit.
- [ ] Treppe und Rampe hinauf/hinunter laufen funktioniert wie zuvor (kein Hängenbleiben, kein Abheben an Kanten).
- [ ] Landung aus vollem Sturzflug (100 Studs/s bei 40° → 77 waagrecht): Zustand `Ground`, kein Zurückprallen > 1 Stud, waagrechtes Tempo im ersten Frame am Boden ≥ 72 Studs/s, danach stetiger Abbau auf 16 ±1 Studs/s in 0,6 ±0,1 s (W gehalten) bzw. auf < 0,5 in 0,8 ±0,15 s (ohne Eingabe: Überschuss-Abbau bis 16, dann `DecelTime`). Am Boden entsteht kein dauerhafter Schwung (Boden ist nicht die Schwung-Bühne). Zähler 0 (Abwärts-Verwerfen ist Impuls).
- [ ] Landung aus dem Segeln: waagrechtes Tempo im ersten Frame ≈ 20 ±2, dann Abbau auf Lauftempo.
- [ ] Doppeltipp im Flug mit 60 Studs/s knapp über dem Boden (< 8 Studs): man fällt, landet und rutscht mit stetigem Abbau aus; kein Tempo-Sprung beim Wechsel.
- [ ] Abheben aus vollem Lauf: im Flug zunächst ≈ 16 Studs/s waagrecht (plus Abheb-Sprung), kein Stopp.
- [ ] Vom Turm laufen: Auffangen (T-102) mit stetigem Übergang, Zähler 0.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte (alle Tuning)
| Wert | Start | Quelle |
|---|---|---|
| Walk.AccelTime | 0,25 s (≙ 64 Studs/s²) | Planner (GDD F26) |
| Walk.DecelTime | 0,2 s (≙ 80 Studs/s²) | Planner (GDD F26) |
| Walk.OverspeedDecel | 100 Studs/s² | Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
Stand: umgesetzt, **nicht im Studio getestet** (Vorgabe: kein Studio-MCP). Verifiziert nur statisch und per `rojo build` (fehlerfrei). Alle Akzeptanzkriterien oben sind deshalb **bewusst nicht abgehakt**; sie müssen im manuellen Playtest nach der Prüfanleitung unten bestätigt werden.

### Geänderte Dateien
- `src/client/Movement/GroundMovement.luau` (neu): waagrechtes Boden-Tempo, Traegheit, Ueberschuss-Abbau, Impuls-Schnittstelle.
- `src/client/Movement/MovementState.luau`: `setState` ruft `GroundMovement.Enter/Exit`; `groundStep` macht nur noch den Sprung (`Humanoid:Move` entfernt); `Reset`/`Start`; Overlay zeigt "Boden-Soll".
- `src/client/Movement/FlightController.luau`: neue Funktion `ReportGroundAccel(accel, isImpulse)` (Sprung-Zaehler zaehlt auch am Boden); Ground-Zweig in `step` setzt `accel` nicht mehr auf 0; `SetActive(false)` setzt `accel` zurueck.
- `src/client/Movement/FlightDebugTools.luau`: Messung (Numpad 4/1/3) nutzt am Boden das Soll-Tempo von GroundMovement; Numpad 6/7 am Boden = waagrechter Impuls (`GroundMovement.ApplyImpulse`, 85 Studs/s) zum Simulieren einer Landung.
- `src/shared/Data/FlightConfig.luau` (shared): `Walk.AccelTime` 0,25 / `Walk.DecelTime` 0,2 / `Walk.OverspeedDecel` 100 plus Assert (> 0).

### Technischer Weg
- Eigene `LinearVelocity` (Attachment `GroundAttachment`, Modus **Plane**, Achsen X/Z, Welt, MaxForce = `Physics.LinearMaxForce`) am HumanoidRootPart, nur in `Ground` aktiv. Die Vertikale ist frei: Schwerkraft, Sprung, Treppen (Humanoid-Stufenlogik) und Rampen bleiben beim Humanoid.
- Damit Humanoid-Antrieb und Constraint nicht gegeneinander arbeiten, bekommt der Humanoid pro Frame `Move(Richtung des Soll-Tempos)` und `WalkSpeed = Soll-Tempo` (mind. 0,1 im Stand, damit er sich zur Eingabe dreht). Massgeblich ist die Constraint; der Humanoid liefert Blickrichtung und Lauf-Animation.
- Eintritt `Ground`: waagrechter Anteil von `AssemblyLinearVelocity` (von `SetActive(false)` gesetzt, Landung: Abwaertsanteil schon verworfen) wird Soll-Tempo, Frame als Impuls markiert (Zaehler 0). Ablauf pro Frame: `moveToward(Soll, Eingabe x Walk.Speed, Rate)`, Rate = `Speed/AccelTime` mit, `Speed/DecelTime` ohne Eingabe; liegt das Tempo ueber `Walk.Speed`, wird der Betrag zusaetzlich auf `max(Walk.Speed, Tempo - OverspeedDecel*dt)` begrenzt (Richtung folgt der Eingabe ueber die Rampe). Danach Klemme `Momentum.ClampAbsolute`.
- Abheben nutzt weiter die Ist-Geschwindigkeit (T-101 unveraendert), `Exit` schaltet die Constraint ab.
- Schnittstelle T-004/T-007: `GroundMovement.ApplyImpulse(velocity)`, `GroundMovement.SetImpulse(speed, direction?, duration, endRate?)` (haelt `duration` s, danach Abbau mit `endRate` oder `OverspeedDecel`). Tempo-Modifikator T-014: [ÜBERHOLT durch T-014: `GroundMovement.SetSpeedMultiplier` existiert nicht mehr; der Bodengang liest `SpeedScale.WalkSpeed()` (Client-Modul `SpeedScale`, Attribut `FlightSpeedMultiplier`)].

### Annahmen (konservativ, bitte bestaetigen)
1. Nach Impuls/Landung baut sich der Betrag mit 100 Studs/s^2 bis `Walk.Speed` ab, auch **in der Luft** (normaler Sprung): Luft-Schwung gibt es nicht, weder Gewinn noch Halten.
2. Die Eingabe lenkt bei Ueberschuss ueber die normale Rampenrate (64 Studs/s^2); bei hohem Tempo drehen sich die Richtung deshalb traege (77 Studs/s: ca. 0,8 rad/s), der Betrag faellt aber ohnehin in ca. 0,6 s auf Lauftempo.
3. Kein Aufbau von Schwung am Boden. Einziger Weg zu Tempo > `Walk.Speed` sind Impulse (Landung, spaeter Boden-Schub/-Haken).
4. Kollision/Wand (Review Runde 1): blockiert, wenn das Ist in Bewegungsrichtung laenger als `Walk.BlockedTime` um mehr als `Walk.BlockedSpeedGap` unter dem Soll liegt; dann wird das Soll auf Ist + `Walk.BlockedSpeedGap` begrenzt (nur nach unten, Freigabe mit Hysterese bei halber Lücke). Die Constraint-Kraft ist auf `AssemblyMass x Walk.MaxForce` begrenzt. Impulse (ApplyImpulse/SetImpulse) setzen das Ist zusaetzlich physisch sofort, da die Constraint kraftbegrenzt ist.
5. Die Humanoid-Werte `WalkSpeed`/`MoveDirection` werden pro Frame ueberschrieben (Nebeneffekt: Lauf-Animation skaliert mit dem Soll-Tempo).

### Exploit-Ueberlegungen
- **Hüpfen/Landen zum Tempo-Halten:** Ein normaler Sprung bleibt in `Ground`, es gibt kein Landungs-Ereignis, das Tempo gewaehrt. Der Abbau laeuft in der Luft weiter. Kein Gewinn.
- **Landen und sofort wieder Abheben (Doppeltipp):** Der Ueberschuss sinkt am Boden mit 100 Studs/s^2, im Flug dagegen langsam (5-10). Wer 77 Studs/s landet und sofort abhebt, hat hoechstens soviel Ueberschuss wie beim Ausklinken ohne Landung, nie mehr. Je Frame am Boden gehen ca. 1,7 Studs/s verloren: Landen ist strikt verlustbehaftet.
- **Tempo aus nichts:** am Boden ohne Impuls nicht moeglich (Ziel immer <= `Walk.Speed` x Multiplikator). Eintritt uebernimmt nur vorhandene Ist-Geschwindigkeit, begrenzt durch `Momentum.AbsoluteMaxSpeed`; Y wird verworfen, kann also keine Hoehe in Tempo tauschen.
- **Offen (Restrisiko):** Plattform-/Beschleunigungs-Effekte der Physik (bewegliche Plattformen, Trampoline) koennen die Ist-Geschwindigkeit beim Eintritt erhoehen; das gibt es noch nicht im Spiel, `AbsoluteMaxSpeed` begrenzt es.
- **Tempo-Multiplikator (T-014):** skaliert nur das Ziel, nicht den Ueberschuss.

### Prüfanleitung (Studio-Playtest, Overlay an; Baseplate + Treppe + Rampe + 60-Studs-Turm)
Zaehler zuruecksetzen mit `P`. Messung: `Numpad 4` druecken ("scharf"), dann Eingabe wechseln; Output zeigt Zeiten (Soll-Tempo, am Boden von GroundMovement).
1. **Anlaufen/Anhalten:** Numpad 4, dann W halten: Tempo erreicht 16 ±1 nach 0,25 ±0,05 s. W loslassen (Numpad 4 erneut vorher): < 0,5 nach 0,2 ±0,05 s. Overlay "Sprünge" bleibt 0.
2. **Umkehr:** W halten, Numpad 4, dann S: Tempo faellt stetig durch 0, nach 0,5 ±0,1 s 16 rueckwaerts. Zaehler 0.
3. **Sprung:** W halten, Leertaste: waagrechtes Tempo in der Luft 16 ±1 (Overlay "Horizontal"); in der Luft S druecken: Umkehr mit derselben Traegheit (0,5 s). Hoehe laut Output (T-101) 7,2 ±1.
4. **Treppe/Rampe:** hoch und runter laufen, auch schraeg und mit W gehalten bis in die Stufe: kein Haengenbleiben, kein Abheben an Kanten. Danach direkt nach Numpad 6 (85) die Treppe hinauf: der Impuls bremst an den Stufen ab (nach ca. 0,15 s wird das Soll auf Ist + `Walk.BlockedSpeedGap` begrenzt), kein Klemmen.
4b. **Wand/Kleben:** in der Luft (Sprung) mit W gegen eine senkrechte Wand: man rutscht ab, bleibt nicht kleben. Am Boden mit W gegen die Wand: nach ca. 0,15 s zeigt "Boden-Soll" im Overlay ca. Ist + 8 (`Walk.BlockedSpeedGap`); von der Wand weglaufen setzt sofort mit normaler Rampe an. Gegen einen Gegner/losen Teil laufen: er wird mit begrenzter Kraft (nicht mit Soll-Tempo) geschoben. Laufanimation und "Boden-Soll" bleiben dabei ruhig (kein Saegezahn: das Soll haelt bei Ist + BlockedSpeedGap).
5. **Landung aus Sturz:** Turm hoch, Doppeltipp (Flug), Doppeltipp (Segeln), W halten (Sturz auf 100 bei 40° = ca. 77 waagrecht) bis zum Boden, ohne W loszulassen: Zustand `Ground`, Overlay "Horizontal" im ersten Frame >= 72, danach Abbau auf 16 ±1 in 0,6 ±0,1 s; kein Zurueckprallen > 1 Stud. Wiederholen ohne Eingabe nach der Landung: < 0,5 in 0,8 ±0,15 s. Zaehler 0. Im Uebergangs-Output (Descent -> Ground) duerfen Soll und Ist in den ersten 0,1 s um hoechstens ca. 2 Studs/s auseinanderlaufen (keine Tempo-Delle durch Humanoid-Zustandswechsel).
6. **Landung aus Segeln:** im Segelabstieg landen: erstes Frame ca. 20 ±2, dann Abbau auf Lauftempo.
7. **Schnelltest ohne Turm:** am Boden Numpad 6 (Impuls 85 in Blickrichtung) mit/ohne W: Abbau wie in 5 (mit W 85 -> 16 in 0,69 s; ohne W 0,89 s), Zaehler 0 (Impuls geflaggt). Numpad 6 und 7 starten am Boden selbst die Messung ("Impuls"); der Output zeigt "Boden: t(Tempo <= 17)" (Abbau auf Lauftempo) und t(Tempo < 0,5). Numpad 6 und 7 geben am Boden denselben waagrechten Betrag 85.
8. **Doppeltipp knapp ueber Boden:** im Flug mit 60 Studs/s auf < 8 Studs Hoehe Doppeltipp: man faellt, landet, rutscht mit stetigem Abbau aus (100 Studs/s^2); kein Tempo-Sprung.
9. **Abheben aus vollem Lauf:** W halten, Doppeltipp: im Flug zunaechst ca. 16 waagrecht (plus Hop), kein Stopp.
10. **Vom Turm laufen:** Auffangen (T-102) mit stetigem Uebergang, Zaehler 0.
11. **Tuning-Fall OverspeedDecel:** in `FlightConfig` kurz `Walk.OverspeedDecel = 40` setzen (Assert verlangt MaxForce > Wert, sonst MaxForce erhoehen), Numpad 6 mit W: Abbau 85 -> 16 in (85-16)/40 = ca. 1,7 s (statt 0,69 s); Werte danach zuruecksetzen.
12. Sitzen/Ragdoll: Constraint aus solange `SeatPart` gesetzt ist oder der Humanoid nicht laeuft/springt/faellt (nur statisch geprueft, im Spiel noch nicht vorhanden).
13. Console: keine Errors/Warnings (insbesondere keine Meldung zu `GroundMovement` oder `LinearVelocity`).

### Ergebnis pro Kriterium
Alle zehn Kriterien plus Console: **nicht geprueft** (kein Studio). Rojo-Build fehlerfrei; Logik statisch gegen die Rechenbeispiele geprueft (16 in 0,25 s, Umkehr 0,5 s, 77 -> 16 in 0,61 s, ohne Eingabe 0,61 + 0,2 s).

### Nachbesserung nach Review Runde 1
1. Ueberschuss-Abbau: Betrag und Richtung getrennt (`rotateToward` mit Winkelschritt `walk/AccelTime*dt/Tempo`, Betrag `max(walk, Tempo - Rate*dt)`), `Walk.OverspeedDecel` und `endRate` aus `SetImpulse` gelten jetzt unabhaengig von den Rampen-Raten; Pruefschritt 11 (OverspeedDecel = 40).
2. Eigener Wert `Walk.MaxForce` (Kraft pro Masse, Assert), Blockade-Rueckfuehrung des Soll auf das Ist (`Walk.BlockedSpeedGap`/`BlockedTime`); Impulse setzen das Ist physisch sofort, weil die Constraint kraftbegrenzt ist. Pruefschritte 4/4b.
3. `FlightDebugTools`: Messung am Boden mit `Walk.Speed - 1` und Stopp < 0,5 (plus "Ueberschuss abgebaut"), Uebergangs-Aufzeichnung mit Boden-Soll und waagrechtem Ist (Auswertung Lauftempo/< 0,5), Numpad 6/7 am Boden starten die Messung.
4. Schritt 7: 0,89 s. 5. Numpad 7 am Boden: Blick waagrecht normiert, dann x 85. 6. Constraint aus bei `SeatPart` oder Zustand ausser Running/RunningNoPhysics/Jumping/Freefall/Landed/GettingUp; bewegliche Plattformen als Notiz fuer den Planner. 7. Overlay zeigt am Boden die echte Beschleunigung.
Weiterhin **nicht im Studio getestet**; rojo build fehlerfrei. Offenes Risiko: ob `GettingUp` nach `SetActive(false)` im Spiel kurz auftritt (dann bleibt die Constraint an, harmlos) und ob 150 pro Masse an Setzstufen reicht (Tuning `Walk.MaxForce`).

### Nachbesserung nach Review Runde 2
1. Zweig "kein Lauf-Zustand": Humanoid bekommt weiter `WalkSpeed` und `Move(Eingabe)` (Klettern/Schwimmen); der Zustandstest wird im ersten Frame nach `Enter` (`impulsePending`) uebersprungen, und `PlatformStanding` gilt als erlaubt, solange `PlatformStand == false` ist; beides unabhaengig von der Heartbeat-Reihenfolge. Pruefschritt 5 ergaenzt.
2. Blockade ohne Saegezahn: nach `BlockedTime` wird das Soll auf `Ist + BlockedSpeedGap` begrenzt (statt auf das Ist) und bleibt begrenzt, solange die Luecke ueber dem halben `BlockedSpeedGap` liegt (Hysterese `BLOCKED_RELEASE_FACTOR`). Weiter nicht im Studio getestet; rojo build fehlerfrei.

### Hinweise für den PR-Text (shared)
- `src/shared/Data/FlightConfig.luau`: neu `Walk.AccelTime`, `Walk.DecelTime`, `Walk.OverspeedDecel`, `Walk.MaxForce` (150 Studs/s^2 pro Masse; Kraftgrenze der Boden-Constraint = AssemblyMass x Wert), `Walk.BlockedSpeedGap` (8), `Walk.BlockedTime` (0,15) plus Asserts; keine bestehenden Werte geaendert.


## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- Server-Plausibilitaet (T-012): Boden-Tempo kann bis `Momentum.AbsoluteMaxSpeed` (150) nach einer Landung liegen; Boden-Grenzwerte dort nicht auf `Walk.Speed` festnageln.
- T-004/T-007: Boden-Schub/-Haken sollen `GroundMovement.SetImpulse` nutzen; T-014: `GroundMovement.SetSpeedMultiplier` (ÜBERHOLT durch T-014, ersetzt durch `SpeedScale.WalkSpeed()`).
- Bewegliche Plattformen (Soll ist weltbezogen, schiebt Spieler von fahrenden Plattformen) und Sitze/Ragdoll-Rueckkehr sind nur grob behandelt (Constraint aus bei Sitz/Nicht-Lauf-Zustand); bei Einfuehrung beweglicher Plattformen eigener Task.

## Review
<!-- reviewer -->
### Review Runde 1 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG**

Geprüft: `git diff eeec5e8..79dc00a` (alle 6 Dateien), statisch gegen Task, CLAUDE.md und GDD (F22, F26, „Schwung bleibt erhalten“);
`rojo build` fehlerfrei. Kein Studio-Playtest (Vorgabe), daher kein Kriterium abschliessend bestätigt.

#### Akzeptanzkriterien
| # | Kriterium | Ergebnis | Begründung |
|---|---|---|---|
| 1 | Anlaufen 16 in 0,25 s / Stopp < 0,5 in 0,2 s, Zähler 0 | nicht prüfbar (rechnerisch erfüllt) | Rate 16/0,25 = 64, 16/0,2 = 80; max. 80 Studs/s² << `MaxSmoothAcceleration` 600. Ob die Physik dem Soll folgt, zeigt nur der Playtest. |
| 2 | Umkehr W→S 0,5 s | nicht prüfbar (rechnerisch erfüllt) | 32 / 64 = 0,5 s, stetig durch 0. |
| 3 | Sprung: Tempo in der Luft 16, gleiche Trägheit | nicht prüfbar (logisch erfüllt) | Normaler Sprung bleibt in `Ground`, Constraint wirkt nur in X/Z. |
| 4 | Treppe/Rampe ohne Hängenbleiben/Abheben | nicht prüfbar, **Risiko** | siehe Mangel 2 (MaxForce 1e6 gegen Setzstufe/Wand). |
| 5 | Landung aus Sturz: ≥ 72 im ersten Frame, 0,6 s mit W / 0,8 s ohne | nicht prüfbar (rechnerisch erfüllt) | `landFromDescent` setzt waagrechtes Ist = 77, `Enter` übernimmt es; Abbau 61/100 = 0,61 s, ohne Eingabe + 0,2 s = 0,81 s. Das Werkzeug misst es aber falsch (Mangel 3). |
| 6 | Landung aus Segeln ≈ 20 | nicht prüfbar (logisch erfüllt) | Segel-Tempo 20 wird beim Aufsetzen übernommen. |
| 7 | Doppeltipp knapp über Boden, stetiger Abbau | nicht prüfbar (logisch erfüllt) | `landOnGround` → `SetActive(false)` setzt Ist = Soll, `Enter` übernimmt X/Z; Abbau auch in der Luft mit 100. |
| 8 | Abheben aus vollem Lauf ≈ 16 + Hop | nicht prüfbar (logisch erfüllt) | `takeoff` unverändert (Ist-Geschwindigkeit), `Exit` schaltet die Constraint im selben Frame ab. |
| 9 | Vom Turm laufen, Auffangen stetig | nicht prüfbar (logisch erfüllt) | `enterDescent(true)` nimmt das Ist; `SetActive(true)` und `Exit` im selben Frame. |
| 10 | Console ohne Errors/Warnings | nicht prüfbar | Build fehlerfrei, statisch keine offensichtlichen Laufzeitfehler. |

Unverändert geblieben (statisch bestätigt): Flug-Schritt im FlightController (A1, W2–W5, K1), nur ergänzt um `accel`-Reset in `SetActive(false)`
und den Ground-Zweig; `tryExitDescent` / T-103-Ausklink-Übergang unverändert. Ownership eingehalten (nur `src/client/Movement/` +
`src/shared/Data/`, shared im PR-Hinweis erwähnt). `--!strict`, keine deprecated APIs, keine neuen Remotes, Server unberührt. Instanzen werden
bei Respawn/Tod (`Reset` über `onSession` und `CharacterRemoving`) zerstört; die zwei Modul-Verbindungen bestehen bewusst einmal pro Modul
(kein Leak). Exploits: kein Tempo aus nichts, Hüpfen und Landen+Abheben ohne Gewinn, Wand-Kontakt baut kein Tempo über dem Ziel auf (über
`Walk.Speed` nur durch Impulse, Abbau läuft auch an der Wand weiter). Scope: `SetSpeedMultiplier` ist etwas mehr als verlangt, aber klein
und vom Task vorbereitet – kein Mangel. IP: keine Original-Namen oder -Inhalte.

#### Mängel
**Wichtig**
1. `src/client/Movement/GroundMovement.luau:179-193` – Der Überschuss-Abbau läuft nicht mit `Walk.OverspeedDecel`, sondern mit
   `max(OverspeedDecel, Rampenrate)`: `moveToward(velocity, direction*walk, rate*dt)` verkürzt den Betrag schon selbst um 64 (mit W) bzw.
   80 Studs/s² (ohne Eingabe). Die Klemme `speed - OverspeedDecel*dt` greift nur, wenn sie stärker ist. Mit dem Startwert 100 stimmt das
   zufällig, aber jeder Tuning-Wert `OverspeedDecel < 80` und jede `endRate < 64/80` aus `SetImpulse` (Schnittstelle T-004/T-007, z. B. ein
   langer Auslauf nach Boden-Haken) wird stillschweigend ignoriert. Das widerspricht dem Umfang („baut sich mit `Walk.OverspeedDecel` ab …
   Betrag sinkt, Richtung folgt mit der normalen Rate“) und dem Doku-Kommentar von `SetImpulse`. Lösung: im Überschuss-Regime Betrag und
   Richtung trennen – Betrag `max(walk, speed - decel*dt)`, Richtung per Drehung zur Eingabe mit Winkelschritt aus der normalen Rate
   (`rate*dt / speed`), ohne Eingabe Richtung halten; erst unter `walk` die Vektor-Rampe. Prüfanleitung um einen Fall mit
   `OverspeedDecel = 40` ergänzen (Abbau 61/40 ≈ 1,5 s).
2. `src/client/Movement/GroundMovement.luau:114` (mit Annahme 4) – Die Boden-Constraint nutzt `Physics.LinearMaxForce` = 1 000 000, und
   das Soll wird nie an das Ist gekoppelt. Läuft oder springt man mit W gegen eine Wand oder eine Setzstufe, drückt die Constraint mit
   bis zu 1e6 in die Fläche. Die Reibung daraus übersteigt das Gewicht des Charakters um ein Vielfaches. Risiken: „an der Wand kleben“ (in
   der Luft mit W gegen eine Wand), Hängenbleiben an Treppen (Kriterium 4) und unbegrenztes Schieben loser Teile oder anderer Spieler mit
   Soll-Tempo (4v4-Balance, nach einer Landung bis 150 Studs/s). Im Flug fehlt der Humanoid-Bodenkontakt, dort stellte sich die Frage nicht.
   Lösung: eigener Wert `Walk.MaxForce` (z. B. Charaktermasse × `Walk.Speed / Walk.AccelTime` × Sicherheitsfaktor, oder
   `ForceLimitMode.PerAxis` mit `MaxPlanarAxesForce`), zusätzlich das Soll in Kontakt-Richtung auf das Ist zurückführen, wenn das Ist
   dauerhaft deutlich darunter liegt. Prüfanleitung ergänzen: „in der Luft mit W gegen eine Wand springen – man rutscht ab, bleibt nicht
   kleben“ und „Treppe mit 16 und direkt nach Numpad 6 (85) hinauf“.
3. `src/client/Movement/FlightDebugTools.luau:67-68, 293, 535` – Die Prüfwerkzeuge liefern für den Bodengang falsche Auswertungen. Die
   Prüfanleitung („Output zeigt Zeiten“) ist damit nicht tauglich:
   - Messung (Numpad 4): `reachSpeed = Move.BaseSpeed - 2` = **58** → am Boden immer „nie“; `STOP_SPEED` = 1 statt Kriterium < 0,5.
   - Übergangs-Aufzeichnung (Descent → Ground, Kriterien 5–7): nutzt `FlightController.GetVelocity()`, am Boden = 0 → „erster Frame 0,0
     (0 %)“, „Tempo < 1: 0,00 s“; die Spalte „Ist“ ist der 3D-Betrag (inkl. Vertikale).
   - Numpad 6 (Schritt 7) startet keine Messung und ist kein Eingabewechsel, die Abbauzeiten sind also gar nicht messbar.
   Lösung: Ziel- und Stopp-Schwellen je Zustand (am Boden `Walk.Speed - 1` und 0,5, als Konstanten bzw. Config); in der
   Übergangs-Aufzeichnung am Boden `GroundMovement.GetVelocity()` als Soll und waagrechtes Ist ausgeben, Auswertung „Zeit bis 16 ±1 / bis
   < 0,5“; Numpad 6 am Boden startet `startMeasurement("Impuls", true)`. Prüfanleitung entsprechend anpassen.

**Kosmetisch**
4. `docs/tasks/T-105-bodengang-schwung.md`, Prüfanleitung Schritt 7 – „ohne W ca. 0,86 s“ ist falsch: (85−16)/100 + 16/80 = 0,69 + 0,2 =
   **0,89 s**.
5. `src/client/Movement/FlightDebugTools.luau:586-588` – Numpad 7 (mit Neigung) am Boden: `horizontalVector(look*85)` verkürzt den Impuls auf
   85·cos(Neigung); der Kommentar „Neigung wird ignoriert“ trifft nicht zu. Richtung waagrecht normieren, dann × `TestMomentumSpeed`.
6. `src/client/Movement/GroundMovement.luau:145-153` – Sitzen (`Humanoid.Sit`/Seat), `Physics`-/`Ragdoll`-Zustände und bewegliche
   Plattformen werden nicht berücksichtigt: die Welt-Constraint würde einen Sitz mitziehen bzw. den Spieler von einer fahrenden Plattform
   schieben. Gibt es im Spiel noch nicht; mindestens bei `SeatPart ~= nil` Constraint aus, den Rest als Notiz für den Planner.
7. `src/client/Movement/FlightController.luau:179-187` – Das Overlay zeigt im Bodengang weiter Beschleunigung 0 (fester Wert), obwohl
   `ReportGroundAccel` jetzt `current.accel` setzt; `current.accel` übergeben.

Auflagen nach Behebung: manueller Studio-Playtest aller zehn Kriterien mit korrigierten Werkzeugen, insbesondere Kriterium 4 und die
Wand-Prüfung aus Mangel 2.

### Review Runde 2 (2026-12-15)
Urteil: **ÄNDERUNGEN NÖTIG** (ein wichtiger Mangel, kleine Korrektur)

Geprüft: `git diff 1a79d6a..2bb1174` (GroundMovement, FlightDebugTools, FlightController, FlightConfig, Task-Datei), statisch; `rojo build`
fehlerfrei. Weiterhin kein Studio-Playtest, daher alle Kriterien „nicht prüfbar“; rechnerisch weiter erfüllt (16 in 0,25 s, Umkehr 0,5 s,
77 → 16 in 0,61 s, ohne Eingabe 0,81 s, Prüfschritt 11: 69/40 ≈ 1,7 s korrekt).

#### Mängel aus Runde 1
| # | Ergebnis | Begründung |
|---|---|---|
| 1 Überschuss-Abbau | behoben | Betrag `max(walk, speed - rate*dt)` und Richtung (`rotateToward`, Winkelschritt `walk/AccelTime*dt/speed`) getrennt; `OverspeedDecel`/`endRate` gelten jetzt auch unter 64/80. Gegenrichtung mit stabiler Drehseite abgefangen. |
| 2 MaxForce/Wand | behoben (Restrisiko Playtest) | `MaxForce = AssemblyMass × 150`: Wandreibung (µ ≈ 0,3 → ≈ 45 × Masse) liegt klar unter der Schwerkraft (196 × Masse) → kein Kleben; Assert MaxForce > alle Boden-Raten. Blockade: Soll folgt dem Ist nur nach unten, als Impuls markiert, kein „aufgeladenes“ Tempo hinter Hindernissen. |
| 3 Prüfwerkzeuge | behoben | Messung am Boden mit `Walk.Speed − 1`, Stopp < 0,5, „Überschuss abgebaut“; Übergangs-Aufzeichnung mit Boden-Soll und waagrechtem Ist; Numpad 6/7 starten die Messung. |
| 4 Schritt 7 | behoben | 0,89 s. |
| 5 Numpad 7 | behoben | erst waagrecht normiert, dann × 85. |
| 6 Sitz/Ragdoll | behoben, aber siehe neuer Mangel 1 | `SeatPart` oder Zustand ausserhalb der Liste → Constraint aus, Soll = Ist. |
| 7 Overlay-Beschleunigung | behoben | `current.accel`. |

Zusätzlich geprüft:
- **Impulse setzen das Ist physisch** (`GroundMovement.luau:250-253`): kein neues Exploit-Risiko – der Client besitzt seinen Charakter ohnehin,
  Schutz kann nur die Server-Plausibilität (T-012) leisten; die Aufrufer sind lokale Module, Werte sind endlich und auf `AbsoluteMaxSpeed`
  geklemmt. Zähler: der Frame ist als Impuls markiert. Beim Landen (`Enter`) wird nur das ohnehin übernommene Ist zurückgeschrieben – harmlos.
- **Blockade:** keine Tempo-Gewinne, kein Kleben; Held-Impuls (`SetImpulse`) setzt `blockedTime` zurück, drückt aber nur mit begrenzter Kraft.
- **Unverändert:** Flug-Schritt (A1, W2–W5, K1) nur Overlay-Argument geändert; `Descent.luau`, `MovementState.luau` und der
  T-103-Ausklink-Übergang in dieser Runde unberührt. Ownership/strict/keine Remotes weiter eingehalten. Neue shared-Werte im PR-Hinweis erwähnt.
- Prüfschritte 4, 4b, 7, 11, 12 tauglich und rechnerisch korrekt (12 ist nur statisch prüfbar, korrekt so vermerkt).

#### Neue Mängel
**Wichtig**
1. `src/client/Movement/GroundMovement.luau:188-199` – Der Zweig „kein Lauf-Zustand“ füttert den Humanoid nicht mehr (`Move`/`WalkSpeed`
   fehlen), und `PlatformStanding` steht nicht in `ALLOWED_STATES`. Folgen:
   a) **Landen:** `SetActive(false)` schaltet `PlatformStand` erst im Landeframe ab; der Humanoid-Zustand wechselt erst im nächsten
      Physikschritt. Läuft `step` im selben Heartbeat nach `watchStep` (Reihenfolge der Heartbeat-Verbindungen ist nicht garantiert), liefert
      `GetState()` noch `PlatformStanding` → Constraint aus, Lande-Impuls verworfen. Im folgenden Physikschritt bremst der Humanoid-Antrieb
      ungebremst Richtung `WalkSpeed` 16 (von `Exit` beim Abheben) mit der alten `MoveDirection`; danach rechnet das Soll von 77 weiter, das
      Ist liegt darunter → Tempo-Delle, Nachschieben durch die Constraint, ggf. Blockade-Rückfall. Gefährdet Kriterien 5–7 („stetiger Abbau“).
   b) **Klettern/Schwimmen:** in `Climbing`/`Swimming` bekommt der Humanoid keine Eingabe mehr (bis Runde 1 rief `Humanoid:Move` jeder Frame
      auf) → an Leitern/Truss kein Hochklettern mehr möglich (Regression ggü. T-101, sobald solche Teile in eine Map kommen).
   Lösung: im Zweig weiter `currentHumanoid.WalkSpeed = Walk.Speed × Multiplikator` und `currentHumanoid:Move(inputDirection(), false)`
   setzen; `PlatformStanding` als erlaubt behandeln, solange `humanoid.PlatformStand == false` (Übergangsframe), oder den Zustandstest im
   Frame mit `impulsePending` (direkt nach `Enter`) überspringen. Prüfanleitung Schritt 5: im Übergangs-Output prüfen, dass Soll und Ist in
   den ersten 0,1 s nicht um mehr als ca. 2 Studs/s auseinanderlaufen.

**Kosmetisch**
2. `src/client/Movement/GroundMovement.luau:254-270` – Mit W schräg/frontal gegen eine Wand entsteht ein Sägezahn: Soll fällt nach 0,15 s aufs
   Ist, rampt mit 64 wieder hoch, ab 8 Studs/s Lücke nach weiteren 0,15 s erneut zurück. `WalkSpeed` und damit die Laufanimation flackern; beim
   schrägen Entlangrutschen schwankt das Tangentialtempo leicht. Spielerisch harmlos (kein Gewinn); bei Bedarf nur die Komponente in
   Kontaktrichtung zurückführen oder das Soll auf `Ist + BlockedSpeedGap` begrenzen statt auf das Ist. Prüfschritt 4b um „Animation ruhig“
   ergänzen, falls gewünscht.

Auflagen nach Behebung: manueller Studio-Playtest aller zehn Kriterien plus Prüfschritte 4b und 11; Bestätigung der Annahmen 1–5 durch Patrick.

### Review Runde 3 (2026-12-15)
Urteil: **FREIGEGEBEN** (mit Auflagen)

Geprüft: `git diff 0f56eb1..eb0e9d6` (nur `GroundMovement.luau` und Task-Datei), statisch; `rojo build` fehlerfrei. Weiterhin kein Studio-Playtest.

#### Mängel aus Runde 2
| # | Ergebnis | Begründung |
|---|---|---|
| 1 Nicht-Lauf-Zweig / PlatformStanding | behoben | Zweig setzt weiter `WalkSpeed = Walk.Speed × Multiplikator` und `Move(inputDirection())` (Klettern/Schwimmen wieder bedienbar). Zustandstest entfällt im ersten Frame nach `Enter` (`impulsePending`) und bei `PlatformStanding` mit `PlatformStand == false` – unabhängig von der Heartbeat-Reihenfolge. `SeatPart` wird davon getrennt weiter geprüft, ein Impuls im Sitz schaltet die Constraint also nicht ein. Lande-Impuls wird im ersten Frame physisch geschrieben (Soll = Ist), keine Delle mehr aus diesem Pfad. |
| 2 Sägezahn an der Wand | behoben | Nach `BlockedTime` Begrenzung auf `max(along, 0) + BlockedSpeedGap`; frontal gegen die Wand pendelt sich das Soll ruhig bei 8 ein (Rampe hebt, Begrenzung senkt im selben Frame, Änderung ≈ 0). Hysterese: Freigabe erst bei Lücke ≤ 4. Kein Tempo-Gewinn beim Loslösen (höchstens Ist + 8, Kraft begrenzt), kein Kleben (Reibung ≈ 45 × Masse < Schwerkraft). An Stufen wirkt die Begrenzung praktisch nicht (Ist + 8 ≥ Lauftempo). Begrenzung wird nur geflaggt, nicht physisch geschrieben (Reihenfolge `if isImpulse … elseif` korrekt). |

**`BLOCKED_RELEASE_FACTOR = 0.5` – Magic Number?** Nein im Sinne von CLAUDE.md: benannte, kommentierte Modulkonstante der Regel-Logik
(Hysterese-Anteil, relativ zum Config-Wert `Walk.BlockedSpeedGap`), gleiche Kategorie wie `MIN_WALK_SPEED` oder `VERTICAL_AXIS_LIMIT` in
`Momentum`. Kein Balancing-Wert, der getunt werden soll. Soll er doch getunt werden, gehört er als `Walk.BlockedReleaseFactor` nach
`FlightConfig` (siehe Kosmetisch 2).

**Regressionen:** keine gefunden. Flug-Schritt (A1, W2–W5, K1), `Descent`, `MovementState`, T-103-Ausklink-Übergang in dieser Runde unberührt;
Ownership, `--!strict`, keine Remotes, Aufräumen bei Respawn unverändert korrekt.

#### Akzeptanzkriterien
Alle zehn: **nicht prüfbar** ohne Studio; rechnerisch bzw. logisch erfüllt (siehe Runde 1/2). Kriterium 4 (Treppe/Rampe) bleibt das
Haupt-Risiko der Plane-Constraint und muss im Playtest bestätigt werden.

#### Mängel
**Kosmetisch** (blockieren nicht)
1. `docs/tasks/T-105-bodengang-schwung.md` Prüfschritt 4 („Soll folgt nach ca. 0,15 s dem Ist“) und 4b („zeigt ‚Boden-Soll‘ (nahezu) das Ist“)
   sowie Kommentar `src/client/Movement/GroundMovement.luau:266-267` („folgt das Soll dem Ist“) beschreiben noch Runde 2: jetzt gilt
   Soll = Ist + `Walk.BlockedSpeedGap` (frontal an der Wand ≈ 8). Beim nächsten Anfassen angleichen.
2. `src/client/Movement/GroundMovement.luau:42` – `BLOCKED_RELEASE_FACTOR` bei Bedarf als Tuning-Wert nach `FlightConfig.Walk` verschieben.

#### Auflagen
- Manueller Studio-Playtest aller zehn Kriterien plus Prüfschritte 4b, 5 (Soll/Ist-Abstand in den ersten 0,1 s), 7 und 11 vor dem Merge;
  Ergebnis in der Task-Datei nachtragen.
- Patrick bestätigt die Annahmen 1–5 (Abschnitt „Annahmen“) und die neuen Werte `Walk.MaxForce`/`BlockedSpeedGap`/`BlockedTime`.
- PR-Text erwähnt die shared-Änderungen an `FlightConfig.luau` (vorbereitet unter „Hinweise für den PR-Text“).
