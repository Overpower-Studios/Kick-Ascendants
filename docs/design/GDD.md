# Kick Ascendants – Game Design Document

Single Source of Truth fürs Design. Gepflegt vom `planner`, entschieden von den Menschen.
Eigene Namen überall – keine Namen aus dem Original (siehe `docs/IP-RICHTLINIE.md`).

## Pitch
Teambasierte Luftkämpfe: Zwei Teams à 4 Spieler fliegen frei durch eine Himmelsarena, kämpfen mit
Tritten und Spezialfähigkeiten und spielen um Ziele. Kurze Matches (~3 min), schneller Einstieg.

## Kernschleife
Lobby → Charakter wählen → Match (3 min) → Ergebnis → Belohnung → Lobby

## Systeme (Startstand – vom planner zu verfeinern)
### Flug
Freie Bewegung in alle Richtungen, Boost, Ausweichmanöver. Details: `docs/research/flug.md` (folgt)

### Kampf
Nahkampf-Tritte mit Knockback, Spezialfähigkeit pro Charakter mit Cooldown.

### Charaktere („Ascendants“ – Arbeitsname)
Mehrere spielbare Charaktere mit unterschiedlichen Werten (HP, Tempo, Schaden) und je einer Fähigkeit.
Rollen statt Kopien: z. B. Tank, Schneller Jäger, Unterstützer.

### Modi
1. **Kristall-Modus** (Arbeitsname): Teams sammeln Kristalle im Feld; mehr Kristalle bei Ende = Sieg.
2. Weitere Modi später.

### Wächter
Starke neutrale NPCs im Feld, die man als Team besiegen kann; Belohnung TBD.

## Offene Entscheidungen
- [ ] Endgültiger Name für Charaktere / „Ascendants“-Begriff
- [ ] Steuerung PC vs. Mobile – beide von Anfang an?
- [ ] Matchmaking: eigener Lobby-Place oder alles in einem Place für den Prototyp?
