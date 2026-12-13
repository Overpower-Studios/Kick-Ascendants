---
name: status
description: Projektstand von Kick Ascendants – Tasks nach Status, offene PRs, Assets in Prüfung, offene Design-Entscheidungen. Aufruf mit /status.
---

# /status

Lies `docs/tasks/*.md`, `docs/assets/*.md`, „Offene Entscheidungen“ in `docs/design/GDD.md`,
und falls `gh` verfügbar ist `gh pr list`.

Ausgabe, knapp:
- **In Arbeit / Review:** Task, Owner, Branch
- **Bereit zum Start** (geplant, Abhängigkeiten erfüllt): Task, Owner
- **Blockiert:** Task, woran
- **Offene PRs**
- **Assets:** pending (mit IP-Urteil), freigegeben aber nicht hochgeladen
- **Offene Entscheidungen** für die Menschen
- **Vorschlag:** der eine sinnvollste nächste Schritt
