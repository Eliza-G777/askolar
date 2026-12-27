package et.askolar.askolar_mobile

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/** The few things only Android can do for the app. The other side is `Phone` in lib/page_tools.dart. */
class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The kind of alert our sender names (backend/supabase/functions/send-push). Without it Android files our alerts under "Miscellaneous".
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val alerts = NotificationChannel("askolar", getString(R.string.alerts_channel), NotificationManager.IMPORTANCE_DEFAULT)
            getSystemService(NotificationManager::class.java).createNotificationChannel(alerts)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "askolar/phone").setMethodCallHandler { call, result ->
            when (call.method) {
                "allow" -> allow(call.argument<Boolean>("camera") == true, call.argument<Boolean>("microphone") == true, result)
                "settings" -> result.success(openSettings())
                "say" -> say(call.argument<String>("text") ?: "", call.argument<String>("lang") ?: "en", (call.argument<Double>("rate") ?: 1.0).toFloat(), result)
                "hush" -> {
                    hush()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Asks for the camera, the microphone or both, once, when one of our pages wants them. */
    private fun allow(camera: Boolean, microphone: Boolean, result: MethodChannel.Result) {
        val missing = listOfNotNull(
            if (camera) Manifest.permission.CAMERA else null,
            if (microphone) Manifest.permission.RECORD_AUDIO else null,
        ).filter { checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED }
        if (missing.isEmpty()) {
            result.success(true)
            return
        }
        waiting?.success(false)
        waiting = result
        requestPermissions(missing.toTypedArray(), ASK)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != ASK) return
        waiting?.success(grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED })
        waiting = null
    }

    private fun openSettings(): Boolean = try {
        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
        true
    } catch (e: Exception) {
        false
    }

    // Reading a book aloud: Android's web view has no voice, the phone does. One sentence at a time; the answer comes when it is finished.
    private var voice: TextToSpeech? = null
    private var speaking: MethodChannel.Result? = null
    private var sentence = 0

    private fun answer(word: String) {
        speaking?.success(word)
        speaking = null
    }

    private fun hush() {
        sentence++
        voice?.stop()
        answer("stopped")
    }

    private fun say(text: String, lang: String, rate: Float, result: MethodChannel.Result) {
        hush()
        speaking = result
        val mine = sentence
        val ready = voice
        if (ready != null) {
            speak(ready, text, lang, rate, mine)
            return
        }
        // the engine starts by itself the first time, and says when it is ready
        var made: TextToSpeech? = null
        made = TextToSpeech(applicationContext) { status ->
            runOnUiThread {
                val engine = made
                if (status != TextToSpeech.SUCCESS || engine == null) {
                    engine?.shutdown()
                    if (mine == sentence) answer("none")
                } else {
                    engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(id: String?) = Unit
                        override fun onDone(id: String?) = finished(id, "done")

                        @Deprecated("Deprecated in Java")
                        override fun onError(id: String?) = finished(id, "none")
                    })
                    voice?.shutdown()
                    voice = engine
                    if (mine == sentence) speak(engine, text, lang, rate, mine)
                }
            }
        }
    }

    private fun finished(id: String?, word: String) = runOnUiThread { if (id == sentence.toString()) answer(word) }

    private fun speak(engine: TextToSpeech, text: String, lang: String, rate: Float, mine: Int) {
        if (engine.setLanguage(Locale.forLanguageTag(lang)) < TextToSpeech.LANG_AVAILABLE) {
            answer("novoice")
            return
        }
        engine.setSpeechRate(rate)
        if (engine.speak(text.take(TextToSpeech.getMaxSpeechInputLength() - 1), TextToSpeech.QUEUE_FLUSH, null, mine.toString()) != TextToSpeech.SUCCESS) answer("none")
    }

    override fun onDestroy() {
        hush()
        voice?.shutdown()
        voice = null
        super.onDestroy()
    }

    private companion object {
        const val ASK = 7301
    }
}
