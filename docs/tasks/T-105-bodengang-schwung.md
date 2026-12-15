# T-105: Bodengang mit Schwung (Trägheit, Lande-Schwung, Boden-Überschuss)

- **Status:** geplant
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

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
