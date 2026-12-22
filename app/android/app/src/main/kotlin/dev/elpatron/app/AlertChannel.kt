package dev.elpatron.app

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * What android_alerts.dart asks of Android, and what the person touched to come
 * to the app. Whatever throws while it handles a call reaches Dart as an error.
 */
class AlertChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val context: Context = activity.applicationContext
    private val channel = MethodChannel(messenger, "dev.elpatron.app/alerts")

    /**
     * What Dart has not taken yet: the entry whose supervision starts, or an
     * empty one for Today.
     */
    private var opened: String? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "replaceAll" -> {
                    val plan = call.argument<List<Map<String, Any?>>>("alerts")!!.map(::alertFrom)
                    answer(result, change(call) { now -> replace(plan, now) })
                }
                "clearAll" -> {
                    val written = AlarmScheduler.check(context) { cleared() }
                    AlertNotices.clear(context)
                    answer(result, written)
                }
                "lastContents" -> result.success(AlarmStore.read(context).lastContents)
                "tryIn" -> tryIn(call, result)
                "missing" -> result.success(missing())
                "open" -> {
                    open(call.arguments as String)
                    result.success(null)
                }
                "takeOpened" -> {
                    result.success(opened)
                    opened = null
                }
                else -> result.notImplemented()
            }
        }
    }

    /** Tells Dart, if [intent] comes from an alert. */
    fun take(intent: Intent) {
        opened = MainActivity.entryIn(intent) ?: return
        channel.invokeMethod("opened", null)
    }

    fun release() = channel.setMethodCallHandler(null)

    private fun answer(result: MethodChannel.Result, written: Boolean) {
        if (written) result.success(null) else result.error("store", "It was not written", null)
    }

    /** [change], with the names of the notifications that come in [call]. */
    private fun change(call: MethodCall, change: AlarmState.(now: Long) -> AlarmState): Boolean {
        val channels = call.argument<Map<String, String>>("channels")
        val written = AlarmScheduler.check(context) { now ->
            (if (channels == null) this else copy(channels = channels)).change(now)
        }
        // They appear in the settings of the system before the first alert.
        if (channels != null) AlertNotices.createChannels(context, AlarmStore.read(context))
        return written
    }

    private fun tryIn(call: MethodCall, result: MethodChannel.Result) {
        if (AlarmStore.read(context).onScreen != null) {
            return result.error("showing", "An alert is on the screen", null)
        }
        val content = call.argument<String>("content")!!
        val delay = call.argument<Number>("delayMs")!!.toLong()
        // It works from memory too.
        change(call) { now -> withTrial(content, now + delay) }
        result.success(null)
    }

    private fun alertFrom(sent: Map<String, Any?>) = PlannedAlert(
        id = sent["id"] as String,
        localMs = (sent["localMs"] as Number).toLong(),
        covers = sent["covers"] as Boolean,
        task = sent["task"] as String?,
        supervises = sent["supervises"] as String?,
        content = sent["content"] as String,
        later = (sent["later"] as List<*>).map { it as String },
        second = sent["second"] as Boolean,
    )

    /** The names are those of AlertPermission in Dart. */
    private fun missing(): List<String> {
        val manager = context.getSystemService(NotificationManager::class.java)
        val power = context.getSystemService(PowerManager::class.java)
        return buildList {
            if (!AlertNotices.areAllowed(context) || AlertNotices.blockedChannel(context) != null) {
                add("notifications")
            }
            if (Build.VERSION.SDK_INT >= 34 && !manager.canUseFullScreenIntent()) add("fullScreen")
            if (!Settings.canDrawOverlays(context)) add("overlay")
            if (!power.isIgnoringBatteryOptimizations(context.packageName)) add("battery")
            // Later USE_EXACT_ALARM gives it, and before nobody asked.
            if (Build.VERSION.SDK_INT in 31..32) {
                val alarms = context.getSystemService(AlarmManager::class.java)
                if (!alarms.canScheduleExactAlarms()) add("exactAlarms")
            }
        }
    }

    private fun open(permission: String) {
        val app = Uri.parse("package:${context.packageName}")
        when (permission) {
            "notifications" -> {
                // Only with the app allowed: its page is above the one of a kind.
                val blocked =
                    if (AlertNotices.areAllowed(context)) AlertNotices.blockedChannel(context) else null
                if (Build.VERSION.SDK_INT >= 26 && blocked != null) {
                    openChannelSettings(blocked)
                } else if (Build.VERSION.SDK_INT >= 33 && isFirstQuestion()) {
                    activity.requestPermissions(
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQUEST,
                    )
                } else {
                    openNotificationSettings(app)
                }
            }
            "fullScreen" ->
                if (Build.VERSION.SDK_INT >= 34) {
                    activity.startActivity(
                        Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, app),
                    )
                }
            "overlay" ->
                activity.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, app))
            "battery" ->
                activity.startActivity(
                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
                )
            "exactAlarms" ->
                if (Build.VERSION.SDK_INT >= 31) {
                    activity.startActivity(
                        Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, app),
                    )
                }
        }
    }

    private fun openChannelSettings(channel: String) = activity.startActivity(
        Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            .putExtra(Settings.EXTRA_CHANNEL_ID, channel),
    )

    private fun openNotificationSettings(app: Uri) = activity.startActivity(
        if (Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app)
        },
    )

    /** Android ignores the question after two denials; its settings still work. */
    private fun isFirstQuestion(): Boolean {
        val preferences = activity.getPreferences(Context.MODE_PRIVATE)
        val asked = preferences.getBoolean(ASKED, false)
        preferences.edit().putBoolean(ASKED, true).apply()
        return !asked
    }

    private companion object {
        /** SupervisionChannel has the 33. */
        const val PERMISSION_REQUEST = 34
        const val ASKED = "asked_notifications"
    }
}
