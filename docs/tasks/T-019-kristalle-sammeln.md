# T-019: Kristalle erscheinen und werden eingesammelt

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-019-kristalle-sammeln
- **Abhängig von:** T-015, T-016, T-017
- **GDD-Abschnitt:** docs/design/GDD.md#kristall-modus

## Ziel
Zum Matchstart liegen Kristalle an allen Fundorten; Spieler sammeln sie durch Berührung im
Vorbeiflug/-lauf ein und tragen sie – ohne Obergrenze (GDD K-5).

## Umfang
- `src/server/Modes/CrystalMode/CrystalField.luau`: verwaltet alle Kristalle im Feld.
  - Bei Phase `Running` an jedem `CrystalSpawn` einen Kristall (Platzhalter-Part, neutral gefärbt,
    `Anchored`, `CanCollide = false`, Tag `Crystal`, Attribut `HomeSpawn`).
  - Aufsammeln server-autoritativ: Server prüft mit fester Rate (≥ 10 Hz) den Abstand jedes lebenden
    Team-Spielers (HumanoidRootPart) zu jedem Kristall; ≤ `PickupRadius` → aufgesammelt. Abstands-Prüfung
    statt `Touched`, damit schnelle Durchflüge nicht durchrutschen.
  - Getragene Menge als Attribut `CarriedCrystals` am Player (repliziert, wird von UI/Movement gelesen).
  - Kein Tragelimit: Jeder berührte Kristall wird aufgesammelt, egal wie viele man schon trägt.
  - API für andere Module: `CrystalField.spawnAt(position, homeSpawn)` (für Drops, T-023/T-025),
    `CrystalField.returnHome(crystal)`, `CrystalField.clearAll()`.
  - `CrystalFeedback` (Pickup) an den Sammler feuern.
  - Phase `Ended`/neuer Zyklus: alle Kristalle entfernen, `CarriedCrystals` = 0.
- Erhaltungsregel (GDD K-4): keine neuen Kristalle über die 50 hinaus.
- **Nicht** Teil dieses Tasks: Slowdown (T-020), Einlagern (T-022), Tod (T-023), Anzeige (T-028/T-029).

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/CrystalField.luau` (neu)
- `src/server/Modes/CrystalMode/init.luau` (neu, Modus-Einstieg, an MatchService-Phasen gekoppelt)

## Akzeptanzkriterien (im Playtest prüfbar)
- [x] Bei Phasenwechsel auf `Running` liegen genau 50 Kristalle (Tag `Crystal`) im Workspace.
- [x] Spieler läuft/fliegt durch eine Reihe aus 5 Kristallen → `CarriedCrystals` steigt um 5, alle 5 sind verschwunden.
- [x] Kein Limit: Mit `CarriedCrystals = 20` (per Command Bar gesetzt) wird ein weiterer berührter Kristall aufgesammelt → 21.
- [x] Ein Spieler ohne Team (Zuschauer) sammelt nichts.
- [ ] Ein per Client-Script verschobener Kristall (nur lokal) hat keinen Einfluss: Der Server zählt nur Server-Positionen.
- [x] Bei Matchende + neuem Zyklus haben alle Spieler `CarriedCrystals = 0` und es liegen wieder 50 Kristalle.
- [x] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| CrystalsInCirculation | 50 | Recherche (GDD K-4) |
| PickupRadius | 4 Studs | Vorschlag Planner |
| PickupCheckRate | 10 Hz | Vorschlag Planner (neu ergänzen) |

---
## Umsetzung
Geänderte Dateien: `src/server/Modes/CrystalMode/CrystalField.luau` (neu), `src/server/Modes/CrystalMode/init.luau` (neu),
`src/server/init.server.luau` (Start des Modus), `src/shared/Data/CrystalMode.luau` (+ `PickupCheckRate = 10`, shared – im PR erwähnen).

Test: Playtest in Studio (1 Spieler, Server-Skripte per execute_luau, Teleport durch Kristallpositionen).
- 50 Kristalle bei `Running`: OK (50 mit Tag `Crystal`).
- Reihe aus 5: OK (CarriedCrystals 0 -> 5, Feld 50 -> 45).
- Kein Limit: OK (auf 20 gesetzt, ein Kristall -> 21).
- Zuschauer (Team = nil): OK (nichts aufgesammelt, Kristall bleibt).
- Lokal verschobener Kristall: NICHT per Client-Script getestet; per Konstruktion erfüllt (Server prüft nur eigene Server-Positionen, Client-Änderungen replizieren nicht).
- Matchende + neuer Zyklus: OK (Ended: 0 Kristalle, carried 0; nächster Zyklus: 50 Kristalle, carried 0).
- Console: keine Errors/Warnings aus dem Task (nur vorhandene ContentId-Meldungen des Avatar-Ladens).
Hinweis: Bei 10 Hz und Radius 4 (Durchmesser 8) werden Durchflüge > ca. 80 Studs/s evtl. verpasst.

## Notizen für Planner
- Erhaltungsregel: `spawnAt` zählt Feld + getragen; eingelagerte Kristalle (T-022) sind nicht berücksichtigt – dort anpassen.
- Drops (T-023): erst `CarriedCrystals` senken, dann `spawnAt`. `HomeSpawn` ist der Name des CrystalSpawn-Parts (String).
- Falls Flugtempo > ca. 80 Studs/s: PickupCheckRate erhöhen oder Segment-Abstandstest ergänzen.


### Nacharbeit Review Runde 1
- Mangel 1: `checkPickups` nutzt jetzt einen Segmenttest (Kristall zur Strecke letzte -> aktuelle HRP-Position). Plausible Länge = `Dash.Speed * Validation.SpeedToleranceFactor * dt + Validation.ExtraDistancePerInterval` (FlightConfig); längere Strecken zählen als Teleport (nur aktueller Punkt). Track wird bei Tod, neuem Charakter, Teamwechsel, Phasenende und `PlayerRemoving` gelöscht.
- Mangel 2: Feedback-Arten als gefrorene Tabelle `CrystalMode.FeedbackKind` in `src/shared/Data/CrystalMode.luau`; Server nutzt `FeedbackKind.Pickup`.
- Playtest Durchflug (Server-Skript bewegt das HRP pro Heartbeat geradlinig mittig durch je einen Kristall, frischer Zyklus mit 50 Kristallen, 60 Studs Strecke): 110 Studs/s: 8/8, 140 Studs/s: 8/8. Seitlicher Versatz und Client-Besitz des HRP (echte Replikation) nicht erneut getestet. Console ohne neue Errors/Warnings.
- Mangel 4 (Abgang mit Kristallen) gehört zu T-023: Kristalle des Spielers sind bis dahin aus dem Umlauf. Im PR erwähnen: `src/server/init.server.luau`, `src/shared/Data/CrystalMode.luau`.
## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff main...HEAD` (5 Dateien), eigener Playtest in Studio (1 Spieler, Server- und Client-Kontext per execute_luau).

### Akzeptanzkriterien
- **50 Kristalle bei `Running`:** erfüllt. 50 Teile mit Tag `Crystal`, 50 `CrystalSpawn`-Marker, Phase `Running`.
- **Reihe aus 5 durchfliegen → +5:** nur teilweise erfüllt. Beim Durchteleportieren klappt es (Implementer-Test), beim echten Durchflug aber nicht zuverlässig. Eigener Test: Der Client bewegt das HRP pro Heartbeat geradlinig mitten durch einen Kristall (8 Durchflüge je Tempo): 60 Studs/s → 7/8 aufgesammelt, 110 (Schub) → 6/8, 140 (Haken) → 5/8, 110 mit 2,5 Studs seitlichem Versatz → 5/6. Bei Schub- und Hakentempo bringt eine Reihe aus 5 also nicht verlässlich +5. Siehe Mangel 1.
- **Kein Limit (20 → 21):** erfüllt. Auf 20 gesetzt, einen Kristall berührt → 21, der Kristall ist entfernt.
- **Zuschauer sammelt nichts:** erfüllt. Bei `Team = nil` und HRP 0,5 s im Kristall bleibt der Wert unverändert, der Kristall bleibt liegen. Zusätzlich geprüft: Ein toter Spieler (Health 0) sammelt auch nichts.
- **Lokal verschobener Kristall ohne Einfluss:** erfüllt, jetzt selbst getestet. Der Client setzt `CrystalSpawn_B_15` 1 s lang lokal auf die HRP-Position. Server: Kristall weiter bei (108, 90, -90), `CarriedCrystals` = 0, Feld = 50.
- **Matchende + neuer Zyklus:** erfüllt. `Ended`: 0 Kristalle, carried 0. Nächstes `Running`: 50 Kristalle, carried 0.
- **Keine Errors/Warnings:** erfüllt. Die Console zeigt nur die bekannten ContentId-Meldungen vom Laden des Avatars; die kommen nicht aus diesem Task.

### Mängel (nach Schwere)
**Kritisch**
- keine

**Wichtig**
1. `src/server/Modes/CrystalMode/CrystalField.luau:150-172` (`checkPickups`) mit `PickupCheckRate = 10`: Ein reiner Punkt-Abstandstest bei 10 Hz lässt Kristalle bei Flugtempo durchrutschen. Der Erfassungsbereich ist eine Sehne von höchstens 8 Studs, pro Prüfung legt der Spieler aber 11 Studs (Schub 110) bzw. 14 Studs (Haken 140) zurück. Schon beim mittigen Durchflug liegt die rechnerische Fehlrate bei etwa 27 % bzw. 43 %, mit seitlichem Versatz höher. Der Playtest bestätigt das (siehe oben). Das widerspricht ausdrücklich dem Task-Ziel „damit schnelle Durchflüge nicht durchrutschen“ und dem Kriterium „fliegt durch eine Reihe aus 5“. Der Implementer hat das Problem nur als Notiz an den Planner weitergegeben, statt es zu lösen.
   **Lösung:** Segmenttest statt Punkttest. Pro Spieler die zuletzt geprüfte HRP-Position merken (`lastPos[player]`). Bei jeder Prüfung den Abstand jedes Kristalls zur Strecke `lastPos → origin` messen (Punkt-zu-Segment, `t = clamp((c-a)·(b-a)/|b-a|², 0, 1)`). Ist die Strecke länger als plausibel (`FlightConfig.Dash.Speed * SpeedModifier.SpeedToleranceFactor * elapsed`), gilt sie als Teleport/Respawn: dann nur den Punkttest an `origin` machen, damit ein Teleport nicht die ganze Strecke einsammelt. `lastPos` bei Tod, Respawn, Teamwechsel und `PlayerRemoving` löschen. Alternativ oder zusätzlich in jedem Heartbeat prüfen: 8 Spieler × 50 Kristalle sind vernachlässigbar. Das allein reicht aber nicht, weil der Server Client-Positionen nur mit der Replikationsrate sieht. Danach den Durchflugtest mit 110/140 Studs/s wiederholen: Ziel 8/8.

**Klein**
2. `CrystalField.luau:25` (`FEEDBACK_PICKUP = "Pickup"`): Die Feedback-Arten (Pickup/Deposit/Dropped/Released) sind nur als Kommentar in `Remotes.luau` festgehalten. Der Client (T-028) muss denselben String kennen. **Lösung:** Die Arten als gefrorene Tabelle in `src/shared/Data/CrystalMode.luau` oder neben den Remotes definieren und auf beiden Seiten daraus lesen.
3. Exploit-Hinweis, kein Mangel dieses Tasks: Das HRP gehört dem Client, und die serverseitige Plausibilitätsprüfung (T-012) gibt es noch nicht. Ein Exploiter kann deshalb alle 50 Kristalle per Teleport in wenigen Sekunden einsammeln. Die Lösung zu Mangel 1 darf das nicht verschlimmern (Segmentlänge begrenzen, siehe oben). In T-012 sollte das Aufsammeln die Teleport-Erkennung berücksichtigen.
4. Ein Spieler verlässt das Match mit `CarriedCrystals > 0`: Diese Kristalle verschwinden für den Rest der Runde aus dem Umlauf. Akzeptabel bis T-023, dort beim `PlayerRemoving` droppen. Bitte als Notiz für den Planner ergänzen.
5. `src/server/init.server.luau` steht in keinem Ownership-Bereich (Server-Einstieg, faktisch gemeinsam). Die Änderung ist eine Zeile und in Ordnung, aber bitte im PR-Text erwähnen, ebenso `src/shared/Data/CrystalMode.luau`.

### Sonst geprüft, ohne Befund
- Ownership: Neue Dateien nur in `src/server/Modes/` (Fabian). Die Shared-Änderung ist minimal und im Task vermerkt.
- `--!strict` ist in beiden neuen Modulen gesetzt. `task.*`, Services oben, keine deprecated APIs. Balancing-Werte kommen aus `Data/CrystalMode`, die Platzhalter-Optik steht in benannten Konstanten.
- Remotes: Es wird nur das zentral definierte `CrystalFeedback` genutzt, Richtung Server → Client. Kein neuer Client→Server-Eingang, also keine Angriffsfläche durch Remotes.
- Server-autoritativ: Nur Server-Positionen und Server-Attribute zählen, Clientänderungen an Kristallen sind wirkungslos (getestet).
- Connections: Heartbeat wird bei Phasenwechsel getrennt, `PlayerAdded`/`PhaseChanged` sind per Guard einmalig. Kein Leak.
- Entfernen während der Iteration (`crystals[crystal] = nil` in `for ... in crystals`) ist in Luau zulässig.
- Scope: `getCount`/`spawnAll`/`init` sind sinnvolle Hilfen ohne Mehrumfang. Slowdown, Einlagern und Anzeige wurden nicht vorgezogen.
- IP: keine Original-Namen oder -Inhalte.

## Review Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff 6b988a2..HEAD` (`CrystalField.luau` und `Data/CrystalMode.luau`) sowie ein eigener Playtest mit **echter Client-Bewegung**. Das HRP gehört dem Client, das Client-Skript setzt es pro Heartbeat neu, und der Server sieht nur die replizierte Position.

### Akzeptanzkriterien
- **Reihe/Durchflug → aufgesammelt:** jetzt erfüllt. Bei jedem Durchflug wurde geprüft, ob genau der Ziel-Kristall verschwindet:

| Tempo (Studs/s) | Seitlicher Versatz | Aufgesammelt |
|---|---|---|
| 110 | 0 | 6/6 |
| 140 | 0 | 6/6 |
| 110 | 2,5 Studs | 6/6 |
| 140 | 2,5 Studs | 6/6 |
| 140 | 3,5 Studs | 2/2 |

  Die Durchflüge haben nebenbei alle übrigen Kristalle auf ihren Linien mitgenommen: Feld 50 → 0, `CarriedCrystals` = 50.
- **Gegenprobe:** Bei 140 Studs/s mit 5 Studs Versatz, also ausserhalb des Radius, blieben 3/3 Kristalle liegen. Der Segmenttest sammelt also nicht zu grosszügig.
- Die übrigen Kriterien gelten weiter wie in Runde 1. Erneut geprüft habe ich: neuer Zyklus (`Ended`: 0 Kristalle, carried 0, danach `Running`: 50, carried 0) und Console (nur die bekannten ContentId-Meldungen des Avatars).

### Teleport-Grenze / Exploit
- Plausible Strecke pro Prüfung: `Dash.Speed * SpeedToleranceFactor * dt + ExtraDistancePerInterval`, bei 10 Hz also ca. 27,5 Studs.
- **Test:** Sprung über einen Kristall in einem Frame, danach 0,6 s Stillstand.

| Sprungweite | Ergebnis |
|---|---|
| 60 Studs | 3/3 liegen geblieben, Teleport korrekt erkannt |
| 40 Studs | 2/3 liegen geblieben, 1/3 eingesammelt |
| 24 Studs | 1/1 eingesammelt, wie erwartet innerhalb der Toleranz |

- **Bewertung:** Das ist keine relevante Verschlimmerung. Der Streifen, den ein Cheater wegfegen kann, ist auf etwa Haken-Tempo plus Toleranz begrenzt. Ohne Plausibilitätsprüfung (T-012) konnte er schon vorher jeden Kristall direkt per Teleport auf dessen Position einsammeln, und das bleibt der stärkere Angriff. Der Ausreisser bei 40 Studs kommt vermutlich von der Server-Interpolation bzw. Replikation, die Zwischenpositionen liefert, oder von Heartbeat-Jitter im `dt`. Das ist unkritisch.
- Track-Reset geprüft (Code): Tod (`getRoot` → nil löscht den Track), Respawn (anderer `character`), Teamwechsel (`team`-Vergleich), Phasenende (`stopPickup` → `table.clear`), `PlayerRemoving`. Korrekt.

### Mängel
**Kritisch / Wichtig:** keine.

**Klein** (blockieren nicht):
1. `src/server/Modes/CrystalMode/CrystalField.luau` (`init`): Die `PlayerRemoving`-Connection wird nicht in einer Variablen gehalten. Wegen des Guards ist das unkritisch und kein Leak, aus Konsistenz aber neben `playerConnection` speichern.
2. Aus Runde 1 offen und verschoben: Kristalle eines Spielers, der das Spiel verlässt, gehen bis T-023 verloren. T-012 sollte das Aufsammeln in die Teleport-Erkennung einbeziehen.
3. Im PR-Text die gemeinsam genutzten Dateien erwähnen: `src/server/init.server.luau` und `src/shared/Data/CrystalMode.luau` (`PickupCheckRate`, `FeedbackKind`).
