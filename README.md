# ClipPilot

Eine Web-App im Stil von vidIQ: YouTube- und TikTok-Konto verbinden, Video hochladen und mit einem Klick auf beiden Plattformen veröffentlichen. Dazu gibt es Creator-Tools wie einen Titel-Score, Titel-Ideen, einen Hashtag-Generator und Posting-Zeiten.

Die App ist kostenlos. Sie nutzt die offiziellen, kostenlosen APIs von Google und TikTok. Dafür brauchst du **eigene API-Zugangsdaten** (siehe unten).

## Starten

```bash
npm install
cp .env.example .env   # Zugangsdaten eintragen
npm start
```

Dann im Browser öffnen: http://localhost:3000

## YouTube einrichten (ca. 10 Minuten)

1. Gehe zu https://console.cloud.google.com und lege ein Projekt an.
2. **APIs & Dienste → Bibliothek** → „YouTube Data API v3“ aktivieren.
3. **OAuth-Zustimmungsbildschirm** → Typ „Extern“, App-Name eintragen und dich selbst als **Testnutzer** hinzufügen.
4. **Anmeldedaten → OAuth-Client-ID** → Typ „Webanwendung“, autorisierte Weiterleitungs-URI:
   `http://localhost:3000/auth/youtube/callback`
5. Client-ID und Client-Secret in `.env` bei `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` eintragen.

Hinweise:
- Kostenloses Kontingent: 10.000 Einheiten pro Tag, ein Upload kostet ca. 1.600, also **ca. 6 Uploads pro Tag**.
- Solange Google deine App nicht geprüft hat, werden über die API hochgeladene Videos automatisch auf **privat** gesetzt. Für öffentliche Uploads musst du ein Audit beantragen.

## TikTok einrichten

1. Gehe zu https://developers.tiktok.com, registriere dich und erstelle eine App.
2. Füge die Produkte **Login Kit** und **Content Posting API** hinzu (Direct Post aktivieren).
3. Scopes: `user.info.basic`, `video.upload`, `video.publish`.
4. Redirect URI: `http://localhost:3000/auth/tiktok/callback`.
   TikTok verlangt für Web-Apps meist eine **HTTPS-Domain**. Für lokale Tests eignet sich ein Tunnel (z. B. ngrok oder Cloudflare Tunnel). Setze dann `BASE_URL` auf die HTTPS-Adresse.
5. Client Key und Client Secret in `.env` bei `TIKTOK_CLIENT_KEY` / `TIKTOK_CLIENT_SECRET` eintragen.
6. Füge dein TikTok-Konto in der Sandbox als Testnutzer hinzu.

Hinweise:
- Solange TikTok deine App nicht geprüft hat, können Videos nur mit Sichtbarkeit **„Nur ich“** gepostet werden. Für öffentliche Posts musst du die App prüfen lassen.
- Die Auswahl der Sichtbarkeit, die Schalter für Kommentare/Duett/Stitch und der Hinweis zur Music Usage Confirmation sind von TikTok vorgeschrieben und bereits eingebaut.

## Online stellen

Die App läuft auf jedem Node.js-Host (Render, Railway, Fly.io, eigener VPS). Wichtig:
- `BASE_URL` auf deine Domain setzen (https).
- Die Redirect-URIs in Google und TikTok auf die neue Domain anpassen.
- Für mehrere Nutzer einen dauerhaften Session-Store verwenden (z. B. Redis). Ohne ihn verlieren alle beim Neustart die Verbindung.

## Aufbau

- `server.js`: OAuth für Google und TikTok, Upload zu YouTube (resumable) und TikTok (in Teilen), Statusabfrage
- `public/`: Oberfläche (HTML/CSS/JS, ohne Build-Schritt)
- Tokens liegen nur in der Server-Session, nie im Browser. Der Verlauf wird lokal im Browser gespeichert.
