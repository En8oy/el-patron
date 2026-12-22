package dev.elpatron.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** The time of an alert came, or the person swiped its notification away. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AlarmScheduler.check(context.applicationContext) { now ->
            // The same as leaving the alert without an answer.
            if (intent.action == SWIPED) left(now) else this
        }
    }

    companion object {
        const val SWIPED = "dev.elpatron.app.SWIPED"
    }
}
