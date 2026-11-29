package de.kibot

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Rect
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Base64
import android.view.Display
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import java.io.ByteArrayOutputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

/**
 * Bedienungshilfe-Dienst: sieht den Bildschirm (Bildschirmfoto + Elementliste)
 * und führt Gesten in jeder App aus.
 */
class BotService : AccessibilityService() {

    companion object {
        @Volatile var instance: BotService? = null
        @Volatile var logListener: ((String) -> Unit)? = null

        const val MAX_SCHRITTE = 30
        private const val BILD_BREITE = 720
        private const val PAUSE_NACH_AKTION = 1200L

        /** Online-Spiele gegen echte Spieler: hier arbeitet der Bot nicht. */
        private val GESPERRTE_APPS = listOf(
            "com.supercell.",            // Brawl Stars, Clash Royale, Clash of Clans …
            "com.tencent.ig",            // PUBG Mobile
            "com.activision.callofduty",
            "com.mobile.legends",
            "com.riotgames.",
            "com.epicgames.",
            "com.garena.",
            "com.miHoYo.",
        )

        fun istGesperrt(paket: String): Boolean = GESPERRTE_APPS.any { paket.startsWith(it, ignoreCase = true) }
    }

    private val main = Handler(Looper.getMainLooper())
    @Volatile var laeuft = false
        private set

    private var overlay: View? = null
    private var overlayText: TextView? = null

    override fun onServiceConnected() { instance = this }
    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}
    override fun onInterrupt() {}

    override fun onDestroy() {
        laeuft = false
        versteckeOverlay()
        instance = null
        super.onDestroy()
    }

    // ---------------- Steuerung ----------------

    fun starten(auftrag: String, apiKey: String) {
        if (laeuft) return
        laeuft = true
        zeigeOverlay()
        Thread {
            try {
                schleife(auftrag, ClaudeClient(apiKey))
            } catch (e: Exception) {
                log("Fehler: ${e.message}")
            } finally {
                laeuft = false
                main.postDelayed({ versteckeOverlay() }, 5000)
            }
        }.start()
    }

    fun stoppen() {
        if (laeuft) log("Wird gestoppt …")
        laeuft = false
    }

    private fun log(text: String) {
        main.post {
            logListener?.invoke(text)
            overlayText?.text = text
        }
    }

    private fun schleife(auftrag: String, claude: ClaudeClient) {
        performGlobalAction(GLOBAL_ACTION_HOME)
        Thread.sleep(1000)
        val verlauf = ArrayList<String>()

        for (schritt in 1..MAX_SCHRITTE) {
            if (!laeuft) { log("Gestoppt."); return }

            val app = aktuelleApp()
            if (istGesperrt(app)) {
                log("Gestoppt: $app ist ein Online-Spiel und für den Bot gesperrt.")
                return
            }

            log("Schritt $schritt: schaue auf den Bildschirm …")
            val foto = bildschirmfoto()
            if (foto == null) {
                log("Bildschirmfoto fehlgeschlagen, versuche es erneut …")
                Thread.sleep(1500)
                continue
            }
            val elemente = elementListe(foto.faktor)

            val a = claude.naechsteAktion(foto.base64, foto.breite, foto.hoehe, auftrag, app, elemente, verlauf)
            if (!laeuft) { log("Gestoppt."); return }

            log("Schritt $schritt: ${a.aktion}\n${a.gedanke}")
            when (a.aktion) {
                "fertig" -> { log("Fertig: ${a.text}"); return }
                "abbrechen" -> { log("Abgebrochen: ${a.text}"); return }
            }

            fuehreAus(a, foto.faktor)

            val wo = if (a.aktion == "tippen" || a.aktion == "lange_druecken") " bei (${a.x},${a.y})" else ""
            val was = if (a.text.isNotBlank()) " \"${a.text}\"" else ""
            verlauf.add("$schritt. ${a.aktion}$wo$was | ${a.gedanke}")
            if (verlauf.size > 12) verlauf.removeAt(0)

            Thread.sleep(PAUSE_NACH_AKTION)
        }
        log("Schrittlimit ($MAX_SCHRITTE) erreicht.")
    }

    // ---------------- Sehen ----------------

    private fun aktuelleApp(): String = rootInActiveWindow?.packageName?.toString() ?: "unbekannt"

    private class Foto(val base64: String, val breite: Int, val hoehe: Int, val faktor: Float)

    private fun bildschirmfoto(): Foto? {
        // Statusfenster kurz ausblenden, damit es nicht auf dem Foto ist
        main.post { overlay?.visibility = View.INVISIBLE }
        Thread.sleep(150)

        val fertig = CountDownLatch(1)
        var bild: Bitmap? = null
        takeScreenshot(Display.DEFAULT_DISPLAY, mainExecutor, object : TakeScreenshotCallback {
            override fun onSuccess(ergebnis: ScreenshotResult) {
                val puffer = ergebnis.hardwareBuffer
                val hw = Bitmap.wrapHardwareBuffer(puffer, ergebnis.colorSpace)
                bild = hw?.copy(Bitmap.Config.ARGB_8888, false)
                hw?.recycle()
                puffer.close()
                fertig.countDown()
            }

            override fun onFailure(fehlercode: Int) { fertig.countDown() }
        })
        fertig.await(5, TimeUnit.SECONDS)
        main.post { overlay?.visibility = View.VISIBLE }

        val voll = bild ?: return null
        val faktor = BILD_BREITE.toFloat() / voll.width
        val klein = Bitmap.createScaledBitmap(voll, BILD_BREITE, (voll.height * faktor).roundToInt(), true)
        val daten = ByteArrayOutputStream()
        klein.compress(Bitmap.CompressFormat.JPEG, 70, daten)
        val foto = Foto(Base64.encodeToString(daten.toByteArray(), Base64.NO_WRAP), klein.width, klein.height, faktor)
        voll.recycle()
        if (klein !== voll) klein.recycle()
        return foto
    }

    /** Sichtbare Texte und Knöpfe mit ihrem Mittelpunkt in Foto-Koordinaten. */
    private fun elementListe(faktor: Float): String {
        val wurzel = rootInActiveWindow ?: return "(keine Elemente lesbar)"
        val sb = StringBuilder()
        var anzahl = 0
        val r = Rect()

        fun durchlaufe(knoten: AccessibilityNodeInfo?, tiefe: Int) {
            if (knoten == null || anzahl >= 80 || tiefe > 40) return
            if (knoten.isVisibleToUser) {
                val text = (knoten.text ?: knoten.contentDescription)?.toString()?.trim()?.take(60) ?: ""
                if (text.isNotEmpty() || knoten.isClickable || knoten.isEditable) {
                    knoten.getBoundsInScreen(r)
                    if (r.width() > 0 && r.height() > 0) {
                        val art = when {
                            knoten.isEditable -> " [Eingabefeld]"
                            knoten.isClickable -> " [klickbar]"
                            else -> ""
                        }
                        val cx = (r.centerX() * faktor).roundToInt()
                        val cy = (r.centerY() * faktor).roundToInt()
                        sb.append("- \"").append(text).append('"').append(art).append(" @ ").append(cx).append(',').append(cy).append('\n')
                        anzahl++
                    }
                }
            }
            for (i in 0 until knoten.childCount) durchlaufe(knoten.getChild(i), tiefe + 1)
        }

        durchlaufe(wurzel, 0)
        return if (sb.isEmpty()) "(keine Elemente lesbar)" else sb.toString()
    }

    // ---------------- Handeln ----------------

    private fun fuehreAus(a: Aktion, faktor: Float) {
        fun s(v: Int) = v / faktor
        when (a.aktion) {
            "tippen" -> geste(Path().apply { moveTo(s(a.x), s(a.y)) }, 60)
            "lange_druecken" -> geste(Path().apply { moveTo(s(a.x), s(a.y)) }, 900)
            "wischen" -> geste(Path().apply { moveTo(s(a.x), s(a.y)); lineTo(s(a.x2), s(a.y2)) }, 450)
            "text" -> textEingeben(a.text)
            "zurueck" -> performGlobalAction(GLOBAL_ACTION_BACK)
            "home" -> performGlobalAction(GLOBAL_ACTION_HOME)
            "app_oeffnen" -> appOeffnen(a.text)
            "warten" -> Thread.sleep(1500)
        }
    }

    private fun geste(pfad: Path, dauerMs: Long) {
        val g = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(pfad, 0, dauerMs))
            .build()
        val fertig = CountDownLatch(1)
        val ok = dispatchGesture(g, object : GestureResultCallback() {
            override fun onCompleted(gestureDescription: GestureDescription?) { fertig.countDown() }
            override fun onCancelled(gestureDescription: GestureDescription?) { fertig.countDown() }
        }, main)
        if (ok) fertig.await(dauerMs + 2000, TimeUnit.MILLISECONDS)
    }

    private fun textEingeben(text: String) {
        val feld = rootInActiveWindow?.findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
        if (feld == null) {
            log("Kein aktives Eingabefeld gefunden.")
            return
        }
        val argumente = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
        }
        feld.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, argumente)
    }

    private fun appOeffnen(name: String) {
        val pm = packageManager
        val alle = pm.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
        val treffer = alle.firstOrNull { it.loadLabel(pm).toString().equals(name, ignoreCase = true) }
            ?: alle.firstOrNull { it.loadLabel(pm).toString().contains(name, ignoreCase = true) }
        if (treffer == null) {
            log("App \"$name\" nicht gefunden.")
            return
        }
        val paket = treffer.activityInfo.packageName
        if (istGesperrt(paket)) {
            log("$name ist ein Online-Spiel und für den Bot gesperrt.")
            laeuft = false
            return
        }
        pm.getLaunchIntentForPackage(paket)?.let {
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(it)
        }
    }

    // ---------------- Statusfenster ----------------

    private fun zeigeOverlay() = main.post {
        if (overlay != null) return@post
        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        val dichte = resources.displayMetrics.density

        val statusText = TextView(this).apply {
            setTextColor(Color.WHITE)
            textSize = 12f
            maxLines = 5
            maxWidth = (240 * dichte).toInt()
            text = "Startet …"
        }
        val stopp = Button(this).apply {
            text = "Stopp"
            setOnClickListener { stoppen() }
        }
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(0xE61D2433.toInt())
            val p = (10 * dichte).toInt()
            setPadding(p, p, p, p)
            addView(statusText)
            addView(stopp)
        }
        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = (8 * dichte).toInt()
            y = (80 * dichte).toInt()
        }
        wm.addView(box, lp)
        overlay = box
        overlayText = statusText
    }

    private fun versteckeOverlay() = main.post {
        overlay?.let { (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(it) }
        overlay = null
        overlayText = null
    }
}
