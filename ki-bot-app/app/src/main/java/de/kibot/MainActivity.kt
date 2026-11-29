package de.kibot

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.text.InputType
import android.view.Gravity
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast

class MainActivity : Activity() {

    private lateinit var status: TextView
    private lateinit var protokoll: TextView
    private lateinit var protokollScroll: ScrollView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val prefs = getSharedPreferences("kibot", MODE_PRIVATE)
        val d = resources.displayMetrics.density
        fun dp(v: Int) = (v * d).toInt()

        val titel = TextView(this).apply {
            text = "KI-Bot"
            textSize = 26f
        }
        val untertitel = TextView(this).apply {
            text = "Sag dem Bot, was er auf deinem Handy erledigen soll. Er schaut auf den Bildschirm und tippt für dich."
            textSize = 14f
        }
        status = TextView(this).apply { textSize = 14f }

        val hilfeKnopf = Button(this).apply {
            text = "1. Bedienungshilfe aktivieren"
            setOnClickListener { startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)) }
        }

        val schluessel = EditText(this).apply {
            hint = "2. Claude-API-Schlüssel (sk-ant-…)"
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
            setText(prefs.getString("apiKey", ""))
        }

        val auftrag = EditText(this).apply {
            hint = "3. Auftrag, z. B. „Öffne YouTube und suche nach Lo-Fi-Musik“"
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
            minLines = 3
            gravity = Gravity.TOP or Gravity.START
            setText(prefs.getString("auftrag", ""))
        }

        val start = Button(this).apply {
            text = "Bot starten"
            setOnClickListener {
                val key = schluessel.text.toString().trim()
                val was = auftrag.text.toString().trim()
                prefs.edit().putString("apiKey", key).putString("auftrag", was).apply()
                val dienst = BotService.instance
                when {
                    dienst == null -> toast("Bitte zuerst die Bedienungshilfe „KI-Bot“ aktivieren.")
                    key.isEmpty() -> toast("Bitte den API-Schlüssel eingeben.")
                    was.isEmpty() -> toast("Bitte einen Auftrag eingeben.")
                    dienst.laeuft -> toast("Der Bot läuft schon.")
                    else -> {
                        protokoll.text = ""
                        dienst.starten(was, key)
                    }
                }
            }
        }
        val stopp = Button(this).apply {
            text = "Stopp"
            setOnClickListener { BotService.instance?.stoppen() }
        }
        val knoepfe = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(start, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 2f))
            addView(stopp, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))
        }

        protokoll = TextView(this).apply {
            textSize = 13f
            setTextIsSelectable(true)
        }
        protokollScroll = ScrollView(this).apply { addView(protokoll) }

        val inhalt = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(16), dp(24), dp(16), dp(16))
            val abstand = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { bottomMargin = dp(10) }
            listOf(titel, untertitel, status, hilfeKnopf, schluessel, auftrag, knoepfe).forEach { addView(it, abstand) }
            addView(TextView(context).apply { text = "Protokoll"; textSize = 16f })
            addView(protokollScroll, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f))
        }
        setContentView(inhalt)
    }

    override fun onResume() {
        super.onResume()
        status.text = if (BotService.instance != null) {
            "✔ Bedienungshilfe ist aktiv."
        } else {
            "✘ Bedienungshilfe ist aus. Tippe auf „Bedienungshilfe aktivieren“ und schalte „KI-Bot“ ein."
        }
        BotService.logListener = { zeile ->
            protokoll.append(zeile + "\n\n")
            protokollScroll.post { protokollScroll.fullScroll(ScrollView.FOCUS_DOWN) }
        }
    }

    override fun onDestroy() {
        BotService.logListener = null
        super.onDestroy()
    }

    private fun toast(text: String) = Toast.makeText(this, text, Toast.LENGTH_LONG).show()
}
