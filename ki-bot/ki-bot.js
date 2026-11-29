/**
 * KI-Bot für Autox.js
 * --------------------
 * Ein Assistent, der den Bildschirm sieht und dein Handy bedient.
 * Du gibst einen Auftrag ein (z. B. "Öffne die Einstellungen und schalte
 * den Dunkelmodus ein"). Der Bot macht ein Bildschirmfoto, fragt Claude,
 * was als Nächstes zu tun ist, und führt die Aktion aus: tippen, wischen,
 * Text schreiben, zurück, Home, App öffnen. Das wiederholt er, bis der
 * Auftrag erledigt ist oder das Schrittlimit erreicht ist.
 *
 * Voraussetzungen:
 *  - Autox.js (oder Auto.js) mit aktivierter Bedienungshilfe
 *  - Ein Claude-API-Schlüssel (https://console.anthropic.com)
 *
 * Wichtig: Der Bot ist für Alltagsaufgaben gedacht. Online-Spiele gegen
 * echte Spieler sind gesperrt (siehe GESPERRTE_APPS), weil Bots dort
 * gegen die Regeln der Spiele verstoßen und zu Kontosperren führen.
 */

// ---------------- Einstellungen ----------------
var MODELL = "claude-opus-5-5";
var MAX_SCHRITTE = 25;          // Sicherheitslimit pro Auftrag
var BILD_BREITE = 720;          // Bildschirmfoto wird auf diese Breite verkleinert
var PAUSE_NACH_AKTION = 1200;   // ms warten, damit der Bildschirm reagieren kann
var GESPERRTE_APPS = [
  "com.supercell.",             // Brawl Stars, Clash Royale, Clash of Clans …
  "com.tencent.ig",             // PUBG Mobile
  "com.activision.callofduty",
  "com.mobile.legends",
  "com.riotgames."
];

// ---------------- Start ----------------
auto.waitFor();                 // Bedienungshilfe muss aktiv sein
if (!requestScreenCapture()) {
  toast("Ohne Bildschirmaufnahme kann der Bot nichts sehen.");
  exit();
}

var speicher = storages.create("ki-bot");
var apiKey = speicher.get("apiKey");
if (!apiKey) {
  apiKey = dialogs.rawInput("Claude-API-Schlüssel eingeben (wird nur auf diesem Handy gespeichert):", "");
  if (!apiKey) { toast("Kein Schlüssel eingegeben."); exit(); }
  speicher.put("apiKey", apiKey.trim());
  apiKey = apiKey.trim();
}

var auftrag = dialogs.rawInput("Was soll der Bot für dich tun?", speicher.get("letzterAuftrag", ""));
if (!auftrag) { toast("Kein Auftrag."); exit(); }
speicher.put("letzterAuftrag", auftrag);

try { http.__okhttp__.setTimeout(90000); } catch (e) { /* ältere Versionen */ }

// ---------------- Statusfenster ----------------
var fenster = floaty.window(
  <frame gravity="center" bg="#cc1d2433">
    <vertical padding="8">
      <text id="status" textColor="#ffffff" textSize="13sp" maxLines="4" w="220dp">Startet …</text>
      <button id="stopp" text="Stopp" h="40dp" />
    </vertical>
  </frame>
);
fenster.setPosition(20, 120);
var gestoppt = false;
fenster.stopp.click(function () { gestoppt = true; status("Wird gestoppt …"); });

function status(text) {
  log(text);
  ui.run(function () { fenster.status.setText(text); });
}

// ---------------- Claude fragen ----------------
var SYSTEM = [
  "Du steuerst ein Android-Handy, um den Auftrag des Nutzers zu erledigen.",
  "Du bekommst ein Bildschirmfoto und die bisherigen Schritte und wählst genau EINE nächste Aktion.",
  "Koordinaten beziehen sich auf das Bildschirmfoto in Pixeln (Ursprung oben links).",
  "Ignoriere das kleine dunkle Statusfenster mit dem Stopp-Knopf, es gehört zum Bot.",
  "Aktionen: tippen (x,y), lange_druecken (x,y), wischen (x,y nach x2,y2), text (tippt 'text' ins fokussierte Feld),",
  "zurueck, home, app_oeffnen (App-Name in 'text'), warten, fertig (Auftrag erledigt, kurze Zusammenfassung in 'text'),",
  "abbrechen (Auftrag nicht machbar oder nicht erlaubt, Grund in 'text').",
  "Nicht benutzte Felder setzt du auf 0 bzw. leeren Text.",
  "Spiele keine Online-Spiele gegen echte Menschen, tätige keine Käufe und gib keine Passwörter oder Zahlungsdaten ein;",
  "in solchen Fällen wähle abbrechen."
].join("\n");

var SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: ["gedanke", "aktion", "x", "y", "x2", "y2", "text"],
  properties: {
    gedanke: { type: "string", description: "Kurz: was du siehst und warum du diese Aktion wählst" },
    aktion: { type: "string", enum: ["tippen", "lange_druecken", "wischen", "text", "zurueck", "home", "app_oeffnen", "warten", "fertig", "abbrechen"] },
    x: { type: "integer" }, y: { type: "integer" },
    x2: { type: "integer" }, y2: { type: "integer" },
    text: { type: "string" }
  }
};

function frageClaude(bildBase64, breite, hoehe, verlauf) {
  var anfrage = {
    model: MODELL,
    max_tokens: 4000,
    output_config: { effort: "low", format: { type: "json_schema", schema: SCHEMA } },
    fallbacks: "default",
    system: SYSTEM,
    messages: [{
      role: "user",
      content: [
        { type: "image", source: { type: "base64", media_type: "image/jpeg", data: bildBase64 } },
        { type: "text", text:
          "Auftrag: " + auftrag +
          "\nBildschirmfoto: " + breite + " x " + hoehe + " Pixel." +
          "\nBisherige Schritte:\n" + (verlauf.length ? verlauf.join("\n") : "(noch keine)") +
          "\nWas ist die nächste Aktion?" }
      ]
    }]
  };

  var antwort = http.request("https://api.anthropic.com/v1/messages", {
    method: "POST",
    contentType: "application/json",
    headers: {
      "x-api-key": apiKey,
      "anthropic-version": "2023-06-01",
      "anthropic-beta": "server-side-fallback-2026-07-01"
    },
    body: JSON.stringify(anfrage)
  });

  var daten = antwort.body.json();
  if (antwort.statusCode === 401) {
    speicher.remove("apiKey");
    throw new Error("API-Schlüssel ungültig. Beim nächsten Start neu eingeben.");
  }
  if (antwort.statusCode !== 200) {
    throw new Error("API-Fehler " + antwort.statusCode + ": " + (daten.error ? daten.error.message : ""));
  }
  if (daten.stop_reason === "refusal") {
    return { gedanke: "Claude hat abgelehnt.", aktion: "abbrechen", x: 0, y: 0, x2: 0, y2: 0, text: "Anfrage abgelehnt" };
  }
  for (var i = 0; i < daten.content.length; i++) {
    if (daten.content[i].type === "text") return JSON.parse(daten.content[i].text);
  }
  throw new Error("Keine Antwort von Claude erhalten.");
}

// ---------------- Hilfsfunktionen ----------------
function istGesperrt() {
  var paket = currentPackage() || "";
  for (var i = 0; i < GESPERRTE_APPS.length; i++) {
    if (paket.indexOf(GESPERRTE_APPS[i]) === 0) return paket;
  }
  return null;
}

function bildschirmfoto() {
  var voll = captureScreen();
  var faktor = BILD_BREITE / voll.getWidth();
  var klein = images.resize(voll, [BILD_BREITE, Math.round(voll.getHeight() * faktor)]);
  var ergebnis = {
    base64: images.toBase64(klein, "jpg", 70),
    breite: klein.getWidth(),
    hoehe: klein.getHeight(),
    faktor: faktor
  };
  klein.recycle();
  return ergebnis;
}

function fuehreAus(a, faktor) {
  var sx = function (v) { return Math.round(v / faktor); };
  switch (a.aktion) {
    case "tippen":         click(sx(a.x), sx(a.y)); break;
    case "lange_druecken": press(sx(a.x), sx(a.y), 800); break;
    case "wischen":        swipe(sx(a.x), sx(a.y), sx(a.x2), sx(a.y2), 400); break;
    case "text":           setText(a.text); break;
    case "zurueck":        back(); break;
    case "home":           home(); break;
    case "app_oeffnen":    launchApp(a.text); break;
    case "warten":         sleep(1500); break;
  }
}

// ---------------- Hauptschleife ----------------
var verlauf = [];
try {
  for (var schritt = 1; schritt <= MAX_SCHRITTE && !gestoppt; schritt++) {
    var gesperrt = istGesperrt();
    if (gesperrt) { status("Gestoppt: " + gesperrt + " ist für den Bot gesperrt."); break; }

    status("Schritt " + schritt + ": schaue auf den Bildschirm …");
    var foto = bildschirmfoto();
    var a = frageClaude(foto.base64, foto.breite, foto.hoehe, verlauf);
    if (gestoppt) break;

    status("Schritt " + schritt + ": " + a.aktion + "\n" + a.gedanke);
    if (a.aktion === "fertig")   { status("Fertig: " + a.text); break; }
    if (a.aktion === "abbrechen") { status("Abgebrochen: " + a.text); break; }

    fuehreAus(a, foto.faktor);
    verlauf.push(schritt + ". " + a.aktion +
      (a.aktion === "tippen" || a.aktion === "lange_druecken" ? " bei (" + a.x + "," + a.y + ")" : "") +
      (a.text ? " \"" + a.text + "\"" : "") + " | " + a.gedanke);
    if (verlauf.length > 12) verlauf.shift();
    sleep(PAUSE_NACH_AKTION);
  }
  if (!gestoppt && schritt > MAX_SCHRITTE) status("Schrittlimit (" + MAX_SCHRITTE + ") erreicht.");
} catch (e) {
  status("Fehler: " + e.message);
}

sleep(4000);
fenster.close();
