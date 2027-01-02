package com.personal.qada_tracker

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject
import java.util.Calendar

internal enum class WidgetWriteResult { SAVED, MISSED, CLEARED, STALE_DAY, BALANCE_CONFLICT, UNAVAILABLE, NOT_STARTED, NOT_ENDED, EXEMPT }

internal object PrayerWidgetStore {
    private fun read(db: SQLiteDatabase): JSONObject? = JournalFile.document(db, "journal")?.let { JSONObject(it) }

    fun read(context: Context): JSONObject? = JournalFile.openExisting(context)?.use { read(it) }

    /** The five saved times for [date], or null when they are missing or for another place. */
    private fun times(db: SQLiteDatabase, root: JSONObject, date: String): List<PrayerSlot>? {
        val calendar = try { PrayerTimeStore.calendar(db) } catch (_: Exception) { null } ?: return null
        if (root.optJSONObject("prayerTimes")?.optJSONObject("place")?.optString("key") != calendar.key) return null
        val day = calendar.entries.filter { it.date == date }
        return PrayerWidgetPolicy.prayers.map { prayer -> day.firstOrNull { it.prayer == prayer } ?: return null }
    }

    fun times(context: Context, root: JSONObject, date: String): List<PrayerSlot>? =
        JournalFile.openExisting(context)?.use { times(it, root, date) }

    fun toggle(context: Context, prayer: String, expectedDay: String,
                clock: () -> Calendar = { Calendar.getInstance() }): WidgetWriteResult =
        toggle(context, prayer, expectedDay, clock, markOnly = false)

    /** Marks an unrecorded prayer performed. Any existing record is left alone. */
    fun mark(context: Context, prayer: String, expectedDay: String,
                clock: () -> Calendar = { Calendar.getInstance() }): WidgetWriteResult =
        toggle(context, prayer, expectedDay, clock, markOnly = true)

    private fun toggle(context: Context, prayer: String, expectedDay: String, clock: () -> Calendar, markOnly: Boolean): WidgetWriteResult =
        write(context, prayer, expectedDay, clock, markOnly = markOnly) { root, date, times, now ->
            if (PrayerWidgetPolicy.status(root, date, prayer) == "performed") WidgetWriteResult.CLEARED
            // It only rejects a tap it proves is early: without a
            // matching timetable the tap is accepted, as in the app.
            else if (times != null && now < times[PrayerWidgetPolicy.prayers.indexOf(prayer)].at) WidgetWriteResult.NOT_STARTED
            else WidgetWriteResult.SAVED
        }

    fun toggleMissed(context: Context, prayer: String, expectedDay: String,
                clock: () -> Calendar = { Calendar.getInstance() }): WidgetWriteResult =
        write(context, prayer, expectedDay, clock, missed = true) { root, date, times, now ->
            if (PrayerWidgetPolicy.status(root, date, prayer) == "missed") WidgetWriteResult.CLEARED
            else if (times != null && now < times[PrayerWidgetPolicy.prayers.indexOf(prayer)].at) WidgetWriteResult.NOT_STARTED
            else if (!PrayerWidgetPolicy.windowEnded(times, prayer, now)) WidgetWriteResult.NOT_ENDED
            else WidgetWriteResult.MISSED
        }

    private fun write(context: Context, prayer: String, expectedDay: String, clock: () -> Calendar, missed: Boolean = false, markOnly: Boolean = false,
                check: (JSONObject, String, List<PrayerSlot>?, Long) -> WidgetWriteResult): WidgetWriteResult {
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
                // Check the saved source and dated timetable under the same
                // write lock as the journal. No network or Flutter is needed.
                val result = check(root, date, times(db, root, date), now.timeInMillis)
                if (result == WidgetWriteResult.NOT_STARTED || result == WidgetWriteResult.NOT_ENDED) return result
                val next = try { if (missed) PrayerWidgetPolicy.toggleMissed(root, date, prayer) else PrayerWidgetPolicy.toggle(root, date, prayer) }
                    catch (_: WidgetBalanceConflict) { return WidgetWriteResult.BALANCE_CONFLICT }
                db.execSQL("UPDATE journal SET document = ? WHERE id = 1", arrayOf(next.toString()))
                db.setTransactionSuccessful()
                return result
            } finally { db.endTransaction() }
        }
    }
}
