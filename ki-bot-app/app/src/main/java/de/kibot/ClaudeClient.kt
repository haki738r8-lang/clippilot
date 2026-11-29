package de.kibot

import org.json.JSONArray
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Eine Aktion, die Claude für den nächsten Schritt gewählt hat. */
data class Aktion(
    val gedanke: String,
    val aktion: String,
    val x: Int, val y: Int,
    val x2: Int, val y2: Int,
    val text: String,
)

/**
 * Fragt Claude anhand eines Bildschirmfotos nach der nächsten Aktion.
 * Direkte HTTP-Anfrage an die Messages API, damit die App ohne
 * zusätzliche Bibliotheken auskommt.
 */
class ClaudeClient(private val apiKey: String) {

    companion object {
        private const val URL_MESSAGES = "https://api.anthropic.com/v1/messages"
        private const val MODELL = "claude-opus-5-5"

        private val SYSTEM = """
            Du steuerst ein Android-Handy, um den Auftrag des Nutzers zu erledigen.
            Du bekommst ein Bildschirmfoto, eine Liste der sichtbaren Bedienelemente und die bisherigen Schritte.
            Wähle genau EINE nächste Aktion.
            Koordinaten beziehen sich auf das Bildschirmfoto in Pixeln (Ursprung oben links).
            Die Elementliste nennt den Mittelpunkt jedes Elements in denselben Koordinaten; nutze sie zum genauen Tippen.
            Aktionen:
            - tippen (x,y), lange_druecken (x,y), wischen (von x,y nach x2,y2)
            - text: schreibt 'text' in das gerade aktive Eingabefeld (vorher ins Feld tippen)
            - zurueck, home, warten
            - app_oeffnen: startet die App mit dem Namen in 'text'
            - fertig: Auftrag erledigt, kurze Zusammenfassung in 'text'
            - abbrechen: Auftrag nicht machbar oder nicht erlaubt, Grund in 'text'
            Nicht benutzte Felder setzt du auf 0 bzw. leeren Text.
            Spiele keine Online-Spiele gegen echte Menschen, tätige keine Käufe und gib keine Passwörter
            oder Zahlungsdaten ein; wähle in solchen Fällen abbrechen.
            Antworte auf Deutsch.
        """.trimIndent()

        private val SCHEMA = JSONObject(
            """
            {
              "type": "object",
              "additionalProperties": false,
              "required": ["gedanke", "aktion", "x", "y", "x2", "y2", "text"],
              "properties": {
                "gedanke": {"type": "string", "description": "Kurz: was du siehst und warum du diese Aktion wählst"},
                "aktion": {"type": "string", "enum": ["tippen", "lange_druecken", "wischen", "text", "zurueck", "home", "app_oeffnen", "warten", "fertig", "abbrechen"]},
                "x": {"type": "integer"}, "y": {"type": "integer"},
                "x2": {"type": "integer"}, "y2": {"type": "integer"},
                "text": {"type": "string"}
              }
            }
            """.trimIndent()
        )
    }

    fun naechsteAktion(
        bildBase64: String,
        breite: Int,
        hoehe: Int,
        auftrag: String,
        app: String,
        elemente: String,
        verlauf: List<String>,
    ): Aktion {
        val frage = buildString {
            append("Auftrag: ").append(auftrag).append('\n')
            append("Aktuelle App: ").append(app).append('\n')
            append("Bildschirmfoto: ").append(breite).append(" x ").append(hoehe).append(" Pixel\n")
            append("Sichtbare Elemente:\n").append(elemente).append('\n')
            append("Bisherige Schritte:\n")
            append(if (verlauf.isEmpty()) "(noch keine)" else verlauf.joinToString("\n"))
            append("\nWas ist die nächste Aktion?")
        }

        val inhalt = JSONArray()
            .put(JSONObject().put("type", "image").put("source",
                JSONObject().put("type", "base64").put("media_type", "image/jpeg").put("data", bildBase64)))
            .put(JSONObject().put("type", "text").put("text", frage))

        val anfrage = JSONObject()
            .put("model", MODELL)
            .put("max_tokens", 4000)
            .put("output_config", JSONObject()
                .put("effort", "low")
                .put("format", JSONObject().put("type", "json_schema").put("schema", SCHEMA)))
            .put("fallbacks", "default")
            .put("system", SYSTEM)
            .put("messages", JSONArray().put(JSONObject().put("role", "user").put("content", inhalt)))

        val verbindung = URL(URL_MESSAGES).openConnection() as HttpURLConnection
        try {
            verbindung.requestMethod = "POST"
            verbindung.doOutput = true
            verbindung.connectTimeout = 30_000
            verbindung.readTimeout = 120_000
            verbindung.setRequestProperty("content-type", "application/json")
            verbindung.setRequestProperty("x-api-key", apiKey)
            verbindung.setRequestProperty("anthropic-version", "2023-06-01")
            verbindung.setRequestProperty("anthropic-beta", "server-side-fallback-2026-07-01")
            verbindung.outputStream.use { it.write(anfrage.toString().toByteArray(Charsets.UTF_8)) }

            val status = verbindung.responseCode
            val strom = if (status in 200..299) verbindung.inputStream else verbindung.errorStream
            val antwortText = strom?.bufferedReader()?.use { it.readText() } ?: ""

            if (status == 401) throw IOException("API-Schlüssel ungültig. Bitte in der App prüfen.")
            if (status == 429) throw IOException("Zu viele Anfragen oder Guthaben aufgebraucht (429).")
            if (status != 200) {
                val meldung = runCatching { JSONObject(antwortText).getJSONObject("error").getString("message") }
                    .getOrDefault(antwortText.take(200))
                throw IOException("API-Fehler $status: $meldung")
            }

            val antwort = JSONObject(antwortText)
            if (antwort.optString("stop_reason") == "refusal") {
                return Aktion("Claude hat die Anfrage abgelehnt.", "abbrechen", 0, 0, 0, 0, "Anfrage abgelehnt")
            }
            val bloecke = antwort.getJSONArray("content")
            for (i in 0 until bloecke.length()) {
                val block = bloecke.getJSONObject(i)
                if (block.getString("type") == "text") {
                    val j = JSONObject(block.getString("text"))
                    return Aktion(
                        gedanke = j.optString("gedanke"),
                        aktion = j.optString("aktion", "warten"),
                        x = j.optInt("x"), y = j.optInt("y"),
                        x2 = j.optInt("x2"), y2 = j.optInt("y2"),
                        text = j.optString("text"),
                    )
                }
            }
            throw IOException("Keine Antwort von Claude erhalten.")
        } finally {
            verbindung.disconnect()
        }
    }
}
