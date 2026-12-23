package com.solatify.app.solatify.notifications

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.UserManager
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone

private const val TAG = "SecondSetOfAlarms"
private const val PACKAGE_LIST = "scheduled_notifications"
private const val PACKAGE_RECEIVER =
    "com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"

/**
 * Up to 1.5.0 a start of the app without a window planned every prayer a second
 * time, through flutter_local_notifications. That package sets its list again
 * after each update and restart, so until the app is opened two adhans would
 * sound at once. This cancels what is in [planned] too, also when the package
 * was stopped before it could write its list; a prayer that only the list has,
 * because Android refused the app's own alarm, stays.
 *
 * Call it on the main thread, where the package's receiver works on the list.
 */
fun removeSecondSetOfAlarms(context: Context, planned: List<PrayerAlarm>) {
    // The list cannot be read before the first unlock.
    if (!context.getSystemService(UserManager::class.java).isUserUnlocked) return
    try {
        val preferences = context.getSharedPreferences(PACKAGE_LIST, Context.MODE_PRIVATE)
        val list = JSONArray(preferences.getString(PACKAGE_LIST, null) ?: "[]")
        val prayers = planned.map { it.prayerKey to it.scheduledAtMillis }.toSet()
        val (second, only) = List(list.length(), list::getJSONObject)
            .partition { (it.optString("payload") to timeOf(it)) in prayers }

        val alarmManager = context.getSystemService(AlarmManager::class.java)
        val ids = second.map { it.getInt("id") } + planned.map { it.id }
        val cancelled = (ids.toSet() - only.map { it.getInt("id") }.toSet()).count { id ->
            val alarm = PendingIntent.getBroadcast(
                context,
                id,
                Intent().setClassName(context, PACKAGE_RECEIVER),
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            ) ?: return@count false
            alarmManager.cancel(alarm)
            alarm.cancel()
            true
        }
        if (second.isNotEmpty()) {
            preferences.edit().putString(PACKAGE_LIST, JSONArray(only).toString()).apply()
        }
        Log.d(TAG, "Cancelled $cancelled, kept ${only.size}")
    } catch (exception: Exception) {
        Log.e(TAG, "Unable to remove the second set", exception)
    }
}

private fun timeOf(alarm: JSONObject): Long? {
    val format = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.ROOT)
    format.timeZone = TimeZone.getTimeZone(alarm.optString("timeZoneName"))
    return runCatching { format.parse(alarm.getString("scheduledDateTime"))?.time }.getOrNull()
}
