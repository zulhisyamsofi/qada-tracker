package com.personal.qada_tracker

import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

internal class WidgetBalanceConflict : IllegalStateException()

/** Shared journal v1/v2 rules for the native launcher writer. No qada is recorded. */
internal object PrayerWidgetPolicy {
    val prayers = listOf("subuh", "zohor", "asar", "maghrib", "isyak")
    val labels = listOf("Subuh", "Zohor", "Asar", "Maghrib", "Isyak")

    fun midnight(now: Calendar): Calendar = (now.clone() as Calendar).apply {
        add(Calendar.DAY_OF_MONTH, 1)
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }
    fun nextMidnight(now: Calendar): Calendar = midnight(now).apply { set(Calendar.SECOND, 1) }

    private fun validDay(day: String): Boolean {
        if (!Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}").matches(day)) return false
        val formatter = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { isLenient = false }
        return try { formatter.format(formatter.parse(day)!!) == day } catch (_: Exception) { false }
    }

    fun validate(root: JSONObject, date: String) {
        PrayerExemptions.validate(root)
        require(validDay(date))
        val start = root.getString("startDate")
        // A start after today only means that the phone's date was changed.
        require(validDay(start) && start >= "1900-01-01")
        root.getJSONObject("records")
    }

    fun status(root: JSONObject, date: String, prayer: String): String {
        require(prayer in prayers)
        return PrayerExemptions.status(root, date, prayer)

    }

    /** Copy before editing so rejection cannot change even the caller's object. */
    fun toggle(root: JSONObject, date: String, prayer: String): JSONObject {
        validate(root, date)
        if (status(root, date, prayer) != "performed") return perform(root, date, prayer)
        return JSONObject(root.toString()).apply {
            getJSONObject("records").getJSONObject(date).put(prayer, "unrecorded")
        }
    }

    /** Missed, or back to unrecorded. The caller checks that the prayer's time has ended. */
    fun toggleMissed(root: JSONObject, date: String, prayer: String): JSONObject {
        validate(root, date)
        if (replaced(root, date, prayer)) throw WidgetBalanceConflict()
        val missed = status(root, date, prayer) == "missed"
        if (missed && balance(root, prayer) < 1L) throw WidgetBalanceConflict()
        return JSONObject(root.toString()).apply {
            val records = getJSONObject("records")
            val row = records.optJSONObject(date) ?: JSONObject().also { records.put(date, it) }
            row.put(prayer, if (missed) "unrecorded" else "missed")
        }
    }

    fun replaced(root: JSONObject, date: String, prayer: String): Boolean {
        val entries = root.optJSONArray("replacements") ?: return false
        return (0 until entries.length()).any { i ->
            entries.getJSONObject(i).let { it.optString("prayer") == prayer && it.optString("missedDate") == date }
        }
    }

    /**
     * Whether today's [prayer] can be missed yet, as in PrayerRecordingPolicy in the app.
     * Isyak lasts past midnight, so today's never can. Unknown times do not block the mark.
     */
    fun windowEnded(times: List<PrayerSlot>?, prayer: String, now: Long): Boolean {
        val index = prayers.indexOf(prayer)
        if (index == 4) return false
        if (times == null) return true
        val end = if (index == 0) times[0].sunriseAt ?: return true else times[index + 1].at
        return now >= end
    }

    /** The prayer whose time it is: the last one to start, or Subuh before it starts. */
    fun current(times: List<PrayerSlot>?, now: Long, unmarked: (String) -> Boolean): Int = when {
        times != null -> times.indexOfLast { it.at <= now }.coerceAtLeast(0)
        // Without times, the next prayer to mark.
        else -> prayers.indexOfFirst(unmarked).let { if (it < 0) 4 else it }
    }

    /** When the widgets next look different: at the next prayer, or at midnight. */
    fun nextChange(now: Calendar, times: List<PrayerSlot>?): Long {
        val midnight = nextMidnight(now).timeInMillis
        val next = times?.firstOrNull { it.at > now.timeInMillis }?.at ?: return midnight
        return minOf(next, midnight)
    }

    fun perform(root: JSONObject, date: String, prayer: String): JSONObject {
        validate(root, date)
        val status = status(root, date, prayer)
        if (status == "performed") return root
        if (replaced(root, date, prayer)) throw WidgetBalanceConflict()
        if (status == "missed" && balance(root, prayer) < 1L) throw WidgetBalanceConflict()
        return JSONObject(root.toString()).apply {
            val records = getJSONObject("records")
            val row = records.optJSONObject(date) ?: JSONObject().also { records.put(date, it) }
            row.put(prayer, "performed")
        }
    }

    private fun balance(root: JSONObject, prayer: String): Long {
        var balance = root.getJSONObject("starting").getLong(prayer)
        require(balance in 0L..1000000000L)
        val records = root.getJSONObject("records")
        for (date in records.keys()) if (status(root, date, prayer) == "missed") balance++
        val entries = root.getJSONArray("replacements")
        for (index in 0 until entries.length()) {
            val entry = entries.getJSONObject(index)
            if (entry.getString("prayer") == prayer) {
                val count = entry.getLong("quantity")
                require(count in 1L..1000000000L)
                balance -= count
            }
        }
        return balance
    }
}
