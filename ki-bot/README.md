# KI-Bot für Autox.js

Ein Bot, der deinen Handy-Bildschirm sieht und Aufgaben für dich erledigt.
Du schreibst einen Auftrag in normaler Sprache. Der Bot macht Bildschirmfotos,
lässt Claude entscheiden, was zu tun ist, und tippt, wischt oder schreibt
dann selbst.

## Einrichtung

1. **Autox.js** auf dem Android-Handy installieren.
2. In Autox.js die **Bedienungshilfe** und die **Schwebefenster-Berechtigung** erlauben.
3. `ki-bot.js` aufs Handy kopieren und in Autox.js öffnen.
4. Einen Claude-API-Schlüssel auf https://console.anthropic.com erstellen.
5. Skript starten. Beim ersten Start fragt der Bot nach dem Schlüssel und
   speichert ihn nur auf dem Handy.

## Benutzung

Skript starten, Auftrag eingeben, fertig. Beispiele:

- „Öffne die Einstellungen und schalte den Dunkelmodus ein“
- „Öffne YouTube und suche nach Lo-Fi-Musik“
- „Stelle einen Wecker auf 7:30 Uhr“
- „Schreib in WhatsApp an Mama: Komme heute später“

Ein kleines Fenster zeigt, was der Bot gerade denkt. Mit **Stopp** brichst du jederzeit ab.

## Was der Bot kann

| Aktion           | Bedeutung                           |
|------------------|-------------------------------------|
| `tippen`         | Auf eine Stelle tippen              |
| `lange_druecken` | Lange auf eine Stelle drücken       |
| `wischen`        | Von einem Punkt zum anderen wischen |
| `text`           | Text ins aktive Eingabefeld tippen  |
| `zurueck`/`home` | Zurück- bzw. Home-Taste             |
| `app_oeffnen`    | Eine App per Namen starten          |
| `fertig`         | Auftrag erledigt                    |

## Einstellungen (oben im Skript)

- `MAX_SCHRITTE`: höchstens so viele Schritte pro Auftrag (Standard 25)
- `BILD_BREITE`: Größe der Bildschirmfotos. Kleiner ist billiger, größer ist genauer.
- `PAUSE_NACH_AKTION`: Wartezeit nach jeder Aktion

## Kosten und Grenzen

- Jeder Schritt ist eine API-Anfrage mit Bild und kostet ein paar Cent-Bruchteile.
  Ein Auftrag mit 10 Schritten kostet grob 2 bis 5 Cent.
- Der Bot braucht pro Schritt ein paar Sekunden. Für schnelle Echtzeit-Sachen
  wie Action-Spiele ist er nicht gemacht.
- Online-Spiele gegen echte Spieler (z. B. Brawl Stars, Clash Royale, PUBG) sind gesperrt.
  Bots verstoßen dort gegen die Regeln und führen zu Kontosperren.
- Käufe, Passwörter und Zahlungsdaten fasst der Bot nicht an.
