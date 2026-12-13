---
name: asset
description: Clean-Room-Asset-Workflow – Entwurf aus Funktions-Brief, IP-Prüfung, menschliche Freigabe. Aufruf mit /asset A-xxx (Brief muss in docs/assets/briefs/ existieren).
---

# /asset A-xxx

Clean Room: Gib dem `asset-designer` **nur** den Pfad zum Brief. Keine Zusammenfassungen aus
`docs/research/`, keine Links, keine Original-Namen in deinem Auftrag an ihn.

1. Prüfen, dass `docs/assets/briefs/A-xxx-*.md` existiert und keine Original-Namen oder
   Aussehens-Beschreibungen des Originals enthält. Falls doch: abbrechen, an `planner` zurück.
2. `asset-designer` mit dem Brief-Pfad starten.
3. `ip-checker` für `assets/pending/A-xxx/` starten.
4. Urteil **hoch** → `asset-designer` erneut, nur mit den Änderungsvorgaben aus
   `docs/assets/review/A-xxx.md` (nicht mit der Begründung/den Quellen). Maximal 2 Runden.
5. **STOPP – Mensch:** Zeige pro Asset: Konzeptbild-Pfade, IP-Urteil, Begründung.
   Frage, welche Variante freigegeben wird.
6. Bei Freigabe: Dateien von `assets/pending/A-xxx/` nach `assets/approved/A-xxx/` verschieben,
   Status in `docs/assets/A-xxx.md` auf `freigegeben` setzen.
7. **Nicht hochladen.** Dem Menschen sagen: Upload manuell unter der Gruppe, nach
   `docs/IP-RICHTLINIE.md` → „Upload zu Roblox“, danach Asset-ID in `docs/assets/A-xxx.md` eintragen.
