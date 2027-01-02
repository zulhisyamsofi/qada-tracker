package com.personal.qada_tracker


internal data class PrayerSlot(val prayer: String, val at: Long, val date: String, val time: String, val sunriseAt: Long? = null)
/** [at] is when to ask about a prayer whose time ends at [endsAt]. */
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
    /** Subuh ends at sunrise, and the others end when the next prayer starts. */
    fun checks(entries: List<PrayerSlot>): List<PrayerCheck> = entries.mapIndexedNotNull { index, slot ->
        val following = entries.getOrNull(index + 1)?.takeIf {
            it.prayer == names[(names.indexOf(slot.prayer) + 1) % names.size] && it.at - slot.at < 24 * 60 * 60 * 1000L
        }
        (if (slot.prayer == "subuh") slot.sunriseAt else following?.at)?.let { PrayerCheck(slot, it) }
    }
    fun timely(at: Long, now: Long): Boolean = now >= at && now - at <= 15 * 60 * 1000L
    fun epochMillis(seconds: Long): Long {
        require(seconds > 0 && seconds < 10000000000L)
        return seconds * 1000L
    }
}
