# T-123: Finale Effekt-Texturen einsetzen (ersetzt Platzhalter)

- **Status:** geplant – **blockiert**, bis ein Mensch die Texturen aus A-101–A-105 geprüft, freigegeben und unter
  der Gruppe hochgeladen hat (IP-Richtlinie, Abschnitt Upload). Agents laden nichts hoch.
- **Owner:** Patrick
- **Branch:** feature/T-123-vfx-finale-texturen
- **Abhängig von:** T-117, T-118, T-119, T-120, T-121; Upload der Assets A-101–A-105 durch einen Menschen (Asset-IDs
  liegen vor). Davor: Entscheidung Teamfarben/Palette (GDD F8/M5), auf die A-101 und A-104 warten.
- **GDD-Abschnitt:** docs/design/GDD.md#stilregeln-in-eigenen-worten

## Ziel
Die Platzhalter-Effekte werden durch die freigegebenen, flächig gezeichneten Flipbook-Texturen ersetzt. Der Takt,
das Budget und die Logik bleiben gleich.

## Umfang
- Asset-IDs in `VfxConfig.Textures` eintragen (eine Stelle). `FlightConfig.Effects.Assets` aus T-013 gibt es seit
  T-117 nicht mehr; Brief A-001 ist durch A-101–A-105 ersetzt und wird nicht eingebaut.
- `Jet`, `Puff`, `Streak`, Speedlines, Nachbild, Bogen und Impact verwenden, wenn eine Textur-ID gesetzt ist,
  `ParticleEmitter` mit Flipbook (Layout laut Brief, `FlipbookFramerate` = `PoseRate`) bzw. `Beam`/`ImageLabel` mit
  Textur; ohne ID weiter der Platzhalter (Fallback, z. B. im Test-Place ohne Assets).
- Einfärbung: graustufige Texturen per `Color` in Teamfarbe (Antrieb, Smear, Streifen) bzw. ungefärbt (Staub, Impact).
- **Nicht** Teil dieses Tasks: neue Effekte, Upload.

## Betroffene Dateien (geplant)
- `src/client/Vfx/Primitives/*.luau`, `src/client/Vfx/Effects/*.luau`
- `src/shared/Data/VfxConfig.luau` (shared)

## Akzeptanzkriterien (im Playtest prüfbar)
- [ ] Mit eingetragenen IDs: alle Effekte aus T-116–T-121 zeigen die Texturen; Flipbook-Bilder wechseln im Takt (12/s).
- [ ] Mit leerer ID für ein Asset: dieser Effekt fällt auf den Platzhalter zurück, keine Errors.
- [ ] Teamfarbe weiter korrekt (2 Clients, verschiedene Teams): Antrieb, Smear und Streifen im jeweiligen Team-Hauptton/-Hellton, ohne feste Zuordnung im Code (Zuordnung laut F8/M5).
- [ ] Alle Kriterien aus T-122 (Performance, Lesbarkeit) gelten weiter.
- [ ] Keine Errors/Warnings in der Console

## Balancing-Startwerte
| Wert | Start | Quelle |
|---|---|---|
| VfxConfig.Textures.* | leer, bis Upload durch einen Menschen | – |

---
## Umsetzung
<!-- implementer: geänderte Dateien, Testvorgehen, Ergebnis pro Kriterium -->

## Notizen für Planner
<!-- implementer: entdeckte Zusatzarbeit -->

## Review
<!-- reviewer -->
