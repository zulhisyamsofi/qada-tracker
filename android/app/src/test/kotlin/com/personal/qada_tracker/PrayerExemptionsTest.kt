package com.personal.qada_tracker

import org.json.JSONArray
import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.Locale

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], application = android.app.Application::class)
class PrayerExemptionsTest {
    private val now = GregorianCalendar(2026, Calendar.DECEMBER, 26, 21, 0).timeInMillis
    private fun pause(id: String, from: String, through: String) = JSONObject().put("id", id).put("from", from).put("through", through)
    private fun journal(pauses: JSONArray = JSONArray()) = JSONObject().put("version", 3).put("records", JSONObject())
        .put("replacements", JSONArray()).put("trackingPauses", pauses)
    private fun accepts(date: String) = try { PrayerExemptions.validate(journal(JSONArray().put(pause("a", date, "2200-12-31")))); true }
        catch (_: IllegalArgumentException) { false }

    @Test fun onlyRealCalendarDatesAreAccepted() {
        for (date in listOf("1900-01-01", "2000-02-29", "2024-02-29", "2026-04-30", "2200-12-31")) assertTrue(date, accepts(date))
        for (date in listOf("1899-12-31", "1900-02-29", "2026-02-29", "2100-02-29", "2026-04-31", "2026-00-10", "2026-13-01",
            "2026-01-00", "2026-1-1", "2201-01-01", "2026-01-01x", "")) assertFalse(date, accepts(date))
    }

    @Test fun stampFollowsUpcomingExemptionsOnly() {
        val root = journal()
        val before = PrayerExemptions.stamp(root, now)
        root.getJSONObject("records").put("2020-01-01", JSONObject().put("subuh", "exempt"))
        assertEquals(before, PrayerExemptions.stamp(root, now))
        root.getJSONObject("records").put("2026-12-26", JSONObject().put("isyak", "exempt"))
        assertNotEquals(before, PrayerExemptions.stamp(root, now))
    }

    @Test fun theHeaviestAcceptedBackupIsReadQuickly() {
        val pauses = JSONArray()
        for (i in 0 until 2000) pauses.put(pause("$i", "2200-01-01", "2200-01-01"))
        val root = journal(pauses)
        val format = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        val day = GregorianCalendar(1900, Calendar.JANUARY, 1)
        while (day.timeInMillis < now) {
            val date = format.format(day.time)
            root.getJSONObject("records").put(date, JSONObject().put("subuh", "missed"))
            root.getJSONArray("replacements").put(JSONObject().put("prayer", "subuh").put("quantity", 1).put("missedDate", date))
            day.add(Calendar.DAY_OF_MONTH, 1)
        }
        val start = System.nanoTime()
        PrayerExemptions.validate(root)
        PrayerExemptions.stamp(root, now)
        val millis = (System.nanoTime() - start) / 1_000_000
        println("HEAVY $millis ms")
        assertTrue("took $millis ms", millis < 5000)
    }
}
