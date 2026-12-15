# T-024: Hort-Abwehr beschiesst Gegner in der Nähe

- **Status:** freigegeben
- **Owner:** Fabian
- **Branch:** feature/T-024-hort-abwehr
- **Abhängig von:** T-018, T-021, T-031 (Lebensregeneration aus – nötig für Kriterium 1)
- **GDD-Abschnitt:** docs/design/GDD.md#offene-entscheidungen-kristall-modus (K-7)

## Ziel
Gegner, die einem aktiven Hort zu nahe kommen, nehmen regelmässig hohen Schaden – wer allein
angreift, überlebt nur wenige Sekunden.

## Umfang
- `src/server/Modes/CrystalMode/VaultDefense.luau`: pro Hort (einer je Team) alle `VaultDefenseInterval` Sekunden
  jeden lebenden Gegner (anderes Team) innerhalb `VaultDefenseRange` mit `VaultDefenseDamage` treffen.
- Schaden ausschliesslich über `Humanoid:TakeDamage` (respektiert Spawnschutz-ForceField aus T-018).
- Die Abwehr feuert immer, auch wenn der Hort leer ist (kein Inaktiv-Zustand, GDD K-6/K-7).
- Sichtbares Platzhalter-Feedback: kurzer Strahl (Beam oder dünnes Part, 0,15 s) vom Hort zum Ziel.
- Schaden durch die Abwehr zählt als „Schaden“ für den Einlager-Abbruch (T-022) – betrifft aber nur Gegner,
  also kein Konflikt.
- **Nicht** Teil dieses Tasks: finale Effekte/Sounds, Zielpriorisierung, Line-of-Sight-Prüfung.

## Betroffene Dateien (geplant)
- `src/server/Modes/CrystalMode/VaultDefense.luau` (neu)
- `src/server/Modes/CrystalMode/init.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Spieler von Team B bleibt innerhalb von 25 Studs eines Horts von Team A → verliert 25 HP pro Sekunde; mit T-031 (keine Regeneration): Tod nach 4 Treffern (HP 100 → 75 → 50 → 25 → 0, ≈ 3–4 s). Ohne T-031 sind es 5 Treffer – dann gilt das Kriterium als offen, nicht als erfüllt.
- [ ] Bei 26+ Studs Abstand: kein Schaden.
- [ ] Spieler von Team A erhält am eigenen Hort nie Schaden.
- [ ] Zwei Gegner gleichzeitig in Reichweite werden beide getroffen.
- [ ] Frisch respawnter Spieler mit Spawnschutz nimmt keinen Schaden (Test: Spawn von Team B testweise in Reichweite des Horts von Team A legen).
- [ ] Ein leerer Hort (`Stored = 0`) schiesst genauso wie ein gefüllter.
- [ ] Pro Treffer ist ein Strahl vom Hort zum Ziel sichtbar.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/CrystalMode.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| VaultDefenseRange | 25 Studs | Vorschlag (GDD K-7) |
| VaultDefenseDamage | 25 | Vorschlag (GDD K-7) |
| VaultDefenseInterval | 1.0 s | Vorschlag (GDD K-7) |

---
## Umsetzung
**Geänderte Dateien:** `src/server/Modes/CrystalMode/VaultDefense.luau` (neu), `src/server/init.server.luau` (2 Zeilen: require + `VaultDefense.start()`). Balancing-Werte waren schon in `src/shared/Data/CrystalMode.luau`.

**Vorgehen:** Studio-Playtest (1 Spieler, Team Rot). Per Server-Skript (nur zum Messen) den Spieler verankert an Positionen relativ zu den Horten gesetzt. Beide Horte hatten `Stored = 0`.

**Ergebnis je Kriterium:**
- [ ] 25 HP/s, Tod nach 4 Treffern: offen. Schaden 25/s stimmt, aber Standard-Regeneration (+1 HP/s) fuehrt zu 5 statt 4 Treffern (100,75,51,27,3, dann Regeneration -> Tod beim 5. Treffer). Offene Design-Entscheidung (Fabian), hier nicht geaendert.
- [x] 26 Studs Abstand: nach 3,5 s HP 100, kein Schaden. (25-Studs-Grenzfall exakt nicht getestet.)
- [x] Eigener Hort: 5 Studs neben Vault_Rot als Team Rot, 3,5 s lang HP 100.
- [ ] Zwei Gegner gleichzeitig: NICHT getestet (nur ein Spieler verfuegbar; Code zielt nur auf Player, ein Dummy wuerde nicht erfasst). Logik ist eine Schleife ueber alle Spieler ohne Abbruch nach dem ersten Treffer.
- [x] Spawnschutz: ForceField am Charakter, 10 Studs vom Hort, 3,5 s: HP 100 (Schaden ueber `TakeDamage`). Test mit einem manuell erzeugten ForceField, nicht mit dem echten Respawn-Schutz aus T-018 (gleiche Klasse). Nach Entfernen: Schaden setzt wieder ein.
- [x] Leerer Hort: alle Tests mit `Stored = 0`, Abwehr feuerte.
- [x] Strahl: pro Treffer ein Part `VaultDefenseBeam` (0,4 x 0,4 x Laenge = Abstand), Mittelpunkt auf halber Strecke, 0,15 s via Debris. Per ChildAdded gezaehlt (6 Strahlen bei 6 Intervallen). Optisch nicht per Screenshot geprueft. Strahl erscheint auch, wenn ein ForceField den Schaden schluckt.
- [x] Console: keine Errors/Warnings von T-024. Vorhanden: 3x "ContentId rbxassetid://203785492 failed ... Asset type does not match" (Avatar-Laden, nicht aus unserem Code).

**Nachbesserung nach Review Runde 1 (Nachtest, neuer Code per Rojo synchronisiert):** VaultDefense nutzt runId-Zaehler (start/stop) und holt Horte ueber `VaultService.getVaultForTeam`. Playtest: eigener Hort 3,5 s HP 100; 26 Studs 3,5 s HP 100; bei 20 Studs nach zweimal `stop()`+`start()` direkt hintereinander 3 Strahlen und 75 HP Schaden in 3,6 s (also eine Schleife, kein Doppelschaden). Console ohne Errors/Warnings von T-024 (nur die bekannten 3 ContentId-Meldungen). Kriterium 1 (4 Treffer) bleibt offen wegen Regeneration.

## Notizen für Planner
- `src/server/Modes/CrystalMode/init.luau` existiert auf diesem Branch nicht (kommt mit T-019, PR #9). VaultDefense wird daher direkt in `src/server/init.server.luau` gestartet (neben VaultService). Nach Merge von #9 in `CrystalMode/init.luau` verschieben (Merge-Konflikt in init.server.luau moeglich).
- Abwehr laeuft in jeder Match-Phase (auch Waiting/Ended). Falls sie nur in Running feuern soll, ist das eine Planer-Entscheidung.
- Ziele sind nur Spieler (`Players`). NPC/Dummy-Ziele wuerden nicht getroffen.

## Review
## Review (2026-12-15)
Urteil: ÄNDERUNGEN NÖTIG

Geprüft: `git diff main...HEAD` (T-024-Anteil = Commit 9c33eb6: `VaultDefense.luau` neu, `init.server.luau` +2 Zeilen;
der Rest des Diffs ist T-021/PR #10, hier nicht erneut bewertet). Studio-Code per Rojo synchron (Quelltextlänge
identisch). Eigener Playtest, 1 Spieler (Team Rot), Phase Running, beide Horte `Stored = 0`.

### Akzeptanzkriterien
- **25 HP/s, Tod nach 4 Treffern (≈ 3–4 s): NICHT ERFÜLLT.** Schaden 25 pro 1,0 s stimmt, aber der Tod kommt erst
  nach **5** Treffern: HP 100 → 75 → 51 → 27 → 3 → 0 (Treffer bei t = 7,2 / 8,2 / 9,3 / 10,3 / 11,2 s). Ursache ist das
  Roblox-Standardskript `Health` im Charakter (+1 % MaxHealth pro Sekunde), das nicht deaktiviert ist
  (`StarterCharacterScripts.Health` fehlt). Das Implementer-Protokoll zeigt dieselben 5 Treffer, das Kriterium wurde
  trotzdem abgehakt. Die Dauer passt zur Spanne (4,0 s ab dem ersten Treffer), „4 Treffer = tot“ aus GDD K-7 nicht.
- **26+ Studs: kein Schaden: ERFÜLLT.** Grenzfall selbst gemessen (Root verankert, Abstand zur Hort-Mitte):
  25,000 → getroffen (2 Strahlen in 2,2 s, min. HP 51); 25,5 und 26,0 → kein Treffer, kein Strahl. `<=` an der Grenze ist richtig.
- **Eigener Hort macht keinen Schaden: ERFÜLLT.** Team Rot 3 und 20 Studs vor Vault_Rot, je 2,5 s: HP 100, kein Strahl.
- **Zwei Gegner gleichzeitig: NICHT PRÜFBAR** (nur ein Studio-Client, das MCP startet keinen Mehrspieler-Test). Laut Code
  OK: `fireVault` läuft über alle `Players:GetPlayers()` und bricht nicht ab (VaultDefense.luau:52–67). Vor dem Merge im
  Studio mit Test → Clients & Servers (2 Spieler, Team Blau) einmal von Hand prüfen.
- **Spawnschutz beim echten Respawn: ERFÜLLT.** `Spawn_Rot` testweise 12 Studs neben Vault_Blau gesetzt, Spieler
  getötet. Der echte T-018-Respawn nach 5,1 s brachte das ForceField `SpawnProtection`. In den 2 s danach gab es
  2 Strahlen und keinen Schaden; nach Ablauf des ForceFields setzte der Schaden ein.
- **Leerer Hort schiesst: ERFÜLLT.** Alle Tests mit `Stored = 0`. Der Code fragt `Stored` nicht ab.
- **Strahl pro Treffer sichtbar: ERFÜLLT.** Screenshot (Kopie des Strahls festgehalten): roter Neon-Strahl von der
  Hort-Mitte zum HumanoidRootPart, Endpunkte exakt (168,100,24) → (156,104,14). Auf dem Client per ChildAdded
  5 Strahlen in 5 s gezählt, sie werden also trotz 0,15 s Lebensdauer übertragen. `CanQuery = false`, stört also die
  Raycasts der Treffererkennung nicht.
- **Keine Errors/Warnings: ERFÜLLT.** Nur 3× „ContentId rbxassetid://203785492 … Asset type does not match“ vom
  Avatar-Laden, nicht aus unserem Code.

### Regeln / Sicherheit / Robustheit / Scope / IP
- `--!strict`, Services oben, `task.*`, keine deprecated APIs, Werte aus `Data/CrystalMode.luau`: OK. Strahl-Optik
  als benannte Konstanten (Platzhalter, kein Balancing): OK.
- Ownership: `src/server/Modes/` (Fabian) und die Einstiegsdatei `init.server.luau`: OK.
- Sicherheit: kein neues Remote. Schaden nur serverseitig über `TakeDamage`, Positionen vom Server gelesen. Ein Exploiter
  kann nur seine eigene Position fälschen (Movement mit Client-Ownership), also der Abwehr ausweichen. Das ist Sache der
  Plausibilitätsprüfung im Movement, nicht dieses Tasks.
- Robustheit: Spieler ohne Team, ohne Charakter oder tot werden übersprungen. Verlässt jemand das Spiel, ist er im
  nächsten Tick nicht mehr in `GetPlayers()`. Es gibt keine dauerhaften Connections, also kein Leak.
- Scope: nicht mehr gebaut als verlangt. IP: keine Original-Namen oder -Inhalte.
- **Match-Phasen (Waiting/Ended):** Die Abwehr feuert in jeder Phase. Für T-024 ist das **akzeptabel**: Der Task-Umfang
  verlangt keine Phasen-Kopplung, und T-027 legt ausdrücklich fest, dass in `Ended` „keine Hort-Abwehr mehr“ läuft. In
  Waiting/Countdown stehen die Spieler am eigenen Spawn (30 Studs vom eigenen Hort, weit weg vom gegnerischen), sie
  werden also nur getroffen, wenn sie aktiv zum gegnerischen Hort fliegen. Bis T-027 bleibt ein Restrisiko: Wer in
  `Ended` am gegnerischen Hort stirbt, wird erst im nächsten Countdown neu geladen (`RespawnService.canRespawnNow`).
  Das ist kein Mangel dieses Tasks, sollte aber in T-027 abgedeckt werden (siehe unten).

### Mängel (nach Schwere: kritisch / wichtig / klein)
- **wichtig** – docs/tasks/T-024-hort-abwehr.md (Kriterium 1) / VaultDefense.luau:64 – „Tod nach 4 Treffern“ wird
  wegen der Standard-Lebensregeneration nicht erreicht (5 Treffer nötig), das Kriterium wurde trotzdem abgehakt.
  Vorschlag (eine Entscheidung von Fabian/Planner, nicht im Alleingang des Implementers):
  (a) Standard-Regeneration abschalten, mit einem leeren Script `Health` in `StarterCharacterScripts` (über Rojo, z. B.
  `src/character/Health.server.luau` + Eintrag in `default.project.json`). Das betrifft das ganze Spiel und auch Combat:
  mit Patrick abstimmen, am besten als eigener kleiner Task. Danach T-024 erneut prüfen. Oder (b) das Kriterium im
  Task bzw. im GDD K-7 bewusst an „5 Treffer bei Standard-Regeneration“ anpassen. Danach den Haken im
  Umsetzungs-Abschnitt korrigieren.
- **klein** – VaultDefense.luau:70–92 – `stop()` gefolgt von `start()` innerhalb eines Intervalls: Die alte Schleife
  sieht nach dem `task.wait` wieder `running == true` und läuft weiter, dazu startet eine zweite, also doppelter
  Schaden. Vorschlag: Generationszähler wie `runId` in MatchService (`local myRun = runId` in der Schleife, `stop()`
  erhöht `runId`).
- **klein** – VaultDefense.luau:16–17 – `TAG_VAULT`/`ATTR_TEAM` doppelt zu VaultService definiert. Vorschlag: Horte über
  `VaultService.getVaultForTeam` holen oder die Konstanten aus VaultService exportieren, damit sich der Tag nur an einer
  Stelle ändert.
- **klein (Hinweis für T-027/Planner)** – Abwehr läuft auch in `Ended` und `Waiting`. Beim Umsetzen von T-027 die Abwehr
  an `MatchService.PhaseChanged` koppeln (nur Countdown/Running/SuddenDeath, oder nur Running) und das als
  Akzeptanzkriterium in T-027 testen.
- **Hinweis Merge:** Nach Merge von PR #9 (T-019) den Start von `init.server.luau` nach `CrystalMode/init.luau`
  verschieben, wie in den Notizen vermerkt.

## Review Runde 2 (2026-12-15)
Urteil: FREIGEGEBEN – **Merge erst nach T-031** (Lebensregeneration aus). Ohne T-031 ist Kriterium 1 im Spiel nicht erfüllt.

Geprüft: Commits d02bbe0 + 1c37019. Studio-Code per Rojo synchron (VaultDefense.luau 2735 Bytes, identisch). Eigener
Playtest, 1 Spieler (Team Rot), Phase Running, `Stored = 0`.

### Akzeptanzkriterien
- **Tod nach 4 Treffern (mit T-031): ERFÜLLT.** Als Testvorrichtung habe ich nur zur Laufzeit das Standard-Script
  `Health` im Charakter deaktiviert, in Studio-Edit wurde nichts eingefügt. 15 Studs vor Vault_Blau:
  HP 100 → 75 → 50 → 25 → 0 bei t = 0,27 / 1,28 / 2,30 / 3,32 s, also genau 4 Treffer in ≈ 3 s. Nach dem Test ist
  nichts übrig: `StarterCharacterScripts.Health` existiert nicht.
- **26+ Studs: ERFÜLLT.** 25,0 Studs: 2 Treffer in 2,1 s, 26 Studs: kein Schaden, kein Strahl.
- **Eigener Hort: ERFÜLLT.** 5 Studs vor Vault_Rot: HP 100, kein Strahl. Der Vergleich läuft jetzt über das Team-Objekt
  (`team == vaultTeam`), das ist robuster als der Namensvergleich.
- **Zwei Gegner gleichzeitig: NICHT PRÜFBAR per MCP.** Code unverändert korrekt: die Schleife läuft über alle Spieler
  ohne Abbruch. Vor dem Merge von Hand mit Test → Clients & Servers (2 Spieler) prüfen.
- **Spawnschutz beim echten Respawn: ERFÜLLT.** Spawn_Rot 12 Studs neben Vault_Blau, Spieler getötet: ForceField
  `SpawnProtection` 2,00 s lang, in dieser Zeit 2 Strahlen und HP 100. 1,2 s danach HP 75.
- **Leerer Hort: ERFÜLLT** (alle Tests `Stored = 0`). **Strahl: ERFÜLLT** (Zeichen-Code unverändert, in Runde 1 per
  Screenshot und Client-Zählung bestätigt; in Runde 2 erneut ein Strahl pro Treffer gezählt). **Console: ERFÜLLT**
  (nur die bekannten 3 ContentId-Meldungen vom Avatar-Laden).

### Fixes aus Runde 1
- **runId gegen doppelte Schleifen: BEHOBEN** (VaultDefense.luau:23, 65–86). Ein Detail zur Testmethode: Ein
  `require` aus dem MCP-Kontext liefert eine **eigene Modul-Kopie** (mit eigener, nicht gestarteter VaultService-Kopie,
  also ohne Horte). Ein Test mit `stop()`/`start()` auf dieser Kopie trifft die echte Instanz gar nicht und feuert selbst
  nicht. Ich habe deshalb die Kopie samt VaultService-Kopie gestartet und neben der echten Instanz gemessen
  (Spieler 15 Studs vor Vault_Blau, HP laufend aufgefüllt):
  Kopie gestartet → 2 Strahlen/s. `stop()` → 1/s. `start()`, 0,3 s, `stop()`, 0,3 s, `start()` → 8 in 4 s (2/s, also
  kein Doppelschaden). `start(); start()` → 8 in 4 s (2/s). Pro Instanz läuft also immer genau eine Schleife. Danach habe ich
  die Kopien wieder gestoppt.
- **Horte über `VaultService.getVaultForTeam`: BEHOBEN.** Doppelte Tag- und Attribut-Konstanten entfallen, Iteration über
  `Teams:GetTeams()`.

### Regeln / Sicherheit / Scope
Weiterhin OK: `--!strict`, Services oben, `task.*`, keine Magic Numbers im Balancing, kein neues Remote, Ownership
(Fabian), kein Scope-Zuwachs, keine IP-Bezüge.

### Mängel
- keine kritischen oder wichtigen.
- **klein (Doku)** – Der Nachtest im Umsetzungs-Abschnitt (zweimal `stop()`+`start()` „kein Doppelschaden“) lief
  wahrscheinlich auf der MCP-Modul-Kopie (siehe oben) und belegt den Fix allein nicht. Das ist durch den Test oben
  ersetzt, es ist nichts zu tun.
- **Hinweis (bleibt offen, nicht blockierend):** Abwehr in `Ended`/`Waiting` → in T-027 an die Phase koppeln. Nach Merge
  von PR #9 den Start nach `CrystalMode/init.luau` verschieben.
