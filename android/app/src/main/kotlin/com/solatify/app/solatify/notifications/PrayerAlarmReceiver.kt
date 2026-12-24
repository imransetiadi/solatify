package com.solatify.app.solatify.notifications

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.solatify.app.solatify.R
import com.solatify.app.solatify.service.AdhanPlaybackService

class PrayerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != PrayerAlarmScheduler.ACTION_PRAYER_ALARM) return

        val id = intent.getIntExtra(PrayerAlarmScheduler.EXTRA_ID, 0)
        val isReminder = intent.getBooleanExtra(PrayerAlarmScheduler.EXTRA_IS_REMINDER, false)
        val scheduledAt = intent.getLongExtra(PrayerAlarmScheduler.EXTRA_SCHEDULED_AT, 0L)
        val now = System.currentTimeMillis()
        val lateMillis = if (scheduledAt > 0L) now - scheduledAt else 0L
        val endsAt = intent.getLongExtra(PrayerAlarmScheduler.EXTRA_ENDS_AT, 0L)
        val logDate = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_LOG_DATE)
        val hasPrayedButton = logDate != null && PrayedStore.showsButton(context, logDate)

        // Android can deliver an alarm hours late, for example when the clock
        // is corrected after the phone was flat. Every missed prayer would
        // then call the adhan at once, at the wrong time.
        val countsDown = isReminder &&
            intent.getStringExtra(PrayerAlarmScheduler.EXTRA_PRAYER_KEY) in COUNTDOWN_KEYS
        if (lateMillis > (if (countsDown) MAX_LATE_REMINDER else MAX_LATE_NOTIFICATION)) {
            Log.w(TAG, "Dropped prayer alarm id=$id, ${lateMillis / 60_000} minutes late")
            PrayerAlarmScheduler(context).cancel(id)
            return
        }

        // Asks for a prayer before its time ends: not after that, and not on a
        // day without prayers.
        if (endsAt > 0L && (now >= endsAt || !hasPrayedButton)) {
            PrayerAlarmScheduler(context).cancel(id)
            return
        }

        val baseTitle = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_TITLE) ?: "Waktu Salat"
        val baseBody = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_BODY) ?: "Telah masuk waktu salat."
        val prayerKey = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_PRAYER_KEY) ?: "prayer"
        val requestedSoundMode =
            intent.getStringExtra(PrayerAlarmScheduler.EXTRA_SOUND_MODE) ?: SOUND_MODE_ADHAN
        // A reminder comes before the prayer time: it must never sound like
        // the adhan, so in adhan mode it uses the short notification sound.
        val soundMode = when {
            // Still worth knowing, but no longer the moment for the adhan.
            lateMillis > MAX_LATE_SOUND -> SOUND_MODE_SILENT
            isReminder && requestedSoundMode == SOUND_MODE_ADHAN -> SOUND_MODE_BEEP
            else -> requestedSoundMode
        }
        val channelId = channelIdFor(soundMode)
        val language = intent.getStringExtra(PrayerAlarmScheduler.EXTRA_LANGUAGE)
        val isEnglish = language == "en"
        ensureNotificationChannels(context, isEnglish)
        // New alarms carry final, localised text from Dart. Alarms stored by
        // older versions (e.g. restored after a reboot before the app is
        // opened) still get the old reminder wording.
        val title = if (isReminder && language == null) "Pengingat $baseTitle" else baseTitle
        val body = if (isReminder && language == null) "Sebentar lagi: $baseBody" else baseBody

        // The notification holds the button that stops the adhan, so without
        // it there is no adhan either.
        if (!canShow(context, channelId)) {
            Log.w(TAG, "Notifications are off; no prayer notification id=$id")
            PrayerAlarmScheduler(context).cancel(id)
            AdhanPlaybackService.tellEnded()
            return
        }

        // In adhan mode the full adhan is played by AdhanPlaybackService. The
        // adhan channel also has the adhan as its sound (channels cannot be
        // changed once created), so when the service is running the
        // notification itself is posted silently to avoid two overlapping
        // adhans. If the service cannot start, the channel sound still plays.
        // A reminder that rings uses the same service. Its own channel has the
        // short sound, which is heard when the service cannot start.
        val rings = soundMode == AdhanPlaybackService.SOUND_MODE_RING
        val playsInService = (rings || soundMode == SOUND_MODE_ADHAN && !isReminder) &&
            startAdhanPlayback(context, intent, isEnglish, prayerKey)
        if (rings && !playsInService) AdhanPlaybackService.tellEnded()

        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.ic_stat_solatify)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(priorityFor(soundMode))
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(buildContentIntent(context, id, prayerKey, logDate))
            .setOnlyAlertOnce(false)
            .addExtras(Bundle().apply {
                putString("prayerKey", prayerKey)
                putString("soundMode", soundMode)
                putBoolean("isReminder", isReminder)
            })
            .applySoundAndVibration(context, soundMode)

        if (playsInService) {
            val stopAdhan = AdhanPlaybackService.stopIntent(context)
            builder
                .setSilent(true)
                .addAction(
                    NotificationCompat.Action.Builder(
                        R.drawable.ic_stat_solatify,
                        when {
                            rings -> if (isEnglish) "Stop" else "Hentikan"
                            else -> if (isEnglish) "Stop adhan" else "Hentikan adzan"
                        },
                        stopAdhan,
                    )
                        .addExtras(
                            Bundle().apply {
                                putBoolean(AdhanPlaybackService.EXTRA_STOPS_ADHAN, true)
                            },
                        )
                        .build(),
                )
                // Swiping the notification away also stops the adhan.
                .setDeleteIntent(stopAdhan)
        }

        if (endsAt > 0L) builder.setTimeoutAfter(endsAt - now)

        if (hasPrayedButton && logDate != null) {
            val prayer = prayerKey.removePrefix(PrayerAlarmScheduler.PRAYER_ENDS_PREFIX)
            builder.addAction(
                R.drawable.ic_stat_solatify,
                PrayedReceiver.buttonText(isEnglish),
                PrayedReceiver.buttonIntent(context, id, prayer, logDate, isEnglish),
            )
        }

        dismissOldNotifications(context, begunPrayer = prayerKey.takeUnless { isReminder })
        NotificationManagerCompat.from(context).notify(id, builder.build())
        PrayerAlarmScheduler(context).cancel(id)
        Log.d(TAG, "Displayed prayer notification id=$id prayer=$prayerKey soundMode=$soundMode reminder=$isReminder")
    }

    /** False when the user turned off all notifications of the app or this
     *  category, or never allowed them (Android 13+). */
    private fun canShow(context: Context, channelId: String): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        val channel = context.getSystemService(NotificationManager::class.java)
            .getNotificationChannel(channelId)
        return channel?.importance != NotificationManager.IMPORTANCE_NONE
    }

    private fun NotificationCompat.Builder.applySoundAndVibration(
        context: Context,
        soundMode: String,
    ): NotificationCompat.Builder {
        return when (soundMode) {
            SOUND_MODE_SILENT -> setSilent(true).setVibrate(null)
            SOUND_MODE_BEEP, AdhanPlaybackService.SOUND_MODE_RING ->
                setDefaults(NotificationCompat.DEFAULT_SOUND).setVibrate(longArrayOf(0, 180))
            else -> setSound(adhanSoundUri(context)).setVibrate(longArrayOf(0, 700, 300, 700))
        }
    }

    /** Returns false when the OS refused to start the service: with an exception
     *  (e.g. Android 12+ background start limits after an inexact alarm), or
     *  without a word and without a name (Android 9 to 11, when the user or a
     *  battery saver restricts the app in the background). */
    private fun startAdhanPlayback(
        context: Context,
        alarm: Intent,
        isEnglish: Boolean,
        prayerKey: String,
    ): Boolean {
        val serviceIntent = Intent(context, AdhanPlaybackService::class.java)
            .putExtras(alarm)
            .putExtra(AdhanPlaybackService.EXTRA_IS_ENGLISH, isEnglish)
            .putExtra(AdhanPlaybackService.EXTRA_PRAYER_KEY, prayerKey)
        // Android only keeps the phone awake until onReceive returns; the
        // service starts after that.
        context.getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "solatify:adhan")
            .acquire(SERVICE_START_TIMEOUT)
        return try {
            val started = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
            if (started == null) Log.w(TAG, "Android does not start the adhan playback service")
            started != null
        } catch (exception: Exception) {
            Log.e(TAG, "Unable to start adhan playback service", exception)
            false
        }
    }

    private fun buildContentIntent(
        context: Context,
        id: Int,
        prayerKey: String,
        logDate: String?,
    ): PendingIntent {
        val launchIntent = PrayerAlarmScheduler.openAppIntent(context)
        launchIntent.putExtra("route", PrayerAlarmScheduler.routeFor(prayerKey))
        launchIntent.putExtra("prayerKey", prayerKey)
        launchIntent.putExtra(PrayerAlarmScheduler.EXTRA_LOG_DATE, logDate)
        launchIntent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP

        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getActivity(context, id + CONTENT_INTENT_OFFSET, launchIntent, flags)
    }

    companion object {
        private const val TAG = "PrayerAlarmReceiver"
        private const val CONTENT_INTENT_OFFSET = 200000

        private const val MINUTE = 60_000L
        private const val SERVICE_START_TIMEOUT = 10_000L

        /** The adhan still sounds this long after the prayer time. */
        private const val MAX_LATE_SOUND = 15 * MINUTE

        /** A little more than the hour that Android may take without the
         *  permission for exact alarms. */
        private const val MAX_LATE_NOTIFICATION = 65 * MINUTE

        /** Reminders that say how many minutes are left, so they go stale
         *  fast. The others, such as the one for the morning dhikr, do not. */
        private val COUNTDOWN_KEYS = setOf("subuh", "dzuhur", "ashar", "magrib", "isya", "sahur")
        private const val MAX_LATE_REMINDER = 5 * MINUTE
    }
}

const val CHANNEL_ID = "prayer_times_adhan_channel"
const val BEEP_CHANNEL_ID = "prayer_times_beep_channel"
const val SILENT_CHANNEL_ID = "prayer_times_silent_channel"
private const val SOUND_MODE_ADHAN = "adhan"
private const val SOUND_MODE_BEEP = "beep"
private const val SOUND_MODE_SILENT = "silent"
private const val ALMOST_A_DAY = 23 * 60 * 60_000L

/** Reminders of what ends when Fajr begins, and the question about "tomorrow". */
private val UNTIL_FAJR_KEYS = setOf("sahur", "sepertiga_malam", "akhir_ramadan")

/**
 * Takes away the notifications from the same prayer of the day before and
 * older: Android drops new ones of an app that already shows 50. When
 * [begunPrayer] has just begun, also what only counted until then: its "in 10
 * minutes", the question whether the one before is prayed (Android 7 cannot
 * take it away at its time) and, at Fajr, suhoor and the last third of the
 * night.
 */
fun dismissOldNotifications(context: Context, begunPrayer: String? = null) {
    val manager = context.getSystemService(NotificationManager::class.java)
    val yesterday = System.currentTimeMillis() - ALMOST_A_DAY
    manager.activeNotifications
        .filter {
            val shown = it.notification.extras
            val prayerKey = shown.getString("prayerKey") ?: return@filter false
            it.postTime <= yesterday ||
                (prayerKey == begunPrayer && shown.getBoolean("isReminder")) ||
                (begunPrayer != null && prayerKey.startsWith(PrayerAlarmScheduler.PRAYER_ENDS_PREFIX)) ||
                (begunPrayer == "subuh" && prayerKey in UNTIL_FAJR_KEYS)
        }
        .forEach { manager.cancel(it.tag, it.id) }
}

/** Takes away the shown notifications whose prayer key [isOver], but not the one
 *  with the ID [exceptId]. */
fun dismissNotifications(context: Context, exceptId: Int? = null, isOver: (String) -> Boolean) {
    val manager = context.getSystemService(NotificationManager::class.java)
    manager.activeNotifications
        .filter { shown ->
            shown.id != exceptId &&
                shown.notification.extras.getString("prayerKey")?.let(isOver) == true
        }
        .forEach { manager.cancel(it.tag, it.id) }
}

/** Creates the categories that are not there yet. The app does so at its first
 *  start and renames them with its language, so the names here are only for the
 *  unlikely case that an alarm comes before that. */
fun ensureNotificationChannels(context: Context, isEnglish: Boolean) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return

    val alarmAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()
    val notificationAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    val adhanChannel = NotificationChannel(
        CHANNEL_ID,
        if (isEnglish) "Prayer times with the adhan" else "Waktu salat dengan adzan",
        NotificationManager.IMPORTANCE_HIGH,
    ).apply {
        enableVibration(true)
        setSound(adhanSoundUri(context), alarmAttributes)
    }

    val beepChannel = NotificationChannel(
        BEEP_CHANNEL_ID,
        if (isEnglish) "Prayer times and reminders with a short sound" else "Waktu salat dan pengingat dengan bunyi singkat",
        NotificationManager.IMPORTANCE_DEFAULT,
    ).apply {
        enableVibration(true)
        setSound(android.provider.Settings.System.DEFAULT_NOTIFICATION_URI, notificationAttributes)
    }

    val silentChannel = NotificationChannel(
        SILENT_CHANNEL_ID,
        if (isEnglish) "Prayer times without sound" else "Waktu salat tanpa suara",
        NotificationManager.IMPORTANCE_LOW,
    ).apply {
        enableVibration(false)
        setSound(null, null)
    }

    val manager = context.getSystemService(NotificationManager::class.java)
    listOf(adhanChannel, beepChannel, silentChannel)
        .filter { manager.getNotificationChannel(it.id) == null }
        .forEach(manager::createNotificationChannel)
}

fun adhanSoundUri(context: Context): Uri {
    return Uri.parse("android.resource://${context.packageName}/raw/adhan")
}

private fun channelIdFor(soundMode: String): String {
    return when (soundMode) {
        SOUND_MODE_BEEP, AdhanPlaybackService.SOUND_MODE_RING -> BEEP_CHANNEL_ID
        SOUND_MODE_SILENT -> SILENT_CHANNEL_ID
        else -> CHANNEL_ID
    }
}

private fun priorityFor(soundMode: String): Int {
    return when (soundMode) {
        SOUND_MODE_SILENT -> NotificationCompat.PRIORITY_DEFAULT
        SOUND_MODE_BEEP, AdhanPlaybackService.SOUND_MODE_RING -> NotificationCompat.PRIORITY_HIGH
        else -> NotificationCompat.PRIORITY_MAX
    }
}
