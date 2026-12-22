package dev.elpatron.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import org.json.JSONObject

/** The notifications of alerts. Their texts come from Dart. */
object AlertNotices {
    /** SupervisionService has the 1. */
    private const val ALARM = 2

    /** With the id of the alert as its tag. */
    private const val NOTICE = 3

    private const val ALARM_CHANNEL = "alerts"

    /** For an alert that comes back once its sound is over. */
    private const val AGAIN_CHANNEL = "alerts_again"
    private const val NOTICE_CHANNEL = "alert_notices"

    /** Goes with the alert that covers the screen, and opens it. */
    fun showAlarm(context: Context, state: AlarmState, content: JSONObject, silent: Boolean) {
        val open = PendingIntent.getActivity(
            context,
            0,
            AlertActivity.intent(context),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val swiped = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, AlarmReceiver::class.java).setAction(AlarmReceiver.SWIPED),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        post(context, state, null, ALARM) {
            val builder = builder(context, if (silent) AGAIN_CHANNEL else ALARM_CHANNEL)
            if (Build.VERSION.SDK_INT < 26) {
                @Suppress("DEPRECATION")
                builder.setPriority(Notification.PRIORITY_MAX)
                @Suppress("DEPRECATION")
                if (!silent) {
                    builder.setSound(Settings.System.DEFAULT_ALARM_ALERT_URI, AlarmSound.attributes)
                }
            }
            builder
                .fill(content)
                .setCategory(Notification.CATEGORY_ALARM)
                .setContentIntent(open)
                .setFullScreenIntent(open, true)
                .setOngoing(true)
                // From Android 14 on it can be swiped away anyway.
                .setDeleteIntent(swiped)
        }
    }

    fun isAlarmShown(context: Context) = managerOf(context).activeNotifications.any { it.id == ALARM }

    fun hideAlarm(context: Context) = managerOf(context).cancel(ALARM)

    /** A normal one, which opens Today. */
    fun show(context: Context, state: AlarmState, id: String, content: JSONObject) =
        post(context, state, id, NOTICE) {
            val builder = builder(context, NOTICE_CHANNEL)
            if (Build.VERSION.SDK_INT < 26) {
                @Suppress("DEPRECATION")
                builder.setDefaults(Notification.DEFAULT_SOUND)
            }
            builder
                .fill(content)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentIntent(MainActivity.pendingIntent(context))
                .setAutoCancel(true)
        }

    /** Takes away all of them. */
    fun clear(context: Context) {
        hideAlarm(context)
        val manager = managerOf(context)
        for (shown in manager.activeNotifications) {
            if (shown.id == NOTICE) manager.cancel(shown.tag, NOTICE)
        }
    }

    /** Whether the person would see and hear one that covers the screen. */
    fun canNotify(context: Context): Boolean =
        areAllowed(context) && !isBlocked(context, ALARM_CHANNEL)

    /** Whether the app may notify. False too without the permission of Android 13. */
    fun areAllowed(context: Context) = managerOf(context).areNotificationsEnabled()

    /** The first kind that alerts need and the person blocked, if there is one. */
    fun blockedChannel(context: Context): String? =
        listOf(ALARM_CHANNEL, NOTICE_CHANNEL).find { isBlocked(context, it) }

    private fun isBlocked(context: Context, channel: String) =
        Build.VERSION.SDK_INT >= 26 &&
            managerOf(context).getNotificationChannel(channel)?.importance ==
            NotificationManager.IMPORTANCE_NONE

    /** Does nothing if they exist, except for giving them their names again. */
    fun createChannels(context: Context, state: AlarmState) {
        if (Build.VERSION.SDK_INT < 26) return
        fun channel(id: String, name: String, importance: Int) = NotificationChannel(
            id, state.channels[name] ?: id, importance,
        ).apply { lockscreenVisibility = Notification.VISIBILITY_PUBLIC }
        managerOf(context).createNotificationChannels(
            listOf(
                channel(ALARM_CHANNEL, "alarm", NotificationManager.IMPORTANCE_HIGH).apply {
                    setSound(Settings.System.DEFAULT_ALARM_ALERT_URI, AlarmSound.attributes)
                    enableVibration(true)
                },
                channel(AGAIN_CHANNEL, "again", NotificationManager.IMPORTANCE_HIGH).apply {
                    setSound(null, null)
                    enableVibration(false)
                },
                channel(NOTICE_CHANNEL, "notice", NotificationManager.IMPORTANCE_DEFAULT),
            ),
        )
    }

    private fun post(
        context: Context, state: AlarmState, tag: String?, id: Int, build: () -> Notification.Builder,
    ) {
        try {
            createChannels(context, state)
            // Android ignores it without the permission.
            managerOf(context).notify(tag, id, build().build())
        } catch (_: RuntimeException) {
            // What comes after it still has to be shown.
        }
    }

    private fun builder(context: Context, channel: String) =
        if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

    private fun Notification.Builder.fill(content: JSONObject): Notification.Builder {
        val aim = if (content.isNull("aim")) null else content.optString("aim")
        val text = listOfNotNull(aim, content.optString("message")).joinToString("\n")
        return setSmallIcon(R.drawable.ic_supervision)
            .setContentTitle(content.optString("title"))
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setWhen(content.optLong("at"))
            .setShowWhen(true)
            // The alert itself goes over the lock screen.
            .setVisibility(Notification.VISIBILITY_PUBLIC)
    }

    private fun managerOf(context: Context) =
        context.getSystemService(NotificationManager::class.java)
}
