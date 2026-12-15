# T-028: HUD Kristall-Modus (Timer, Teamscores, Trage-Menge, Ergebnis)

- **Status:** review
- **Owner:** Fabian
- **Branch:** feature/T-028-kristall-hud
- **Abhängig von:** T-017, T-019, T-021, T-027
- **GDD-Abschnitt:** docs/design/GDD.md#ui--feedback

## Ziel
Der Spieler sieht jederzeit Restzeit, Stand beider Teams und wie viele Kristalle er selbst trägt;
am Ende erscheint das Ergebnis, und er wird gewarnt, wenn ein eigener Hort angegriffen wird.

## Umfang
- `src/client/UI/CrystalHud.luau` (per Code erzeugte ScreenGui, Platzhalter-Optik, eigenes Layout):
  - Restzeit mm:ss aus `MatchTimeLeft`; in den letzten `FinalCountdownWarning` Sekunden rot; in `SuddenDeath` Hinweis „Sudden Death“.
  - Teamscores aus `Team.CrystalScore`, eigenes Team links / farblich markiert.
  - Eigene Trage-Menge als reine Zahl aus `CarriedCrystals` (kein Maximum, kein Tragelimit – GDD K-5);
    ab `HeavyCarryThreshold` hervorgehoben + Hinweis „Schwer beladen – einlagern!“.
  - Respawn-Countdown aus `RespawnAt` (T-018), solange tot.
  - `VaultAlert` → 2 s Warnbanner „Hort wird angegriffen“.
  - `MatchEnded` → Ergebnis-Overlay (Sieg / Niederlage / Unentschieden + Endstand) bis zum nächsten Zyklus.
- Texte im Code als Konstanten in einer Tabelle (später lokalisierbar); keine Texturen mit Schrift.
- Skaliert auf Mobile (UIScale/AnchorPoints; nichts ausserhalb des sichtbaren Bereichs bei 1334×750).
- **Nicht** Teil dieses Tasks: Minimap (T-030), Overhead-Anzeige (T-029), finale Icons (A-005).

## Betroffene Dateien (geplant)
- `src/client/UI/CrystalHud.luau` (neu)
- `src/client/init.client.luau`

## Akzeptanzkriterien (im Playtest prüfbar)
- [x] Timer zeigt während `Running` die Restzeit und weicht höchstens 1 s von `MatchTimeLeft` ab; ab 0:20 rot.
- [x] Nach Einlagern ändert sich der Teamscore im HUD innerhalb von 0,5 s.
- [x] Trage-Anzeige folgt `CarriedCrystals` innerhalb von 0,2 s und zeigt kein „/ Maximum“; bei 9 kein Hinweis, ab 10 erscheint der Einlager-Hinweis; auch 3-stellige Werte (per Command Bar 120) passen ins Feld.
- [x] Während der Respawn-Wartezeit wird ein Countdown angezeigt, der bei 0 endet, wenn der Spieler erscheint.
- [x] Bei Hort-Schaden (Debug-Befehl aus T-025) sehen nur Spieler des betroffenen Teams das Warnbanner.
- [x] Bei Matchende sehen Gewinner „Sieg“, Verlierer „Niederlage“, bei Draw beide „Unentschieden“, jeweils mit Endstand.
- [x] Im Device-Emulator (Phone, Querformat) sind alle Elemente vollständig sichtbar und überlappen sich nicht.
- [x] Keine Errors/Warnings in der Console

## Balancing-Startwerte
In `src/shared/Data/Match.luau` (aus T-015):
| Wert | Start | Quelle |
|---|---|---|
| FinalCountdownWarning | 20 s | Vorschlag Recherche |
| HeavyCarryThreshold (in `CrystalMode.luau`) | 10 | Vorschlag Planner |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->
**Geänderte Dateien**
- `src/client/UI/CrystalHud.luau` (neu): ScreenGui `CrystalHud`, Texte in `TEXT`-Tabelle, Layout-Konstanten oben, `UIScale` nach Bildschirmhöhe (0,7 bis 1,25).
- `src/client/init.client.luau`: eine Zeile (`require(script.UI.CrystalHud).Start()`).
- `src/shared/Data/CrystalMode.luau` (gemeinsam): neuer Wert `VaultAlertBannerDuration = 2`.

**Layout:** Zeit + Scores + Status + Warnbanner als Stapel oben mittig, aber nur im freien Streifen zwischen Debug-Overlay (oben links, liest dessen Label-Rechtskante) und Minimap (liest `Minimap.Map`-Linkskante), nachgeführt alle 0,25 s. Trage-Anzeige unten mittig, Hinweis darüber. Respawn-Countdown Bildmitte, Ergebnis-Overlay Vollbild (DisplayOrder 6, versteckt den Respawn-Text).

**Test (Studio-Playtest, Rojo 34872)**
- Timer: MatchTimeLeft 172 -> "2:52"; Anzeige = Attribut (Abweichung 0 s, event-gesteuert). Rot ab <= 20 s bestätigt (0:17 bis 0:01 Farbe 1,0.27,0.27; davor weiss). Sudden Death: Statuszeile "Sudden Death", Timer 0:10 laufend (Screenshot).
- Einlagern mit E (user_keyboard_input, Charakter am Hort fixiert, sonst driftet er ausser Reichweite): Score im HUD 7 bzw. 5, Trage-Anzeige 0; Anzeige aktualisiert über Attribut-Signale im selben Frame (Latenz nicht separat gemessen).
- CarriedCrystals 9: kein Hinweis; 10: "Schwer beladen – einlagern!" + Gold; 120: passt ins Feld (TextFits true, auch auf Phone). Kein "/ Maximum".
- Respawn: Tod per Humanoid.Health=0: "Respawn in 5" bis "1", Label verschwindet beim Spawn.
- Warnbanner: VaultAlert per Server-FireClient (Health 345/1234), ~2 s sichtbar, zeigt "Hort-HP". `/vaultdmg` kann bei einem Spieler nicht testen (trifft den gegnerischen Hort, den Gegner-Team-Clients sehen würden). Die Team-Beschränkung liegt im Server (VaultService, nur Teammitglieder) und wurde nur per Code-Lesung, nicht im Playtest geprüft.
- Ergebnis: Sieg real (Rot 5 : 0 Blau nach Einlagern, MatchDuration lokal 30 s); Unentschieden real (0:0, Sudden Death, SuddenDeathMax lokal 10 s; Screenshot); Niederlage per Server-FireAllClients (winner=Blau) – nicht über echten Spielverlauf; Overlay verschwindet im Countdown. Match.luau-Änderung zurückgesetzt, nicht committet.
- Device-Simulator iPhone 17 Pro quer (Viewport 750x381, UIScale 0,7), gemessen: Stapel x 479-603 (Debug-Overlay endet bei 472, Minimap beginnt bei 612), Banner y 54-86, Timer/Scores y 5-51; Carry x 325-423 y 280-311, Hinweis x 257-492 y 262-277; JumpButton x 655-725 y 233-303; Minimap y 8-91. Keine Überlappung, alles im Viewport; Texte TextFits true. Simulator danach auf default.
- Console: keine neuen Errors/Warnings (bekannt: ContentId 203785492, "Infinite yield PlayerModule" aus MovementState, nicht von diesem Task).
- Nicht geprüft: Portrait, Team-Sicht von Spielern des Gegnerteams, mehrere echte Spieler.

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->
- Debug-Overlay (T-104) ist 460 px breit und lässt auf Phone quer nur ~140 px Streifen zwischen sich und der Minimap; HUD weicht dynamisch aus. Overlay verkleinern oder per Config ausblenden wäre sinnvoll.
- `/vaultdmg` trifft nur den gegnerischen Hort; ein Debugbefehl für den eigenen Hort würde den Banner-Test mit einem Spieler erlauben.

## Review
<!-- reviewer -->
