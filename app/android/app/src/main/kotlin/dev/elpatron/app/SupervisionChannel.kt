package dev.elpatron.app

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * What system_device.dart asks of Android for a supervision, and what Android
 * tells it. Whatever throws while it handles a call reaches Dart as an error.
 */
class SupervisionChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val context: Context = activity.applicationContext
    private val channel = MethodChannel(messenger, "dev.elpatron.app/supervision")
    private val keyguard = context.getSystemService(KeyguardManager::class.java)
    private val power = context.getSystemService(PowerManager::class.java)

    /** The calls to `start` that wait for the person to answer. */
    private val starting = mutableListOf<MethodChannel.Result>()

    /** Null while nothing is supervised. */
    private var lockReceiver: BroadcastReceiver? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> start(result)
                "canNotify" -> result.success(SupervisionService.canNotify(context))
                "show" -> SupervisionService.show(context, noticeFrom(call)) { failure ->
                    if (failure == null) {
                        result.success(null)
                    } else {
                        result.error("service", failure.toString(), null)
                    }
                }
                "vibrate" -> {
                    vibrate(call.argument<List<Number>>("pattern")!!)
                    result.success(null)
                }
                "stop" -> {
                    stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * The app may be hidden before SCREEN_OFF arrives, and Dart would take it
     * for an absence.
     */
    fun tellIfLocked() {
        if (lockReceiver != null && isLocked()) tellLocked(true)
    }

    /** Also when nothing was asked, because it was denied for good before. */
    fun onPermissionsAnswered(requestCode: Int) {
        if (requestCode == PERMISSION_REQUEST) answerStart()
    }

    /** Ends everything: the activity, and Dart with it, is going away. */
    fun release() {
        channel.setMethodCallHandler(null)
        stop()
        // The question can no longer be answered.
        answerStart()
    }

    private fun start(result: MethodChannel.Result) {
        SupervisionService.onAction = { action -> channel.invokeMethod("action", action) }
        SupervisionService.createChannel(context)
        watchLock()
        starting += result
        // Android takes one question at a time, and its answer is for all.
        if (starting.size > 1) return
        if (Build.VERSION.SDK_INT < 33 ||
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            answerStart()
            return
        }
        try {
            activity.requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST,
            )
        } catch (_: RuntimeException) {
            // It goes on without the notification, as if denied.
            answerStart()
        }
    }

    private fun answerStart() {
        if (starting.isEmpty()) return
        // It may have been locked while the question was there.
        tellLocked(isLocked())
        val answered = starting.toList()
        starting.clear()
        answered.forEach { it.success(null) }
    }

    /** Does not touch the vibration: that of the end is still going on. */
    private fun stop() {
        lockReceiver?.let { context.unregisterReceiver(it) }
        lockReceiver = null
        SupervisionService.onAction = null
        SupervisionService.stop(context)
    }

    private fun watchLock() {
        if (lockReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                when (intent.action) {
                    Intent.ACTION_SCREEN_OFF -> tellLocked(true)
                    Intent.ACTION_USER_PRESENT -> tellLocked(false)
                    // Without a lock screen, or not locked yet, no one else
                    // says that the person is back.
                    Intent.ACTION_SCREEN_ON ->
                        if (!keyguard.isKeyguardLocked) tellLocked(false)
                }
            }
        }
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            // Exported, because the lock screen is an app of its own and its
            // USER_PRESENT would not arrive otherwise. Only the system can send
            // these three.
            context.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            context.registerReceiver(receiver, filter)
        }
        lockReceiver = receiver
    }

    private fun isLocked() = !power.isInteractive || keyguard.isKeyguardLocked

    private fun tellLocked(locked: Boolean) = channel.invokeMethod("locked", locked)

    /**
     * As an alarm: the person asked to be told, so it works in silence and with
     * the screen off too.
     */
    @Suppress("DEPRECATION") // What replaces it needs API 33.
    private fun vibrate(pattern: List<Number>) {
        val vibrator = context.getSystemService(Vibrator::class.java)
        val timings = LongArray(pattern.size) { pattern[it].toLong() }
        val alarm = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build()
        if (Build.VERSION.SDK_INT >= 26) {
            vibrator.vibrate(VibrationEffect.createWaveform(timings, -1), alarm)
        } else {
            vibrator.vibrate(timings, -1, alarm)
        }
    }

    /** The names of the buttons are those of DeviceAction in Dart. */
    private fun noticeFrom(call: MethodCall) = SupervisionNotice(
        title = call.argument("title")!!,
        text = call.argument("text")!!,
        remainingMs = call.argument<Number>("remainingMs")!!.toLong(),
        paused = call.argument("paused")!!,
        buttons = listOf(
            "next" to call.argument<String>("nextLabel"),
            "pauseOrResume" to call.argument<String>("pauseLabel"),
            "addMinute" to call.argument<String>("addLabel"),
        ),
    )

    private companion object {
        const val PERMISSION_REQUEST = 33
    }
}
