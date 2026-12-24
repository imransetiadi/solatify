package com.solatify.app.solatify.notifications

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.solatify.app.solatify.R
import java.util.TimeZone

private const val NOTICE_ID = 99004
private const val PREFS_NAME = "solatify_place_of_prayers"
private const val KEY_CITY = "city"
private const val KEY_ZONE = "zone"
private const val KEY_TOLD_IN = "toldInZone"

/**
 * After a flight the phone takes the clock of the new place, which Android
 * tells while the app is closed too. The adhan is still planned for the old
 * place then, and can sound in the middle of the night.
 */
class PhoneZoneReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_TIMEZONE_CHANGED) tellOfOtherZone(context)
    }
}

/** Keeps the place that the planned prayers are for. */
fun notePlaceOfPrayers(context: Context, city: String, zone: String) {
    openStore(context).edit().putString(KEY_CITY, city).putString(KEY_ZONE, zone).apply()
    if (isOnClockOf(zone)) forgetOtherZone(context)
}

fun dismissOtherZone(context: Context) {
    NotificationManagerCompat.from(context).cancel(NOTICE_ID)
}

/**
 * Says so once in each new time zone, without a sound. It changes nothing: a
 * tap opens Home, which has a card to choose a city or to keep this one. The
 * texts are those of that card, see otherZoneTitle in app_localizations.dart.
 */
private fun tellOfOtherZone(context: Context) {
    val store = openStore(context)
    val city = store.getString(KEY_CITY, null) ?: return
    val zone = store.getString(KEY_ZONE, null) ?: return
    if (isOnClockOf(zone)) {
        forgetOtherZone(context)
        return
    }
    val phoneZone = TimeZone.getDefault().id
    if (store.getString(KEY_TOLD_IN, null) == phoneZone) return

    val now = System.currentTimeMillis()
    val next = PrayerAlarmScheduler(context).getStoredAlarms()
        .firstOrNull { it.scheduledAtMillis > now && !it.isReminder } ?: return
    store.edit().putString(KEY_TOLD_IN, phoneZone).apply()

    val isEnglish = next.language == "en"
    ensureNotificationChannels(context, isEnglish)
    val title = if (isEnglish) {
        "Your phone is in another time zone"
    } else {
        "HP-mu ada di zona waktu lain"
    }
    val text = if (isEnglish) {
        "The prayer times and the adhan still follow $city. Tap to choose your city."
    } else {
        "Jadwal salat dan adzan masih mengikuti $city. Ketuk untuk memilih kotamu."
    }
    val openHome = PrayerAlarmScheduler.openAppIntent(context).putExtra("route", "/home")
    val notice = NotificationCompat.Builder(context, SILENT_CHANNEL_ID)
        .setSmallIcon(R.drawable.ic_stat_solatify)
        .setContentTitle(title)
        .setContentText(text)
        .setStyle(NotificationCompat.BigTextStyle().bigText(text))
        .setAutoCancel(true)
        .setContentIntent(
            PendingIntent.getActivity(
                context,
                NOTICE_ID,
                openHome,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    try {
        NotificationManagerCompat.from(context).notify(NOTICE_ID, notice.build())
    } catch (exception: SecurityException) {
        Log.w("OtherZoneNotice", "Notifications are off", exception)
    }
}

/** Back on the clock of the place: the next journey is told of again. */
private fun forgetOtherZone(context: Context) {
    openStore(context).edit().remove(KEY_TOLD_IN).apply()
    dismissOtherZone(context)
}

/** Also true for a zone that this Android does not know. */
private fun isOnClockOf(zone: String): Boolean {
    val place = TimeZone.getTimeZone(zone)
    val now = System.currentTimeMillis()
    return place.id != zone || place.getOffset(now) == TimeZone.getDefault().getOffset(now)
}

/** Can be read before the first unlock after a restart, like the alarms. */
private fun openStore(context: Context): SharedPreferences =
    context.createDeviceProtectedStorageContext()
        .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
