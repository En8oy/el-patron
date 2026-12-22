package dev.elpatron.app

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var supervision: SupervisionChannel? = null
    private var alerts: AlertChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        supervision = SupervisionChannel(this, messenger)
        alerts = AlertChannel(this, messenger)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Coming back from the recent ones brings the old intent again.
        val again = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (!again) alerts?.take(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        alerts?.take(intent)
    }

    override fun onStart() {
        super.onStart()
        // An alert that could not open over other apps can over this one.
        AlarmScheduler.check(applicationContext) { now ->
            if (AlertActivity.current == null) back(now) else this
        }
    }

    /** Before `super`, which tells Dart that the app is hidden. */
    override fun onStop() {
        supervision?.tellIfLocked()
        super.onStop()
    }

    /** Called when the activity is destroyed, while Dart can still be answered. */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        supervision?.release()
        supervision = null
        alerts?.release()
        alerts = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        supervision?.onPermissionsAnswered(requestCode)
    }

    companion object {
        private const val FROM_ALERT = "dev.elpatron.app.FROM_ALERT"
        private const val ENTRY = "entry"

        /**
         * Opens the app from an alert: the supervision of [entry], or Today
         * without one. An app that is already open is the same one.
         */
        fun intent(context: Context, entry: String = ""): Intent =
            Intent(context, MainActivity::class.java)
                .setAction(FROM_ALERT)
                .putExtra(ENTRY, entry)
                .addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )

        /** Opens Today. */
        fun pendingIntent(context: Context): PendingIntent = PendingIntent.getActivity(
            context,
            0,
            intent(context),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        /** The entry of an [intent] from an alert, or null of any other. */
        fun entryIn(intent: Intent): String? =
            if (intent.action == FROM_ALERT) intent.getStringExtra(ENTRY) ?: "" else null
    }
}
