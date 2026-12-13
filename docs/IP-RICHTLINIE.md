# IP-Richtlinie – was wir vom Original übernehmen dürfen

Gilt für Menschen und alle Agents. Ich bin kein Anwalt; das hier ist eine vorsichtige Arbeitsregel,
keine Rechtsberatung. Im Zweifel gilt immer die strengere Auslegung.

## Grundprinzip
Urheberrecht schützt den **konkreten Ausdruck** (Bilder, Modelle, Texte, Musik, Charakterdesigns, Namen
als Marken), nicht **Ideen und Spielregeln**. Wir bauen also nach, *wie das Spiel funktioniert*,
aber nicht, *wie es aussieht und heisst*.

## 🟢 Erlaubt (übernehmen, so genau wie wir wollen)
- Spielmechaniken: freier 3D-Flug, Kick-Nahkampf, Knockback, Ausweichen, Boost
- Matchstruktur: 4v4, Rundenlänge, Respawn-Regeln
- Spielmodi als Regelwerk (Kristalle sammeln, Flaggen-Modus, Ball-Modus)
- NPC-Rollen (z. B. starke neutrale Wächter auf dem Feld)
- Zahlen und Balancing-Verhältnisse, soweit aus Beobachtung abgeleitet
- Allgemeiner Stil: Anime-/Cel-Shading-Look, bunte Himmelsarenen – ein **Genre-Stil** ist nicht geschützt
- UI-Funktionen (Minimap zeigt Kristalle, Teamkameraden etc.) – mit eigenem Layout und eigener Optik

## 🔴 Verboten
- Namen des Spiels, der Charaktere, Skills, Modi, Items, Maps (eigene Namen erfinden!)
- Screenshots, Artworks, Icons, Logos, Sounds, Musik, Texte des Originals ins Repo oder ins Spiel
- **Screenshots/Artworks des Originals als Input für Bild- oder 3D-Generierung**
  (image-to-image, image-to-3D, „mach das in meinem Stil“) – das Ergebnis ist eine Bearbeitung des
  geschützten Werks, egal wie stark die KI es verändert. Das ist keine Grauzone.
- Charakterdesigns, die man trotz anderem Namen als bestimmten Original-Charakter erkennt
  (gleiche Silhouette + Farbschema + Accessoires)
- Map-Layouts 1:1 nachbauen
- In Titel, Beschreibung, Thumbnails oder Tags mit dem Original werben („Kick-Flight auf Roblox“)

## 🟡 Grauzone – nur mit Freigabe durch einen Menschen
- Ein Element ist funktional fast zwingend und sieht deshalb ähnlich aus (z. B. Jet-Stiefel mit Düsen)
- Ein Mode-Regelwerk ist sehr spezifisch und ungewöhnlich
- Der `ip-checker` vergibt Ähnlichkeit „mittel“

## Clean-Room-Prozess für Assets
Das ist der Mechanismus, der uns schützt – nicht „die KI verändert es ja“.

1. **Wer das Original sieht, entwirft nicht. Wer entwirft, sieht das Original nicht.**
   - `researcher` und `ip-checker` dürfen das Original ansehen.
   - `asset-designer` hat **keinen Webzugriff** und darf `docs/research/` nicht lesen.
2. Der `planner` schreibt für jedes Asset einen **Funktions-Brief** in `docs/assets/briefs/`:
   nur Spielfunktion, Gameplay-Lesbarkeit, eigener Name, eigener Stil-Rahmen. Keine Beschreibung des
   Original-Aussehens, keine Original-Namen.
3. `asset-designer` erzeugt aus dem Brief mehrere Konzepte → `assets/pending/`.
4. `ip-checker` vergleicht mit öffentlich sichtbarem Original-Material und bewertet Ähnlichkeit
   (niedrig / mittel / hoch). Hoch → verworfen, mittel → Mensch entscheidet.
5. Ein Mensch gibt frei. Erst dann Upload.

## Upload zu Roblox
- Nur ein Mensch lädt hoch, nach Sichtprüfung jedes einzelnen Assets.
- Immer **unter der Gruppe** hochladen, nie unter einem Privat-Account.
- Prüfen auf Roblox-Moderation: keine Haut-lastigen Texturen, keine Texte/Symbole, die als
  Hassymbol, Gang-Zeichen o. Ä. gelesen werden könnten, keine realen Marken/Logos.
- Nie Batch-Uploads aus einer Pipeline ohne Sichtprüfung.
