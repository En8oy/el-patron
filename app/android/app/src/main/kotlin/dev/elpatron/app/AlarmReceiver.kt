package dev.elpatron.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** The time of an alert came. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AlarmScheduler.check(context.applicationContext)
    }
}
