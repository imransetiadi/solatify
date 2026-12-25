package com.solatify.app.solatify.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context

object PrayerWidgetStore {
    private const val PREFS_NAME = "solatify_prayer_widget"
    private const val NEXT_PRAYER_NAME = "nextPrayerName"
    private const val NEXT_PRAYER_TIME_LABEL = "nextPrayerTimeLabel"
    private const val COUNTDOWN_LABEL = "countdownLabel"
    private const val LOCATION_LABEL = "locationLabel"
    private const val HIJRI_LABEL = "hijriLabel"
    private const val SCHEDULE = "schedule"
    private const val DAYS = "days"
    private const val COUNTDOWN_FORMAT = "countdownFormat"
    private const val EXPIRED_LABEL = "expiredLabel"

    fun save(context: Context, data: Map<String, String>) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(NEXT_PRAYER_NAME, data[NEXT_PRAYER_NAME] ?: "-")
            .putString(NEXT_PRAYER_TIME_LABEL, data[NEXT_PRAYER_TIME_LABEL] ?: "--:--")
            .putString(COUNTDOWN_LABEL, data[COUNTDOWN_LABEL] ?: "--:--")
            .putString(LOCATION_LABEL, data[LOCATION_LABEL] ?: "Solatify")
            .putString(HIJRI_LABEL, data[HIJRI_LABEL] ?: "Jadwal salat")
            .putString(SCHEDULE, data[SCHEDULE] ?: "")
            .putString(DAYS, data[DAYS] ?: "")
            .putString(COUNTDOWN_FORMAT, data[COUNTDOWN_FORMAT] ?: "")
            .putString(EXPIRED_LABEL, data[EXPIRED_LABEL] ?: "")
            .apply()
    }

    fun read(context: Context): PrayerWidgetData {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return PrayerWidgetData(
            nextPrayerName = prefs.getString(NEXT_PRAYER_NAME, "-") ?: "-",
            nextPrayerTimeLabel = prefs.getString(NEXT_PRAYER_TIME_LABEL, "--:--") ?: "--:--",
            countdownLabel = prefs.getString(COUNTDOWN_LABEL, "--:--") ?: "--:--",
            locationLabel = prefs.getString(LOCATION_LABEL, "Solatify") ?: "Solatify",
            hijriLabel = prefs.getString(HIJRI_LABEL, "Jadwal salat") ?: "Jadwal salat",
            slots = PrayerSlot.parse(prefs.getString(SCHEDULE, "")),
            days = PrayerWidgetDay.parse(prefs.getString(DAYS, "")),
            countdownFormat = prefs.getString(COUNTDOWN_FORMAT, "") ?: "",
            expiredLabel = prefs.getString(EXPIRED_LABEL, "") ?: "",
        )
    }

    fun refreshWidgets(context: Context) {
        val appWidgetManager = AppWidgetManager.getInstance(context)
        val component = ComponentName(context, PrayerWidgetProvider::class.java)
        val ids = appWidgetManager.getAppWidgetIds(component)
        PrayerWidgetProvider.updateWidgets(context, appWidgetManager, ids)
    }
}

data class PrayerWidgetData(
    val nextPrayerName: String,
    val nextPrayerTimeLabel: String,
    val countdownLabel: String,
    val locationLabel: String,
    val hijriLabel: String,
    val slots: List<PrayerSlot>,
    val days: List<PrayerWidgetDay>,
    /** Words around the countdown, with `%s` for the time left; may be empty. */
    val countdownFormat: String,
    val expiredLabel: String,
) {
    /** The first prayer after [nowMillis], or null once the schedule ran out. */
    fun nextSlot(nowMillis: Long): PrayerSlot? = slots.firstOrNull { it.epochMillis > nowMillis }

    /** Null after the last synced day: its Hijri date is then an old one. */
    fun dayAt(millis: Long): PrayerWidgetDay? =
        days.lastOrNull { it.startMillis <= millis }
            ?.takeIf { it != days.last() || millis - it.startMillis < DAY_MILLIS }

    /**
     * When the calendar day after [millis] starts, or null after the last one
     * synced.
     */
    fun nextDayStart(millis: Long): Long? =
        (days.map { it.startMillis } + listOfNotNull(days.lastOrNull()?.let { it.startMillis + DAY_MILLIS }))
            .firstOrNull { it > millis }

    /** The prayers from Fajr to Isha that [slot] belongs to. */
    fun slotsOnDayOf(slot: PrayerSlot): List<PrayerSlot> = slots.filter { it.day == slot.day }

    private companion object {
        const val DAY_MILLIS = 24 * 60 * 60 * 1_000L
    }
}

/**
 * One prayer synced by the app: `name|epochMillis|time`, entries joined by `;`
 * with an empty one between one day's Isha and the next Fajr. The time is written as the phone is set: "18:28", or "6:28 PM" with a space
 * that does not break.
 */
data class PrayerSlot(
    val name: String,
    val epochMillis: Long,
    val timeLabel: String,
    /** The same for the five from Fajr to Isha, also an Isha after midnight. */
    val day: Int,
) {
    /** "Dzuhur (Jumat)" is too long for a column of the five times. */
    val shortName: String get() = name.substringBefore(" (")

    /** Without AM or PM, where there is no room for it. */
    val shortTimeLabel: String get() = timeLabel.substringBefore('\u00A0')

    companion object {
        fun parse(raw: String?): List<PrayerSlot> {
            if (raw.isNullOrEmpty()) return emptyList()
            var day = 0
            return raw.split(";").mapNotNull { entry ->
                if (entry.isEmpty()) day++
                val parts = entry.split("|")
                val millis = parts.getOrNull(1)?.toLongOrNull()
                if (parts.size != 3 || millis == null) null else PrayerSlot(parts[0], millis, parts[2], day)
            }.sortedBy { it.epochMillis }
        }
    }
}

/** A calendar day in the prayer location: `startMillis|Hijri date`. */
data class PrayerWidgetDay(
    val startMillis: Long,
    val hijriLabel: String,
) {
    companion object {
        fun parse(raw: String?): List<PrayerWidgetDay> {
            if (raw.isNullOrEmpty()) return emptyList()
            return raw.split(";").mapNotNull { entry ->
                val start = entry.substringBefore("|").toLongOrNull()
                if (start == null) null else PrayerWidgetDay(start, entry.substringAfter("|", ""))
            }.sortedBy { it.startMillis }
        }
    }
}
