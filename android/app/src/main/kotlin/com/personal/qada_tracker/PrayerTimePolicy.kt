package com.personal.qada_tracker

import java.util.Calendar
import java.util.TimeZone

internal data class PrayerSlot(val prayer: String, val at: Long, val date: String, val time: String, val sunriseAt: Long? = null)
/** [at] is when to ask about a prayer, 15 minutes before [endsAt]. */
internal data class PrayerCheck(val slot: PrayerSlot, val endsAt: Long) {
    val at: Long get() = endsAt - 15 * 60 * 1000L
}
internal object PrayerTimePolicy {
    val names = listOf("subuh", "zohor", "asar", "maghrib", "isyak")
    val labels = listOf("Subuh", "Zohor", "Asar", "Maghrib", "Isyak")
    val apiNames = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")
    fun next(entries: List<PrayerSlot>, now: Long): List<PrayerSlot> = names.mapNotNull { name ->
        entries.filter { it.prayer == name && it.at > now }.minByOrNull { it.at }
    }
    /** Subuh ends at sunrise, and Zohor, Asar and Maghrib when the next prayer
     *  starts. Isyak lasts until dawn but is asked about before midnight. */
    fun checks(entries: List<PrayerSlot>, timezone: String): List<PrayerCheck> = entries.mapIndexedNotNull { index, slot ->
        when (slot.prayer) {
            "subuh" -> slot.sunriseAt
            "isyak" -> PrayerWidgetPolicy.midnight(Calendar.getInstance(TimeZone.getTimeZone(timezone)).apply { timeInMillis = slot.at }).timeInMillis
            else -> entries.getOrNull(index + 1)?.takeIf { it.date == slot.date }?.at
        }?.let { PrayerCheck(slot, it) }
    }
    fun timely(at: Long, now: Long): Boolean = now >= at && now - at <= 15 * 60 * 1000L
    fun epochMillis(seconds: Long): Long {
        require(seconds > 0 && seconds < 10000000000L)
        return seconds * 1000L
    }
}
