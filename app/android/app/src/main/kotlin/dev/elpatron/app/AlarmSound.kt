package dev.elpatron.app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings

/** The alarm tone of the phone and the vibration, for a minute per alert. */
object AlarmSound {
    private const val LONGEST_MS = 60_000L

    val attributes: AudioAttributes =
        AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
    private val pulses = longArrayOf(0, 800, 600)

    private val handler = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null

    /** Gives back the sound of the others, which stops while this rings. */
    private var giveBack: (() -> Unit)? = null
    private var vibrator: Vibrator? = null

    var isRinging = false
        private set

    /** How long the alert [on] can still sound. */
    fun leftFor(on: OnScreen, now: Long): Long =
        (on.sinceMs + LONGEST_MS - now).coerceIn(0, LONGEST_MS)

    /** Goes on if it was already ringing: [stop] comes between two alerts. */
    fun ring(context: Context, on: OnScreen) {
        val left = leftFor(on, System.currentTimeMillis())
        if (isRinging || left == 0L) return
        isRinging = true
        handler.postDelayed(::stop, left)
        try {
            vibrator = context.getSystemService(Vibrator::class.java).also(::vibrate)
        } catch (_: RuntimeException) {
            // It still sounds.
        }
        try {
            // Null when the phone has no alarm tone; it still vibrates.
            player = MediaPlayer.create(
                context.applicationContext,
                Settings.System.DEFAULT_ALARM_ALERT_URI,
                null,
                attributes,
                0,
            )
            player?.run {
                takeSound(context)
                isLooping = true
                start()
            }
        } catch (_: RuntimeException) {
            silence()
        }
    }

    private fun takeSound(context: Context) {
        val manager = context.getSystemService(AudioManager::class.java)
        val length = AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
        if (Build.VERSION.SDK_INT >= 26) {
            val request =
                AudioFocusRequest.Builder(length).setAudioAttributes(attributes).build()
            manager.requestAudioFocus(request)
            giveBack = { manager.abandonAudioFocusRequest(request) }
        } else {
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(null, AudioManager.STREAM_ALARM, length)
            @Suppress("DEPRECATION")
            giveBack = { manager.abandonAudioFocus(null) }
        }
    }

    private fun silence() {
        player?.release()
        player = null
        giveBack?.invoke()
        giveBack = null
    }

    fun stop() {
        isRinging = false
        handler.removeCallbacksAndMessages(null)
        silence()
        vibrator?.cancel()
        vibrator = null
    }

    @Suppress("DEPRECATION") // What replaces it needs API 33.
    private fun vibrate(vibrator: Vibrator) {
        if (Build.VERSION.SDK_INT >= 26) {
            vibrator.vibrate(VibrationEffect.createWaveform(pulses, 0), attributes)
        } else {
            vibrator.vibrate(pulses, 0, attributes)
        }
    }
}
