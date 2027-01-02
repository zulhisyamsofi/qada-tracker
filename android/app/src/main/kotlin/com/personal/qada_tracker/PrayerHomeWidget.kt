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
import android.view.View
import android.widget.RemoteViews
import android.widget.Toast
import org.json.JSONObject
import java.util.Calendar
import java.util.concurrent.Executors

/** The five widget designs. Each has its own provider, so a phone can show any mix of them. */
internal enum class WidgetKind(val provider: Class<out PrayerHomeWidget>, val layout: Int) {
    // Widgets placed before the other designs existed belong to this provider.
    TILES(PrayerHomeWidget::class.java, R.layout.prayer_widget_tiles),
    BAR(PrayerBarWidget::class.java, R.layout.prayer_widget_bar),
    RING(PrayerRingWidget::class.java, R.layout.prayer_widget_ring),
    NOW(PrayerNowWidget::class.java, R.layout.prayer_widget_now),
    ROWS(PrayerRowsWidget::class.java, R.layout.prayer_widget_rows);

    fun component(context: Context) = ComponentName(context, provider)
}

class PrayerBarWidget : PrayerHomeWidget()
class PrayerRingWidget : PrayerHomeWidget()
class PrayerNowWidget : PrayerHomeWidget()
class PrayerRowsWidget : PrayerHomeWidget()

/** Native launcher widgets: they work without starting a Flutter engine. */
open class PrayerHomeWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = updateAsync(context)
    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) = updateAsync(context)
    // The last widget of one design may leave others in place.
    override fun onDisabled(context: Context) = updateAsync(context)

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            MARK, MISS -> {
                val pending = goAsync()
                execute {
                    try {
                        val prayer = intent.getStringExtra("prayer")
                        val expectedDay = intent.getStringExtra("date")
                        val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                        if (prayer !in PrayerWidgetPolicy.prayers || expectedDay == null || id !in ids(context)) return@execute
                        val result = try {
                            if (intent.action == MISS) PrayerWidgetStore.toggleMissed(context, prayer!!, expectedDay)
                            else PrayerWidgetStore.toggle(context, prayer!!, expectedDay)
                        }
                            catch (error: Exception) {
                                Log.w("PrayerWidget", "Could not save prayer", error)
                                WidgetWriteResult.UNAVAILABLE
                            }
                        if (result == WidgetWriteResult.SAVED || result == WidgetWriteResult.MISSED || result == WidgetWriteResult.CLEARED) {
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
                            WidgetWriteResult.MISSED -> "$label ditanda tertinggal untuk hari ini"
                            WidgetWriteResult.CLEARED -> "$label dikembalikan ke belum direkod"
                            WidgetWriteResult.STALE_DAY -> "Hari baharu. Tekan sekali lagi untuk merekod solat hari ini."
                            WidgetWriteResult.BALANCE_CONFLICT -> "Batalkan penggantian qada yang berkenaan dalam aplikasi dahulu."
                            WidgetWriteResult.UNAVAILABLE -> "Tidak dapat disimpan. Buka Qada Tracker dan cuba lagi."
                            WidgetWriteResult.NOT_STARTED -> "Waktu $label belum bermula. Semak waktunya di Hari Ini."
                            WidgetWriteResult.NOT_ENDED -> "Waktu $label belum tamat."
                            WidgetWriteResult.EXEMPT -> "$label dikecualikan. Buka aplikasi untuk mengubahnya."
                        } else when (result) {
                            WidgetWriteResult.SAVED -> "$label recorded for today"
                            WidgetWriteResult.MISSED -> "$label marked missed for today"
                            WidgetWriteResult.CLEARED -> "$label returned to unrecorded"
                            WidgetWriteResult.STALE_DAY -> "New day. Tap again to record today's prayer."
                            WidgetWriteResult.BALANCE_CONFLICT -> "Undo the matching qada replacement in the app first."
                            WidgetWriteResult.UNAVAILABLE -> "Could not save. Open Qada Tracker and try again."
                            WidgetWriteResult.NOT_STARTED -> "$label hasn't started yet. Check Today for its time."
                            WidgetWriteResult.NOT_ENDED -> "$label hasn't ended yet."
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
        const val MISS = "com.personal.qada_tracker.WIDGET_MISSED"
        const val ROLLOVER = "com.personal.qada_tracker.WIDGET_MIDNIGHT"
        const val JOURNAL_CHANGED = "com.personal.qada_tracker.WIDGET_JOURNAL_CHANGED"
        private const val ALARM_ID = 2400
        private val executor = Executors.newSingleThreadExecutor()

        internal fun refreshLater(context: Context) = execute {
            try { refreshAll(context) } catch (error: Exception) { Log.w("PrayerWidget", "Widget refresh failed", error) }
        }
        internal fun execute(block: () -> Unit) { executor.execute(block) }
        private fun ids(context: Context, kind: WidgetKind): IntArray =
            AppWidgetManager.getInstance(context).getAppWidgetIds(kind.component(context)) ?: IntArray(0)
        private fun ids(context: Context) = WidgetKind.entries.flatMap { ids(context, it).toList() }

        internal fun refreshAll(context: Context) {
            if (ids(context).isEmpty()) { cancel(context); return }
            val now = Calendar.getInstance()
            val root = try { PrayerWidgetStore.read(context) }
                catch (error: Exception) { Log.w("PrayerWidget", "Could not read journal", error); null }
            val times = try { root?.let { PrayerWidgetStore.times(context, it, ReminderPolicy.day(now)) } } catch (_: Exception) { null }
            val manager = AppWidgetManager.getInstance(context)
            for (kind in WidgetKind.entries) for (id in ids(context, kind)) {
                fun view(size: String) = views(context, id, root, now, times, kind, manager.getAppWidgetOptions(id)?.getInt(size) ?: 0)
                // The launcher reports one height for each way the phone is held.
                manager.updateAppWidget(id, if (kind == WidgetKind.BAR)
                    RemoteViews(view(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT), view(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT))
                    else views(context, id, root, now, times, kind))
            }
            schedule(context, now, times)
        }

        /** One prayer as the widgets show it. */
        private class Cell(
            val name: String, val time: String?, val done: Boolean, val missed: Boolean, val exempt: Boolean, val future: Boolean,
            val mark: PendingIntent, val miss: PendingIntent, val say: String, val sayMiss: String,
        ) {
            val open get() = !done && !missed && !exempt && !future
            val shortTime get() = time?.substringBefore(' ')
        }

        /** 12-hour clock, as in lib/prayer_time_format.dart. */
        private fun clock(time: String): String {
            val hour = time.substringBefore(':').toInt()
            return "${if (hour % 12 == 0) 12 else hour % 12}:${time.substringAfter(':')} ${if (hour < 12) "AM" else "PM"}"
        }

        internal fun views(context: Context, widgetId: Int, journal: JSONObject?, now: Calendar,
                           times: List<PrayerSlot>? = null, kind: WidgetKind = WidgetKind.TILES, height: Int = 0): RemoteViews {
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
            val look = WidgetLook.of(root?.optString("style"), root?.optString("color"), dark)
            val malay = root?.optString("language") == "ms"
            val open = PendingIntent.getActivity(context, ALARM_ID, Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(PrayerReminders.OPEN_TODAY, true)
            }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            fun send(action: String, authority: String, prayer: String) = PendingIntent.getBroadcast(context, 0,
                Intent(context, PrayerHomeWidget::class.java).apply {
                    this.action = action
                    data = Uri.Builder().scheme("qada-widget").authority(authority).appendPath(widgetId.toString()).appendPath(date).appendPath(prayer).build()
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
                    putExtra("date", date); putExtra("prayer", prayer)
                }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val cells = PrayerWidgetPolicy.prayers.mapIndexed { i, prayer ->
                val status = if (root != null) PrayerWidgetPolicy.status(root, date, prayer) else "unrecorded"
                val replaced = root != null && PrayerWidgetPolicy.replaced(root, date, prayer)
                val done = status == "performed" || replaced
                val future = status == "unrecorded" && times != null && now.timeInMillis < times[i].at
                val inApp = root == null || status == "exempt" || replaced
                val time = times?.get(i)?.time?.let(::clock)
                val name = PrayerWidgetPolicy.labels[i]
                val title = if (time == null) name else "$name, $time"
                val say = if (malay) when {
                    replaced -> "$title, qada ditunaikan. Buka aplikasi untuk semakan."
                    status == "exempt" -> "$title, dikecualikan. Tekan untuk membuka aplikasi."
                    done -> "$title, ditunaikan. Tekan untuk mengosongkan."
                    future -> "$title, belum bermula."
                    status == "missed" -> "$title, tertinggal. Tekan untuk tanda ditunaikan."
                    else -> "$title, belum direkod. Tekan untuk tanda ditunaikan."
                } else when {
                    root == null -> "$name. Open Qada Tracker to start or refresh."
                    replaced -> "$title, qada completed. Open the app to review."
                    status == "exempt" -> "$title, exempt. Tap to open the app."
                    done -> "$title, performed. Tap to leave unrecorded."
                    future -> "$title, not started yet."
                    status == "missed" -> "$title, missed. Tap to mark performed."
                    else -> "$title, unrecorded. Tap to mark performed."
                }
                val missed = status == "missed" && !replaced
                val sayMiss = if (malay) "$name, ${if (missed) "tertinggal. Tekan untuk mengosongkan." else "tanda tertinggal"}"
                    else "$name, ${if (missed) "missed. Tap to leave unrecorded." else "mark missed"}"
                Cell(name, time, done, missed, status == "exempt", future,
                    if (inApp) open else send(MARK, "perform", prayer), if (inApp) open else send(MISS, "miss", prayer), say, sayMiss)
            }
            val current = PrayerWidgetPolicy.current(times, now.timeInMillis) { p -> root == null || PrayerWidgetPolicy.status(root, date, p) == "unrecorded" }
            return RemoteViews(context.packageName, kind.layout).apply {
                setOnClickPendingIntent(R.id.widget_root, open)
                tint(R.id.widget_panel, look.background)
                if (kind == WidgetKind.BAR && height > BAR_HEIGHT) {
                    val space = ((height - BAR_HEIGHT) / 2f * context.resources.displayMetrics.density).toInt()
                    setViewPadding(R.id.widget_root, 0, space, 0, space)
                }
                val face = WidgetFace(this, look, WidgetArt(context))
                when (kind) {
                    WidgetKind.TILES -> cells.forEachIndexed { i, cell -> face.tile(i, cell) }
                    WidgetKind.BAR -> cells.forEachIndexed { i, cell -> face.slot(i, cell, i == current) }
                    WidgetKind.RING -> face.ring(cells, current)
                    WidgetKind.NOW -> face.now(cells, current)
                    WidgetKind.ROWS -> cells.forEachIndexed { i, cell -> face.row(i, cell) }
                }
            }
        }

        private fun RemoteViews.tint(id: Int, color: Int) = setInt(id, "setColorFilter", color)
        private fun RemoteViews.button(id: Int, action: PendingIntent, say: String) {
            setOnClickPendingIntent(id, action)
            setContentDescription(id, say)
        }

        private val ROOM = listOf("Maghrib", "12:58 PM")
        /** The Bar's height in dp. In a taller space it stays slim, in the middle. */
        private const val BAR_HEIGHT = 76

        /** Fills in one design. The layouts hold only white shapes and empty pictures. */
        private class WidgetFace(private val views: RemoteViews, private val look: WidgetLook, private val art: WidgetArt) {
            private fun fill(cell: Cell) = when {
                cell.done -> look.fill
                cell.missed -> look.missed
                cell.open -> look.soft
                else -> Color.TRANSPARENT
            }
            private fun ink(cell: Cell) = when {
                cell.done -> look.onFill
                cell.missed -> look.onMissed
                cell.open -> look.ink
                else -> look.muted
            }
            private fun icon(cell: Cell) = when {
                cell.done -> WidgetIcon.CHECK
                cell.missed -> WidgetIcon.CROSS
                cell.exempt -> WidgetIcon.DASH
                cell.open -> WidgetIcon.CIRCLE
                else -> null
            }
            private fun lines(name: WidgetLine, time: String?, size: Float, color: Int) =
                listOfNotNull(name, time?.let { WidgetLine(it, size, color, spacing = -0.1f) })
            /** A transparent colour filter would leave the white shape visible. */
            private fun box(id: Int, color: Int) {
                views.setViewVisibility(id, if (color == Color.TRANSPARENT) View.INVISIBLE else View.VISIBLE)
                views.tint(id, color)
            }

            fun tile(i: Int, cell: Cell) {
                val ink = ink(cell)
                box(BOXES[i], fill(cell))
                views.setImageViewBitmap(LABELS[i], art.label(
                    lines(WidgetLine(cell.name, 14f, ink, 700, -0.3f), cell.time, 12f, ink),
                    icon(cell) ?: WidgetIcon.DOT, 24f, if (cell.future) look.line else ink, 4f, room = ROOM))
                views.button(CELLS[i], cell.mark, cell.say)
            }

            fun slot(i: Int, cell: Cell, current: Boolean) {
                views.setViewVisibility(CELLS[i], if (current) View.GONE else View.VISIBLE)
                views.setViewVisibility(WIDE[i], if (current) View.VISIBLE else View.GONE)
                val ink = ink(cell)
                if (current) {
                    box(WIDE_BOXES[i], if (cell.future || cell.exempt) look.soft else fill(cell))
                    views.setImageViewBitmap(WIDE_LABELS[i], art.label(
                        lines(WidgetLine(cell.name, if (cell.name.length > 6) 17f else 20f, ink, 800, -0.5f), cell.time, 12f, ink), centered = false))
                    box(KNOBS[i], if (cell.open || cell.future || cell.exempt) look.background else Color.TRANSPARENT)
                    views.setImageViewBitmap(WIDE_ICONS[i], art.icon(if (cell.missed || cell.exempt) icon(cell)!! else WidgetIcon.CHECK, 22f, ink))
                    views.button(WIDE[i], cell.mark, cell.say)
                } else {
                    box(BOXES[i], fill(cell))
                    views.setImageViewBitmap(LABELS[i], art.label(
                        lines(WidgetLine(cell.name, 12f, ink, 700, -0.4f), cell.shortTime, 11f, ink), icon(cell), 18f, ink, 1f, room = ROOM.take(1)))
                    views.button(CELLS[i], cell.mark, cell.say)
                }
            }

            fun ring(cells: List<Cell>, current: Int) {
                val cell = cells[current]
                val segments = cells.map { if (it.done) look.fill else if (it.missed) look.missed else if (it.open) look.line else look.soft }
                views.setImageViewBitmap(R.id.widget_ring, art.ring(segments, listOfNotNull(
                    WidgetLine(cell.name, if (cell.name.length > 6) 21f else 25f, look.ink, 800, -0.7f),
                    cell.time?.let { WidgetLine(it, 13f, look.muted) })))
                views.button(R.id.widget_root, cell.mark, cell.say)
            }

            fun now(cells: List<Cell>, current: Int) {
                val cell = cells[current]
                views.tint(R.id.widget_now_box, look.soft)
                views.setImageViewBitmap(R.id.widget_now_label, art.label(
                    lines(WidgetLine(cell.name, 38f, look.ink, 800, -1.5f), cell.time, 15f, look.muted), centered = false))
                box(R.id.widget_now_knob, if (cell.done || cell.missed) fill(cell) else look.background)
                views.setImageViewBitmap(R.id.widget_now_icon, art.icon(if (cell.missed || cell.exempt) icon(cell)!! else WidgetIcon.CHECK, 36f, ink(cell)))
                views.button(R.id.widget_now, cell.mark, cell.say)
                cells.forEachIndexed { i, other ->
                    views.setViewVisibility(CELLS[i], if (i == current) View.GONE else View.VISIBLE)
                    if (i == current) return@forEachIndexed
                    val ink = ink(other)
                    box(BOXES[i], fill(other))
                    views.setImageViewBitmap(LABELS[i], art.label(
                        // A blank second line keeps the mark below the name.
                        lines(WidgetLine(other.name, 14f, ink, 700, -0.3f), other.shortTime ?: " ", 12f, ink), centered = false, room = ROOM.take(1)))
                    val icon = icon(other)
                    views.setViewVisibility(ICONS[i], if (icon == null) View.GONE else View.VISIBLE)
                    if (icon != null) views.setImageViewBitmap(ICONS[i], art.icon(icon, 17f, ink))
                    views.button(CELLS[i], other.mark, other.say)
                }
            }

            fun row(i: Int, cell: Cell) {
                val quiet = cell.future || cell.exempt
                views.tint(BOXES[i], look.soft)
                views.setImageViewBitmap(LABELS[i], art.label(listOf(WidgetLine(cell.name, 20f, if (quiet) look.muted else look.ink, 800, -0.6f)), centered = false, room = ROOM.take(1)))
                views.setViewVisibility(TIMES[i], if (cell.time == null) View.GONE else View.VISIBLE)
                cell.time?.let { views.setImageViewBitmap(TIMES[i], art.label(listOf(WidgetLine(it, 13f, look.muted)))) }
                views.tint(KNOBS[i], if (cell.done) look.fill else look.background)
                views.setImageViewBitmap(ICONS[i], art.icon(if (cell.exempt) WidgetIcon.DASH else WidgetIcon.CHECK, 21f, if (cell.done) look.onFill else if (quiet) look.muted else look.ink))
                views.button(CELLS[i], cell.mark, cell.say)
                views.tint(MISS_BOXES[i], if (cell.missed) look.missed else look.background)
                views.setImageViewBitmap(MISS_ICONS[i], art.icon(WidgetIcon.CROSS, 21f, if (cell.missed) look.onMissed else if (quiet) look.muted else look.ink))
                views.button(MISSES[i], cell.miss, cell.sayMiss)
            }
        }

        private val CELLS = intArrayOf(R.id.widget_subuh, R.id.widget_zohor, R.id.widget_asar, R.id.widget_maghrib, R.id.widget_isyak)
        private val BOXES = intArrayOf(R.id.widget_subuh_box, R.id.widget_zohor_box, R.id.widget_asar_box, R.id.widget_maghrib_box, R.id.widget_isyak_box)
        private val LABELS = intArrayOf(R.id.widget_subuh_label, R.id.widget_zohor_label, R.id.widget_asar_label, R.id.widget_maghrib_label, R.id.widget_isyak_label)
        private val ICONS = intArrayOf(R.id.widget_subuh_icon, R.id.widget_zohor_icon, R.id.widget_asar_icon, R.id.widget_maghrib_icon, R.id.widget_isyak_icon)
        private val TIMES = intArrayOf(R.id.widget_subuh_time, R.id.widget_zohor_time, R.id.widget_asar_time, R.id.widget_maghrib_time, R.id.widget_isyak_time)
        private val KNOBS = intArrayOf(R.id.widget_subuh_knob, R.id.widget_zohor_knob, R.id.widget_asar_knob, R.id.widget_maghrib_knob, R.id.widget_isyak_knob)
        private val WIDE = intArrayOf(R.id.widget_subuh_wide, R.id.widget_zohor_wide, R.id.widget_asar_wide, R.id.widget_maghrib_wide, R.id.widget_isyak_wide)
        private val WIDE_BOXES = intArrayOf(R.id.widget_subuh_wide_box, R.id.widget_zohor_wide_box, R.id.widget_asar_wide_box, R.id.widget_maghrib_wide_box, R.id.widget_isyak_wide_box)
        private val WIDE_LABELS = intArrayOf(R.id.widget_subuh_wide_label, R.id.widget_zohor_wide_label, R.id.widget_asar_wide_label, R.id.widget_maghrib_wide_label, R.id.widget_isyak_wide_label)
        private val WIDE_ICONS = intArrayOf(R.id.widget_subuh_wide_icon, R.id.widget_zohor_wide_icon, R.id.widget_asar_wide_icon, R.id.widget_maghrib_wide_icon, R.id.widget_isyak_wide_icon)
        private val MISSES = intArrayOf(R.id.widget_subuh_miss, R.id.widget_zohor_miss, R.id.widget_asar_miss, R.id.widget_maghrib_miss, R.id.widget_isyak_miss)
        private val MISS_BOXES = intArrayOf(R.id.widget_subuh_miss_box, R.id.widget_zohor_miss_box, R.id.widget_asar_miss_box, R.id.widget_maghrib_miss_box, R.id.widget_isyak_miss_box)
        private val MISS_ICONS = intArrayOf(R.id.widget_subuh_miss_icon, R.id.widget_zohor_miss_icon, R.id.widget_asar_miss_icon, R.id.widget_maghrib_miss_icon, R.id.widget_isyak_miss_icon)
        private fun alarm(context: Context) = PendingIntent.getBroadcast(context, ALARM_ID,
            Intent(context, PrayerHomeWidget::class.java).setAction(ROLLOVER),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        private fun cancel(context: Context) { context.getSystemService(AlarmManager::class.java).cancel(alarm(context)) }

        private fun schedule(context: Context, now: Calendar, times: List<PrayerSlot>?) {
            val manager = context.getSystemService(AlarmManager::class.java)
            val at = PrayerWidgetPolicy.nextChange(now, times)
            val operation = alarm(context)
            try {
                if (Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms()) manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
                else manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
            } catch (_: SecurityException) { manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation) }
        }
    }
}
