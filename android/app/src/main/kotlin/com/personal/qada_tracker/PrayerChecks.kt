package com.personal.qada_tracker

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.widget.Toast
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/** Asks about a prayer that is still unrecorded shortly before its time ends,
 *  or before midnight for Isyak. */
internal object PrayerChecks {
    const val CHECK = "com.personal.qada_tracker.PRAYER_CHECK"
    const val DONE = "com.personal.qada_tracker.PRAYER_CHECK_DONE"
    private const val ID = 2400
    private const val CHANNEL = "prayer_check"
    private fun prefs(context: Context) = context.getSharedPreferences("prayer_checks", Context.MODE_PRIVATE)
    private fun alarms(context: Context) = context.getSystemService(AlarmManager::class.java)
    private fun notifications(context: Context) = context.getSystemService(NotificationManager::class.java)
    private fun token(check: PrayerCheck, source: String) = "$source|${check.slot.prayer}|${check.endsAt}"

    fun channel(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) notifications(context).createNotificationChannel(NotificationChannel(
            CHANNEL, "Unmarked prayer reminder", NotificationManager.IMPORTANCE_DEFAULT
        ).apply { description = "A question 15 minutes before a prayer's time ends, or before midnight for Isyak, when that prayer is still unrecorded." })
    }
    fun notificationsAllowed(context: Context): Boolean = PrayerReminders.appNotificationsAllowed(context) &&
        (Build.VERSION.SDK_INT < 26 || notifications(context).getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)

    private fun pending(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context, ID, Intent(context, PrayerTimeReceiver::class.java).apply { action = CHECK },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun configure(context: Context, now: Long = System.currentTimeMillis()) =
        configure(context, PrayerTimeStore.config(context), PrayerTimeStore.calendar(context), now)

    /** Runs after every journal change, so a mark also removes its question. */
    @Synchronized
    fun configure(context: Context, config: PrayerTimeConfig?, calendar: SavedPrayerCalendar?, now: Long) {
        channel(context)
        val journal = config?.journal
        if (config == null || journal == null || !config.checks) {
            alarms(context).cancel(pending(context))
            notifications(context).cancel(ID)
            prefs(context).edit().clear().apply()
            return
        }
        val shown = prefs(context).getString("shown", null)?.split("/")
        if (shown != null && PrayerExemptions.status(journal, shown[0], shown[1]) != "unrecorded") {
            notifications(context).cancel(ID)
            prefs(context).edit().remove("shown").apply()
        }
        // One alarm at a time. A check that Android delayed past its own time
        // stays first in line until it is handled or its prayer has ended.
        val handled = prefs(context).getString("handled", null)
        val next = calendar?.takeIf { it.key == config.key }?.let { PrayerTimePolicy.checks(it.entries, it.timezone) }
            ?.firstOrNull { it.endsAt > now && token(it, config.key) != handled }
        if (next == null) {
            alarms(context).cancel(pending(context))
            return
        }
        try {
            if (PrayerReminders.exactAllowed(context)) alarms(context).setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.at, pending(context))
            else alarms(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.at, pending(context))
        } catch (_: SecurityException) {
            alarms(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.at, pending(context))
        }
    }

    /** Decides from the saved journal and timetable, never from the alarm itself. */
    @Synchronized
    fun deliver(context: Context, now: Long = System.currentTimeMillis()) {
        val config = PrayerTimeStore.config(context)
        val journal = config?.journal
        val calendar = PrayerTimeStore.calendar(context)?.takeIf { it.key == config?.key }
        if (config != null && journal != null && config.checks && calendar != null) {
            val handled = prefs(context).getString("handled", null)
            val check = PrayerTimePolicy.checks(calendar.entries, calendar.timezone).firstOrNull { now >= it.at && now < it.endsAt }
                ?.takeIf { token(it, config.key) != handled }
            if (check != null) {
                prefs(context).edit().putString("handled", token(check, config.key)).commit()
                val slot = check.slot
                if (slot.date >= journal.getString("startDate") && notificationsAllowed(context) &&
                    PrayerExemptions.status(journal, slot.date, slot.prayer) == "unrecorded") {
                    post(context, check, calendar.timezone, journal.optString("language") == "ms", now)
                }
            }
        }
        configure(context, config, calendar, now)
    }

    /** The notification's button. Uses the widget's rules for marking today. */
    fun markDone(context: Context, intent: Intent, clock: () -> Calendar = { Calendar.getInstance() }) {
        val prayer = intent.getStringExtra("prayer") ?: return
        val date = intent.getStringExtra("date") ?: return
        val result = try { PrayerWidgetStore.mark(context, prayer, date, clock) } catch (error: Exception) {
            Log.w("PrayerChecks", "Could not save prayer", error)
            WidgetWriteResult.UNAVAILABLE
        }
        val malay = PrayerTimeStore.config(context)?.journal?.optString("language") == "ms"
        val label = PrayerTimePolicy.labels[PrayerTimePolicy.names.indexOf(prayer)]
        // A failed save keeps the question, so nothing looks recorded when it is not.
        val message = if (result == WidgetWriteResult.SAVED) { if (malay) "$label direkod untuk hari ini" else "$label recorded for today" }
            else if (malay) "Tidak dapat disimpan. Buka Qada Tracker dan cuba lagi." else "Could not save. Open Qada Tracker and try again."
        Handler(Looper.getMainLooper()).post { Toast.makeText(context, message, Toast.LENGTH_LONG).show() }
        if (result != WidgetWriteResult.SAVED) return
        configure(context, clock().timeInMillis)
        context.sendBroadcast(Intent(PrayerHomeWidget.JOURNAL_CHANGED).setPackage(context.packageName))
        PrayerWidgetStore.read(context)?.let { PrayerReminders.sync(context, it.optBoolean("reminderEnabled", false), clock()) }
        PrayerHomeWidget.refreshAll(context)
    }

    private fun post(context: Context, check: PrayerCheck, timezone: String, malay: Boolean, now: Long) {
        val index = PrayerTimePolicy.names.indexOf(check.slot.prayer)
        val label = PrayerTimePolicy.labels[index]
        val end = SimpleDateFormat("h:mm a", Locale.US).apply { timeZone = TimeZone.getTimeZone(timezone) }.format(Date(check.endsAt))
        val title = if (malay) "Sudah solat $label?" else "Have you prayed $label?"
        // Isyak itself lasts until dawn, so do not say that it ends at midnight.
        val text = if (check.slot.prayer == "isyak") { if (malay) "Belum ditandakan. Sudah hampir tengah malam." else "It isn't marked yet. It's almost midnight." }
            else if (malay) "Belum ditandakan. Waktu $label tamat pada $end."
            else "It isn't marked yet. $label ends at $end."
        val open = PendingIntent.getActivity(context, ID, Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(PrayerReminders.OPEN_TODAY, true)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val done = PendingIntent.getBroadcast(context, ID, Intent(context, PrayerTimeReceiver::class.java).apply {
            action = DONE
            putExtra("prayer", check.slot.prayer); putExtra("date", check.slot.date)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
        builder.setSmallIcon(R.drawable.notification_icon).setContentTitle(title).setContentText(text)
            .setContentIntent(open).setAutoCancel(true)
            .addAction(Notification.Action.Builder(null as Icon?, if (malay) "Tandakan selesai" else "Mark as done", done).build())
        // Tapping opens Today and the button marks today, so the question cannot outlive the day.
        if (Build.VERSION.SDK_INT >= 26) {
            val midnight = PrayerWidgetPolicy.nextMidnight(Calendar.getInstance().apply { timeInMillis = now })
            builder.setTimeoutAfter(midnight.timeInMillis - now)
        }
        try {
            notifications(context).notify(ID, builder.build())
            prefs(context).edit().putString("shown", "${check.slot.date}/${check.slot.prayer}").apply()
        } catch (_: SecurityException) { /* Permission was revoked while delivering. */ }
    }
}
