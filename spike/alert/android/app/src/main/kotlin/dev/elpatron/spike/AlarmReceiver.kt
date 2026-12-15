package dev.elpatron.spike

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.provider.Settings

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val openAlert = Intent(context, AlertActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        notify(context, openAlert)
        // A full-screen intent is only a banner while the phone is in use. The
        // overlay permission allows opening the alert over the current app.
        if (Settings.canDrawOverlays(context)) context.startActivity(openAlert)
    }

    private fun notify(context: Context, openAlert: Intent) {
        val manager = context.getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(CHANNEL, "Alerts", NotificationManager.IMPORTANCE_HIGH)
        channel.setSound(
            Settings.System.DEFAULT_ALARM_ALERT_URI,
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
        )
        manager.createNotificationChannel(channel)

        val content = PendingIntent.getActivity(context, 0, openAlert, PendingIntent.FLAG_IMMUTABLE)
        manager.notify(
            NOTIFICATION_ID,
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("El Patrón")
                .setContentText(AlertScheduler.message(context))
                .setCategory(Notification.CATEGORY_ALARM)
                .setContentIntent(content)
                .setFullScreenIntent(content, true)
                .setOngoing(true)
                .build(),
        )
    }

    companion object {
        const val NOTIFICATION_ID = 1
        private const val CHANNEL = "alerts"
    }
}
