package dev.elpatron.spike

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Android forgets alarms on reboot, so this sets the stored one again. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) AlertScheduler.restore(context)
    }
}
