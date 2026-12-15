package dev.elpatron.spike

import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** The alert. It runs `alertMain` in Dart and rings until it is answered. */
class AlertActivity : FlutterActivity() {
    private var player: MediaPlayer? = null
    private var answered = false
    private val vibrator by lazy { getSystemService(Vibrator::class.java) }
    private val alarmAudio =
        AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()

    override fun getDartEntrypointFunctionName() = "alertMain"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "launchMessage" -> result.success(AlertScheduler.message(this))
                    "finishAlert" -> {
                        result.success(null)
                        answered = true
                        AlertScheduler.clear(this)
                        finishAndRemoveTask()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onStart() {
        super.onStart()
        AlertScheduler.cancelAlarm(this)
        getSystemService(NotificationManager::class.java).cancel(AlarmReceiver.NOTIFICATION_ID)
        ring()
    }

    override fun onStop() {
        // Leaving without answering brings the alert back a few seconds later.
        if (!answered) AlertScheduler.restore(this)
        super.onStop()
    }

    override fun onDestroy() {
        player?.release()
        player = null
        vibrator.cancel()
        super.onDestroy()
    }

    private fun ring() {
        if (player != null) return
        // Null when the phone has no alarm tone set; it still vibrates.
        player = MediaPlayer.create(
            this, Settings.System.DEFAULT_ALARM_ALERT_URI, null, alarmAudio, 0,
        )?.apply {
            isLooping = true
            start()
        }
        vibrator.vibrate(
            VibrationEffect.createWaveform(longArrayOf(0, 800, 600), 0), alarmAudio,
        )
    }
}
