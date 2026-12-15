# Kick Ascendants

Roblox-Spiel: 4v4-Luftkämpfe mit freiem 3D-Flug und Kick-Nahkampf. Mechanisch inspiriert vom
Mobile-Spiel Kick-Flight (Grenge), aber mit **eigenen** Charakteren, Namen, Optik und Assets.
Zwei Entwickler, jeder mit eigenem Claude-Konto. Dieses File ist der gemeinsame Kontext.

## Pflichtlektüre vor jeder Arbeit
- `docs/IP-RICHTLINIE.md` – was wir vom Original übernehmen dürfen und was nicht. **Verbindlich.**
- `docs/WORKFLOW.md` – wie Agents und Menschen zusammenarbeiten.
- `docs/design/GDD.md` – aktueller Spielentwurf (Single Source of Truth fürs Design).

## Agenten
| Agent | Rolle | Schreibt nach |
|---|---|---|
| `researcher` | Recherchiert Mechaniken des Originals im Web, abstrahiert sie | `docs/research/` |
| `planner` | Macht aus Recherche + GDD konkrete Tasks mit Akzeptanzkriterien | `docs/design/`, `docs/tasks/` |
| `implementer` | Setzt genau einen Task in Luau um und testet ihn | `src/` |
| `reviewer` | Prüft Code gegen Task, Konventionen und Playtest. Ändert nichts. | `docs/tasks/` (Review-Abschnitt) |
| `asset-designer` | Entwirft und generiert **originale** Assets aus Funktionsbeschreibungen (Clean Room) | `assets/pending/`, `docs/assets/` |
| `ip-checker` | Vergleicht Entwürfe mit dem Original, blockiert zu grosse Ähnlichkeit | `docs/assets/review/` |

Workflows starten über die Skills `/research`, `/feature`, `/asset`, `/status`.
Subagents können keine weiteren Subagents starten – orchestriert wird immer aus der Hauptsession.

## Harte Regeln
1. **Code nur in `src/` als Datei bearbeiten, nie per Studio-MCP.** Rojo synct Dateien → Studio;
   Änderungen in Studio gehen verloren. Studio-MCP nur zum Lesen, Playtesten, Console-Output.
2. **Nie auf `main` committen oder pushen.** Feature-Branch `feature/T-xxx-kurzname` + Pull Request.
   Gemergt wird nur per Cross-Review: Der Agent des **anderen** Entwicklers prüft den PR (`/pr-review`),
   gibt ihn auf GitHub frei und merged ihn. Eigene PRs merged ein Agent nie.
3. **Nie Assets zu Roblox hochladen.** Assets landen in `assets/pending/`. Hochladen tut nur ein Mensch
   nach Freigabe (siehe IP-Richtlinie, Abschnitt Upload). Grund: automatisch hochgeladene, ungeprüfte
   Bilder haben bereits einmal zu einem permanenten Account-Ban geführt.
4. **Keine Namen, Texte, Bilder, Sounds oder Modelle des Originals ins Repo.** Nur Links und
   eigene Beschreibungen in eigenen Worten.
5. **Ownership respektieren** (siehe unten). Fremde Bereiche nur ändern, wenn der Task es ausdrücklich sagt.

## Ownership
- `src/server/Movement/`, `src/client/Movement/`, `src/server/Combat/`, `src/client/Combat/`, `src/client/Camera/` → **Patrick** (Movement/Combat)
- `src/server/Match/`, `src/server/Modes/`, `src/client/UI/`, `src/server/Guardians/` → **Fabian** (Match/Modus)
- `src/shared/` → gemeinsam; Änderungen im PR-Text erwähnen
- PRs von Patrick reviewt und merged Fabians Agent, und umgekehrt (`/pr-review`, siehe `docs/WORKFLOW.md`).

## Architektur
- Rojo-Projekt: `src/server` → ServerScriptService, `src/client` → StarterPlayerScripts, `src/shared` → ReplicatedStorage.Shared
- Ein Modul pro System (`ModuleScript`), Einstieg über je ein `init.server.luau` / `init.client.luau`
- **Movement:** clientseitig (Network Ownership beim Spieler), `LinearVelocity` + `AlignOrientation` am
  HumanoidRootPart. Server prüft nur Plausibilität (Max-Speed, Teleport-Erkennung).
- **Combat:** Client erkennt Treffer → `Remotes.KickHit:FireServer(targetId, hitData)` → Server validiert
  Distanz, Cooldown, Winkel (mit Ping-Toleranz) → Schaden/Knockback.
- **Remotes:** alle in `src/shared/Remotes.luau` definiert, Ordner `ReplicatedStorage.Remotes`. Namen in PascalCase.
- **Daten:** Kicker, Skills, Balancing-Werte als Tabellen in `src/shared/Data/`. Keine Magic Numbers im Code.

## Konventionen
- `--!strict` in allen neuen Modulen
- `task.wait`/`task.spawn`/`task.delay`, nie `wait`/`spawn`/`delay`
- Services oben im Modul via `game:GetService`
- Kein `while true do` ohne Abbruchbedingung; Verbindungen aufräumen (`Maid`/`Trove`-Muster oder manuell)
- Server vertraut dem Client nie bei Schaden, Punkten, Währung
