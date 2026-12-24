package com.solatify.app.solatify.notifications

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.solatify.app.solatify.R
import com.solatify.app.solatify.service.AdhanPlaybackService
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * The button "Sudah salat" on a prayer notification. The tracker itself can
 * only be written by the app, so the prayer waits in [PrayedStore] until the
 * app is opened.
 */
class PrayedReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ACTION_PRAYED) return
        val id = intent.getIntExtra(PrayerAlarmScheduler.EXTRA_ID, 0)
        val prayerKey = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_PRAYER_KEY) ?: return
        val logDate = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_LOG_DATE) ?: return
        val isEnglish = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_LANGUAGE) == "en"

        val isKept = PrayedStore.add(context, prayerKey, logDate)
        AdhanPlaybackService.stopForTicked(context, prayerKey, id)
        if (isKept) {
            // Ticked on the adhan, it is not asked for later; ticked on the
            // question, the adhan in the tray has nothing left to say.
            val question = PrayerAlarmScheduler.PRAYER_ENDS_PREFIX + prayerKey
            PrayerAlarmScheduler(context).cancelPrayerEnds(prayerKey, logDate)
            dismissNotifications(context, exceptId = id) { it == prayerKey || it == question }
        }
        showAnswer(context, id, prayerKey, logDate, isKept, isEnglish)
        Log.d(TAG, "Prayed $prayerKey of $logDate, kept: $isKept")
    }

    /** Takes the place of the prayer notification: for a moment when the tick
     *  is kept. A tap on it opens the tracker, where the tick can be taken back
     *  or set. */
    private fun showAnswer(
        context: Context,
        id: Int,
        prayerKey: String,
        logDate: String,
        isKept: Boolean,
        isEnglish: Boolean,
    ) {
        val manager = NotificationManagerCompat.from(context)
        manager.cancel(id)
        val name = prayerName(prayerKey, isEnglish)
        val title = when {
            isKept -> if (isEnglish) "$name marked done" else "$name ditandai selesai"
            else -> if (isEnglish) "$name not marked yet" else "$name belum tercatat"
        }
        val text = when {
            isKept -> if (isEnglish) "Tap to open the Worship Tracker." else "Ketuk untuk membuka Tracker Ibadah."
            isEnglish ->
                "Your phone may be out of storage. Free up some space, then tick it in the Worship Tracker."
            else ->
                "Mungkin ruang di HP sudah penuh. Kosongkan sedikit, lalu centang di Tracker Ibadah."
        }
        val openTracker = PrayerAlarmScheduler.openAppIntent(context)
            .putExtra("route", PrayerAlarmScheduler.TRACKER_ROUTE)
            .putExtra(PrayerAlarmScheduler.EXTRA_LOG_DATE, logDate)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val notification = NotificationCompat.Builder(context, SILENT_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_solatify)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(NotificationCompat.BigTextStyle().bigText(text))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(
                PendingIntent.getActivity(
                    context,
                    TICKED_REQUEST_CODE,
                    openTracker,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        if (isKept) notification.setTimeoutAfter(TICKED_SHOWN_FOR)
        try {
            manager.notify(id, notification.build())
        } catch (exception: SecurityException) {
            // Notifications were turned off in the meantime.
            Log.w(TAG, "Could not show whether $prayerKey is ticked", exception)
        }
    }

    companion object {
        private const val TAG = "PrayedReceiver"
        private const val ACTION_PRAYED = "com.solatify.app.solatify.PRAYED"
        private const val REQUEST_CODE_OFFSET = 300000
        private const val TICKED_REQUEST_CODE = 299999
        private const val TICKED_SHOWN_FOR = 10_000L

        fun buttonText(isEnglish: Boolean): String = if (isEnglish) "I've prayed" else "Sudah salat"

        fun buttonIntent(
            context: Context,
            id: Int,
            prayerKey: String,
            logDate: String,
            isEnglish: Boolean,
        ): PendingIntent = PendingIntent.getBroadcast(
            context,
            id + REQUEST_CODE_OFFSET,
            Intent(context, PrayedReceiver::class.java)
                .setAction(ACTION_PRAYED)
                .putExtra(PrayerAlarmScheduler.EXTRA_ID, id)
                .putExtra(PrayerAlarmScheduler.EXTRA_PRAYER_KEY, prayerKey)
                .putExtra(PrayerAlarmScheduler.EXTRA_LOG_DATE, logDate)
                .putExtra(PrayerAlarmScheduler.EXTRA_LANGUAGE, if (isEnglish) "en" else "id"),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        /** The names of prayerName in app_localizations.dart. */
        private fun prayerName(prayerKey: String, isEnglish: Boolean): String = when (prayerKey) {
            "subuh" -> if (isEnglish) "Fajr" else "Subuh"
            "dzuhur" -> if (isEnglish) "Dhuhr" else "Dzuhur"
            "ashar" -> if (isEnglish) "Asr" else "Ashar"
            "magrib" -> if (isEnglish) "Maghrib" else "Magrib"
            "isya" -> if (isEnglish) "Isha" else "Isya"
            else -> prayerKey
        }
    }
}

/** Prayers ticked on a notification that the app has not put in the tracker
 *  yet. Kept, like the alarms, where it can be read before the first unlock. */
object PrayedStore {
    private const val TAG = "PrayedStore"
    private const val PREFS_NAME = "solatify_prayed"
    private const val KEY_PRAYED = "prayed"
    private const val KEY_HIDDEN_THROUGH = "hiddenThrough"
    private const val DAY = "logDate"
    private const val PRAYER = "prayerKey"

    /** Called on the main thread, so that an open app can fill in its tracker
     *  at once. */
    var onAdded: (() -> Unit)? = null

    private fun preferences(context: Context) = context.createDeviceProtectedStorageContext()
        .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** Returns whether it is kept: a phone that is full cannot store it. */
    @Synchronized
    fun add(context: Context, prayerKey: String, logDate: String): Boolean {
        val prayed = read(context).put(JSONObject().put(PRAYER, prayerKey).put(DAY, logDate))
        // Written at once: the process may end as soon as the receiver returns.
        val isKept = preferences(context).edit().putString(KEY_PRAYED, prayed.toString()).commit()
        onAdded?.invoke()
        return isKept
    }

    /** The prayers that wait for the tracker, oldest first. */
    @Synchronized
    fun waiting(context: Context): List<Map<String, String>> {
        val prayed = read(context)
        return List(prayed.length()) {
            val tick = prayed.getJSONObject(it)
            mapOf(PRAYER to tick.getString(PRAYER), DAY to tick.getString(DAY))
        }
    }

    /** The [count] oldest ones are in the tracker now. */
    @Synchronized
    fun forget(context: Context, count: Int) {
        val prayed = read(context)
        repeat(minOf(count, prayed.length())) { prayed.remove(0) }
        preferences(context).edit().putString(KEY_PRAYED, prayed.toString()).apply()
    }

    private fun read(context: Context): JSONArray = try {
        JSONArray(preferences(context).getString(KEY_PRAYED, null) ?: "[]")
    } catch (exception: JSONException) {
        Log.e(TAG, "Unable to read the ticked prayers", exception)
        JSONArray()
    }

    /** No button up to and including this day (yyyy-MM-dd): the user marked it
     *  as a day without prayers. */
    fun hideButtonThrough(context: Context, day: String?) {
        preferences(context).edit().putString(KEY_HIDDEN_THROUGH, day).apply()
    }

    fun showsButton(context: Context, logDate: String): Boolean {
        val hiddenThrough = preferences(context).getString(KEY_HIDDEN_THROUGH, null) ?: return true
        return logDate > hiddenThrough
    }
}
