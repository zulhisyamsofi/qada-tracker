package com.personal.qada_tracker

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.database.sqlite.SQLiteDatabase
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
import org.robolectric.annotation.SQLiteMode
import org.robolectric.shadows.ShadowAlarmManager
import java.io.File
import java.util.Calendar
import java.util.TimeZone

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33, 35])
@SQLiteMode(SQLiteMode.Mode.NATIVE)
class PrayerChecksTest {
    private lateinit var context: Context
    private lateinit var file: File
    private lateinit var oldZone: TimeZone
    private val key = "waktusolat-v2:kuala_lumpur:3.1390:101.6869"
    private val names = PrayerTimePolicy.names
    private val manager get() = context.getSystemService(NotificationManager::class.java)
    private val posted: Notification? get() = manager.activeNotifications.singleOrNull { it.id == 2400 }?.notification
    private val title get() = posted?.extras?.getString(Notification.EXTRA_TITLE)
    private val text get() = posted?.extras?.getString(Notification.EXTRA_TEXT)
    private val alarm: Long? get() = shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms
        .singleOrNull { shadowOf(it.operation).savedIntent.action == PrayerChecks.CHECK }?.triggerAtTime

    // Starts: Subuh 5:00 (sunrise 7:00), Zohor 13:00, Asar 16:00, Maghrib 19:00, Isyak 20:00.
    private fun at(day: Int, hour: Int, minute: Int = 0): Long = Calendar.getInstance(TimeZone.getTimeZone("Asia/Kuala_Lumpur")).apply {
        clear(); set(2026, Calendar.NOVEMBER, day, hour, minute)
    }.timeInMillis
    private fun slots() = (14..18).flatMap { day -> names.mapIndexed { index, prayer ->
        val hour = listOf(5, 13, 16, 19, 20)[index]
        PrayerSlot(prayer, at(day, hour), "2026-11-$day", "%02d:00".format(hour), if (index == 0) at(day, 7) else null)
    } }
    private fun journal(checks: Boolean? = true, alerts: Boolean = false): JSONObject = JSONObject().put("version", 2)
        .put("startDate", "2026-11-14").put("records", JSONObject()).put("replacements", JSONArray())
        .put("starting", JSONObject().apply { names.forEach { put(it, 0) } })
        .put("prayerTimes", JSONObject().put("notifications", alerts).apply { if (checks != null) put("checks", checks) }
            .put("place", JSONObject().put("key", key).put("label", "Kuala Lumpur").put("latitude", 3.139).put("longitude", 101.6869)))
    private fun mark(root: JSONObject, day: Int, prayer: String, value: String) {
        val records = root.getJSONObject("records")
        val row = records.optJSONObject("2026-11-$day") ?: JSONObject().also { records.put("2026-11-$day", it) }
        row.put(prayer, value)
    }
    private fun save(root: JSONObject) = SQLiteDatabase.openOrCreateDatabase(file, null).use { db ->
        db.execSQL("CREATE TABLE IF NOT EXISTS journal(id INTEGER PRIMARY KEY, document TEXT NOT NULL)")
        db.execSQL("CREATE TABLE IF NOT EXISTS prayer_calendar(id INTEGER PRIMARY KEY, document TEXT NOT NULL)")
        db.execSQL("INSERT OR REPLACE INTO journal VALUES(1,?)", arrayOf(root.toString()))
        db.execSQL("INSERT OR REPLACE INTO prayer_calendar VALUES(1,?)", arrayOf(SavedPrayerCalendar(key, "Asia/Kuala_Lumpur", at(14, 10), slots(), "WLY01").json().toString()))
    }

    @Before fun setup() {
        oldZone = TimeZone.getDefault(); TimeZone.setDefault(TimeZone.getTimeZone("Asia/Kuala_Lumpur"))
        context = RuntimeEnvironment.getApplication()
        file = File(context.filesDir, "journal.sqlite"); file.delete()
        ShadowAlarmManager.setAutoSchedule(false)
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        shadowOf(RuntimeEnvironment.getApplication()).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
    }
    @After fun cleanup() { file.delete(); TimeZone.setDefault(oldZone) }

    @Test fun eachPrayerIsCheckedFifteenMinutesBeforeItEnds() {
        val checks = PrayerTimePolicy.checks(slots()).filter { it.slot.date == "2026-11-14" }.associate { it.slot.prayer to it.at }
        assertEquals(mapOf("subuh" to at(14, 6, 45), "zohor" to at(14, 15, 45), "asar" to at(14, 18, 45),
            "maghrib" to at(14, 19, 45), "isyak" to at(15, 4, 45)), checks)
        // The last Isyak has no known end, and neither does Subuh without a sunrise.
        assertFalse(PrayerTimePolicy.checks(slots()).any { it.slot.prayer == "isyak" && it.slot.date == "2026-11-18" })
        assertFalse(PrayerTimePolicy.checks(slots().map { it.copy(sunriseAt = null) }).any { it.slot.prayer == "subuh" })
        // A missing month must not stretch Isyak to a later Subuh.
        assertFalse(PrayerTimePolicy.checks(slots().filter { it.date != "2026-11-15" }).any { it.slot.prayer == "isyak" && it.slot.date == "2026-11-14" })
    }

    @Test fun asksOnceAboutAnUnrecordedPrayerAndSchedulesTheNextCheck() {
        save(journal())
        PrayerTimeAlarms.configure(context, true, at(14, 16, 5))
        assertEquals(at(14, 18, 45), alarm)
        PrayerChecks.deliver(context, at(14, 18, 45))
        assertEquals("Have you prayed Asar?", title)
        assertEquals("It isn't marked yet. Asar ends at 7:00 PM.", text)
        assertTrue(shadowOf(posted!!.contentIntent).savedIntent.getBooleanExtra(PrayerReminders.OPEN_TODAY, false))
        assertEquals(at(14, 19, 45), alarm)
        manager.cancelAll()
        PrayerChecks.deliver(context, at(14, 18, 50))
        assertNull(posted)
    }

    @Test fun staysSilentForEveryRecordedStatusAndBeforeTracking() {
        for (status in listOf("performed", "missed", "exempt")) {
            save(journal().also { mark(it, 15, "asar", status) })
            PrayerChecks.deliver(context, at(15, 18, 45))
            assertNull(status, posted)
            PrayerChecks.configure(context, null, null, at(15, 18, 46))
        }
        save(journal().put("startDate", "2026-11-15"))
        PrayerChecks.deliver(context, at(15, 4, 45))
        assertNull(posted)
    }

    @Test fun pausedPrayersAreNotAskedAbout() {
        save(journal().put("trackingPauses", JSONArray().put(JSONObject().put("id", "p").put("from", "2026-11-14").put("through", JSONObject.NULL))))
        PrayerChecks.deliver(context, at(14, 18, 45))
        assertNull(posted)
    }

    @Test fun markingThePrayerRemovesTheQuestionButMarkingAnotherDoesNot() {
        val root = journal(); save(root)
        PrayerChecks.deliver(context, at(14, 18, 45))
        mark(root, 14, "zohor", "performed"); save(root)
        PrayerTimeAlarms.configure(context, false, at(14, 18, 46))
        assertNotNull(posted)
        mark(root, 14, "asar", "performed"); save(root)
        PrayerTimeAlarms.configure(context, false, at(14, 18, 47))
        assertNull(posted)
    }

    @Test fun markingOnTheWidgetSilencesTheReminder() {
        save(journal())
        val now = Calendar.getInstance().apply { timeInMillis = at(14, 17) }
        assertEquals(WidgetWriteResult.SAVED, PrayerWidgetStore.toggle(context, "asar", "2026-11-14") { now })
        PrayerChecks.deliver(context, at(14, 18, 45))
        assertNull(posted)
    }

    @Test fun isyakIsAskedAboutBeforeDawnAndOpensHistory() {
        save(journal())
        PrayerChecks.configure(context, at(14, 23))
        assertEquals(at(15, 4, 45), alarm)
        PrayerChecks.deliver(context, at(15, 4, 45))
        assertEquals("Have you prayed last night's Isyak?", title)
        assertEquals("It isn't marked yet. Isyak ends at 5:00 AM.", text)
        val intent = shadowOf(posted!!.contentIntent).savedIntent
        assertTrue(intent.getBooleanExtra(PrayerChecks.OPEN_HISTORY, false))
        assertFalse(intent.getBooleanExtra(PrayerReminders.OPEN_TODAY, true))
    }

    @Test fun malayText() {
        save(journal().put("language", "ms"))
        PrayerChecks.deliver(context, at(14, 6, 45))
        assertEquals("Sudah solat Subuh?", title)
        assertEquals("Belum ditandakan. Waktu Subuh tamat pada 7:00 AM.", text)
        PrayerChecks.deliver(context, at(15, 4, 45))
        assertEquals("Sudah solat Isyak malam tadi?", title)
    }

    @Test fun aDelayedCheckIsKeptUntilThePrayerEndsAndThenDropped() {
        save(journal())
        // Any journal change while Android holds the alarm back must not skip it.
        PrayerChecks.configure(context, at(14, 18, 50))
        assertEquals(at(14, 18, 45), alarm)
        PrayerChecks.deliver(context, at(14, 19))
        assertNull(posted)
        assertEquals(at(14, 19, 45), alarm)
    }

    @Test fun theSwitchWorksWithoutAlertsAndOldJournalsFollowTheAlertSwitch() {
        save(journal(checks = false, alerts = true))
        PrayerTimeAlarms.configure(context, true, at(14, 16, 5))
        assertNull(alarm)
        PrayerChecks.deliver(context, at(14, 18, 45))
        assertNull(posted)
        save(journal(checks = null, alerts = true))
        PrayerTimeAlarms.configure(context, true, at(14, 16, 5))
        assertEquals(at(14, 18, 45), alarm)
        save(journal(checks = null, alerts = false))
        PrayerTimeAlarms.configure(context, true, at(14, 16, 5))
        assertNull(alarm)
        save(journal())
        PrayerTimeAlarms.configure(context, true, at(14, 16, 5))
        assertEquals(1, shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.size)
        PrayerChecks.deliver(context, at(14, 18, 45))
        assertNotNull(posted)
        save(journal(checks = false))
        PrayerTimeAlarms.configure(context, true, at(14, 18, 46))
        assertNull(posted)
    }
}
