package com.personal.qada_tracker

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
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
class PrayerNotificationTest {
    private lateinit var context: Context
    private lateinit var file: File
    private lateinit var oldZone: TimeZone
    private val key = "waktusolat-v2:kuala_lumpur:3.1390:101.6869"
    private val names = PrayerTimePolicy.names
    private fun at(day: Int, hour: Int, minute: Int = 0): Long = Calendar.getInstance(TimeZone.getTimeZone("Asia/Kuala_Lumpur")).apply {
        clear(); set(2026, Calendar.NOVEMBER, day, hour, minute)
    }.timeInMillis
    private var time = 0L
    private fun clock(day: Int = 14, hour: Int = 11, minute: Int = 0) { time = at(day, hour, minute) }
    private fun journal(): JSONObject = JSONObject().put("version", 1).put("startDate", "2026-11-14")
        .put("reminderEnabled", true).put("records", JSONObject())
        .put("prayerTimes", JSONObject().put("notifications", true).put("checks", false).put("place", JSONObject()
            .put("key", key).put("label", "Kuala Lumpur").put("latitude", 3.139).put("longitude", 101.6869)))
    private fun save(root: JSONObject = journal()) {
        val slots = (14..30).flatMap { day -> names.mapIndexed { index, prayer ->
            val hour = listOf(5,13,16,19,20)[index]
            PrayerSlot(prayer, at(day,hour), "2026-11-$day", "%02d:00".format(hour))
        }}
        SQLiteDatabase.openOrCreateDatabase(file,null).use { db ->
            db.execSQL("CREATE TABLE IF NOT EXISTS journal(id INTEGER PRIMARY KEY, document TEXT NOT NULL)")
            db.execSQL("CREATE TABLE IF NOT EXISTS prayer_calendar(id INTEGER PRIMARY KEY, document TEXT NOT NULL)")
            db.execSQL("INSERT OR REPLACE INTO journal VALUES(1,?)", arrayOf(root.toString()))
            db.execSQL("INSERT OR REPLACE INTO prayer_calendar VALUES(1,?)", arrayOf(SavedPrayerCalendar(key,"Asia/Kuala_Lumpur",at(14,10),slots,"WLY01").json().toString()))
        }
    }
    private fun prayerIntent(prayer: String): Intent {
        val alarms = shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms
        return Intent(shadowOf(alarms.first { shadowOf(it.operation).savedIntent.getStringExtra("prayer") == prayer }.operation).savedIntent)
    }
    @Before fun setup() {
        oldZone=TimeZone.getDefault(); TimeZone.setDefault(TimeZone.getTimeZone("Asia/Kuala_Lumpur"))
        context=RuntimeEnvironment.getApplication()
        file=File(context.filesDir,"journal.sqlite"); file.delete()
        clock()
        ShadowAlarmManager.setAutoSchedule(false)
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        shadowOf(RuntimeEnvironment.getApplication()).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
        save()
    }
    @After fun cleanup() { file.delete(); TimeZone.setDefault(oldZone) }

    @Test fun scheduledPrayerCarriesPayloadPostsNotificationAndSchedulesTomorrow() {
        PrayerTimeAlarms.configure(context,true,time)
        val alarms=shadowOf(context.getSystemService(AlarmManager::class.java))
        assertEquals(5,alarms.scheduledAlarms.size)
        val intent=prayerIntent("zohor")
        assertEquals(key,intent.getStringExtra("source"))
        assertEquals(at(14,13),intent.getLongExtra("at",0))
        clock(hour=13)
        PrayerTimeAlarms.deliver(context,intent,time)
        val manager=context.getSystemService(NotificationManager::class.java)
        val posted=manager.activeNotifications.single { it.id==10002 }.notification
        assertEquals("Time for Zohor",posted.extras.getString(Notification.EXTRA_TITLE))
        assertTrue(posted.extras.getString(Notification.EXTRA_TEXT)!!.contains("1:00 PM"))
        assertFalse(posted.extras.getString(Notification.EXTRA_TEXT)!!.contains("13:00"))
        assertTrue(shadowOf(posted.contentIntent).savedIntent.getBooleanExtra(PrayerTimeAlarms.OPEN,false))
        assertEquals(at(15,13),prayerIntent("zohor").getLongExtra("at",0))
        PrayerTimeAlarms.deliver(context,intent,time)
        assertEquals(1,manager.activeNotifications.size)
    }

    @Test fun staleInexactAlarmIsNotReplayedAsAnOnTimePrayerAlert() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        PrayerTimeAlarms.configure(context,true,time)
        val intent=prayerIntent("zohor")
        clock(hour=13,minute=25)
        PrayerTimeAlarms.deliver(context,intent,time)
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
    }
    @Test fun delayedAlertsStopAtNextPrayerAndDoNotReplayOldEvents() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        PrayerTimeAlarms.configure(context,true,time)
        val intent=prayerIntent("maghrib")
        clock(hour=20)
        PrayerTimeAlarms.deliver(context,intent,time)
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
        clock(day=15,hour=11)
        PrayerTimeAlarms.deliver(context,intent,time)
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
    }

    @Test fun exactAlertsStayStrictAndNeverNotifyEarly() {
        PrayerTimeAlarms.configure(context,true,time)
        val intent=prayerIntent("zohor")
        PrayerTimeAlarms.deliver(context,intent,at(14,12,59))
        PrayerTimeAlarms.deliver(context,intent,at(14,13,25))
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
    }

    @Test fun permissionRevocationAndPrayerChannelBlockingSuppressPosts() {
        PrayerTimeAlarms.configure(context,true,time)
        val intent=prayerIntent("zohor")
        shadowOf(RuntimeEnvironment.getApplication()).denyPermissions(Manifest.permission.POST_NOTIFICATIONS)
        PrayerTimeAlarms.deliver(context,intent,at(14,13))
        val manager=context.getSystemService(NotificationManager::class.java)
        assertTrue(manager.activeNotifications.isEmpty())
        shadowOf(RuntimeEnvironment.getApplication()).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
        manager.deleteNotificationChannel("prayer_times")
        manager.createNotificationChannel(NotificationChannel("prayer_times","Prayer times",NotificationManager.IMPORTANCE_NONE))
        PrayerTimeAlarms.deliver(context,intent,at(14,13))
        assertTrue(manager.activeNotifications.isEmpty())
    }

    @Test fun dailyChannelCanBeDisabledWhilePrayerAlertsStayAllowed() {
        PrayerReminders.createChannel(context)
        PrayerTimeAlarms.channel(context)
        val manager=context.getSystemService(NotificationManager::class.java)
        manager.deleteNotificationChannel("daily_check_in")
        manager.createNotificationChannel(NotificationChannel("daily_check_in","Check-in",NotificationManager.IMPORTANCE_NONE))
        val access=PrayerReminders.access(context)
        assertEquals(false,access["notifications"])
        assertEquals(true,access["appNotifications"])
        assertEquals(true,access["prayerNotifications"])
        PrayerTimeAlarms.configure(context, true, time)
        PrayerTimeAlarms.deliver(context, prayerIntent("zohor"), at(14, 13))
        assertEquals("Time for Zohor", manager.activeNotifications.single().notification.extras.getString(Notification.EXTRA_TITLE))
    }

    @Test fun optingOutClearsPendingPrayerAlarmsAndNotifications() {
        PrayerTimeAlarms.configure(context,true,time)
        val intent=prayerIntent("zohor")
        PrayerTimeAlarms.deliver(context,intent,at(14,13))
        val root=journal()
        root.getJSONObject("prayerTimes").put("notifications",false)
        save(root)
        PrayerTimeAlarms.configure(context,true,at(14,13,1))
        assertTrue(shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.isEmpty())
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
    }

    @Test fun forcedRepairRestoresAlarmsLostWhileAppWasClosed() {
        PrayerTimeAlarms.configure(context,true,time)
        val manager=context.getSystemService(AlarmManager::class.java)
        shadowOf(manager).scheduledAlarms.toList().forEach { alarm -> alarm.operation?.let { manager.cancel(it) } }
        assertTrue(shadowOf(manager).scheduledAlarms.isEmpty())
        PrayerTimeAlarms.configure(context,true,time)
        assertEquals(5,shadowOf(manager).scheduledAlarms.size)
    }

    @Test fun dailyCheckInPostsForOneUnrecordedPrayerAndClearsOnlyWhenAllAreConfirmed() {
        val root=journal()
        val row=JSONObject().apply { names.dropLast(1).forEach { put(it,"performed") } }
        root.getJSONObject("records").put("2026-11-14",row)
        save(root)
        val now=Calendar.getInstance().apply { timeInMillis=at(14,23) }
        PrayerReminders.sync(context,true,now)
        PrayerReminders.deliver(context,"2026-11-14",now)
        val manager=context.getSystemService(NotificationManager::class.java)
        assertTrue(manager.activeNotifications.any { it.id==2300 })
        row.put("subuh","missed"); save(root)
        PrayerReminders.sync(context,true,now)
        assertTrue(manager.activeNotifications.any { it.id==2300 })
        row.put("isyak","missed"); save(root)
        PrayerReminders.sync(context,true,now)
        assertTrue(manager.activeNotifications.isEmpty())
        PrayerReminders.deliver(context,"2026-11-14",now)
        assertTrue(manager.activeNotifications.isEmpty())
    }

    @Test fun configuredDailyTimeIsReadFromDiskAndNeverFiresBeforeTheNewTarget() {
        val root = journal().put("version", 2).put("reminderMinutes", 21 * 60 + 15)
        save(root)
        val calendar = Calendar.getInstance().apply { timeInMillis = at(14, 20) }
        PrayerReminders.sync(context, true, calendar)
        val alarm = shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.single()
        assertEquals(at(14, 21, 15), alarm.triggerAtTime)
        calendar.timeInMillis = at(14, 21, 14)
        PrayerReminders.deliver(context, "2026-11-14", calendar)
        val manager = context.getSystemService(NotificationManager::class.java)
        assertTrue(manager.activeNotifications.isEmpty())
        calendar.timeInMillis = at(14, 21, 15)
        PrayerReminders.deliver(context, "2026-11-14", calendar)
        assertTrue(manager.activeNotifications.any { it.id == 2300 })
        assertEquals(at(15, 21, 15), shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.single().triggerAtTime)
    }
    @Test fun perPrayerChoicesCancelDeselectedAlarmsAndRejectStaleDeliveries() {
        PrayerTimeAlarms.configure(context, true, time)
        val oldIsyak = prayerIntent("isyak")
        PrayerTimeAlarms.deliver(context, prayerIntent("zohor"), at(14, 13))
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.any { it.id == 10002 })
        val root = journal(); root.getJSONObject("prayerTimes").put("notificationMask", 5); save(root)
        PrayerTimeAlarms.configure(context, false, time)
        fun selected() = shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.map {
            shadowOf(it.operation).savedIntent.getStringExtra("prayer")
        }.toSet()
        assertEquals(setOf("subuh", "asar"), selected())
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
        PrayerTimeAlarms.deliver(context, oldIsyak, at(14, 20))
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
        root.getJSONObject("prayerTimes").put("notificationMask", 0); save(root)
        PrayerTimeAlarms.configure(context, false, time)
        assertTrue(selected().isEmpty())
    }
    @Test fun ongoingPauseSuppressesOldBroadcastsAndPartialResumeSchedulesOnlyEligibleTimes() {
        PrayerTimeAlarms.configure(context, true, time)
        val stale = prayerIntent("zohor")
        val root = journal().put("version", 2).put("trackingPauses", JSONArray().put(JSONObject()
            .put("id", "pause").put("from", "2026-11-14").put("through", JSONObject.NULL).put("fromPrayer", 0).put("throughPrayer", 4)))
        save(root); PrayerTimeAlarms.configure(context, false, time)
        assertTrue(shadowOf(context.getSystemService(AlarmManager::class.java)).scheduledAlarms.isEmpty())
        PrayerTimeAlarms.deliver(context, stale, at(14, 13))
        assertTrue(context.getSystemService(NotificationManager::class.java).activeNotifications.isEmpty())
        root.getJSONArray("trackingPauses").getJSONObject(0).put("through", "2026-11-15").put("throughPrayer", 1)
        save(root); PrayerTimeAlarms.configure(context, false, time)
        assertEquals(at(15, 16), prayerIntent("asar").getLongExtra("at", 0))
        assertEquals(at(16, 13), prayerIntent("zohor").getLongExtra("at", 0))
    }
    @Test fun individualExemptionSkipsOneOccurrenceAndExplicitAlertPreferenceCanKeepPrayerTimes() {
        val root = journal().put("version", 2)
        root.getJSONObject("records").put("2026-11-14", JSONObject().put("zohor", "exempt"))
        save(root); PrayerTimeAlarms.configure(context, false, time)
        assertEquals(at(15, 13), prayerIntent("zohor").getLongExtra("at", 0))
        assertEquals(at(14, 20), prayerIntent("isyak").getLongExtra("at", 0))
        root.put("mutePrayerAlertsWhenExempt", false); save(root)
        PrayerTimeAlarms.configure(context, false, time)
        assertEquals(at(14, 13), prayerIntent("zohor").getLongExtra("at", 0))
    }
    @Test fun dailyCheckInIgnoresExemptPrayersButAnExplicitRequiredExceptionStillNeedsReview() {
        val root = journal().put("version", 2).put("trackingPauses", JSONArray().put(JSONObject()
            .put("id", "days").put("from", "2026-11-14").put("through", "2026-11-15")))
        root.getJSONObject("records").put("2026-11-14", JSONObject().put("subuh", "missed"))
        save(root)
        val calendar = Calendar.getInstance().apply { timeInMillis = at(14, 23) }
        PrayerReminders.sync(context, true, calendar)
        PrayerReminders.deliver(context, "2026-11-14", calendar)
        val manager = context.getSystemService(NotificationManager::class.java)
        assertTrue(manager.activeNotifications.isEmpty())
        root.getJSONObject("records").put("2026-11-15", JSONObject().put("zohor", "unrecorded"))
        save(root); calendar.timeInMillis = at(15, 23)
        PrayerReminders.deliver(context, "2026-11-15", calendar)
        assertTrue(manager.activeNotifications.any { it.id == 2300 })
    }

    @Test fun malayPreferenceTranslatesPrayerAndDailyNotificationText() {
        save(journal().put("language", "ms"))
        PrayerTimeAlarms.configure(context, true, time)
        PrayerTimeAlarms.deliver(context, prayerIntent("zohor"), at(14, 13))
        val manager = context.getSystemService(NotificationManager::class.java)
        assertEquals("Waktu Zohor", manager.activeNotifications.first { it.id == 10002 }.notification.extras.getString(Notification.EXTRA_TITLE))
        val clock = Calendar.getInstance().apply { timeInMillis = at(14, 23) }
        PrayerReminders.sync(context, true, clock)
        PrayerReminders.deliver(context, "2026-11-14", clock)
        assertEquals("Masa untuk jurnal solat anda", manager.activeNotifications.first { it.id == 2300 }.notification.extras.getString(Notification.EXTRA_TITLE))
    }
}
