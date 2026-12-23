package com.solatify.app.solatify.service

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import com.solatify.app.solatify.R
import com.solatify.app.solatify.notifications.PrayerAlarmScheduler

class AdhanPlaybackService : Service() {
    private var mediaPlayer: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())
    private var isEnglish = false
    private var prayerKey: String? = null
    private var focusRequest: AudioFocusRequest? = null

    private val audioManager: AudioManager?
        get() = getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    private val alarmAttributes: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP_ADHAN) {
            PrayerAlarmScheduler(this).doNotCallAgain()
            releasePlayer()
            stopSelf()
            return START_NOT_STICKY
        }

        isEnglish = intent?.getBooleanExtra(EXTRA_IS_ENGLISH, false) ?: false
        try {
            startForeground(PLAYBACK_NOTIFICATION_ID, buildPlaybackNotification())
        } catch (exception: IllegalStateException) {
            // ForegroundServiceStartNotAllowedException, right after a start of
            // the phone. Uncaught it would end the app.
            val again = intent?.extras?.let(PrayerAlarmScheduler(this)::callAgain) ?: false
            Log.w(TAG, "Android allows no adhan now; again=$again", exception)
            stopSelf()
            return START_NOT_STICKY
        }
        // Far north Isha can begin in the same minute as Fajr. One adhan is
        // enough then, and it must be the one with the line of Fajr.
        val nextPrayer = intent?.getStringExtra(EXTRA_PRAYER_KEY)
        if (mediaPlayer != null && prayerKey == FAJR_KEY && nextPrayer != FAJR_KEY) {
            Log.d(TAG, "The adhan for Fajr goes on; none for $nextPrayer")
            return START_NOT_STICKY
        }
        prayerKey = nextPrayer
        playingPrayer = nextPrayer
        playAdhan()
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        playingPrayer = null
        releasePlayer()
        removeStopButtons()
        tickedNotificationId = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun playAdhan() {
        releasePlayer()

        // The alarm volume is the user's choice; it is no longer raised
        // silently when muted. Any failure stops the service instead of
        // crashing the app in the background.
        try {
            startPlayer()
        } catch (exception: Exception) {
            Log.e(TAG, "Unable to play adhan", exception)
            releasePlayer()
            stopSelf()
        }
    }

    /** The prayer notification stays, but there is nothing left to stop. */
    private fun removeStopButtons() {
        val manager = getSystemService(NotificationManager::class.java)
        manager.activeNotifications
            .filter { it.id != PLAYBACK_NOTIFICATION_ID && it.id != tickedNotificationId }
            .filter { it.notification.extras.getString("soundMode") == "adhan" }
            .filter { it.notification.actions.orEmpty().any(::stopsAdhan) }
            .forEach {
                val notification = it.notification
                notification.actions =
                    notification.actions.filterNot(::stopsAdhan).toTypedArray()
                notification.flags = notification.flags or Notification.FLAG_ONLY_ALERT_ONCE
                manager.notify(it.tag, it.id, notification)
            }
    }

    private fun stopsAdhan(action: Notification.Action): Boolean =
        action.extras.getBoolean(EXTRA_STOPS_ADHAN)

    /** Pauses other audio (Quran recitation, music) for the adhan; they may
     *  resume when focus is abandoned after it ends. */
    private fun requestAudioFocus() {
        val manager = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(alarmAttributes)
                .build()
            focusRequest = request
            manager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
    }

    private fun abandonAudioFocus() {
        val manager = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { manager.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            manager.abandonAudioFocus(null)
        }
    }

    /** Also true while the phone rings and for calls over the internet. */
    private fun isInCall(): Boolean = audioManager?.mode in CALL_MODES

    private val stopForCall = object : Runnable {
        override fun run() {
            if (isInCall()) {
                Log.d(TAG, "Adhan stopped for a call")
                stopSelf()
            } else {
                handler.postDelayed(this, CALL_CHECK_INTERVAL)
            }
        }
    }

    private fun startPlayer() {
        if (isInCall()) {
            Log.d(TAG, "No adhan during a call")
            stopSelf()
            return
        }
        // Only the adhan for Fajr says "as-salatu khayrun minan-nawm".
        val recording = if (prayerKey == FAJR_KEY) R.raw.adhan_fajr else R.raw.adhan
        val assetFileDescriptor = resources.openRawResourceFd(recording)
        requestAudioFocus()
        mediaPlayer = MediaPlayer().apply {
            setAudioAttributes(alarmAttributes)
            setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            setDataSource(
                assetFileDescriptor.fileDescriptor,
                assetFileDescriptor.startOffset,
                assetFileDescriptor.length,
            )
            assetFileDescriptor.close()
            setOnCompletionListener {
                stopSelf()
            }
            setOnErrorListener { _, what, extra ->
                Log.e(TAG, "Adhan playback failed what=$what extra=$extra")
                stopSelf()
                true
            }
            prepare()
            start()
            Log.d(TAG, "Adhan playback started: ${resources.getResourceEntryName(recording)}")
        }
        handler.postDelayed(stopForCall, CALL_CHECK_INTERVAL)
    }

    private fun releasePlayer() {
        handler.removeCallbacks(stopForCall)
        mediaPlayer?.run {
            try {
                if (isPlaying) stop()
            } catch (exception: IllegalStateException) {
                Log.w(TAG, "MediaPlayer already stopped", exception)
            }
            release()
        }
        mediaPlayer = null
        abandonAudioFocus()
    }

    private fun buildPlaybackNotification(): Notification {
        ensurePlaybackChannel()
        val stopPendingIntent = stopIntent(this)

        return NotificationCompat.Builder(this, PLAYBACK_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_solatify)
            .setContentTitle("Solatify")
            .setContentText(if (isEnglish) "Adhan is playing" else "Adzan sedang diputar")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setOngoing(true)
            .setSilent(true)
            .addAction(
                R.drawable.ic_stat_solatify,
                if (isEnglish) "Stop" else "Berhenti",
                stopPendingIntent,
            )
            .build()
    }

    private fun ensurePlaybackChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return

        val channel = NotificationChannel(
            PLAYBACK_CHANNEL_ID,
            if (isEnglish) "Adhan that is playing" else "Adzan yang sedang diputar",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = if (isEnglish) "Shows a button to stop the adhan" else "Menampilkan tombol untuk menghentikan adzan"
            setSound(null, null)
            enableVibration(false)
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    companion object {
        /** The prayer whose adhan sounds now. */
        @Volatile
        private var playingPrayer: String? = null

        /** Being replaced, so it must not be shown again without its stop
         *  button. */
        @Volatile
        private var tickedNotificationId: Int? = null

        /** Stops the adhan for [prayerKey], but not one for a later prayer. */
        fun stopForTicked(context: Context, prayerKey: String, notificationId: Int) {
            PrayerAlarmScheduler(context).doNotCallAgain()
            if (playingPrayer != prayerKey) return
            tickedNotificationId = notificationId
            context.stopService(Intent(context, AdhanPlaybackService::class.java))
        }

        /** Stops the adhan; used by the stop action and by dismissing the
         *  prayer notification. */
        fun stopIntent(context: Context): PendingIntent {
            val intent = Intent(context, AdhanPlaybackService::class.java).apply {
                action = ACTION_STOP_ADHAN
            }
            val immutable =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            return PendingIntent.getService(
                context,
                STOP_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or immutable,
            )
        }

        const val EXTRA_IS_ENGLISH = "isEnglish"
        const val EXTRA_PRAYER_KEY = "prayerKey"

        /** Marks the button of a prayer notification that stops the adhan. */
        const val EXTRA_STOPS_ADHAN = "stopsAdhan"
        private const val FAJR_KEY = "subuh"
        private const val TAG = "AdhanPlaybackService"
        private const val ACTION_STOP_ADHAN = "com.solatify.app.solatify.STOP_ADHAN"
        private const val PLAYBACK_CHANNEL_ID = "adhan_playback_service_channel"
        private const val PLAYBACK_NOTIFICATION_ID = 99001
        private const val STOP_REQUEST_CODE = 99002
        private const val CALL_CHECK_INTERVAL = 1_000L
        private val CALL_MODES = setOf(
            AudioManager.MODE_RINGTONE,
            AudioManager.MODE_IN_CALL,
            AudioManager.MODE_IN_COMMUNICATION,
        )
    }
}
