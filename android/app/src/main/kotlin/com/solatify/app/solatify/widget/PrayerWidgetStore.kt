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

    /**
     * True once every synced prayer has passed. The stored labels are then
     * days old and must not be shown as the next prayer.
     */
    fun isExpired(nowMillis: Long): Boolean = slots.isNotEmpty() && nextSlot(nowMillis) == null

    /** Null after the last synced day: its Hijri date is then an old one. */
    fun dayAt(millis: Long): PrayerWidgetDay? =
        days.lastOrNull { it.startMillis <= millis }
            ?.takeIf { it != days.last() || millis - it.startMillis < DAY_MILLIS }

    /** When the calendar day after [millis] starts, or null if not synced. */
    fun nextDayStart(millis: Long): Long? =
        days.firstOrNull { it.startMillis > millis }?.startMillis

    /** All prayers on the same day as [slot]: after Isya that is tomorrow. */
    fun slotsOnDayOf(slot: PrayerSlot): List<PrayerSlot> {
        val start = dayAt(slot.epochMillis)?.startMillis ?: return emptyList()
        val end = nextDayStart(slot.epochMillis) ?: Long.MAX_VALUE
        return slots.filter { it.epochMillis in start until end }
    }

    private companion object {
        const val DAY_MILLIS = 24 * 60 * 60 * 1_000L
    }
}

/** One prayer synced by the app: `name|epochMillis|HH:mm`, entries joined by `;`. */
data class PrayerSlot(
    val name: String,
    val epochMillis: Long,
    val timeLabel: String,
) {
    /** "Dzuhur (Jumat)" is too long for a column of the five times. */
    val shortName: String get() = name.substringBefore(" (")

    companion object {
        fun parse(raw: String?): List<PrayerSlot> {
            if (raw.isNullOrEmpty()) return emptyList()
            return raw.split(";").mapNotNull { entry ->
                val parts = entry.split("|")
                val millis = parts.getOrNull(1)?.toLongOrNull()
                if (parts.size != 3 || millis == null) null else PrayerSlot(parts[0], millis, parts[2])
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
