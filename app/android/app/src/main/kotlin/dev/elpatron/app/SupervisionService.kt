package dev.elpatron.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.text.format.DateUtils

/** What the notification says, from Dart. */
class SupervisionNotice(
    val title: String,
    val text: String,
    private val remainingMs: Long,
    val paused: Boolean,
    /** The action of each button and its label. Without one, it is not shown. */
    val buttons: List<Pair<String, String?>>,
) {
    /** From 0:00 on, the time counts up. */
    val countsDown = remainingMs > 0

    /**
     * When the clock shows 0:00. The system cuts the seconds and the app rounds
     * up those that are left, so this makes both show the same.
     */
    val zeroAt = System.currentTimeMillis() + remainingMs + if (countsDown) 999 else 0

    /** The time while it stands still, written like the clock of the system. */
    val time: String
        get() {
            val seconds = if (countsDown) (remainingMs + 999) / 1000 else -remainingMs / 1000
            val sign = if (countsDown || seconds == 0L) "" else "+"
            return sign + DateUtils.formatElapsedTime(seconds)
        }
}

/**
 * Keeps the app awake during a supervision and shows it in a notification. Dart
 * keeps the time. Everything here runs on the main thread.
 *
 * It is started with startService and not startForegroundService. Both need the
 * app in front, but with the second one Android kills the app when the service
 * does not reach startForeground, because that failed or because it was stopped
 * first. This way the failure is only an error for Dart.
 */
class SupervisionService : Service() {
    /** Dart stops with the processor, so it has to be on with the phone locked. */
    private val wakeLock by lazy {
        getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "elpatron:supervision")
            .apply { setReferenceCounted(false) }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action != null && running === this) onAction?.invoke(action) else begin()
        return START_NOT_STICKY
    }

    /** The app was closed from the recent ones. */
    override fun onTaskRemoved(rootIntent: Intent?) = stop(this)

    override fun onDestroy() {
        end()
        super.onDestroy()
    }

    private fun begin() {
        // Stopped before it began, or a button left from a closed app.
        val notice = latest ?: return stopSelf()
        try {
            createChannel(this)
            val notification = notificationOf(notice)
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(
                    NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
                )
            } else {
                startForeground(NOTIFICATION, notification)
            }
            keepAwake(!notice.paused)
            running = this
            answer(null)
        } catch (failure: RuntimeException) {
            latest = null
            stopSelf()
            answer(failure)
        }
    }

    private fun update(notice: SupervisionNotice) {
        keepAwake(!notice.paused)
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION, notificationOf(notice))
    }

    private fun end() {
        if (running === this) running = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        keepAwake(false)
    }

    private fun keepAwake(awake: Boolean) {
        if (awake) {
            wakeLock.acquire(LONGEST_MS)
        } else if (wakeLock.isHeld) {
            wakeLock.release()
        }
    }

    private fun notificationOf(notice: SupervisionNotice): Notification {
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }
        builder
            .setSmallIcon(R.drawable.ic_supervision)
            .setContentTitle(notice.title)
            .setContentIntent(openApp())
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (notice.paused) {
            builder.setContentText("${notice.time} · ${notice.text}").setShowWhen(false)
        } else {
            builder
                .setContentText(notice.text)
                .setShowWhen(true)
                .setWhen(notice.zeroAt)
                .setUsesChronometer(true)
                .setChronometerCountDown(notice.countsDown)
        }
        // Otherwise Android may wait 10 seconds before it shows it.
        if (Build.VERSION.SDK_INT >= 31) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        notice.buttons.forEachIndexed { index, (action, label) ->
            if (label != null) builder.addAction(button(index, action, label))
        }
        return builder.build()
    }

    /** Each has its own request code and action, so that none replaces another. */
    private fun button(index: Int, action: String, label: String): Notification.Action {
        val touched = PendingIntent.getService(
            this,
            index + 1,
            Intent(this, SupervisionService::class.java).setAction(action),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        // Android no longer draws the icons of the buttons.
        return Notification.Action.Builder(null as Icon?, label, touched).build()
    }

    /** The same as touching the icon of the app: it comes back where it was. */
    private fun openApp() = PendingIntent.getActivity(
        this,
        0,
        Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .setClass(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    companion object {
        private const val NOTIFICATION = 1
        private const val CHANNEL = "supervision"

        /** The longest supervision there can be. */
        private const val LONGEST_MS = 12 * 60 * 60 * 1000L

        /** Gets the name of each button that is touched. */
        var onAction: ((String) -> Unit)? = null

        /** The service once it is in the foreground. */
        private var running: SupervisionService? = null

        /** Whether a task is being supervised. */
        val isRunning get() = running != null

        /** Null while there is nothing to show. */
        private var latest: SupervisionNotice? = null

        /** Those who asked for a notice before the service was running. */
        private val waiting = mutableListOf<(RuntimeException?) -> Unit>()

        /**
         * Starts the service, which only works with the app in front, or changes
         * its notification, which always does. [answered] gets what failed.
         */
        fun show(
            context: Context, notice: SupervisionNotice, answered: (RuntimeException?) -> Unit,
        ) {
            latest = notice
            waiting += answered
            try {
                val service = running
                if (service == null) {
                    context.startService(Intent(context, SupervisionService::class.java))
                } else {
                    service.update(notice)
                    answer(null)
                }
            } catch (failure: RuntimeException) {
                answer(failure)
            }
        }

        fun stop(context: Context) {
            latest = null
            running?.end()
            context.stopService(Intent(context, SupervisionService::class.java))
            answer(null)
        }

        /** Whether the person would see the notification. */
        fun canNotify(context: Context): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            // False too without the permission of Android 13.
            if (!manager.areNotificationsEnabled()) return false
            return Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(CHANNEL)?.importance !=
                NotificationManager.IMPORTANCE_NONE
        }

        /** Does nothing if it exists, except for giving it its name again. */
        fun createChannel(context: Context) {
            if (Build.VERSION.SDK_INT < 26) return
            val channel = NotificationChannel(
                CHANNEL,
                context.getString(R.string.supervision_channel),
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            context.getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }

        private fun answer(failure: RuntimeException?) {
            val answered = waiting.toList()
            waiting.clear()
            answered.forEach { it(failure) }
        }
    }
}
