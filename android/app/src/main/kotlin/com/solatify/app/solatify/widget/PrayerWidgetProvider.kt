package com.solatify.app.solatify.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import com.solatify.app.solatify.R
import com.solatify.app.solatify.notifications.PrayerAlarmScheduler

/**
 * The home-screen widget: next prayer with a live countdown, the Hijri date
 * and the day's five times. It draws from what the app last synced, so it
 * keeps working for days while the app is closed.
 */
class PrayerWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        // The countdown runs on the time since boot, so it is wrong after the
        // clock is changed until the widget is drawn again.
        if (intent.action == Intent.ACTION_TIME_CHANGED ||
            intent.action == Intent.ACTION_TIMEZONE_CHANGED
        ) {
            PrayerWidgetStore.refreshWidgets(context)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        // Resized: the five times may fit now, or no longer.
        updateWidgets(context, appWidgetManager, intArrayOf(appWidgetId))
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        // Last widget removed: stop waking up at prayer times.
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        alarmManager?.cancel(refreshIntent(context))
    }

    companion object {
        /**
         * Below these sizes (dp, at the normal font size) a part of the widget
         * would be cut off.
         */
        private const val MIN_WIDTH_FOR_TIMES = 230
        private const val MIN_WIDTH_FOR_FULL_TEXT = 200
        private const val MIN_WIDTH_FOR_AM_PM = 270
        private const val MIN_HEIGHT_FOR_TIMES = 130
        private const val MIN_HEIGHT_FOR_LONG_NAME = 110
        private const val MIN_HEIGHT_FOR_HEADER = 80

        private val SLOT_IDS = intArrayOf(
            R.id.widget_slot_0,
            R.id.widget_slot_1,
            R.id.widget_slot_2,
            R.id.widget_slot_3,
            R.id.widget_slot_4,
        )
        private val SLOT_NAME_IDS = intArrayOf(
            R.id.widget_slot_name_0,
            R.id.widget_slot_name_1,
            R.id.widget_slot_name_2,
            R.id.widget_slot_name_3,
            R.id.widget_slot_name_4,
        )
        private val SLOT_TIME_IDS = intArrayOf(
            R.id.widget_slot_time_0,
            R.id.widget_slot_time_1,
            R.id.widget_slot_time_2,
            R.id.widget_slot_time_3,
            R.id.widget_slot_time_4,
        )

        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray,
        ) {
            if (appWidgetIds.isEmpty()) return
            val now = System.currentTimeMillis()
            val data = PrayerWidgetStore.read(context)
            val next = data.nextSlot(now)
            for (appWidgetId in appWidgetIds) {
                val (width, height) = sizeOf(context, appWidgetManager, appWidgetId)
                val views = buildViews(context, data, next, now, width, height)
                appWidgetManager.updateAppWidget(appWidgetId, views)
            }
            scheduleRefresh(context, data, next, now)
        }

        /**
         * Width and height in dp at the normal font size, so a phone set to
         * large text counts as a smaller widget. Huge when the launcher does
         * not say.
         */
        private fun sizeOf(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ): Pair<Int, Int> {
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val landscape = context.resources.configuration.orientation ==
                Configuration.ORIENTATION_LANDSCAPE
            // The launcher gives one range for both orientations: portrait is
            // the narrow and tall end, landscape the wide and short end.
            val width = options.getInt(
                if (landscape) {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH
                },
            )
            val height = options.getInt(
                if (landscape) {
                    AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                } else {
                    AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
                },
            )
            val fontScale = context.resources.configuration.fontScale
            return Pair(
                if (width > 0) (width / fontScale).toInt() else Int.MAX_VALUE,
                if (height > 0) (height / fontScale).toInt() else Int.MAX_VALUE,
            )
        }

        private fun buildViews(
            context: Context,
            data: PrayerWidgetData,
            next: PrayerSlot?,
            now: Long,
            width: Int,
            height: Int,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.prayer_widget)
            views.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context, toSchedule = next != null))
            views.setTextViewText(R.id.widget_location, data.locationLabel)
            val hijriLabel = data.dayAt(now)?.hijriLabel.orEmpty()
            views.setTextViewText(R.id.widget_hijri, hijriLabel)
            // Two columns wide: the city would be cut to a few letters.
            val narrow = width < MIN_WIDTH_FOR_FULL_TEXT
            views.setViewVisibility(R.id.widget_location, if (narrow) View.GONE else View.VISIBLE)
            val showHeader = height >= MIN_HEIGHT_FOR_HEADER && !(narrow && hijriLabel.isEmpty())
            views.setViewVisibility(R.id.widget_header, if (showHeader) View.VISIBLE else View.GONE)
            views.setViewVisibility(R.id.widget_next, if (next == null) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.widget_message, if (next == null) View.VISIBLE else View.GONE)

            if (next == null) {
                // The stored labels may be days old: never show them as the
                // next prayer.
                val message = if (data.expiredLabel.isNotEmpty()) {
                    data.expiredLabel
                } else {
                    context.getString(R.string.prayer_widget_empty)
                }
                views.setTextViewText(R.id.widget_message, message)
                views.setViewVisibility(R.id.widget_times, View.GONE)
                views.setContentDescription(R.id.widget_root, "Solatify. $message")
                return views
            }

            // "Dzuhur (Jumat)" may need a second line.
            val fitsTwoLines = height >= MIN_HEIGHT_FOR_LONG_NAME
            views.setInt(R.id.widget_next_prayer_name, "setMaxLines", if (fitsTwoLines) 2 else 1)
            views.setTextViewText(
                R.id.widget_next_prayer_name,
                if (fitsTwoLines) next.name else next.shortName,
            )
            views.setTextViewText(
                R.id.widget_next_prayer_time,
                if (width >= MIN_WIDTH_FOR_AM_PM) next.timeLabel else next.shortTimeLabel,
            )
            views.setContentDescription(
                R.id.widget_root,
                "Solatify. ${next.name} ${next.timeLabel}, ${data.locationLabel}",
            )
            showCountdown(views, next, now, if (narrow) "" else data.countdownFormat)
            // In dp, not sp, when narrow: there is no room left to grow with the
            // phone's text size. Always set, because the launcher keeps the
            // views when the widget is resized.
            val unit = if (narrow) TypedValue.COMPLEX_UNIT_DIP else TypedValue.COMPLEX_UNIT_SP
            views.setTextViewTextSize(R.id.widget_next_prayer_name, unit, if (narrow) 17f else 22f)
            views.setTextViewTextSize(R.id.widget_next_prayer_time, unit, if (narrow) 22f else 30f)
            views.setTextViewTextSize(R.id.widget_countdown, unit, 13f)

            val today = data.slotsOnDayOf(next)
            val showTimes = today.size == SLOT_IDS.size &&
                width >= MIN_WIDTH_FOR_TIMES && height >= MIN_HEIGHT_FOR_TIMES
            views.setViewVisibility(R.id.widget_times, if (showTimes) View.VISIBLE else View.GONE)
            if (showTimes) {
                today.forEachIndexed { index, slot -> showSlot(context, views, index, slot, next, now) }
            }
            return views
        }

        private fun showCountdown(
            views: RemoteViews,
            next: PrayerSlot,
            now: Long,
            format: String,
        ) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) {
                // These versions can only count up.
                views.setViewVisibility(R.id.widget_countdown, View.GONE)
                return
            }
            // Chronometer base is on the elapsedRealtime clock.
            views.setChronometer(
                R.id.widget_countdown,
                SystemClock.elapsedRealtime() + (next.epochMillis - now),
                format.ifEmpty { null },
                true,
            )
            views.setChronometerCountDown(R.id.widget_countdown, true)
        }

        private fun showSlot(
            context: Context,
            views: RemoteViews,
            index: Int,
            slot: PrayerSlot,
            next: PrayerSlot,
            now: Long,
        ) {
            val isNext = slot == next
            val nameColor = when {
                isNext -> R.color.widget_background
                slot.epochMillis <= now -> R.color.widget_past
                else -> R.color.widget_muted
            }
            val timeColor = when {
                isNext -> R.color.widget_background
                slot.epochMillis <= now -> R.color.widget_past
                else -> R.color.widget_text
            }
            views.setTextViewText(SLOT_NAME_IDS[index], slot.shortName)
            views.setTextViewText(SLOT_TIME_IDS[index], slot.shortTimeLabel)
            views.setTextColor(SLOT_NAME_IDS[index], ContextCompat.getColor(context, nameColor))
            views.setTextColor(SLOT_TIME_IDS[index], ContextCompat.getColor(context, timeColor))
            views.setInt(
                SLOT_IDS[index],
                "setBackgroundResource",
                if (isNext) R.drawable.prayer_widget_slot_next else 0,
            )
        }

        /**
         * Draws the widget again when the next prayer starts, or at midnight
         * for the Hijri date, so it moves on while the app is closed (instead
         * of counting into negative time). RTC does not wake a sleeping phone:
         * nobody looks at the widget then. It must be exact, because Android
         * may put off an inexact alarm by an hour or more, and its own updates
         * (prayer_widget_info.xml) are rare because each one does wake it.
         */
        private fun scheduleRefresh(
            context: Context,
            data: PrayerWidgetData,
            next: PrayerSlot?,
            now: Long,
        ) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val pendingIntent = refreshIntent(context)
            val changesAt = listOfNotNull(next?.epochMillis, data.nextDayStart(now)).minOrNull()
            if (changesAt == null) {
                alarmManager.cancel(pendingIntent)
                return
            }
            val triggerAt = changesAt + 1_000
            try {
                if (PrayerAlarmScheduler(context).canScheduleExactAlarms()) {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pendingIntent)
                } else {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pendingIntent)
                }
            } catch (error: SecurityException) {
                // Inexact alarms need no permission; ignore unexpected OEM limits.
            }
        }

        private fun refreshIntent(context: Context): PendingIntent {
            val ids = AppWidgetManager.getInstance(context)
                .getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java))
            val intent = Intent(context, PrayerWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            }
            return PendingIntent.getBroadcast(context, 1, intent, immutableUpdateFlags())
        }

        private fun openAppIntent(context: Context, toSchedule: Boolean): PendingIntent {
            // The same intent as the icon's. With another one Android opens a
            // second window of the app when it is left on a page of the phone,
            // such as the file picker, and opened again with its icon.
            val intent = PrayerAlarmScheduler.openAppIntent(context)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
            // Without times the app may not be set up yet: start normally.
            if (toSchedule) intent.putExtra("route", "/schedule")
            return PendingIntent.getActivity(context, 0, intent, immutableUpdateFlags())
        }

        private fun immutableUpdateFlags(): Int =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
    }
}
