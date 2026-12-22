package dev.elpatron.app

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * The alert that covers the screen, also over the lock screen. It runs
 * `alertMain` in Dart, and stays for the next alert while there is one.
 */
class AlertActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    /** The id of the one that Dart was told to show. */
    private var shown: String? = null

    /** The entry whose supervision starts once this closes. */
    private var opening: String? = null

    var isInView = false
        private set

    override fun getDartEntrypointFunctionName() = "alertMain"

    /** Without `super`, which gives Dart the plugins of the app: it needs none. */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        channel = MethodChannel(messenger, "dev.elpatron.app/alert").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "content" -> result.success(AlarmScheduler.contentOnScreen(applicationContext))
                    "answer" -> {
                        result.success(null)
                        answer(call.argument("id"), call.argument("answer")!!)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        latest = this
        super.onCreate(savedInstanceState)
        // Otherwise it would turn off, and come back on, for 10 minutes.
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (Build.VERSION.SDK_INT < 27) {
            // Later the manifest says it.
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON,
            )
        }
    }

    override fun onStart() {
        super.onStart()
        isInView = true
        AlarmScheduler.check(applicationContext) { seen() }
        appear()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (isInView) appear()
    }

    override fun onStop() {
        isInView = false
        when {
            // Another one took its place.
            latest !== this || isChangingConfigurations -> {}
            // The question to unlock was left without an answer.
            opening != null -> leave()
            // Also when it was closed before Dart could stop it. Without an alert
            // on the screen, nothing comes back.
            else -> AlarmScheduler.check(applicationContext) { now -> left(now) }
        }
        super.onStop()
    }

    override fun onDestroy() {
        if (latest === this) latest = null
        super.onDestroy()
    }

    /** Shows and sounds the alert that is on the screen now. */
    fun appear() {
        val on = AlarmStore.read(applicationContext).onScreen ?: return close()
        // Its sound gives way to the one from here.
        AlertNotices.hideAlarm(applicationContext)
        AlarmSound.ring(applicationContext, on)
        if (on.id == shown) return
        shown = on.id
        // Dart asks for the first one by itself, if it is not ready yet.
        channel?.invokeMethod("show", AlarmScheduler.contentOnScreen(applicationContext))
    }

    /** Closes it, and opens the app if a supervision starts. */
    fun close() {
        val keyguard = getSystemService(KeyguardManager::class.java)
        if (opening == null || Build.VERSION.SDK_INT < 26 || !keyguard.isKeyguardLocked) {
            return leave()
        }
        // The app cannot go over the lock screen. It opens in any case, and
        // waits behind it.
        keyguard.requestDismissKeyguard(
            this,
            object : KeyguardManager.KeyguardDismissCallback() {
                override fun onDismissSucceeded() = leave()
                override fun onDismissCancelled() = leave()
                override fun onDismissError() = leave()
            },
        )
    }

    private fun leave() {
        val entry = opening
        opening = null
        if (entry != null) startActivity(MainActivity.intent(this, entry))
        finishAndRemoveTask()
    }

    /** [id] is null when what came could not be read. */
    private fun answer(id: String?, answer: String) {
        val state = AlarmStore.read(applicationContext)
        val on = state.onScreen
        // It was taken away meanwhile.
        if (on == null || (id != null && id != on.id)) return appear()
        if (answer == "start") opening = state.alert(on.id)?.supervises
        AlarmScheduler.check(
            applicationContext,
            // It is about to start, and nothing covers it.
            supervising = opening != null || SupervisionService.isRunning,
        ) { now ->
            // The names are those of AlertAnswer in Dart.
            when (answer) {
                "start", "skip" -> answer(on.id, now)
                "snooze" -> snooze(on.id, now)
                else -> unanswered(on.id, now)
            }
        }
    }

    companion object {
        private var latest: AlertActivity? = null

        /** The one that there is, in view or not. */
        val current get() = latest?.takeIf { !it.isFinishing }

        fun intent(context: Context): Intent =
            Intent(context, AlertActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }
}
