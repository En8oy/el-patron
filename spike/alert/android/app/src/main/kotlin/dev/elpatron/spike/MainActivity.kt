package dev.elpatron.spike

import android.Manifest
import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

const val CHANNEL = "elpatron/platform"

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "schedule" -> {
                        val delay = call.argument<Number>("delayMillis")!!.toLong()
                        AlertScheduler.schedule(
                            this, System.currentTimeMillis() + delay, call.argument("message")!!,
                        )
                        result.success(null)
                    }
                    "missingPermissions" -> result.success(missingPermissions())
                    "openPermission" -> {
                        openPermission(call.argument("name")!!)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun missingPermissions(): List<String> {
        val notifications = getSystemService(NotificationManager::class.java)
        val power = getSystemService(PowerManager::class.java)
        return buildList {
            if (!notifications.areNotificationsEnabled()) add("notifications")
            if (Build.VERSION.SDK_INT >= 34 && !notifications.canUseFullScreenIntent()) {
                add("full_screen")
            }
            if (!Settings.canDrawOverlays(this@MainActivity)) add("overlay")
            if (!power.isIgnoringBatteryOptimizations(packageName)) add("battery")
        }
    }

    private fun openPermission(name: String) {
        val app = Uri.parse("package:$packageName")
        when (name) {
            "notifications" ->
                if (Build.VERSION.SDK_INT >= 33 &&
                    shouldAskForNotifications()
                ) {
                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 0)
                } else {
                    startActivity(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
                    )
                }
            "full_screen" ->
                if (Build.VERSION.SDK_INT >= 34) {
                    startActivity(
                        Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, app),
                    )
                }
            "overlay" -> startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, app))
            "battery" ->
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
    }

    /** Android ignores the request after two denials; settings still work then. */
    private fun shouldAskForNotifications(): Boolean {
        val preferences = getPreferences(MODE_PRIVATE)
        val asked = preferences.getBoolean("askedNotifications", false)
        preferences.edit().putBoolean("askedNotifications", true).apply()
        return !asked
    }
}
