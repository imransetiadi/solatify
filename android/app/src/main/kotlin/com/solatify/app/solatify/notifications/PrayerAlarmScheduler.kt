package com.solatify.app.solatify.notifications

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.os.UserManager
import android.provider.Settings
import android.util.Log
import com.solatify.app.solatify.MainActivity
import com.solatify.app.solatify.widget.PrayerWidgetStore
import org.json.JSONArray
import org.json.JSONObject

class PrayerAlarmScheduler(private val context: Context) {
    private val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private val preferences = openPreferences(context)

    fun canScheduleExactAlarms(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()
    }

    fun schedule(alarm: PrayerAlarm): Boolean {
        if (alarm.scheduledAtMillis <= System.currentTimeMillis()) {
            Log.w(TAG, "Skipping past prayer alarm id=${alarm.id} at=${alarm.scheduledAtMillis}")
            cancel(alarm.id)
            return false
        }
        return sync(cancelIds = emptyList(), alarms = listOf(alarm)).isEmpty()
    }

    /**
     * Cancels [cancelIds] and sets [alarms], which replace alarms with the same
     * ids. The stored list is written once: it holds a month of prayers, too
     * much to write again for each of them. Call it off the main thread.
     *
     * An id in both lists is not cancelled first: Android puts the new alarm in
     * the place of the old one in one step. The app can be closed at any moment
     * here, and what is cancelled by then would stay away for days.
     *
     * Returns the ids that could not be set. Alarms already past are left out.
     */
    fun sync(cancelIds: List<Int>, alarms: List<PrayerAlarm>): List<Int> {
        ensureNotificationChannels(context, isEnglish = alarms.firstOrNull()?.language == "en")
        val now = System.currentTimeMillis()
        val replacedIds = (cancelIds + alarms.map { it.id }).toSet()
        val wanted = alarms.filter { it.scheduledAtMillis > now }.sortedBy { it.scheduledAtMillis }
        val wantedIds = wanted.map { it.id }.toSet()
        (replacedIds - wantedIds).forEach(::cancelPendingIntent)

        val set = mutableListOf<PrayerAlarm>()
        val failedIds = mutableListOf<Int>()
        try {
            // Nearest first, so a full alarm list costs the days furthest ahead.
            for (alarm in wanted) {
                if (setAlarm(alarm)) set.add(alarm) else failedIds.add(alarm.id)
            }
        } catch (exception: IllegalStateException) {
            Log.e(TAG, "Android takes no more alarms after ${set.size}", exception)
        }
        // What could not be set must not go off at its old time.
        (wantedIds - set.map { it.id }.toSet()).forEach(::cancelPendingIntent)

        updateStoredAlarms { stored -> stored.filterNot { it.id in replacedIds } + set }
        watchOverAlarms()
        // By age, not by id: the prayer that has just begun was often planned
        // the day before, with the id that tomorrow gets now.
        dismissOldNotifications(context)
        Log.d(TAG, "Set ${set.size} prayer alarms, cancelled ${(replacedIds - wantedIds).size}, exact=${canScheduleExactAlarms()}")
        return failedIds
    }

    /** Throws [IllegalStateException] at Android's limit of 500 alarms per app. */
    private fun setAlarm(alarm: PrayerAlarm): Boolean {
        val pendingIntent = buildPendingIntent(alarm, PendingIntent.FLAG_UPDATE_CURRENT)
        return try {
            if (canScheduleExactAlarms()) {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(alarm.scheduledAtMillis, buildShowIntent(alarm)),
                    pendingIntent,
                )
            } else {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    alarm.scheduledAtMillis,
                    pendingIntent
                )
            }
            true
        } catch (exception: SecurityException) {
            Log.e(TAG, "Unable to schedule prayer alarm id=${alarm.id}", exception)
            false
        }
    }

    /**
     * Lets the alarm with these [extras] go off once more. For 20 seconds after
     * the phone told the app that it has started, Android 15 takes whatever the
     * app does for an answer to that, and then allows no adhan. An alarm counts
     * as a reason of its own as soon as its 10 seconds last longer.
     */
    fun callAgain(extras: Bundle): Boolean {
        val lateMillis = System.currentTimeMillis() - extras.getLong(EXTRA_SCHEDULED_AT)
        if (lateMillis > MAX_LATE_AGAIN || !canScheduleExactAlarms()) return false
        alarmManager.setAlarmClock(
            AlarmManager.AlarmClockInfo(System.currentTimeMillis() + CALL_AGAIN_AFTER, null),
            callAgainIntent(extras),
        )
        return true
    }

    /** For an adhan that the user stopped before it could begin. */
    fun doNotCallAgain() = alarmManager.cancel(callAgainIntent(Bundle.EMPTY))

    /** With a number of its own: the app may write its list again meanwhile. */
    private fun callAgainIntent(extras: Bundle): PendingIntent = PendingIntent.getBroadcast(
        context,
        CALL_AGAIN_REQUEST_CODE,
        Intent(context, PrayerAlarmReceiver::class.java)
            .setAction(ACTION_PRAYER_ALARM)
            .addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
            .putExtras(extras),
        PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag(),
    )

    fun cancel(id: Int) {
        cancelPendingIntent(id)
        updateStoredAlarms { stored -> stored.filterNot { it.id == id } }
    }

    /** [prayerKey] of [logDate] is ticked: nobody needs to ask for it before its
     *  time ends. */
    fun cancelPrayerEnds(prayerKey: String, logDate: String) = getStoredAlarms()
        .filter { it.prayerKey == PRAYER_ENDS_PREFIX + prayerKey && it.logDate == logDate }
        .forEach { cancel(it.id) }

    private fun cancelPendingIntent(id: Int) {
        val pendingIntent = buildPendingIntentForId(id, PendingIntent.FLAG_NO_CREATE) ?: return
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    fun cancelAll() {
        getStoredAlarms().forEach { cancelPendingIntent(it.id) }
        updateStoredAlarms { emptyList() }
        watchOverAlarms()
    }

    /**
     * Sets the stored alarms again. With [showMissed], prayers whose time came
     * while Android had no alarm for them are shown now, unless it is too late
     * for that ([PrayerAlarmReceiver] decides).
     */
    fun rescheduleStoredAlarms(showMissed: Boolean = false): Int {
        val now = System.currentTimeMillis()
        val (future, past) = getStoredAlarms().partition { it.scheduledAtMillis > now }
        sync(cancelIds = past.map { it.id }, alarms = future)
        if (showMissed) past.forEach { context.sendBroadcast(alarmIntent(it)) }
        return future.size
    }

    /** Shows [alarm] at once, as if its time had come. */
    fun showNow(alarm: PrayerAlarm) = context.sendBroadcast(alarmIntent(alarm))

    /**
     * Android 12 lets the user, and Android itself, take back the permission
     * for exact alarms. It then deletes every exact alarm and tells the app
     * nothing, so no adhan would come until the app is opened or the phone
     * restarts. Inexact alarms are not deleted: one at the next prayer finds
     * out. From Android 13 on the permission cannot be taken back.
     */
    private fun watchOverAlarms() {
        if (Build.VERSION.SDK_INT !in Build.VERSION_CODES.S..Build.VERSION_CODES.S_V2) return
        val now = System.currentTimeMillis()
        val next = getStoredAlarms().map { it.scheduledAtMillis }.filter { it > now }.minOrNull()
        val watch = PendingIntent.getBroadcast(
            context,
            WATCH_REQUEST_CODE,
            Intent(context, PrayerAlarmBootReceiver::class.java).setAction(ACTION_WATCH),
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag(),
        )
        if (next == null || !canScheduleExactAlarms()) {
            alarmManager.cancel(watch)
        } else {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, watch)
        }
    }

    /** The answer to [ACTION_WATCH]. */
    fun checkAlarms() {
        if (canScheduleExactAlarms()) {
            watchOverAlarms()
            return
        }
        val alarms = getStoredAlarms()
        rescheduleStoredAlarms(showMissed = true)
        // Android deleted the exact alarm of the widget too.
        PrayerWidgetStore.refreshWidgets(context)
        Log.w(TAG, "Exact alarms were taken away; ${alarms.size} prayers are inexact now")
        if (alarms.isNotEmpty()) {
            showNotOnTime(
                context,
                withAdhan = alarms.any { it.soundMode == "adhan" },
                isEnglish = alarms.first().language == "en",
            )
        }
    }

    fun getPendingIds(): List<Int> {
        val now = System.currentTimeMillis()
        return getStoredAlarms()
            .filter { it.scheduledAtMillis > now }
            .map { it.id }
            .sorted()
    }

    private fun buildPendingIntent(alarm: PrayerAlarm, flags: Int): PendingIntent {
        return PendingIntent.getBroadcast(context, alarm.id, alarmIntent(alarm), flags or immutableFlag())
    }

    private fun alarmIntent(alarm: PrayerAlarm): Intent {
        return Intent(context, PrayerAlarmReceiver::class.java).apply {
            action = ACTION_PRAYER_ALARM
            // As alarm clocks do. Up to Android 13 broadcasts wait in one row
            // for all apps, and after a start of the phone an app that hangs
            // can hold up the adhan for minutes. This one has a row of its own.
            addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
            putExtra(EXTRA_ID, alarm.id)
            putExtra(EXTRA_PRAYER_KEY, alarm.prayerKey)
            putExtra(EXTRA_TITLE, alarm.title)
            putExtra(EXTRA_BODY, alarm.body)
            putExtra(EXTRA_SCHEDULED_AT, alarm.scheduledAtMillis)
            putExtra(EXTRA_IS_REMINDER, alarm.isReminder)
            putExtra(EXTRA_SOUND_MODE, alarm.soundMode)
            putExtra(EXTRA_LANGUAGE, alarm.language)
            putExtra(EXTRA_LOG_DATE, alarm.logDate)
            putExtra(EXTRA_ENDS_AT, alarm.endsAtMillis)
        }
    }

    private fun buildPendingIntentForId(id: Int, flags: Int): PendingIntent? {
        val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
            action = ACTION_PRAYER_ALARM
        }
        return PendingIntent.getBroadcast(context, id, intent, flags or immutableFlag())
    }

    private fun buildShowIntent(alarm: PrayerAlarm): PendingIntent {
        val launchIntent = openAppIntent(context)
        launchIntent.putExtra(EXTRA_PRAYER_KEY, alarm.prayerKey)
        return PendingIntent.getActivity(
            context,
            alarm.id + SHOW_INTENT_OFFSET,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag(),
        )
    }

    /** Locked: an alarm that goes off takes itself out of the list on the main
     *  thread while the app may be writing a new list on another one. */
    private fun updateStoredAlarms(change: (List<PrayerAlarm>) -> List<PrayerAlarm>) {
        synchronized(STORE_LOCK) {
            val array = JSONArray()
            change(getStoredAlarms()).forEach { array.put(it.toJson()) }
            preferences.edit().putString(KEY_ALARMS, array.toString()).apply()
        }
    }

    fun getStoredAlarms(): List<PrayerAlarm> {
        val raw = preferences.getString(KEY_ALARMS, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            List(array.length()) { index -> PrayerAlarm.fromJson(array.getJSONObject(index)) }
        } catch (exception: Exception) {
            Log.e(TAG, "Unable to parse stored prayer alarms", exception)
            emptyList()
        }
    }

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
    }

    fun exactAlarmSettingsIntent(): Intent? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = android.net.Uri.parse("package:${context.packageName}")
            }
        } else {
            null
        }
    }

    companion object {
        private const val TAG = "PrayerAlarmScheduler"
        private const val PREFS_NAME = "solatify_prayer_alarms"
        private const val KEY_ALARMS = "alarms"
        private val STORE_LOCK = Any()
        private const val SHOW_INTENT_OFFSET = 100000
        private const val WATCH_REQUEST_CODE = 99002
        private const val CALL_AGAIN_REQUEST_CODE = 99003
        private const val CALL_AGAIN_AFTER = 11_000L
        private const val MAX_LATE_AGAIN = 60_000L
        private const val SCHEDULE_ROUTE = "/schedule"

        /** Kept where it can be read before the phone is unlocked for the first
         *  time after a restart, so the adhan does not have to wait for that.
         *  Earlier versions kept it in the normal storage. */
        private fun openPreferences(context: Context): SharedPreferences {
            val storage = context.createDeviceProtectedStorageContext()
            if (context.getSystemService(UserManager::class.java).isUserUnlocked) {
                storage.moveSharedPreferencesFrom(context, PREFS_NAME)
            }
            return storage.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        }

        /** By name: before the first unlock Android does not find the activity
         *  that starts the app. */
        fun openAppIntent(context: Context): Intent =
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

        /** Pages of the reminders beside the prayer times. The same list as
         *  notificationRoute in extra_reminder_planner.dart. */
        private val REMINDER_ROUTES = mapOf(
            "zikir_pagi" to "/islamic-content/dhikr",
            "zikir_petang" to "/islamic-content/dhikr",
            "al_kahf" to "/quran/surah/18",
            "khatam" to "/quran",
            "akhir_ramadan" to "/home",
            "puasa_arafah" to "/islamic-content/hijri-calendar",
            "puasa_tasua" to "/islamic-content/hijri-calendar",
            "puasa_asyura" to "/islamic-content/hijri-calendar",
            "puasa_ayyamul_bidh" to "/islamic-content/hijri-calendar",
        )
        const val TRACKER_ROUTE = "/tracker"

        /** Stands before the key of a prayer in the reminder that its time is
         *  about to end. The same as in prayer_ends_planner.dart. */
        const val PRAYER_ENDS_PREFIX = "belum_"
        val OPENABLE_ROUTES = REMINDER_ROUTES.values.toSet() + SCHEDULE_ROUTE + TRACKER_ROUTE

        /** The page that a tap on the notification opens. */
        fun routeFor(prayerKey: String): String = REMINDER_ROUTES[prayerKey]
            ?: if (prayerKey.startsWith(PRAYER_ENDS_PREFIX)) TRACKER_ROUTE else SCHEDULE_ROUTE

        const val ACTION_PRAYER_ALARM = "com.solatify.app.solatify.PRAYER_ALARM"
        const val ACTION_WATCH = "com.solatify.app.solatify.WATCH_ALARMS"
        const val EXTRA_ID = "id"
        const val EXTRA_PRAYER_KEY = "prayerKey"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_SCHEDULED_AT = "scheduledAtMillis"
        const val EXTRA_IS_REMINDER = "isReminder"
        const val EXTRA_SOUND_MODE = "soundMode"
        const val EXTRA_LANGUAGE = "language"
        const val EXTRA_LOG_DATE = "logDate"
        const val EXTRA_ENDS_AT = "endsAtMillis"
    }
}

data class PrayerAlarm(
    val id: Int,
    val prayerKey: String,
    val title: String,
    val body: String,
    val scheduledAtMillis: Long,
    val isReminder: Boolean = false,
    val soundMode: String = "adhan",
    /** "id"/"en" when [title]/[body] are final text from Dart; null for
     *  alarms stored by older versions (the receiver then adds its own
     *  reminder wording). */
    val language: String? = null,
    /** The day in the tracker that a prayer belongs to (yyyy-MM-dd), for the
     *  button "Sudah salat"; null for everything else. */
    val logDate: String? = null,
    /** When the notification has nothing more to say and goes away; 0 for
     *  never. */
    val endsAtMillis: Long = 0L,
) {
    fun toJson(): JSONObject {
        return JSONObject()
            .put("id", id)
            .put("prayerKey", prayerKey)
            .put("title", title)
            .put("body", body)
            .put("scheduledAtMillis", scheduledAtMillis)
            .put("isReminder", isReminder)
            .put("soundMode", soundMode)
            .put("language", language ?: JSONObject.NULL)
            .put("logDate", logDate ?: JSONObject.NULL)
            .put("endsAtMillis", endsAtMillis)
    }

    companion object {
        fun fromJson(json: JSONObject): PrayerAlarm {
            return PrayerAlarm(
                id = json.getInt("id"),
                prayerKey = json.getString("prayerKey"),
                title = json.getString("title"),
                body = json.getString("body"),
                scheduledAtMillis = json.getLong("scheduledAtMillis"),
                isReminder = json.optBoolean("isReminder", false),
                soundMode = json.optString("soundMode", "adhan"),
                language = if (json.isNull("language")) null else json.optString("language"),
                logDate = if (json.isNull("logDate")) null else json.optString("logDate"),
                endsAtMillis = json.optLong("endsAtMillis", 0L),
            )
        }
    }
}
