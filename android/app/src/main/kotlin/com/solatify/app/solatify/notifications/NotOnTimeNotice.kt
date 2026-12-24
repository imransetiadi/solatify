package com.solatify.app.solatify.notifications

import android.app.PendingIntent
import android.content.Context
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.solatify.app.solatify.R

private const val NOTICE_ID = 99003

/**
 * Says, once and without a sound, that the prayers can come late from now on.
 * A tap opens the app, where Home has the button to the settings page. The
 * texts are those of AdhanProblem.notOnTime in app_localizations.dart.
 */
fun showNotOnTime(context: Context, withAdhan: Boolean, isEnglish: Boolean) {
    ensureNotificationChannels(context, isEnglish)
    val title = when {
        withAdhan && isEnglish -> "The adhan can come late or not sound"
        withAdhan -> "Adzan bisa terlambat atau tidak berbunyi"
        isEnglish -> "Prayer reminders can come late"
        else -> "Pengingat salat bisa terlambat"
    }
    val text = if (isEnglish) {
        "Solatify is not allowed to use exact alarms on this phone. Tap to fix it."
    } else {
        "Solatify tidak diizinkan memakai alarm tepat waktu di HP ini. Ketuk untuk memperbaikinya."
    }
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
                PrayerAlarmScheduler.openAppIntent(context),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            ),
        )
    try {
        NotificationManagerCompat.from(context).notify(NOTICE_ID, notice.build())
    } catch (exception: SecurityException) {
        Log.w("NotOnTimeNotice", "Notifications are off", exception)
    }
}

/** The permission is back. */
fun dismissNotOnTime(context: Context) {
    NotificationManagerCompat.from(context).cancel(NOTICE_ID)
}
