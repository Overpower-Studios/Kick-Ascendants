# T-038: Respawn-Anzeige mit Fortschritt und Kristall-Verlust

- **Status:** geplant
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
- [ ] Ohne getragene Kristalle sterben → innerhalb von 0,2 s: Abdunkelung, „Ausgeschaltet“, „Wiedereinstieg in 10“,
      Balken nahe 0 %; **keine** Verlust-Zeile.
- [ ] Der Countdown zählt im Sekundentakt 10 … 1; der Balken steht nach 5 s bei 50 % (± 5 %).
- [ ] Mit 7 getragenen Kristallen sterben → Zeile „7 Kristalle verloren“; beim nächsten Tod ohne Kristalle ist die Zeile weg.
- [ ] Die Anzeige verschwindet erst, wenn der eigene Charakter wieder erscheint: zwischen Ausblenden und
      `CharacterAdded` liegen höchstens 0,1 s (Zeitstempel im Output loggen, Log danach entfernen); es gibt keinen
      Moment ohne Anzeige und ohne Charakter.
- [ ] Absturz unter die Absturzgrenze (T-033, kein Tod) zeigt **keine** Respawn-Anzeige. (Nur prüfbar, wenn T-012/T-033
      auf `main` sind; sonst im Umsetzungsteil als „nicht prüfbar“ vermerken.)
- [ ] Tod kurz vor Zeitablauf (Restzeit < 10 s, `MatchDuration` lokal auf 30 s): Bei `Ended` verschwindet die Anzeige
      sofort, das Ergebnis-Overlay ist sichtbar und nicht abgedunkelt überlagert.
- [ ] Device-Simulator quer (750×381) und hochkant (401×778): Titel, Countdown, Balken und Verlust-Zeile vollständig
      im Bild, keine Überlappung mit der Minimap oder dem Zeit-/Score-Stapel.
- [ ] Code-Lesung: `CrystalsLostOnDeath` wird nur vom Server gesetzt; der Client liest es nur.
- [ ] Keine Errors/Warnings in der Console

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
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
