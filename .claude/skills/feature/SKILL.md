---
name: feature
description: Kompletter Feature-Workflow für Kick Ascendants – Recherche, Planung, Umsetzung, Kontrolle. Aufruf mit /feature <thema>, z. B. /feature flugsteuerung.
---

# /feature <thema>

Du orchestrierst die Subagents. Du selbst schreibst keinen Code und keine Recherche – du delegierst,
prüfst Übergaben und hältst den Menschen an genau zwei Stellen an.

## 1. Recherche
- Gibt es `docs/research/<thema>.md` schon und ist sie ausreichend? Dann überspringen.
- Sonst `researcher` mit dem Thema starten.

## 2. Planung
- `planner` starten: GDD aktualisieren, Tasks schneiden, ggf. Asset-Briefs schreiben.
- **STOPP 1 – Mensch:** Zeige eine Kurzfassung: neue Tasks (Nummer, Titel, Owner, Abhängigkeiten),
  offene Entscheidungen aus dem GDD, benötigte Assets. Frage: „Plan so freigeben?“
  Nur bei Ja weiter. Änderungswünsche → zurück an `planner`.

## 3. Umsetzung + Kontrolle (pro Task, in Abhängigkeitsreihenfolge)
Nur Tasks, deren Owner der aktuelle Mensch ist (fragen, falls unklar).
1. `implementer` mit der Task-Datei starten.
2. `reviewer` mit derselben Task-Datei starten.
3. Urteil ÄNDERUNGEN NÖTIG → `implementer` erneut mit dem Review-Abschnitt. **Maximal 3 Runden**,
   danach stoppen und dem Menschen die offenen Mängel zeigen.
4. Urteil FREIGEGEBEN → mit `gh pr create` einen PR öffnen (Titel `T-xxx: …`, Body: Task-Link,
   Review-Urteil, Test-Ergebnisse). Falls `gh` fehlt: dem Menschen den Link zum PR-Erstellen geben.

## 4. Assets
Falls der Plan Asset-Briefs enthält: dem Menschen `/asset A-xxx` vorschlagen – nicht automatisch starten.

## 5. Abschluss
**STOPP 2 – Mensch:** Liste der geöffneten PRs mit je einer Zeile Inhalt. Mergen tut der Mensch
(idealerweise reviewt die andere Person den PR).
