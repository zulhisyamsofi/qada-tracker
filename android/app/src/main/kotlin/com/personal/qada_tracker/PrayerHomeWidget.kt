package com.personal.qada_tracker

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.widget.RemoteViews
import android.widget.Toast
import org.json.JSONObject
import java.util.Calendar
import java.util.concurrent.Executors

/** Native launcher widget: works without starting a Flutter engine. */
class PrayerHomeWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = updateAsync(context)
    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) = updateAsync(context)
    override fun onEnabled(context: Context) = schedule(context)
    override fun onDisabled(context: Context) = cancel(context)

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            MARK -> {
                val pending = goAsync()
                execute {
                    try {
                        val prayer = intent.getStringExtra("prayer")
                        val expectedDay = intent.getStringExtra("date")
                        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                        if (prayer !in PrayerWidgetPolicy.prayers || expectedDay == null || id !in ids(context)) return@execute
                        val result = try { PrayerWidgetStore.toggle(context, prayer!!, expectedDay) }
                            catch (error: Exception) {
                                Log.w("PrayerWidget", "Could not save prayer", error)
                                WidgetWriteResult.UNAVAILABLE
                            }
                        if (result == WidgetWriteResult.SAVED || result == WidgetWriteResult.CLEARED) {
                            context.sendBroadcast(Intent(JOURNAL_CHANGED).setPackage(context.packageName))
                            try {
                                PrayerWidgetStore.read(context)?.let { PrayerReminders.sync(context, it.optBoolean("reminderEnabled", false)) }
                            } catch (error: Exception) { Log.w("PrayerWidget", "Could not refresh check-in reminder", error) }
                            try { PrayerChecks.configure(context) }
                            catch (error: Exception) { Log.w("PrayerWidget", "Could not refresh unmarked prayer reminder", error) }
                        }
                        val label = PrayerWidgetPolicy.labels[PrayerWidgetPolicy.prayers.indexOf(prayer)]
                        val malay = try { PrayerWidgetStore.read(context)?.optString("language") == "ms" } catch (_: Exception) { false }
                        val message = if (malay) when (result) {
                            WidgetWriteResult.SAVED -> "$label direkod untuk hari ini"
                            WidgetWriteResult.CLEARED -> "$label dikembalikan ke belum direkod"
                            WidgetWriteResult.STALE_DAY -> "Hari baharu. Tekan sekali lagi untuk merekod solat hari ini."
                            WidgetWriteResult.BALANCE_CONFLICT -> "Batalkan penggantian qada yang berkenaan dalam aplikasi dahulu."
                            WidgetWriteResult.UNAVAILABLE -> "Tidak dapat disimpan. Buka Qada Tracker dan cuba lagi."
                            WidgetWriteResult.NOT_STARTED -> "Waktu $label belum bermula. Semak waktunya di Hari Ini."
                            WidgetWriteResult.EXEMPT -> "$label dikecualikan. Buka aplikasi untuk mengubahnya."
                        } else when (result) {
                            WidgetWriteResult.SAVED -> "$label recorded for today"
                            WidgetWriteResult.CLEARED -> "$label returned to unrecorded"
                            WidgetWriteResult.STALE_DAY -> "New day. Tap again to record today's prayer."
                            WidgetWriteResult.BALANCE_CONFLICT -> "Undo the matching qada replacement in the app first."
                            WidgetWriteResult.UNAVAILABLE -> "Could not save. Open Qada Tracker and try again."
                            WidgetWriteResult.NOT_STARTED -> "$label hasn't started yet. Check Today for its time."
                            WidgetWriteResult.EXEMPT -> "$label is exempt. Open the app to change this."
                        }
                        Handler(Looper.getMainLooper()).post { Toast.makeText(context, message, Toast.LENGTH_LONG).show() }
                        refreshAll(context)
                    } catch (error: Exception) { Log.w("PrayerWidget", "Widget tap failed", error) }
                    finally { pending.finish() }
                }
            }
            ROLLOVER, Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> updateAsync(context)
            else -> super.onReceive(context, intent)
        }
    }

    private fun updateAsync(context: Context) {
        val pending = goAsync()
        execute {
            try { refreshAll(context) }
            catch (error: Exception) { Log.w("PrayerWidget", "Widget refresh failed", error) }
            finally { pending.finish() }
        }
    }

    companion object {
        // Keep the action stable for widgets placed before toggling was added.
        const val MARK = "com.personal.qada_tracker.WIDGET_PERFORM"
        const val ROLLOVER = "com.personal.qada_tracker.WIDGET_MIDNIGHT"
        const val JOURNAL_CHANGED = "com.personal.qada_tracker.WIDGET_JOURNAL_CHANGED"
        private const val ALARM_ID = 2400
        private val executor = Executors.newSingleThreadExecutor()
        private val boxes = intArrayOf(R.id.widget_subuh, R.id.widget_zohor, R.id.widget_asar, R.id.widget_maghrib, R.id.widget_isyak)
        private val names = intArrayOf(R.id.widget_subuh_name, R.id.widget_zohor_name, R.id.widget_asar_name, R.id.widget_maghrib_name, R.id.widget_isyak_name)
        private val symbols = intArrayOf(R.id.widget_subuh_status, R.id.widget_zohor_status, R.id.widget_asar_status, R.id.widget_maghrib_status, R.id.widget_isyak_status)

        /** Drawables and text colours for one theme in light or dark mode. */
        private class Look(
            val panel: Int, val box: Int, val done: Int, val missed: Int,
            ink: String, muted: String, doneInk: String, missedInk: String, missedMark: String,
        ) {
            val ink = Color.parseColor(ink)
            val muted = Color.parseColor(muted)
            val doneInk = Color.parseColor(doneInk)
            val missedInk = Color.parseColor(missedInk)
            val missedMark = Color.parseColor(missedMark)
        }

        private fun original(dark: Boolean) = if (dark)
            Look(R.drawable.widget_panel_dark, R.drawable.widget_box_dark, R.drawable.widget_box_done, R.drawable.widget_box_missed_dark,
                ink = "#EDF9F2", muted = "#B5D8CA", doneInk = "#103B2C", missedInk = "#EDF9F2", missedMark = "#B5D8CA")
        else
            Look(R.drawable.widget_panel_light, R.drawable.widget_box_light, R.drawable.widget_box_done, R.drawable.widget_box_missed_light,
                ink = "#173D31", muted = "#4C7163", doneInk = "#103B2C", missedInk = "#173D31", missedMark = "#4C7163")

        /** A flat look. Missed is the same red in every colour combination. */
        private fun flat(panel: Int, box: Int, done: Int, dark: Boolean, ink: String, muted: String, doneInk: String) = Look(
            panel, box, done, if (dark) R.drawable.widget_mint_missed_dark else R.drawable.widget_mint_missed_light,
            ink, muted, doneInk, if (dark) "#2B0508" else "#FFFFFF", if (dark) "#2B0508" else "#FFFFFF",
        )

        /** Colours match lib/ui/color_combinations.dart. */
        private fun combination(color: String?, dark: Boolean) = when (color) {
            "snow" -> if (dark)
                flat(R.drawable.widget_snow_panel_dark, R.drawable.widget_snow_box_dark, R.drawable.widget_snow_done_dark, true, ink = "#F1F6F3", muted = "#AEBDB5", doneInk = "#07301F")
            else
                flat(R.drawable.widget_snow_panel_light, R.drawable.widget_snow_box_light, R.drawable.widget_snow_done_light, false, ink = "#10301F", muted = "#40604F", doneInk = "#FFFFFF")
            "sky" -> if (dark)
                flat(R.drawable.widget_sky_panel_dark, R.drawable.widget_sky_box_dark, R.drawable.widget_sky_done_dark, true, ink = "#F2F5FA", muted = "#B2BBC9", doneInk = "#10244A")
            else
                flat(R.drawable.widget_sky_panel_light, R.drawable.widget_sky_box_light, R.drawable.widget_sky_done_light, false, ink = "#14233F", muted = "#46566F", doneInk = "#FFFFFF")
            "blue" -> if (dark)
                flat(R.drawable.widget_blue_panel_dark, R.drawable.widget_blue_box_dark, R.drawable.widget_blue_done_dark, true, ink = "#F3F6FF", muted = "#B3C0E2", doneInk = "#12204A")
            else
                flat(R.drawable.widget_blue_panel_light, R.drawable.widget_blue_box_light, R.drawable.widget_blue_done_light, false, ink = "#12204A", muted = "#45506F", doneInk = "#FFFFFF")
            "teal" -> if (dark)
                flat(R.drawable.widget_teal_panel_dark, R.drawable.widget_teal_box_dark, R.drawable.widget_teal_done_dark, true, ink = "#F1FBF6", muted = "#B4D6CF", doneInk = "#0B3032")
            else
                flat(R.drawable.widget_teal_panel_light, R.drawable.widget_teal_box_light, R.drawable.widget_teal_done_light, false, ink = "#0B3032", muted = "#3B4C43", doneInk = "#FFFFFF")
            "lime" -> if (dark)
                flat(R.drawable.widget_lime_panel_dark, R.drawable.widget_lime_box_dark, R.drawable.widget_lime_done_dark, true, ink = "#F1FAF0", muted = "#AECBB9", doneInk = "#10301F")
            else
                flat(R.drawable.widget_lime_panel_light, R.drawable.widget_lime_box_light, R.drawable.widget_lime_done_light, false, ink = "#10301F", muted = "#3C5637", doneInk = "#FFFFFF")
            "navy" -> if (dark)
                flat(R.drawable.widget_navy_panel_dark, R.drawable.widget_navy_box_dark, R.drawable.widget_navy_done_dark, true, ink = "#FFE3EC", muted = "#D9B6C5", doneInk = "#1D2C5E")
            else
                flat(R.drawable.widget_navy_panel_light, R.drawable.widget_navy_box_light, R.drawable.widget_navy_done_light, false, ink = "#1D2C5E", muted = "#4A4F77", doneInk = "#FFFFFF")
            "plum" -> if (dark)
                flat(R.drawable.widget_plum_panel_dark, R.drawable.widget_plum_box_dark, R.drawable.widget_plum_done_dark, true, ink = "#F4EEFF", muted = "#C3B1E3", doneInk = "#2B1050")
            else
                flat(R.drawable.widget_plum_panel_light, R.drawable.widget_plum_box_light, R.drawable.widget_plum_done_light, false, ink = "#2B1050", muted = "#553D7D", doneInk = "#FFFFFF")
            "sand" -> if (dark)
                flat(R.drawable.widget_sand_panel_dark, R.drawable.widget_sand_box_dark, R.drawable.widget_sand_done_dark, true, ink = "#F6EFE2", muted = "#C6BBA6", doneInk = "#2A2824")
            else
                flat(R.drawable.widget_sand_panel_light, R.drawable.widget_sand_box_light, R.drawable.widget_sand_done_light, false, ink = "#2A2824", muted = "#57503F", doneInk = "#F6ECDA")
            else -> mint(dark)
        }

        /** Shared by Mint grid, Grid, and Ring. */
        private fun mint(dark: Boolean) = if (dark)
            Look(R.drawable.widget_mint_panel_dark, R.drawable.widget_mint_box_dark, R.drawable.widget_mint_done_dark, R.drawable.widget_mint_missed_dark,
                ink = "#D9F8E9", muted = "#93CBB1", doneInk = "#07301F", missedInk = "#2B0508", missedMark = "#2B0508")
        else
            Look(R.drawable.widget_mint_panel_light, R.drawable.widget_mint_box_light, R.drawable.widget_mint_done_light, R.drawable.widget_mint_missed_light,
                ink = "#07301F", muted = "#1F5A43", doneInk = "#98EBC4", missedInk = "#FFFFFF", missedMark = "#FFFFFF")

        internal fun execute(block: () -> Unit) { executor.execute(block) }
        private fun ids(context: Context) = AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, PrayerHomeWidget::class.java))

        internal fun refreshAll(context: Context) {
            val ids = ids(context)
            if (ids.isEmpty()) { cancel(context); return }
            val now = Calendar.getInstance()
            val root = try { PrayerWidgetStore.read(context) }
                catch (error: Exception) { Log.w("PrayerWidget", "Could not read journal", error); null }
            val manager = AppWidgetManager.getInstance(context)
            for (id in ids) manager.updateAppWidget(id, views(context, id, root, now))
            schedule(context)
        }

        internal fun views(context: Context, widgetId: Int, journal: JSONObject?, now: Calendar): RemoteViews {
            val date = ReminderPolicy.day(now)
            val root = journal?.takeIf {
                try {
                    PrayerWidgetPolicy.validate(it, date)
                    PrayerWidgetPolicy.prayers.forEach { p -> PrayerWidgetPolicy.status(it, date, p) }
                    true
                } catch (_: Exception) { false }
            }
            val systemDark = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
            val dark = when (root?.optString("theme")) { "dark" -> true; "light" -> false; else -> systemDark }
            // Journals saved before themes existed have no style and use the mint look, as in the app.
            // Original has its own look in mint. Its other colours share the flat look.
            val color = root?.optString("color")
            val look = if (root?.optString("style") == "original" && (color.isNullOrEmpty() || color == "mint")) original(dark) else combination(color, dark)
            val open = PendingIntent.getActivity(context, ALARM_ID, Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(PrayerReminders.OPEN_TODAY, true)
            }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            return RemoteViews(context.packageName, R.layout.prayer_widget).apply {
                setInt(R.id.widget_root, "setBackgroundResource", look.panel)
                setOnClickPendingIntent(R.id.widget_root, open)
                setOnClickPendingIntent(R.id.widget_title, open)
                setOnClickPendingIntent(R.id.widget_prayers, open)
                setTextColor(R.id.widget_title, look.ink)
                for ((index, prayer) in PrayerWidgetPolicy.prayers.withIndex()) {
                    val status = if (root != null) PrayerWidgetPolicy.status(root, date, prayer) else "unrecorded"
                    val entries = root?.optJSONArray("replacements")
                    val replaced = entries != null && (0 until entries.length()).any { i -> entries.getJSONObject(i).let { it.optString("prayer") == prayer && it.optString("missedDate") == date } }
                    val performed = status == "performed" || replaced
                    val exempt = status == "exempt"
                    val background = when {
                        performed -> look.done
                        status == "missed" -> look.missed
                        else -> look.box
                    }
                    setInt(boxes[index], "setBackgroundResource", background)
                    setTextColor(names[index], if (exempt) look.muted else if (performed) look.doneInk else if (status == "missed") look.missedInk else look.ink)
                    setTextColor(symbols[index], if (performed) look.doneInk else if (status == "missed") look.missedMark else look.muted)
                    setTextViewText(symbols[index], if (replaced) "✓" else when (status) { "performed" -> "✓"; "missed" -> "!"; "exempt" -> "–"; else -> "○" })
                    val label = PrayerWidgetPolicy.labels[index]
                    setContentDescription(boxes[index], if (root == null) "$label. Open Qada Tracker to start or refresh." else if (replaced) (if (root.optString("language") == "ms") "$label, qada ditunaikan. Buka aplikasi untuk semakan." else "$label, qada completed. Open the app to review.") else "$label, $status. ${if (exempt) "No qada. Tap to open the app." else if (performed) "Tap to leave unrecorded." else "Tap to mark performed for today."}")
                    val action = if (root == null || exempt || replaced) open else PendingIntent.getBroadcast(context, 0,
                        Intent(context, PrayerHomeWidget::class.java).apply {
                            this.action = MARK
                            data = Uri.Builder().scheme("qada-widget").authority("perform").appendPath(widgetId.toString()).appendPath(date).appendPath(prayer).build()
                            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
                            putExtra("date", date); putExtra("prayer", prayer)
                        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                    setOnClickPendingIntent(boxes[index], action)
                }
            }
        }

        private fun alarm(context: Context) = PendingIntent.getBroadcast(context, ALARM_ID,
            Intent(context, PrayerHomeWidget::class.java).setAction(ROLLOVER),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        private fun cancel(context: Context) { context.getSystemService(AlarmManager::class.java).cancel(alarm(context)) }

        private fun schedule(context: Context) {
            if (ids(context).isEmpty()) { cancel(context); return }
            val manager = context.getSystemService(AlarmManager::class.java)
            val at = PrayerWidgetPolicy.nextMidnight(Calendar.getInstance()).timeInMillis
            val operation = alarm(context)
            try {
                if (Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms()) manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
                else manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
            } catch (_: SecurityException) { manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation) }
        }
    }
}
