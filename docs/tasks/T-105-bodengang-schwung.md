# T-105: Bodengang mit Schwung (Trägheit, Lande-Schwung, Boden-Überschuss)

- **Status:** umgesetzt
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
- Schnittstelle T-004/T-007: `GroundMovement.ApplyImpulse(velocity)`, `GroundMovement.SetImpulse(speed, direction?, duration, endRate?)` (haelt `duration` s, danach Abbau mit `endRate` oder `OverspeedDecel`). Tempo-Modifikator T-014: `GroundMovement.SetSpeedMultiplier(m)` multipliziert das Ziel `Walk.Speed` an genau einer Stelle (Untergrenze `SpeedModifier.MinMultiplier`).

### Annahmen (konservativ, bitte bestaetigen)
1. Nach Impuls/Landung baut sich der Betrag mit 100 Studs/s^2 bis `Walk.Speed` ab, auch **in der Luft** (normaler Sprung): Luft-Schwung gibt es nicht, weder Gewinn noch Halten.
2. Die Eingabe lenkt bei Ueberschuss ueber die normale Rampenrate (64 Studs/s^2); bei hohem Tempo drehen sich die Richtung deshalb traege (77 Studs/s: ca. 0,8 rad/s), der Betrag faellt aber ohnehin in ca. 0,6 s auf Lauftempo.
3. Kein Aufbau von Schwung am Boden. Einziger Weg zu Tempo > `Walk.Speed` sind Impulse (Landung, spaeter Boden-Schub/-Haken).
4. Kollision/Wand: das Soll-Tempo wird nicht an das Ist-Tempo zurueckgesetzt (laeuft man gegen eine Wand, baut sich das Soll normal ab). Abheben nimmt die Ist-Geschwindigkeit, ein Wand-Stopp wird also nicht in den Flug "mitgenommen".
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
4. **Treppe/Rampe:** hoch und runter laufen, auch schraeg: kein Haengenbleiben, kein Abheben an Kanten. (Hauptrisiko der Plane-Constraint; bei Problemen bitte melden.)
5. **Landung aus Sturz:** Turm hoch, Doppeltipp (Flug), Doppeltipp (Segeln), W halten (Sturz auf 100 bei 40° = ca. 77 waagrecht) bis zum Boden, ohne W loszulassen: Zustand `Ground`, Overlay "Horizontal" im ersten Frame >= 72, danach Abbau auf 16 ±1 in 0,6 ±0,1 s; kein Zurueckprallen > 1 Stud. Wiederholen ohne Eingabe nach der Landung: < 0,5 in 0,8 ±0,15 s. Zaehler 0.
6. **Landung aus Segeln:** im Segelabstieg landen: erstes Frame ca. 20 ±2, dann Abbau auf Lauftempo.
7. **Schnelltest ohne Turm:** am Boden Numpad 6 (Impuls 85 in Blickrichtung) mit/ohne W: Abbau wie in 5 (mit W 85 -> 16 in 0,69 s; ohne W ca. 0,86 s), Zaehler 0 (Impuls geflaggt).
8. **Doppeltipp knapp ueber Boden:** im Flug mit 60 Studs/s auf < 8 Studs Hoehe Doppeltipp: man faellt, landet, rutscht mit stetigem Abbau aus (100 Studs/s^2); kein Tempo-Sprung.
9. **Abheben aus vollem Lauf:** W halten, Doppeltipp: im Flug zunaechst ca. 16 waagrecht (plus Hop), kein Stopp.
10. **Vom Turm laufen:** Auffangen (T-102) mit stetigem Uebergang, Zaehler 0.
11. Console: keine Errors/Warnings (insbesondere keine Meldung zu `GroundMovement` oder `LinearVelocity`).

### Ergebnis pro Kriterium
Alle zehn Kriterien plus Console: **nicht geprueft** (kein Studio). Rojo-Build fehlerfrei; Logik statisch gegen die Rechenbeispiele geprueft (16 in 0,25 s, Umkehr 0,5 s, 77 -> 16 in 0,61 s, ohne Eingabe 0,61 + 0,2 s).

### Hinweise für den PR-Text (shared)
- `src/shared/Data/FlightConfig.luau`: neu `Walk.AccelTime`, `Walk.DecelTime`, `Walk.OverspeedDecel` (plus Assert); keine bestehenden Werte geaendert.


## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- Server-Plausibilitaet (T-012): Boden-Tempo kann bis `Momentum.AbsoluteMaxSpeed` (150) nach einer Landung liegen; Boden-Grenzwerte dort nicht auf `Walk.Speed` festnageln.
- T-004/T-007: Boden-Schub/-Haken sollen `GroundMovement.SetImpulse` nutzen; T-014: `GroundMovement.SetSpeedMultiplier`.
- Wand-Kollision am Boden (Soll-Tempo nicht an Ist-Tempo gekoppelt) bei Bedarf in einem eigenen Task behandeln.

## Review
<!-- reviewer -->
