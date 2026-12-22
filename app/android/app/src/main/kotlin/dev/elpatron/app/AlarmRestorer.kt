package dev.elpatron.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Android forgets the alarms when the phone restarts, or while the person
 * forbids exact ones on Android 12. They are for another moment when the clock
 * or the time zone changes.
 *
 * After a restart, Android only calls it once the person unlocks the phone for
 * the first time, which is also when the file can be read. What was due before
 * that still appears if it is not too late.
 */
class AlarmRestorer : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val restarted = intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        AlarmScheduler.check(context.applicationContext) { now ->
            if (restarted) restarted(now) else this
        }
    }
}
