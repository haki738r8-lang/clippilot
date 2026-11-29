# KI-Bot – Android-App

Eine eigene Android-App, die den Bildschirm sieht und für dich in **allen Apps**
tippt, wischt und schreibt. Du sagst ihr in normaler Sprache, was sie tun soll.
Claude schaut sich jedes Bildschirmfoto an und entscheidet den nächsten Schritt.

Kein Auto.js nötig. Die App läuft alleine.

## Installieren

1. Auf GitHub im Repo auf **Releases → „KI-Bot (neueste Version)“** gehen
   und `KI-Bot.apk` herunterladen.
2. Die Datei auf dem Handy öffnen. Android fragt nach der Erlaubnis
   „Unbekannte Apps installieren“. Für den Browser bzw. Dateimanager erlauben.
3. Installieren und öffnen.

Benötigt **Android 11 oder neuer**.

## Einrichten

1. In der App auf **„Bedienungshilfe aktivieren“** tippen und dort **KI-Bot** einschalten.
   (Bei manchen Handys unter „Installierte Apps“ / „Heruntergeladene Apps“.
   Auf Android 13+ evtl. vorher in den App-Infos über ⋮ „Eingeschränkte Einstellungen zulassen“.)
2. Den **Claude-API-Schlüssel** eintragen (erstellen auf https://console.anthropic.com).
   Er wird nur auf deinem Handy gespeichert.

## Benutzen

Auftrag eintippen und **Bot starten**. Beispiele:

- „Öffne die Einstellungen und schalte den Dunkelmodus ein“
- „Öffne YouTube und suche nach Lo-Fi-Musik“
- „Stelle einen Wecker auf 7:30 Uhr“
- „Schreib in WhatsApp an Mama: Komme heute später“

Der Bot geht zum Startbildschirm und legt los. Ein kleines Fenster zeigt, was er
gerade denkt. Mit **Stopp** brichst du jederzeit ab.

## Wie es funktioniert

| Teil | Aufgabe |
|---|---|
| `BotService.kt` | Bedienungshilfe: macht Bildschirmfotos, liest Texte/Knöpfe aus, führt Gesten aus |
| `ClaudeClient.kt` | Schickt Foto + Elementliste an Claude und bekommt die nächste Aktion zurück |
| `MainActivity.kt` | Oberfläche: Schlüssel, Auftrag, Start/Stopp, Protokoll |

Aktionen: tippen, lange drücken, wischen, Text eingeben, zurück, Home, App öffnen, warten.

## Kosten und Grenzen

- Pro Schritt eine API-Anfrage mit Bild. Ein Auftrag mit 10 Schritten kostet grob 2–5 Cent.
- Pro Schritt ein paar Sekunden. Für Echtzeit-Action ist der Bot nicht gemacht.
- Online-Spiele gegen echte Spieler (Brawl Stars und andere Supercell-Spiele, PUBG, CoD …)
  sind gesperrt. Bots verstoßen dort gegen die Regeln und führen zu Kontosperren.
- Käufe, Passwörter und Zahlungsdaten fasst der Bot nicht an.

## Selbst bauen

Mit Android Studio den Ordner `ki-bot-app` öffnen, oder:

```
cd ki-bot-app
gradle assembleDebug
```

GitHub baut die APK bei jeder Änderung automatisch (`.github/workflows/ki-bot-apk.yml`).
