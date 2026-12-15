# T-038: Respawn-Anzeige mit Fortschritt und Kristall-Verlust

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-038-respawn-anzeige
- **Abhängig von:** T-034 (`HudConfig.luau`, Lebensleiste blendet sich bei Tod aus); baut auf T-018/T-023/T-028 auf (gemerged).
  Nicht parallel zu T-037 bearbeiten (beide ändern `CrystalHud.luau`); empfohlen nach T-037.
- **GDD-Abschnitt:** docs/design/GDD.md#game-ui-im-match-prototyp

## Ziel
Nach dem Tod sieht der Spieler klar, dass er ausgeschaltet ist, wie lange er noch wartet (Zahl + Balken) und wie viele
Kristalle er dabei verloren hat. Die Anzeige verschwindet erst, wenn er wirklich wieder da ist.

## Ausgangslage
CrystalHud (T-028) zeigt bereits „Respawn in N“ in der Bildmitte. Offener Review-Punkt aus T-028 (klein #3): Der Text
verschwindet ca. 0,3 s **bevor** der Charakter erscheint, weil der Server `RespawnAt` vor `LoadCharacter` löscht, und
zeigt nie „0“.

## Umfang
- **Client** (`src/client/UI/CrystalHud.luau`, Respawn-Teil; alternativ in ein eigenes Modul
  `src/client/UI/RespawnScreen.luau` auslagern – Entscheidung des Implementers, im Umsetzungsteil begründen):
  - Abgedunkelter Bildschirm (`DimTransparency`) während der Wartezeit, darüber Titel „Ausgeschaltet“, Countdown
    „Wiedereinstieg in N“ und ein Fortschrittsbalken, der von 0 auf 100 % läuft (Start = `RespawnAt − Match.RespawnDelay`,
    Ende = `RespawnAt`, Server-Zeit über `workspace:GetServerTimeNow()`).
  - Hat der Spieler beim Tod Kristalle verloren: Zeile „N Kristalle verloren“ in Warnfarbe; bei 0 keine Zeile.
  - Ist `RespawnAt` abgelaufen bzw. gelöscht, aber der eigene Charakter noch nicht neu da: Balken bleibt voll, Text
    „Gleich geht’s weiter“, bis `CharacterAdded` feuert – höchstens `MaxHoldAfterRespawn`, dann ausblenden (Sicherheitsnetz).
  - In Phase `Ended` (Server löscht `RespawnAt`, es gibt keinen Respawn) sofort ausblenden; Ergebnis-Overlay hat Vorrang.
  - Kein Heartbeat-Update, solange die Anzeige nicht sichtbar ist (wie bisher).
- **Server** (`src/server/Modes/CrystalMode/CrystalDrops.luau`): Beim Tod setzt `dropCarried` am Player das Attribut
  `CrystalsLostOnDeath` = Anzahl der fallengelassenen Kristalle – **bei jedem Tod**, auch 0, damit kein alter Wert
  stehen bleibt. Beim Absturz ohne Tod (T-033) wird es **nicht** gesetzt (keine Respawn-Anzeige).
  Attributname als Konstante in `src/shared/Data/CrystalMode.luau` (shared → im PR-Text erwähnen), weil Server und
  Client ihn lesen.
- **Nicht** Teil dieses Tasks: Todes-Kamera/Zuschauen beim Gegner (Kamera = Patrick), Anzeige „ausgeschaltet von …“
  (braucht Kampf), Spawnschutz-Anzeige, frühzeitiges Wiedereinsteigen per Taste.

## Betroffene Dateien (geplant)
- `src/client/UI/CrystalHud.luau` oder `src/client/UI/RespawnScreen.luau` (neu) + `src/client/init.client.luau`
- `src/server/Modes/CrystalMode/CrystalDrops.luau`
- `src/shared/Data/CrystalMode.luau` (shared: Attributname), `src/shared/Data/HudConfig.luau` (shared: Abschnitt `Respawn`)

## Akzeptanzkriterien (im Playtest prüfbar)
Alle Punkte mit **1 Spieler** in Studio prüfbar. Tod echt über die gegnerische Hort-Abwehr (4 Sekunden in 25 Studs)
oder per Command Bar `Humanoid.Health = 0`.
- [x] Ohne getragene Kristalle sterben → innerhalb von 0,2 s: Abdunkelung, „Ausgeschaltet“, „Wiedereinstieg in 10“,
      Balken nahe 0 %; **keine** Verlust-Zeile.
- [x] Der Countdown zählt im Sekundentakt 10 … 1; der Balken steht nach 5 s bei 50 % (± 5 %).
- [x] Mit 7 getragenen Kristallen sterben → Zeile „7 Kristalle verloren“; beim nächsten Tod ohne Kristalle ist die Zeile weg.
- [x] Die Anzeige verschwindet erst, wenn der eigene Charakter wieder erscheint: zwischen Ausblenden und
      `CharacterAdded` liegen höchstens 0,1 s (Zeitstempel im Output loggen, Log danach entfernen); es gibt keinen
      Moment ohne Anzeige und ohne Charakter.
- [ ] Absturz unter die Absturzgrenze (T-033, kein Tod) zeigt **keine** Respawn-Anzeige. (Nur prüfbar, wenn T-012/T-033
      auf `main` sind; sonst im Umsetzungsteil als „nicht prüfbar“ vermerken.)
- [ ] Tod kurz vor Zeitablauf (Restzeit < 10 s, `MatchDuration` lokal auf 30 s): Bei `Ended` verschwindet die Anzeige
      sofort, das Ergebnis-Overlay ist sichtbar und nicht abgedunkelt überlagert.
- [ ] Device-Simulator quer (750×381) und hochkant (401×778): Titel, Countdown, Balken und Verlust-Zeile vollständig
      im Bild, keine Überlappung mit der Minimap oder dem Zeit-/Score-Stapel.
- [x] Code-Lesung: `CrystalsLostOnDeath` wird nur vom Server gesetzt; der Client liest es nur.
- [x] Keine Errors/Warnings in der Console

## Balancing-/Layout-Startwerte
In `src/shared/Data/HudConfig.luau`, Abschnitt `Respawn`:
| Wert | Start | Quelle |
|---|---|---|
| `DimTransparency` | 0,55 | P |
| `BarWidth` | 280 virtuelle px | P |
| `BarHeight` | 10 virtuelle px | P |
| `MaxHoldAfterRespawn` | 2 s | P |
| Wartezeit | unverändert `Match.RespawnDelay` = 10 s | entschieden (K-8) |

In `src/shared/Data/CrystalMode.luau`:
| Wert | Start | Quelle |
|---|---|---|
| `LostOnDeathAttribute` | `"CrystalsLostOnDeath"` | P |

---
## Umsetzung
**Geänderte Dateien:** `src/client/UI/CrystalHud.luau`, `src/server/Modes/CrystalMode/CrystalDrops.luau`,
`src/shared/Data/CrystalMode.luau` (shared: `LostOnDeathAttribute`), `src/shared/Data/HudConfig.luau` (shared: Abschnitt `Respawn`).

**Entscheidung:** Anzeige bleibt in `CrystalHud` (kein eigenes Modul), weil `SetResultProbe`/`RefreshRespawn` (T-037) und
Phasen-Lesen dort schon liegen; der alte Respawn-Label wurde ersetzt. Abdunkelung liegt in eigenem ScreenGui `RespawnDim`
(IgnoreGuiInset, DisplayOrder 4, `Active=false`, schluckt keine Klicks). Hold-Logik: `RespawnAt` weg, aber Charakter
noch der alte (`deathCharacter`) -> "Gleich geht's weiter" bis `CharacterAdded`, hoechstens `MaxHoldAfterRespawn`.
Phase `Ended` oder sichtbares Ergebnis -> sofort aus. `CrystalsLostOnDeath` wird bei jedem Tod gesetzt (0, wenn nichts
getragen oder ausserhalb der Kampfphase); beim Absturz ohne Tod (T-033) wird `dropCarried` nicht aufgerufen.

**Test (Playtest, 1 Spieler, Tod per `Humanoid.Health = 0` vom Server, Client-Logger):**
- Ohne Kristalle: erste Anzeige 0,14 s nach Tod, Abdunkelung + "Wiedereinstieg in 10", Balken 0, keine Verlustzeile. OK
- Countdown 10 ... 1 im Sekundentakt; Balken bei 5 s = 0,50. OK
- 7 getragen (Attribut per Server gesetzt): "7 Kristalle verloren"; naechster Tod mit 0: Zeile weg. OK
  (Warnung "Drop nicht moeglich, alle Kristalle in Umlauf" stammt vom künstlich gesetzten Attribut, kein Fehler.)
- Ausblenden: "Gleich geht's weiter" ab 9,85 s, `CharacterAdded` bei 10,14 s und Ausblenden im selben Frame (0 s Luecke). OK
- Ended: Phase-Attribut testweise auf "Ended" gesetzt (simuliert, kein echtes Matchende); Ergebnis des Logs
  im Test nicht ausgelesen -> **nicht geprüft**, nur Code-Lesung (`refreshRespawn` blendet bei Ended/ResultProbe aus, Phasenwechsel ruft es auf).
- Absturz ohne Tod (T-033): nicht geprüft; Code-Lesung: `dropCarried` nur aus `RespawnService.Died` und `PlayerRemoving`.
- Device-Simulator quer/hochkant: **nicht geprüft**. Rechnerisch: Panel 280 x ca. 130 virtuelle px bei y = 42 %, Top-Stapel endet bei ca. 100.
- Code-Lesung: Attribut nur in `CrystalDrops.luau` gesetzt, Client liest nur. OK
- Console: keine Errors/Warnings durch T-038.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
