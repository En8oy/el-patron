package dev.elpatron.spike

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/** Keeps a single alarm, stored so it survives a reboot. */
object AlertScheduler {
    private const val PREFERENCES = "alert"
    private const val AT_MILLIS = "atMillis"
    private const val MESSAGE = "message"
    private const val LATE_DELAY_MILLIS = 5_000L

    fun schedule(context: Context, atMillis: Long, message: String) {
        preferences(context).edit()
            .putLong(AT_MILLIS, atMillis)
            .putString(MESSAGE, message)
            .commit()
        setAlarm(context, atMillis)
    }

    /** Sets the stored alarm again. One that is already late fires shortly. */
    fun restore(context: Context) {
        val atMillis = preferences(context).getLong(AT_MILLIS, 0)
        if (atMillis == 0L) return
        setAlarm(context, maxOf(atMillis, System.currentTimeMillis() + LATE_DELAY_MILLIS))
    }

    /** Cancels the system alarm but keeps the alert stored as unanswered. */
    fun cancelAlarm(context: Context) {
        context.getSystemService(AlarmManager::class.java).cancel(alarmIntent(context))
    }

    /** Forgets the alert once the person has answered it. */
    fun clear(context: Context) {
        cancelAlarm(context)
        preferences(context).edit().clear().commit()
    }

    fun message(context: Context): String =
        preferences(context).getString(MESSAGE, null).orEmpty()

    private fun setAlarm(context: Context, atMillis: Long) {
        val openApp = PendingIntent.getActivity(
            context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        context.getSystemService(AlarmManager::class.java).setAlarmClock(
            AlarmManager.AlarmClockInfo(atMillis, openApp), alarmIntent(context),
        )
    }

    private fun alarmIntent(context: Context) = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, AlarmReceiver::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun preferences(context: Context) =
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
}
