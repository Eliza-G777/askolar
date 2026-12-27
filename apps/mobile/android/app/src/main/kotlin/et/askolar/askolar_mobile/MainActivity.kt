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
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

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

    private companion object {
        const val ASK = 7301
    }
}
