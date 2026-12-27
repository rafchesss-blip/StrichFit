package app.strichfit

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.util.Log
import android.view.WindowManager
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var ton: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "strichfit").setMethodCallHandler { ruf, antwort ->
            when (ruf.method) {
                "sprich" -> sprich(ruf.arguments as String)
                "still" -> still()
                "wach" ->
                    if (ruf.arguments == true) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                "plane" -> Erinnerung.plane(this, ruf.arguments as String)
                "erlaube" -> if (Build.VERSION.SDK_INT >= 33 &&
                    checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                ) requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                else -> { antwort.notImplemented(); return@setMethodCallHandler }
            }
            antwort.success(null)
        }
    }

    /** Spielt eine Ansage. Eine neue Ansage löst die alte ab, damit der Trainer nie hinterherredet. */
    private fun sprich(name: String) {
        still()
        val pfad = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset("assets/stimme/$name.m4a")
        val neu = MediaPlayer()
        try {
            assets.openFd(pfad).use { neu.setDataSource(it.fileDescriptor, it.startOffset, it.length) }
            neu.setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build())
            neu.prepare()
            neu.start()
            ton = neu
        } catch (e: java.io.IOException) {
            Log.w("strichfit", "Ansage $name", e)
            neu.release()
        }
    }

    private fun still() {
        ton?.release()
        ton = null
    }

    override fun onStop() {
        still()
        super.onStop()
    }
}
