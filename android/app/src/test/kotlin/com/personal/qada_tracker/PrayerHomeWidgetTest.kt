package com.personal.qada_tracker

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import android.view.MotionEvent
import android.widget.FrameLayout
import org.json.JSONArray
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.annotation.SQLiteMode
import java.io.File
import java.util.Calendar
import java.util.TimeZone
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], qualifiers = "mdpi")
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@SQLiteMode(SQLiteMode.Mode.NATIVE)
class PrayerHomeWidgetTest {
    private lateinit var context: Context
    private lateinit var file: File
    private val today = "2026-11-13"
    private fun clock(zone: String = "Asia/Kuala_Lumpur", year: Int = 2026, month: Int = 11, day: Int = 13, hour: Int = 12): Calendar =
        Calendar.getInstance(TimeZone.getTimeZone(zone)).apply {
            clear(); set(year, month - 1, day, hour, 0, 0)
        }
    private fun journal(): JSONObject = JSONObject().put("version", 1).put("startDate", "2026-11-12")
        .put("theme", "light").put("reminderEnabled", true)
        .put("prayerTimes", JSONObject().put("preserve", "settings").put("place", JSONObject().put("key", "widget-test-place")))
        .put("starting", JSONObject().apply { PrayerWidgetPolicy.prayers.forEach { put(it, 0) } })
        .put("records", JSONObject().put("2026-11-12", JSONObject().put("isyak", "performed")))
        .put("replacements", JSONArray())
    private fun save(root: JSONObject) {
        SQLiteDatabase.openOrCreateDatabase(file, null).use { db ->
            db.execSQL("CREATE TABLE IF NOT EXISTS journal (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)")
            db.execSQL("INSERT OR REPLACE INTO journal(id,document) VALUES(1,?)", arrayOf(root.toString()))
            db.execSQL("CREATE TABLE IF NOT EXISTS prayer_calendar (id INTEGER PRIMARY KEY CHECK (id = 1), document TEXT NOT NULL)")
            // Unrelated widget cases use an already-started saved timetable.
            val dates = listOf(today, "2026-11-14", "2026-11-18", ReminderPolicy.day(Calendar.getInstance())).distinct()
            val formatter = java.text.SimpleDateFormat("yyyy-MM-dd HH:mm", java.util.Locale.US).apply { timeZone = TimeZone.getTimeZone("Asia/Kuala_Lumpur") }
            val slots = dates.flatMap { date -> PrayerWidgetPolicy.prayers.map { p -> PrayerSlot(p, formatter.parse("$date 00:00")!!.time, date, "00:00") } }.sortedBy { it.at }
            db.execSQL("INSERT OR REPLACE INTO prayer_calendar(id,document) VALUES(1,?)", arrayOf(SavedPrayerCalendar("widget-test-place", "Asia/Kuala_Lumpur", 0, slots).json().toString()))
        }
    }
    @Before fun setup() {
        context = RuntimeEnvironment.getApplication()
        file = File(context.filesDir, "journal.sqlite")
        file.delete()
        // Unit tests do not pack Flutter's assets.
        WidgetArt.load = { _, name -> android.graphics.Typeface.createFromFile(File("../../assets/fonts/$name")) }
    }
    @After fun cleanup() { file.delete() }

    @Test fun fiveBoxesToggleSharedJournalWithoutFlutter() {
        val original = journal().put("walkthroughSeen", true)
        save(original)
        for (prayer in PrayerWidgetPolicy.prayers) {
            assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, prayer, today) { clock() })
            assertEquals(WidgetWriteResult.CLEARED, PrayerWidgetStore.toggle(context, prayer, today) { clock() })
            assertEquals("unrecorded", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, today, prayer))
            assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, prayer, today) { clock() })
        }
        val stored = PrayerWidgetStore.read(context)!!
        assertTrue(PrayerWidgetPolicy.prayers.all { PrayerWidgetPolicy.status(stored, today, it) == "performed" })
        assertEquals("performed", PrayerWidgetPolicy.status(stored, "2026-11-12", "isyak"))
        assertEquals(original.getString("startDate"), stored.getString("startDate"))
        assertEquals(original.getJSONObject("prayerTimes").toString(), stored.getJSONObject("prayerTimes").toString())
        assertTrue(stored.getBoolean("reminderEnabled"))
        assertTrue(stored.getBoolean("walkthroughSeen"))
        assertEquals("light", stored.getString("theme"))
        assertEquals(0, stored.getJSONArray("replacements").length())
    }

    @Test fun missedPrayerCorrectionPreservesLedgerAndRejectsNegativeBalance() {
        val root = journal()
        root.getJSONObject("records").put(today, JSONObject().put("subuh", "missed"))
        root.getJSONArray("replacements").put(JSONObject().put("id", "one").put("prayer", "subuh").put("quantity", 1).put("completedAt", "2026-11-13T10:00:00"))
        save(root)
        val previous = PrayerWidgetStore.read(context)!!.toString()
        assertEquals(WidgetWriteResult.BALANCE_CONFLICT, PrayerWidgetStore.toggle(context, "subuh", today) { clock() })
        assertEquals(previous, PrayerWidgetStore.read(context)!!.toString())
        // A starting balance makes the correction valid without changing any replacement.
        root.getJSONObject("starting").put("subuh", 1)
        save(root)
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "subuh", today) { clock() })
        val stored = PrayerWidgetStore.read(context)!!
        assertEquals(1, stored.getJSONObject("starting").getInt("subuh"))
        assertEquals(root.getJSONArray("replacements").toString(), stored.getJSONArray("replacements").toString())
        assertEquals("performed", PrayerWidgetPolicy.status(stored, today, "subuh"))
        assertEquals(WidgetWriteResult.CLEARED, PrayerWidgetStore.toggle(context, "subuh", today) { clock() })
        val cleared = PrayerWidgetStore.read(context)!!
        assertEquals("unrecorded", PrayerWidgetPolicy.status(cleared, today, "subuh"))
        assertEquals(root.getJSONArray("replacements").toString(), cleared.getJSONArray("replacements").toString())
    }

    @Test fun midnightAndDelayedTapsNeverWriteYesterdayOrSilentlyMissElapsedDays() {
        save(PrayerWidgetPolicy.perform(journal(), today, "subuh"))
        val tomorrow = clock(day = 14, hour = 0)
        assertEquals(WidgetWriteResult.STALE_DAY, PrayerWidgetStore.toggle(context, "subuh", today) { tomorrow })
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "zohor", "2026-11-14") { tomorrow })
        val nextWeek = clock(day = 18)
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "asar", "2026-11-18") { nextWeek })
        val stored = PrayerWidgetStore.read(context)!!
        assertEquals("performed", PrayerWidgetPolicy.status(stored, today, "subuh"))
        assertEquals("unrecorded", PrayerWidgetPolicy.status(stored, today, "zohor"))
        assertEquals("performed", PrayerWidgetPolicy.status(stored, "2026-11-14", "zohor"))
        assertFalse(stored.getJSONObject("records").has("2026-11-15"))
        assertEquals("unrecorded", PrayerWidgetPolicy.status(stored, "2026-11-15", "asar"))
        assertEquals("performed", PrayerWidgetPolicy.status(stored, "2026-11-18", "asar"))
    }

    @Test fun writeFailureLeavesOriginalJournalUntouched() {
        save(journal())
        val original = PrayerWidgetStore.read(context)!!.toString()
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("CREATE TRIGGER reject_write BEFORE UPDATE ON journal BEGIN SELECT RAISE(ABORT, 'write failure'); END")
        }
        try { PrayerWidgetStore.toggle(context, "subuh", today) { clock() }; fail("Accepted failed write") }
        catch (_: android.database.sqlite.SQLiteException) { }
        assertEquals(original, PrayerWidgetStore.read(context)!!.toString())
    }

    @Test fun unavailableOrUnsupportedJournalIsNeverInitializedOrReplacedByWidget() {
        assertNull(PrayerWidgetStore.read(context))
        assertEquals(WidgetWriteResult.UNAVAILABLE, PrayerWidgetStore.toggle(context, "subuh", today) { clock() })
        assertFalse(file.exists())
        val root = journal().put("version", 999)
        save(root)
        try { PrayerWidgetStore.toggle(context, "subuh", today) { clock() }; fail("Accepted unsupported version") }
        catch (_: IllegalArgumentException) { }
        assertEquals(root.toString(), PrayerWidgetStore.read(context)!!.toString())
        val view = PrayerHomeWidget.views(context, 1, root, clock()).apply(context, FrameLayout(context))
        assertTrue(view.findViewById<View>(R.id.widget_root).performClick())
        assertTrue(shadowOf(RuntimeEnvironment.getApplication()).nextStartedActivity.getBooleanExtra(PrayerReminders.OPEN_TODAY, false))
    }

    @Test fun invalidPrayerOrTrackingDateCannotModifyJournalButAnEarlierPhoneDateCan() {
        val root = journal()
        save(root)
        try { PrayerWidgetStore.toggle(context, "invalid", today) { clock() }; fail("Accepted invalid prayer") }
        catch (_: IllegalArgumentException) { }
        root.put("startDate", "2026-11-14")
        save(root)
        // The phone's date was moved back after tracking began: records stay usable.
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "subuh", today) { clock() })
        assertEquals("2026-11-14", PrayerWidgetStore.read(context)!!.getString("startDate"))
        root.put("startDate", "not a date")
        save(root)
        try { PrayerWidgetStore.toggle(context, "subuh", today) { clock() }; fail("Accepted an invalid tracking date") }
        catch (_: IllegalArgumentException) { }
        assertEquals(root.toString(), PrayerWidgetStore.read(context)!!.toString())
    }

    private fun bind(id: Int, kind: WidgetKind = WidgetKind.TILES) {
        val manager = AppWidgetManager.getInstance(context)
        val provider = kind.component(context)
        shadowOf(manager).addInstalledProvider(AppWidgetProviderInfo().apply { this.provider = provider })
        shadowOf(manager).setAllowedToBindAppWidgets(true)
        assertTrue(manager.bindAppWidgetIdIfAllowed(id, provider))
    }

    @Test fun allInstancesRefreshFromSameJournalAndScheduleRollover() {
        bind(41); bind(42)
        // Use the actual test clock's local date, as the provider does in Android.
        val date = ReminderPolicy.day(Calendar.getInstance())
        val root = journal().put("startDate", date)
        root.getJSONObject("records").remove("2026-11-12")
        save(PrayerWidgetPolicy.perform(root, date, "subuh"))
        PrayerHomeWidget.refreshAll(context)
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        for (id in listOf(41, 42)) {
            assertTrue(says(manager.getViewFor(id), R.id.widget_subuh).contains("performed. Tap to leave"))
        }
        assertTrue(shadowOf(context.getSystemService(android.app.AlarmManager::class.java)).scheduledAlarms.isNotEmpty())
        // A restore/app correction clears both views on the next sync.
        save(root)
        PrayerHomeWidget.refreshAll(context)
        for (id in listOf(41, 42)) assertTrue(says(manager.getViewFor(id), R.id.widget_subuh).contains("unrecorded"))
    }

    @Test fun widgetColoursFollowTheAppTheme() {
        val root = PrayerWidgetPolicy.perform(journal(), today, "subuh")
        /** The panel, a performed prayer, and an unrecorded one. */
        fun colours(): List<Int> {
            val view = PrayerHomeWidget.views(context, 79, root, clock()).apply(context, FrameLayout(context))
            val picture = capture(view, "colour-${root.optString("style")}-${root.optString("color")}-${root.getString("theme")}", 372, 108)
            return listOf(picture.getPixel(186, 3), picture.getPixel(40, 14), picture.getPixel(186, 14))
        }
        fun hex(vararg names: String) = names.map { android.graphics.Color.parseColor(it) }
        val mint = hex("#98EBC4", "#07301F", "#C4F6DF")
        assertEquals(mint, colours())
        for (style in listOf("mintGrid", "grid", "ring")) {
            root.put("style", style)
            assertEquals(mint, colours())
        }
        root.put("style", "original")
        assertEquals(hex("#EAF9F1", "#166B51", "#FFFFFF"), colours())
        root.put("style", "mintGrid").put("theme", "dark")
        assertEquals(hex("#07301F", "#98EBC4", "#124631"), colours())
        for (style in listOf("original", "ring")) {
            root.put("style", style).put("color", "blue")
            assertEquals(hex("#0E1730", "#FFD84A", "#1D2A50"), colours())
        }
        // Every other combination draws in both modes, on its own background.
        val panels = mutableSetOf<Int>()
        for (color in listOf("snow", "sky", "blue", "teal", "lime", "navy", "plum", "sand")) for (theme in listOf("light", "dark")) {
            root.put("color", color).put("theme", theme)
            panels += colours()[0]
        }
        assertEquals(16, panels.size)
        root.put("color", "a later version's colour").put("theme", "light").put("style", "mintGrid")
        assertEquals(mint, colours())
    }

    private val hours = listOf(6 to 2, 13 to 17, 16 to 40, 19 to 15, 20 to 29)
    private fun times(date: String = today, day: Int = 13) = PrayerWidgetPolicy.prayers.mapIndexed { i, p ->
        val (hour, minute) = hours[i]
        PrayerSlot(p, at(hour, minute, day).timeInMillis, date, "%02d:%02d".format(java.util.Locale.US, hour, minute),
            if (i == 0) at(7, 20, day).timeInMillis else null)
    }
    private fun at(hour: Int, minute: Int, day: Int = 13) = clock(hour = hour, day = day).apply { set(Calendar.MINUTE, minute) }
    private fun says(view: View, id: Int) = view.findViewById<View>(id).contentDescription.toString()
    private fun saveTimes(slots: List<PrayerSlot>) = SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use {
        it.execSQL("UPDATE prayer_calendar SET document = ? WHERE id = 1", arrayOf(SavedPrayerCalendar("widget-test-place", "Asia/Kuala_Lumpur", 0, slots).json().toString()))
    }
    private val sizes = mapOf(WidgetKind.TILES to (372 to 108), WidgetKind.BAR to (372 to 76), WidgetKind.RING to (180 to 180),
        WidgetKind.NOW to (372 to 200), WidgetKind.ROWS to (372 to 310))

    @Test fun everyDesignDrawsInEveryStateAndSize() {
        var root = PrayerWidgetPolicy.perform(journal(), today, "subuh")
        root = PrayerWidgetPolicy.perform(root, today, "zohor")
        val evening = PrayerWidgetPolicy.perform(PrayerWidgetPolicy.toggleMissed(root, today, "subuh"), today, "asar").put("theme", "dark")
        val pause = journal().put("version", 2).put("trackingPauses", JSONArray().put(JSONObject()
            .put("id", "pause").put("from", today).put("through", JSONObject.NULL)))
        for ((kind, size) in sizes) {
            val name = kind.name.lowercase()
            fun draw(label: String, root: JSONObject?, now: Calendar, times: List<PrayerSlot>? = times(), width: Int = size.first, height: Int = size.second) {
                val view = PrayerHomeWidget.views(context, 5, root, now, times, kind, height).apply(context, FrameLayout(context))
                capture(view, "$name-$label", width, height)
                inside(view, view)
                // Every visible mark has ink: the centre of a done button is not its plain colour.
                if (label == "light" && kind == WidgetKind.ROWS) {
                    val button = (view.findViewById<View>(R.id.widget_subuh) as android.view.ViewGroup).getChildAt(1) as android.widget.ImageView
                    val mark = (button.drawable as android.graphics.drawable.BitmapDrawable).bitmap
                    assertTrue((0 until mark.width).any { x -> (0 until mark.height).any { y -> mark.getPixel(x, y) != 0 } })
                }
            }
            draw("light", root, at(17, 0))
            draw("dark", evening, at(19, 30))
            draw("before-subuh", journal(), at(3, 0))
            draw("no-times", root, at(17, 0), null)
            draw("no-journal", null, at(17, 0), null)
            draw("exempt", pause, at(17, 0))
            val narrow = if (kind == WidgetKind.RING) 110 else 280
            draw("small", root, at(17, 0), width = narrow, height = size.second * 3 / 4)
            draw("tall", root, at(17, 0), height = size.second * 3 / 2)
            RuntimeEnvironment.setFontScale(1.6f)
            draw("large-text", evening, at(19, 30), width = if (kind == WidgetKind.RING) 150 else 320)
            RuntimeEnvironment.setFontScale(1f)
        }
    }

    /** Nothing drawn may reach outside its own box. */
    private fun inside(view: View, root: View) {
        if (view.visibility != View.VISIBLE) return
        if (view is android.view.ViewGroup) for (i in 0 until view.childCount) {
            val child = view.getChildAt(i)
            if (child.visibility != View.VISIBLE) continue
            val name = try { context.resources.getResourceEntryName(child.id) } catch (_: Exception) { "box" }
            assertTrue("$name is cut off", child.left >= 0 && child.top >= 0 && child.right <= view.width && child.bottom <= view.height)
            assertTrue("$name is empty", child.width > 0 && child.height > 0)
            inside(child, root)
        }
    }

    @Test fun prayerTargetsAreLargeEnoughToTap() {
        for (kind in listOf(WidgetKind.TILES, WidgetKind.BAR, WidgetKind.NOW, WidgetKind.ROWS)) {
            val (width, height) = sizes.getValue(kind)
            val view = PrayerHomeWidget.views(context, 5, journal(), at(17, 0), times(), kind).apply(context, FrameLayout(context))
            capture(view, "targets", width, height)
            for (id in listOf(R.id.widget_subuh, R.id.widget_isyak)) view.findViewById<View>(id).let {
                assertTrue("$kind ${it.width}x${it.height}", it.width >= 48 && it.height >= 40)
            }
        }
    }

    @Test fun descriptionsSayThePrayerItsTimeAndWhatATapDoes() {
        val root = PrayerWidgetPolicy.toggleMissed(PrayerWidgetPolicy.perform(journal(), today, "zohor"), today, "subuh")
        fun view(kind: WidgetKind) = PrayerHomeWidget.views(context, 5, root, at(17, 0), times(), kind).apply(context, FrameLayout(context))
        val rows = view(WidgetKind.ROWS)
        assertEquals("Subuh, 6:02 AM, missed. Tap to mark performed.", says(rows, R.id.widget_subuh))
        assertEquals("Subuh, missed. Tap to leave unrecorded.", says(rows, R.id.widget_subuh_miss))
        assertEquals("Zohor, 1:17 PM, performed. Tap to leave unrecorded.", says(rows, R.id.widget_zohor))
        assertEquals("Maghrib, 7:15 PM, not started yet.", says(rows, R.id.widget_maghrib))
        assertEquals("Asar, 4:40 PM, unrecorded. Tap to mark performed.", says(view(WidgetKind.RING), R.id.widget_root))
        root.put("language", "ms")
        assertEquals("Asar, 4:40 PM, belum direkod. Tekan untuk tanda ditunaikan.", says(view(WidgetKind.NOW), R.id.widget_now))
    }

    @Test fun barAndNowFollowTheCurrentPrayer() {
        for ((hour, current) in listOf(3 to 0, 6 to 0, 7 to 0, 12 to 0, 14 to 1, 17 to 2, 19 to 2, 20 to 3, 23 to 4)) {
            val now = at(hour, if (hour == 6) 2 else 0)
            val bar = PrayerHomeWidget.views(context, 5, journal(), now, times(), WidgetKind.BAR).apply(context, FrameLayout(context))
            val wide = listOf(R.id.widget_subuh_wide, R.id.widget_zohor_wide, R.id.widget_asar_wide, R.id.widget_maghrib_wide, R.id.widget_isyak_wide)
            assertEquals("$hour", listOf(current), wide.indices.filter { bar.findViewById<View>(wide[it]).visibility == View.VISIBLE })
            val card = PrayerHomeWidget.views(context, 5, journal(), now, times(), WidgetKind.NOW).apply(context, FrameLayout(context))
            assertTrue(says(card, R.id.widget_now).startsWith(PrayerWidgetPolicy.labels[current]))
        }
        // Without saved times, the first unrecorded prayer is the one to mark.
        val root = PrayerWidgetPolicy.perform(journal(), today, "subuh")
        val card = PrayerHomeWidget.views(context, 5, root, at(3, 0), null, WidgetKind.NOW).apply(context, FrameLayout(context))
        assertEquals("Zohor, unrecorded. Tap to mark performed.", says(card, R.id.widget_now))
    }

    @Test fun widgetsRefreshAtTheNextPrayerAndAtMidnight() {
        assertEquals(at(16, 40).timeInMillis, PrayerWidgetPolicy.nextChange(at(14, 0), times()))
        assertEquals(at(19, 15).timeInMillis, PrayerWidgetPolicy.nextChange(at(16, 40), times()))
        val midnight = PrayerWidgetPolicy.nextMidnight(at(21, 0)).timeInMillis
        assertEquals(midnight, PrayerWidgetPolicy.nextChange(at(21, 0), times()))
        assertEquals(midnight, PrayerWidgetPolicy.nextChange(at(14, 0), null))
        assertEquals(at(6, 2).timeInMillis, PrayerWidgetPolicy.nextChange(at(0, 0), times()))
    }

    @Test fun missedNeedsAnEndedPrayerAndCanBeUndone() {
        save(journal())
        saveTimes(times())
        fun miss(prayer: String, now: Calendar) = PrayerWidgetStore.toggleMissed(context, prayer, today) { now }
        fun status(prayer: String) = PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, today, prayer)
        assertEquals(WidgetWriteResult.NOT_ENDED, miss("subuh", at(7, 19)))
        assertEquals(WidgetWriteResult.MISSED, miss("subuh", at(7, 20)))
        assertEquals(WidgetWriteResult.NOT_ENDED, miss("zohor", at(16, 39)))
        assertEquals(WidgetWriteResult.NOT_STARTED, miss("maghrib", at(16, 39)))
        assertEquals(WidgetWriteResult.MISSED, miss("zohor", at(16, 40)))
        assertEquals(WidgetWriteResult.NOT_ENDED, miss("isyak", at(23, 59)))
        assertEquals(WidgetWriteResult.STALE_DAY, miss("asar", at(1, 0, day = 14)))
        assertEquals(listOf("missed", "missed", "unrecorded"), listOf("subuh", "zohor", "asar").map(::status))
        assertEquals(WidgetWriteResult.CLEARED, miss("subuh", at(17, 0)))
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "zohor", today) { at(17, 0) })
        assertEquals(WidgetWriteResult.MISSED, miss("zohor", at(17, 0)))
        assertEquals(listOf("unrecorded", "missed"), listOf("subuh", "zohor").map(::status))
        assertEquals(0, PrayerWidgetStore.read(context)!!.getJSONArray("replacements").length())
    }

    @Test fun missedCannotBeClearedOnceItsQadaIsMadeUpOrDuringAPause() {
        val root = journal().put("version", 3)
        root.getJSONObject("records").put(today, JSONObject().put("subuh", "missed"))
        root.getJSONArray("replacements").put(JSONObject().put("id", "linked").put("prayer", "subuh").put("quantity", 1).put("completedAt", "2026-11-13T12:00:00").put("missedDate", today))
        save(root)
        assertEquals(WidgetWriteResult.BALANCE_CONFLICT, PrayerWidgetStore.toggleMissed(context, "subuh", today) { clock() })
        assertEquals(root.toString(), PrayerWidgetStore.read(context).toString())
        val paused = journal().put("version", 2).put("trackingPauses", JSONArray().put(JSONObject().put("id", "pause").put("from", today).put("through", JSONObject.NULL)))
        save(paused)
        assertEquals(WidgetWriteResult.EXEMPT, PrayerWidgetStore.toggleMissed(context, "subuh", today) { clock() })
        assertEquals(paused.toString(), PrayerWidgetStore.read(context).toString())
    }

    @Test fun everyDesignSavesAndRefreshesTheOthers() {
        WidgetKind.entries.forEachIndexed { i, kind -> bind(60 + i, kind) }
        val date = ReminderPolicy.day(Calendar.getInstance())
        val root = journal().put("startDate", date)
        root.getJSONObject("records").remove("2026-11-12")
        save(root)
        PrayerHomeWidget.refreshAll(context)
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        fun press(id: Int, button: Int) {
            assertTrue(manager.getViewFor(id).findViewById<View>(button).performClick())
            shadowOf(android.os.Looper.getMainLooper()).idle()
            val finished = CountDownLatch(1)
            PrayerHomeWidget.execute { finished.countDown() }
            assertTrue(finished.await(5, TimeUnit.SECONDS))
            shadowOf(android.os.Looper.getMainLooper()).idle()
        }
        // Every saved time in this test is midnight, so Isyak is the current prayer.
        press(61, R.id.widget_subuh)
        press(62, R.id.widget_root)
        press(63, R.id.widget_zohor)
        press(64, R.id.widget_asar_miss)
        val stored = PrayerWidgetStore.read(context)!!
        assertEquals(listOf("performed", "performed", "missed", "unrecorded", "performed"), PrayerWidgetPolicy.prayers.map { PrayerWidgetPolicy.status(stored, date, it) })
        for (id in listOf(60, 64)) {
            assertTrue(says(manager.getViewFor(id), R.id.widget_subuh).contains("performed. Tap to leave"))
            assertTrue(says(manager.getViewFor(id), R.id.widget_asar).contains("missed"))
        }
        press(63, R.id.widget_now)
        assertEquals("unrecorded", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, date, "isyak"))
    }

    @Test fun theReminderButtonRefreshesEveryDesign() {
        WidgetKind.entries.forEachIndexed { i, kind -> bind(70 + i, kind) }
        val date = ReminderPolicy.day(Calendar.getInstance())
        val root = journal().put("startDate", date)
        root.getJSONObject("records").remove("2026-11-12")
        save(root)
        PrayerHomeWidget.refreshAll(context)
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        // Every saved time in this test is midnight, so Isyak is the current prayer.
        val shown = listOf(R.id.widget_isyak, R.id.widget_isyak_wide, R.id.widget_root, R.id.widget_now, R.id.widget_isyak)
        fun all() = shown.mapIndexed { i, id -> says(manager.getViewFor(70 + i), id) }
        for (text in all()) assertTrue(text, text.contains("Isyak") && text.contains("unrecorded"))
        val press = android.content.Intent(PrayerChecks.DONE).putExtra("prayer", "isyak").putExtra("date", date)
        PrayerChecks.markDone(context, press)
        for (text in all()) assertTrue(text, text.contains("Isyak") && text.contains("performed"))
        // A second press leaves the mark in place on all of them.
        PrayerChecks.markDone(context, press)
        for (text in all()) assertTrue(text, text.contains("performed"))
    }

    @Test fun pendingIntentsKeepPrayerDateAndWidgetIdentitySeparate() {
        val view = PrayerHomeWidget.views(context, 7, journal(), clock()).apply(context, FrameLayout(context))
        assertTrue(view.findViewById<View>(R.id.widget_subuh).performClick())
        assertTrue(view.findViewById<View>(R.id.widget_isyak).performClick())
        val broadcasts = shadowOf(RuntimeEnvironment.getApplication()).broadcastIntents.filter { it.action == PrayerHomeWidget.MARK }
        assertEquals(2, broadcasts.size)
        assertEquals("subuh", broadcasts[0].getStringExtra("prayer"))
        assertEquals("isyak", broadcasts[1].getStringExtra("prayer"))
        assertEquals(today, broadcasts[0].getStringExtra("date"))
        assertEquals(7, broadcasts[0].getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, -1))
        assertNotEquals(broadcasts[0].data, broadcasts[1].data)
    }

    @Test fun launcherClickSavesPrayerRefreshesBothWidgetsAndKeepsCheckInUntilDayResolved() {
        bind(91); bind(92)
        val now = Calendar.getInstance()
        val date = ReminderPolicy.day(now)
        val root = journal().put("startDate", date)
        root.getJSONObject("records").remove("2026-11-12")
        save(root)
        PrayerReminders.sync(context, true)
        val notifications = context.getSystemService(android.app.NotificationManager::class.java)
        notifications.notify(2300, android.app.Notification.Builder(context, "daily_check_in")
            .setSmallIcon(R.drawable.notification_icon).setContentTitle("Check in").build())
        assertEquals(1, notifications.activeNotifications.size)
        PrayerHomeWidget.refreshAll(context)
        val manager = shadowOf(AppWidgetManager.getInstance(context))
        assertTrue(manager.getViewFor(91).findViewById<View>(R.id.widget_subuh).performClick())
        shadowOf(android.os.Looper.getMainLooper()).idle()
        val finished = CountDownLatch(1)
        PrayerHomeWidget.execute { finished.countDown() }
        assertTrue("Widget action did not finish", finished.await(5, TimeUnit.SECONDS))
        shadowOf(android.os.Looper.getMainLooper()).idle()
        assertEquals("performed", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, date, "subuh"))
        for (id in listOf(91, 92)) assertTrue(says(manager.getViewFor(id), R.id.widget_subuh).contains("performed. Tap to leave"))
        assertEquals(1, notifications.activeNotifications.size)
        for (button in listOf(R.id.widget_zohor,R.id.widget_asar,R.id.widget_maghrib,R.id.widget_isyak)) {
            assertTrue(manager.getViewFor(91).findViewById<View>(button).performClick())
            shadowOf(android.os.Looper.getMainLooper()).idle()
            val completed=CountDownLatch(1)
            PrayerHomeWidget.execute { completed.countDown() }
            assertTrue(completed.await(5, TimeUnit.SECONDS))
            shadowOf(android.os.Looper.getMainLooper()).idle()
        }
        assertTrue(notifications.activeNotifications.isEmpty())
        assertTrue(shadowOf(RuntimeEnvironment.getApplication()).broadcastIntents.any { it.action == PrayerHomeWidget.JOURNAL_CHANGED })
        assertTrue(manager.getViewFor(92).findViewById<View>(R.id.widget_subuh).performClick())
        shadowOf(android.os.Looper.getMainLooper()).idle()
        val cleared = CountDownLatch(1)
        PrayerHomeWidget.execute { cleared.countDown() }
        assertTrue(cleared.await(5, TimeUnit.SECONDS))
        shadowOf(android.os.Looper.getMainLooper()).idle()
        assertEquals("unrecorded", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, date, "subuh"))
        for (id in listOf(91, 92)) assertTrue(says(manager.getViewFor(id), R.id.widget_subuh).contains("unrecorded"))
    }

    @Test fun midnightUsesLocalCalendarAcrossDstAndTimezoneChanges() {
        for (zone in listOf("Asia/Kuala_Lumpur", "America/New_York", "Pacific/Auckland")) {
            val now = clock(zone, month = 3, day = 8, hour = 0)
            val next = PrayerWidgetPolicy.nextMidnight(now)
            assertEquals("2026-03-09", ReminderPolicy.day(next))
            assertEquals(0, next.get(Calendar.HOUR_OF_DAY))
            assertEquals(0, next.get(Calendar.MINUTE))
            assertEquals(zone, next.timeZone.id)
        }
    }

    @Test fun widgetRejectsEarlyTapAndAllowsItAtTheExactPrayerInstant() {
        save(journal())
        val slots = PrayerWidgetPolicy.prayers.mapIndexed { i, p ->
            val hour = listOf(5, 13, 16, 19, 20)[i]
            PrayerSlot(p, clock(hour = hour).timeInMillis, today, "%02d:00".format(java.util.Locale.US, hour))
        }
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("UPDATE prayer_calendar SET document = ? WHERE id = 1", arrayOf(SavedPrayerCalendar("widget-test-place", "Asia/Kuala_Lumpur", 0, slots).json().toString()))
        }
        val previous = PrayerWidgetStore.read(context)!!.toString()
        assertEquals(WidgetWriteResult.NOT_STARTED, PrayerWidgetStore.toggle(context, "asar", today) { clock(hour = 15).apply { set(Calendar.MINUTE, 59); set(Calendar.SECOND, 59); set(Calendar.MILLISECOND, 999) } })
        assertEquals(previous, PrayerWidgetStore.read(context)!!.toString())
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "asar", today) { clock(hour = 16) })
        assertEquals("performed", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, today, "asar"))
    }

    @Test fun missingWrongPlaceWrongDateAndMalformedTimesDoNotBlockTheWidget() {
        for (kind in listOf("missing", "place", "date", "malformed")) {
            save(journal())
            SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                val original = PrayerTimeStore.calendar(db)!!
                when (kind) {
                    "missing" -> db.execSQL("DELETE FROM prayer_calendar")
                    "place" -> db.execSQL("UPDATE prayer_calendar SET document = ? WHERE id = 1", arrayOf(original.copy(key = "other-place").json().toString()))
                    "date" -> db.execSQL("UPDATE prayer_calendar SET document = ? WHERE id = 1", arrayOf(original.copy(entries = original.entries.filter { it.date != today }).json().toString()))
                    "malformed" -> db.execSQL("UPDATE prayer_calendar SET document = '{bad' WHERE id = 1")
                }
            }
            assertEquals(kind, WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "subuh", today) { clock(hour = 23) })
            assertEquals(kind, "performed", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, today, "subuh"))
        }
    }

    @Test fun clearingPerformedNeedsNoTimetableAndCannotBypassAKnownStartTime() {
        for (kind in listOf("early", "missing", "place")) {
            save(PrayerWidgetPolicy.perform(journal(), today, "subuh"))
            SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use { db ->
                val calendar = PrayerTimeStore.calendar(db)!!
                when (kind) {
                    "missing" -> db.execSQL("DELETE FROM prayer_calendar")
                    "place" -> db.execSQL("UPDATE prayer_calendar SET document = ? WHERE id = 1", arrayOf(calendar.copy(key = "other-place").json().toString()))
                    "early" -> {
                        val entries = calendar.entries.map { if (it.date == today && it.prayer == "subuh") it.copy(at = clock(hour = 5).timeInMillis, time = "05:00") else it }
                        db.execSQL("UPDATE prayer_calendar SET document = ? WHERE id = 1", arrayOf(calendar.copy(entries = entries).json().toString()))
                    }
                }
            }
            assertEquals(WidgetWriteResult.CLEARED, PrayerWidgetStore.toggle(context, "subuh", today) { clock(hour = 0) })
            assertEquals("unrecorded", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, today, "subuh"))
            assertEquals(if (kind == "early") WidgetWriteResult.NOT_STARTED else WidgetWriteResult.SAVED,
                PrayerWidgetStore.toggle(context, "subuh", today) { clock(hour = 0) })
            assertEquals(if (kind == "early") "unrecorded" else "performed", PrayerWidgetPolicy.status(PrayerWidgetStore.read(context)!!, today, "subuh"))
        }
    }

    @Test fun failedClearLeavesPerformedRecordSaved() {
        save(PrayerWidgetPolicy.perform(journal(), today, "subuh"))
        val original = PrayerWidgetStore.read(context)!!.toString()
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use {
            it.execSQL("CREATE TRIGGER reject_clear BEFORE UPDATE ON journal BEGIN SELECT RAISE(ABORT, 'write failure'); END")
        }
        try { PrayerWidgetStore.toggle(context, "subuh", today) { clock() }; fail("Accepted failed clear") }
        catch (_: android.database.sqlite.SQLiteException) { }
        assertEquals(original, PrayerWidgetStore.read(context)!!.toString())
    }

    @Test fun backgroundPaddingAndGapsOpenTodayWhilePrayerBoxesOnlyToggle() {
        val activity = org.robolectric.Robolectric.buildActivity(android.app.Activity::class.java).setup().get()
        val host = FrameLayout(activity)
        activity.setContentView(host)
        val view = PrayerHomeWidget.views(activity, 7, journal(), clock()).apply(activity, host)
        host.addView(view, FrameLayout.LayoutParams(372, 108))
        shadowOf(android.os.Looper.getMainLooper()).idle()
        capture(view, "widget-background", 372, 108)
        val app = shadowOf(RuntimeEnvironment.getApplication())
        val first = view.findViewById<View>(R.id.widget_subuh)
        val second = view.findViewById<View>(R.id.widget_zohor)
        for (x in listOf(2f, (first.right + second.left) / 2f)) {
            tap(view, x, 52f)
            val intent = app.nextStartedActivity
            assertEquals(MainActivity::class.java.name, intent.component!!.className)
            assertTrue(intent.getBooleanExtra(PrayerReminders.OPEN_TODAY, false))
        }
        assertFalse(app.broadcastIntents.any { it.action == PrayerHomeWidget.MARK })
        tap(view, (first.left + first.right) / 2f, 52f)
        assertNull(app.nextStartedActivity)
        assertEquals(1, app.broadcastIntents.count { it.action == PrayerHomeWidget.MARK })
        activity.finish()
    }

    @Test fun exemptWidgetOpensAppAndStalePrayerTapsCannotWriteDuringPause() {
        val root = journal().put("version", 2).put("trackingPauses", JSONArray().put(JSONObject()
            .put("id", "pause").put("from", today).put("through", JSONObject.NULL)))
        save(root)
        val before = PrayerWidgetStore.read(context)!!.toString()
        assertEquals(WidgetWriteResult.EXEMPT, PrayerWidgetStore.toggle(context, "zohor", today) { clock() })
        assertEquals(before, PrayerWidgetStore.read(context)!!.toString())
        for (theme in listOf("light", "dark")) {
            root.put("theme", theme)
            val view = PrayerHomeWidget.views(context, 7, root, clock()).apply(context, FrameLayout(context))
                        assertEquals("Zohor, exempt. Tap to open the app.", says(view, R.id.widget_zohor))
            assertTrue(view.findViewById<View>(R.id.widget_zohor).performClick())
            assertEquals(MainActivity::class.java.name, shadowOf(RuntimeEnvironment.getApplication()).nextStartedActivity.component!!.className)
        }
        root.getJSONArray("trackingPauses").getJSONObject(0).put("through", today).put("throughPrayer", 1)
        save(root)
        assertEquals("exempt", PrayerWidgetPolicy.status(root, today, "zohor"))
        assertEquals("unrecorded", PrayerWidgetPolicy.status(root, today, "asar"))
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "asar", today) { clock() })
        assertTrue(PrayerWidgetStore.read(context)!!.has("trackingPauses"))
    }

    @Test fun malformedExemptionMetadataCannotBeOverwrittenByAWidgetTap() {
        val root = journal().put("version", 2).put("trackingPauses", JSONObject().put("from", today))
        save(root)
        val before = PrayerWidgetStore.read(context)!!.toString()
        try { PrayerWidgetStore.toggle(context, "zohor", today) { clock() }; fail("Accepted malformed exemption data") }
        catch (_: IllegalArgumentException) { }
        assertEquals(before, PrayerWidgetStore.read(context)!!.toString())
    }

    private fun tap(view: View, x: Float, y: Float) {
        val now = android.os.SystemClock.uptimeMillis()
        for (action in listOf(MotionEvent.ACTION_DOWN, MotionEvent.ACTION_UP)) {
            val event = MotionEvent.obtain(now, now, action, x, y, 0)
            view.dispatchTouchEvent(event)
            event.recycle()
        }
        shadowOf(android.os.Looper.getMainLooper()).idle()
    }

    private fun capture(view: View, name: String, width: Int, height: Int): Bitmap {
        view.measure(View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY), View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY))
        view.layout(0, 0, width, height)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        view.draw(Canvas(bitmap))
        if (System.getenv("QADA_CAPTURE_WIDGET") != "1") return bitmap
        val dir = File(requireNotNull(System.getProperty("qada.widget.capture.dir")))
        dir.mkdirs()
        File(dir, "$name.png").outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        return bitmap
    }

    /** Writes the pictures for Android's widget picker and the app's own. */
    @Test @Config(qualifiers = "xhdpi") fun pickerPictures() {
        val root = PrayerWidgetPolicy.perform(PrayerWidgetPolicy.perform(journal(), today, "subuh"), today, "zohor")
        for ((kind, size) in sizes) {
            val view = PrayerHomeWidget.views(context, 5, root, at(17, 0), times(), kind).apply(context, FrameLayout(context))
            capture(view, "widget_preview_${kind.name.lowercase()}", size.first * 2, size.second * 2)
        }
    }

    @Test fun linkedVersionThreeMissCannotBeOverwrittenEvenWithAnotherOutstandingBalance() {
        val root = journal().put("version", 3)
        root.getJSONObject("records").put("2026-11-13", JSONObject().put("subuh", "missed"))
        root.getJSONObject("starting").put("subuh", 2)
        root.getJSONArray("replacements").put(JSONObject().put("id", "linked").put("prayer", "subuh").put("quantity", 1).put("completedAt", "2026-11-13T12:00:00").put("missedDate", "2026-11-13"))
        save(root)
        assertEquals(WidgetWriteResult.BALANCE_CONFLICT, PrayerWidgetStore.toggle(context, "subuh", "2026-11-13") { clock() })
        assertEquals(root.toString(), PrayerWidgetStore.read(context).toString())
    }
}
