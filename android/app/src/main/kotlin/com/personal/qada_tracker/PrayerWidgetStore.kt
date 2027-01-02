package com.personal.qada_tracker

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject
import java.util.Calendar

internal enum class WidgetWriteResult { SAVED, CLEARED, STALE_DAY, BALANCE_CONFLICT, UNAVAILABLE, NOT_STARTED, EXEMPT }

internal object PrayerWidgetStore {
    private fun read(db: SQLiteDatabase): JSONObject? = JournalFile.document(db, "journal")?.let { JSONObject(it) }

    fun read(context: Context): JSONObject? = JournalFile.openExisting(context)?.use { read(it) }

    fun toggle(context: Context, prayer: String, expectedDay: String,
                clock: () -> Calendar = { Calendar.getInstance() }): WidgetWriteResult = write(context, prayer, expectedDay, clock, markOnly = false)

    /** Marks an unrecorded prayer performed. Any existing record is left alone. */
    fun mark(context: Context, prayer: String, expectedDay: String,
                clock: () -> Calendar = { Calendar.getInstance() }): WidgetWriteResult = write(context, prayer, expectedDay, clock, markOnly = true)

    private fun write(context: Context, prayer: String, expectedDay: String,
                clock: () -> Calendar, markOnly: Boolean): WidgetWriteResult {
        require(prayer in PrayerWidgetPolicy.prayers)
        val db = JournalFile.openExisting(context, writable = true) ?: return WidgetWriteResult.UNAVAILABLE
        db.use {
            db.beginTransaction()
            try {
                // Resolve the local day after obtaining the write lock. A stale
                // launcher view must refresh before recording a different day.
                val now = clock()
                val date = ReminderPolicy.day(now)
                if (date != expectedDay) return WidgetWriteResult.STALE_DAY
                val root = read(db) ?: return WidgetWriteResult.UNAVAILABLE
                PrayerWidgetPolicy.validate(root, date)
                if (PrayerWidgetPolicy.status(root, date, prayer) == "exempt") return WidgetWriteResult.EXEMPT
                if (markOnly && PrayerWidgetPolicy.status(root, date, prayer) != "unrecorded") return WidgetWriteResult.SAVED
                val clearing = PrayerWidgetPolicy.status(root, date, prayer) == "performed"
                if (!clearing) {
                    // Check the saved source and dated timetable under the same
                    // write lock as the journal. No network or Flutter is needed.
                    // It only rejects a tap it proves is early: without a
                    // matching timetable the tap is accepted, as in the app.
                    val calendar = try { PrayerTimeStore.calendar(db) } catch (_: Exception) { null }
                    val key = root.optJSONObject("prayerTimes")?.optJSONObject("place")?.optString("key")
                    val times = calendar?.entries?.filter { it.date == date }
                    val time = if (key == calendar?.key && times?.size == 5) times.firstOrNull { it.prayer == prayer } else null
                    if (time != null && now.timeInMillis < time.at) return WidgetWriteResult.NOT_STARTED
                }
                val next = try { PrayerWidgetPolicy.toggle(root, date, prayer) }
                    catch (_: WidgetBalanceConflict) { return WidgetWriteResult.BALANCE_CONFLICT }
                db.execSQL("UPDATE journal SET document = ? WHERE id = 1", arrayOf(next.toString()))
                db.setTransactionSuccessful()
                return if (clearing) WidgetWriteResult.CLEARED else WidgetWriteResult.SAVED
            } finally { db.endTransaction() }
        }
    }
}
