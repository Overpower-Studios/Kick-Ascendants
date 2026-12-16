# T-038: Respawn-Anzeige mit Fortschritt und Kristall-Verlust

- **Status:** freigegeben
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
## Review (2026-12-15)
Urteil: FREIGEGEBEN

Geprüft: `git diff origin/feature/T-037-ergebnis-mvp-statistik...HEAD` (f134576), alle 4 Quelldateien gelesen, dazu
`RespawnService.luau`, `ResultScreen.luau` (Probe/RefreshRespawn), `Scoreboard`/`PlayerStatsTable` (RespawnAt).
Playtest in Studio mit 1 Spieler, Client-Logger auf Panel/Dim/Countdown/Attribute/CharacterAdded (danach Play beendet,
keine Dateien geändert; `Match.luau` **nicht** angefasst – das Matchende wurde stattdessen in voller Länge echt abgewartet).

### Akzeptanzkriterien
- **Ohne Kristalle sterben → Anzeige** – erfüllt. Dim, „Ausgeschaltet“, „Wiedereinstieg in 10“, Fill 0,003 im selben
  Frame wie `RespawnAt` (noch vor dem client-seitigen `Died`), keine Verlust-Zeile.
- **Countdown 10…1, Balken bei 5 s = 50 % ± 5 %** – erfüllt. Takt exakt 1,00 s; Messung bei 5 s: 0,500 (dreimal).
- **7 Kristalle → „7 Kristalle verloren“, nächster Tod ohne → Zeile weg** – erfüllt, **echt** eingesammelt (7 Kristalle
  über den Pickup, nicht per Attribut). `CrystalsLostOnDeath = 7` kam im selben Frame wie `RespawnAt`, kein Aufblitzen
  eines alten Werts. Nächster Tod mit 0: Attribut 0, Zeile unsichtbar.
- **Ausblenden erst bei neuem Charakter (≤ 0,1 s)** – erfüllt. Lücke `CharacterAdded` → Ausblenden 3–4 ms (3 Messungen);
  „Gleich geht’s weiter“ ca. 0,3–0,7 s vor dem Erscheinen (Ladevorlauf). Kein Moment ohne Anzeige und ohne Charakter.
- **Absturz ohne Tod zeigt keine Anzeige** – nicht prüfbar (T-033 nicht auf `main`/in `src`). Code-Lesung reicht aus:
  `CrystalsLostOnDeath` wird nur in `dropCarried` gesetzt, das nur aus `RespawnService.Died` und `PlayerRemoving`
  aufgerufen wird; die Anzeige hängt ausschliesslich an `RespawnAt`, das nur `onDied` setzt.
- **Tod kurz vor Zeitablauf / Ended** – erfüllt, im echten Matchablauf: Tod bei 6 s Restzeit → Sudden Death (0:0),
  Respawn lief dort normal; zweiter Tod bei 4 s SD-Restzeit → `Phase Ended`, `RespawnAt nil`, Panel/Dim aus und
  `ResultScreen` an im selben Frame. Per-Frame-Wächter (Ergebnis sichtbar UND Dim/Panel sichtbar): 0 Treffer über die
  ganze Ergebnisphase; nach `Countdown` kein Wiederauftauchen, neuer Charakter normal geladen.
- **Device-Simulator quer/hochkant** – erfüllt (eigenes Testgerät 778×401; Viewport quer 776×380, hochkant 400×756).
  Quer: Panel y 90–181, Top-Stapel endet bei y 54, Minimap ab x 637, Carry ab y 280, Sprungknopf rechts aussen ab y 232.
  Hochkant: Panel x 64–335, y 230–356; Top-Stapel bis y 72, Minimap bis y 91, Carry ab y 640, Sprungknopf ab y 608.
  Alle Texte `TextFits = true`, nichts ausserhalb des Bilds. Danach Simulation gestoppt, Orientierung LandscapeLeft,
  Testgerät gelöscht.
- **Code-Lesung: Attribut nur vom Server gesetzt** – erfüllt (nur `CrystalDrops.luau:112/117/120`; Client liest nur).
- **Keine Errors/Warnings** – erfüllt für T-038. Vorhandene Ausgaben (PlayerModule-Infinite-Yield aus
  `Movement/MovementState`, Flug-Debuglog, Asset-Typ-Meldung) stammen nicht aus diesem Task.

### Zusatzprüfungen
- Klicks: Shade, Panel und alle Kindelemente `Active=false`; zwei echte Mausklicks während der Abdunkelung (auf Dim und
  auf Panel) kamen mit `gameProcessedEvent=false` beim Spiel an. Die Touch-Region (Thumbstick) liegt teils unter dem
  Panel, wird aber nicht blockiert.
- Regression Punktetafel: „Respawn 9“ in der Spielerzeile läuft weiter. Ergebnis-Bildschirm unverändert.
- Sicherheit: kein neues Remote; das Attribut dient nur der Anzeige, der Server schreibt, der Client liest.
- Konventionen: `--!strict` vorhanden, Startwerte in `HudConfig.Respawn` / `CrystalMode.LostOnDeathAttribute`,
  Layout-Konstanten oben im Modul, Heartbeat nur solange die Anzeige aktiv ist, `Stop` trennt und zerstört `RespawnDim`.
- Scope: nur Geplantes. Ownership: Fabian-Bereiche + shared (im PR-Text erwähnen). IP: keine Originalnamen/-inhalte.

### Mängel (nach Schwere)
Kritisch: keine. Wichtig: keine.

Klein:
- `src/client/UI/CrystalHud.luau:92` – `RESPAWN_DIM_ORDER = 4` ist gleich der Schubleiste (`BoostEnergyBar`, ebenfalls 4);
  welche der beiden oben liegt, ist damit undefiniert, und der Kommentar nennt nur HUD/Minimap. Vorschlag: bewusst
  entscheiden (Schubleiste mit abdunkeln → DisplayOrders so verteilen, dass das Dim darüber liegt; sonst Kommentar
  ergänzen, dass die Schubleiste gleichrangig bleibt).
- `src/client/UI/CrystalHud.luau:411` / `:769` – `refreshRespawn`/`RefreshRespawn` prüfen `started` nicht. Ruft
  `ResultScreen.Stop` nach `CrystalHud.Stop` `RefreshRespawn` auf, während `RespawnAt` gesetzt ist, entsteht eine
  Heartbeat-Verbindung auf zerstörten Labels, die erst über das Sicherheitsnetz endet. Vorschlag: früher Return bei
  `not started`, und in `Stop` `respawnPanel/respawnCountdown/respawnBarFill/lostLabel` auf `nil` setzen.
- `src/client/UI/PlayerStatsTable.luau:25` (nicht Teil dieses Tasks) – die Tafel sagt „Respawn %d“, die neue Anzeige
  „Wiedereinstieg in %d“. Uneinheitliche Wortwahl; Notiz für den Planner, nicht in diesem PR ändern.
