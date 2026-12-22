package dev.elpatron.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import java.util.TimeZone
import org.json.JSONException
import org.json.JSONObject

/**
 * Does what [AlarmState] says: it always has the next alarm set, and shows what
 * is due. Everything here runs on the main thread.
 */
object AlarmScheduler {
    /**
     * Makes [change], looks at the clock and shows what is due, if anything.
     * Returns whether it was written. It never throws.
     */
    fun check(
        context: Context,
        supervising: Boolean = SupervisionService.isRunning,
        change: AlarmState.(now: Long) -> AlarmState = { this },
    ): Boolean {
        val now = System.currentTimeMillis()
        val zone = TimeZone.getDefault()
        val before = AlarmStore.read(context)
        val changed = before.change(now)
        val due = changed.due(now, zone, supervising)
        val state = due.state
        if (due.notices.isNotEmpty()) {
            // They count as answered only once they are there: if the process
            // dies before, they are still due when this alarm comes.
            setAlarm(context, now + COMES_BACK)
            AlarmStore.write(context, changed)
            for (alert in due.notices) {
                AlertNotices.show(context, state, alert.id, contentOf(state, alert, now, zone))
            }
        }
        // Before the screen is covered, so that nothing that fails there stops
        // the next ones.
        setAlarm(context, state.next(now, zone))
        val written = AlarmStore.write(context, state)

        if (before.onScreen != null && before.onScreen.id != state.onScreen?.id) {
            AlarmSound.stop()
            AlertNotices.hideAlarm(context)
            if (state.onScreen == null) AlertActivity.current?.close()
        }
        if (due.covers) cover(context, state, now)
        return written
    }

    /** What the alert on the screen shows, for Dart. Null when there is none. */
    fun contentOnScreen(context: Context): String? {
        val state = AlarmStore.read(context)
        val alert = state.onScreen?.let { state.alert(it.id) } ?: return null
        return contentOf(state, alert, System.currentTimeMillis(), TimeZone.getDefault()).toString()
    }

    private fun cover(context: Context, state: AlarmState, now: Long) {
        val on = state.onScreen ?: return
        // The one before is still there, and this one takes its place.
        AlertActivity.current?.takeIf { it.isInView }?.let { return it.appear() }

        val alert = state.alert(on.id) ?: return
        // Trying again, one that is there goes on sounding. Only then: the one of
        // the alert before may still be going away.
        if (on.tries == 1 || !AlertNotices.isAlarmShown(context)) {
            AlertNotices.showAlarm(
                context,
                state,
                contentOf(state, alert, now, TimeZone.getDefault()),
                silent = AlarmSound.isRinging || AlarmSound.leftFor(on, now) == 0L,
            )
        }
        // Otherwise the notification sounds until the alert opens.
        if (!AlertNotices.canNotify(context)) AlarmSound.ring(context, on)
        try {
            // A full-screen notification is only a banner while the phone is in
            // use. This works over other apps with the overlay permission, and
            // over this one always. Android ignores it otherwise.
            context.startActivity(AlertActivity.intent(context))
        } catch (_: RuntimeException) {
            // The notification is there.
        }
    }

    /** The content that Dart planned, with what is only known at [now]. */
    private fun contentOf(
        state: AlarmState, alert: PlannedAlert, now: Long, zone: TimeZone,
    ): JSONObject {
        val content = try {
            JSONObject(alert.content)
        } catch (_: JSONException) {
            JSONObject()
        }
        val at = alert.momentIn(zone)
        content.put("at", at)
        content.put("canSnooze", state.canSnooze(alert.id))
        alert.laterMessage(at, now)?.let { content.put("message", it) }
        return content
    }

    private fun setAlarm(context: Context, at: Long?) {
        val manager = context.getSystemService(AlarmManager::class.java)
        val alarm = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, AlarmReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (at == null) return manager.cancel(alarm)
        try {
            manager.setAlarmClock(
                AlarmManager.AlarmClockInfo(at, MainActivity.pendingIntent(context)), alarm,
            )
        } catch (_: SecurityException) {
            // Android 12 lets the person forbid exact alarms: it may be late.
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm)
        }
    }
}
