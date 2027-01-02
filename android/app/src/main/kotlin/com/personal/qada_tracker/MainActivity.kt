package com.personal.qada_tracker

import android.Manifest
import android.content.Intent
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.IntentFilter
import android.appwidget.AppWidgetManager
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var widgetChannel: MethodChannel? = null
    private var journalChannel: JournalChannel? = null
    private var widgetReceiverRegistered = false
    private val widgetReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == PrayerHomeWidget.JOURNAL_CHANGED) widgetChannel?.invokeMethod("journalChanged", null)
        }
    }
    private var permissionResult: MethodChannel.Result? = null
    private val requestCode = 2301

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        journalChannel = JournalChannel(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qada_tracker/home_widget").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "sync" -> PrayerHomeWidget.execute {
                        try {
                            PrayerHomeWidget.refreshAll(applicationContext)
                            runOnUiThread { result.success(null) }
                        } catch (_: Exception) { runOnUiThread { result.error("widget", "Unable to refresh the home-screen widget.", null) } }
                    }
                    "requestPin" -> {
                        val requested = try {
                            val manager = AppWidgetManager.getInstance(this@MainActivity)
                            Build.VERSION.SDK_INT >= 26 && manager.isRequestPinAppWidgetSupported &&
                                manager.requestPinAppWidget(ComponentName(this@MainActivity, PrayerHomeWidget::class.java), null, null)
                        } catch (_: Exception) { false }
                        result.success(requested)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qada_tracker/last_export").setMethodCallHandler { call, result ->
            val prefs = getSharedPreferences("last_export", Context.MODE_PRIVATE)
            when (call.method) {
                "read" -> result.success(prefs.getString("date", null))
                "write" -> { prefs.edit().putString("date", call.arguments as String).apply(); result.success(null) }
                else -> result.notImplemented()
            }
        }
        val filter = IntentFilter(PrayerHomeWidget.JOURNAL_CHANGED)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(widgetReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        else {
            @Suppress("DEPRECATION")
            registerReceiver(widgetReceiver, filter)
        }
        widgetReceiverRegistered = true
        PrayerReminders.createChannel(this)
        try { PrayerTimeAlarms.configure(this, force = true) } catch (error: Exception) { android.util.Log.w("PrayerTimes", "Unable to initialize prayer alerts", error) }
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qada_tracker/reminders").apply {
            setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "sync" -> {
                            PrayerReminders.sync(this@MainActivity, call.argument<Boolean>("enabled") == true)
                            PrayerTimeAlarms.configure(this@MainActivity)
                            result.success(null)
                        }
                        "syncPrayerTimes" -> { PrayerTimeAlarms.configure(this@MainActivity, force = true); result.success(null) }
                        "initialPrayerTimesTap" -> {
                            result.success(intent.getBooleanExtra(PrayerTimeAlarms.OPEN, false))
                            intent.removeExtra(PrayerTimeAlarms.OPEN)
                        }
                        "initialHistoryTap" -> {
                            result.success(intent.getBooleanExtra(PrayerChecks.OPEN_HISTORY, false))
                            intent.removeExtra(PrayerChecks.OPEN_HISTORY)
                        }
                        "access" -> result.success(PrayerReminders.access(this@MainActivity))
                        "requestNotifications" -> {
                            if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                if (permissionResult != null) result.error("busy", "A permission request is already open.", null)
                                else {
                                    permissionResult = result
                                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), requestCode)
                                }
                            } else result.success(PrayerReminders.appNotificationsAllowed(this@MainActivity))
                        }
                        "openAlarmSettings" -> {
                            if (Build.VERSION.SDK_INT >= 31) startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
                            result.success(null)
                        }
                        "openNotificationSettings" -> {
                            val intent = if (Build.VERSION.SDK_INT >= 26) Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                            startActivity(intent)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) { result.error("reminders", "Unable to update Android reminder settings.", null) }
            }
        }
    }
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == this.requestCode) {
            permissionResult?.success(PrayerReminders.appNotificationsAllowed(this))
            permissionResult = null
        }
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra(PrayerTimeAlarms.OPEN, false)) channel?.invokeMethod("openPrayerTimes", null)
        if (intent.getBooleanExtra(PrayerReminders.OPEN_TODAY, false)) channel?.invokeMethod("openToday", null)
        if (intent.getBooleanExtra(PrayerChecks.OPEN_HISTORY, false)) channel?.invokeMethod("openHistory", null)
    }
    override fun onDestroy() {
        permissionResult?.success(false)
        permissionResult = null
        channel?.setMethodCallHandler(null)
        widgetChannel?.setMethodCallHandler(null)
        journalChannel?.dispose()
        if (widgetReceiverRegistered) unregisterReceiver(widgetReceiver)
        widgetReceiverRegistered = false
        super.onDestroy()
    }
}
