package com.solatify.app.solatify

import com.solatify.app.solatify.backup.FileOpener
import com.solatify.app.solatify.backup.FileSaver
import com.solatify.app.solatify.backup.LateAnswer
import com.solatify.app.solatify.notifications.PrayedStore
import com.solatify.app.solatify.notifications.PrayerAlarm
import com.solatify.app.solatify.notifications.PrayerAlarmScheduler
import com.solatify.app.solatify.notifications.dismissNotifications
import com.solatify.app.solatify.notifications.dismissOtherZone
import com.solatify.app.solatify.notifications.notePlaceOfPrayers
import com.solatify.app.solatify.qibla.CompassStreamHandler
import com.solatify.app.solatify.service.AdhanPlaybackService
import com.solatify.app.solatify.widget.PrayerWidgetStore
import android.app.ActivityManager
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.text.format.DateFormat
import android.view.Surface
import android.view.View
import android.view.accessibility.AccessibilityManager
import com.ryanheise.audioservice.AudioServiceActivity
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

// AudioServiceActivity (a FlutterActivity) lets just_audio_background keep
// Quran recitation playing in the background with media controls.
class MainActivity : AudioServiceActivity() {
    /** While this activity starts and the app itself was not ended. */
    private var isStillRunning = false

    override fun onCreate(savedInstanceState: Bundle?) {
        if (savedInstanceState != null) {
            // Android had ended the app in the background. It opens on the page
            // where it was (see start_page.dart), not on the one that its first
            // intent asked for back then. New intents come through onNewIntent.
            intent = Intent(Intent.ACTION_MAIN)
        }
        isStillRunning = AudioServicePlugin.getFlutterEngineId()
            .let(FlutterEngineCache.getInstance()::contains)
        stopRingingFor(intent)
        super.onCreate(savedInstanceState)
        isStillRunning = false
        // From Android 15 on this colour is not drawn. But while an app names
        // none, Android goes by the phone's theme: on a light phone it forces
        // dark navigation buttons, unreadable when the app itself is dark.
        // Flutter leaves the colour alone there, so it is named here.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
            @Suppress("DEPRECATION")
            window.navigationBarColor = Color.TRANSPARENT
        }
    }

    /** A second window of the app took over what draws it. */
    private var isReplaced = false

    override fun detachFromFlutterEngine() {
        super.detachFromFlutterEngine()
        isReplaced = true
    }

    /** Whoever comes back to the first window would find it white for good. */
    override fun onStart() {
        super.onStart()
        if (isReplaced) recreate()
    }

    private var uses24Hours: Boolean? = null

    /**
     * Flutter hears of 12 or 24 hours when it starts, but not when the person
     * changes it later in Android's settings.
     */
    override fun onResume() {
        val now = DateFormat.is24HourFormat(this)
        if (uses24Hours != null && uses24Hours != now) {
            findViewById<View>(FLUTTER_VIEW_ID)
                ?.dispatchConfigurationChanged(resources.configuration)
        }
        uses24Hours = now
        // Home says the same.
        dismissOtherZone(this)
        super.onResume()
    }

    /** An app that still runs knows its page better than Android does. */
    override fun shouldRestoreAndSaveState(): Boolean =
        !isStillRunning && super.shouldRestoreAndSaveState()

    /**
     * Android's setting "Time to take action" in milliseconds, 0 when it is
     * left to the app.
     */
    private fun timeToAct(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return 0
        return getSystemService(AccessibilityManager::class.java)?.getRecommendedTimeoutMillis(
            0,
            AccessibilityManager.FLAG_CONTENT_TEXT or AccessibilityManager.FLAG_CONTENT_CONTROLS,
        ) ?: 0
    }

    private fun screenRotation(): Int {
        val screen = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        }
        return screen?.rotation ?: Surface.ROTATION_0
    }

    /**
     * The widget and the notifications open a page with a "route" extra.
     * Flutter itself ignores that extra when the intent does not come from an
     * activity of this app, because any app could send it. So only the pages
     * that are meant to be opened this way are accepted.
     */
    private fun routeOf(intent: Intent?): String? {
        val route = intent?.getStringExtra("route")
            ?.takeIf { it in PrayerAlarmScheduler.OPENABLE_ROUTES }
        val day = intent?.getStringExtra(PrayerAlarmScheduler.EXTRA_LOG_DATE)
            ?.takeIf { DAY.matches(it) }
        // As trackerOn in app_routes.dart writes it.
        return if (route == PrayerAlarmScheduler.TRACKER_ROUTE && day != null) "$route?day=$day" else route
    }

    /** Who opens the notification of the suhoor reminder is awake. */
    private fun stopRingingFor(intent: Intent?) {
        if (intent?.getStringExtra("prayerKey") == AdhanPlaybackService.SUHOOR_KEY) {
            AdhanPlaybackService.stopRinging(this)
        }
    }

    override fun getInitialRoute(): String? = routeOf(intent) ?: super.getInitialRoute()

    /**
     * The page of the last intent that did not start this activity. Android
     * also calls onNewIntent when it had stopped the app in the background
     * and starts it again; Flutter is then not ready for the pushed route,
     * so the app asks for it with "takeOpenedRoute" before its first page.
     */
    private var openedRoute: String? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        stopRingingFor(intent)
        routeOf(intent)?.let {
            openedRoute = it
            flutterEngine?.navigationChannel?.pushRouteInformation(it)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val scheduler = PrayerAlarmScheduler(applicationContext)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "solatify/compass",
        ).setStreamHandler(CompassStreamHandler(applicationContext, ::screenRotation))

        val prayerAlarms = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "solatify/android_prayer_alarms",
        )
        PrayedStore.onAdded = { prayerAlarms.invokeMethod("prayed", null) }
        prayerAlarms.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeOpenedRoute" -> {
                    result.success(openedRoute)
                    openedRoute = null
                }

                "schedulePrayerAlarm" -> {
                    val alarm = prayerAlarmOf(call.arguments)
                    if (alarm == null) {
                        result.error("invalid_arguments", "Missing prayer alarm fields", null)
                        return@setMethodCallHandler
                    }
                    answerLater(result) { scheduler.schedule(alarm) }
                }

                "ringNow" -> {
                    val alarm = prayerAlarmOf(call.arguments)
                    if (alarm == null) {
                        result.error("invalid_arguments", "Missing prayer alarm fields", null)
                        return@setMethodCallHandler
                    }
                    AdhanPlaybackService.whenEnded { result.success(null) }
                    scheduler.showNow(alarm)
                }

                "stopRinging" -> {
                    AdhanPlaybackService.stopRinging(applicationContext)
                    result.success(null)
                }

                "syncPrayerAlarms" -> {
                    val cancelIds = call.argument<List<Int>>("cancelIds").orEmpty()
                    val alarms = call.argument<List<Any?>>("alarms").orEmpty().map(::prayerAlarmOf)
                    if (alarms.any { it == null }) {
                        result.error("invalid_arguments", "Missing prayer alarm fields", null)
                        return@setMethodCallHandler
                    }
                    val city = call.argument<String>("city")
                    val zone = call.argument<String>("timezone")
                    answerLater(result) {
                        if (city != null && zone != null) {
                            notePlaceOfPrayers(applicationContext, city, zone)
                        }
                        scheduler.sync(cancelIds, alarms.filterNotNull())
                    }
                }

                "cancelPrayerAlarm" -> {
                    val id = call.argument<Int>("id")
                    if (id == null) {
                        result.error("invalid_arguments", "Missing alarm id", null)
                        return@setMethodCallHandler
                    }
                    answerLater(result) {
                        scheduler.cancel(id)
                        null
                    }
                }

                "cancelAllPrayerAlarms" -> answerLater(result) {
                    scheduler.cancelAll()
                    null
                }

                "getPendingPrayerAlarmIds" -> answerLater(result) { scheduler.getPendingIds() }

                "waitingPrayed" -> result.success(PrayedStore.waiting(applicationContext))

                "forgetPrayed" -> {
                    PrayedStore.forget(applicationContext, call.argument<Int>("count") ?: 0)
                    result.success(null)
                }

                "removePrayerEndsReminders" -> {
                    val except = call.argument<List<String>>("except").orEmpty()
                    dismissNotifications(applicationContext) { prayerKey ->
                        prayerKey.startsWith(PrayerAlarmScheduler.PRAYER_ENDS_PREFIX) &&
                            prayerKey !in except
                    }
                    result.success(null)
                }

                "hidePrayedButtonThrough" -> {
                    PrayedStore.hideButtonThrough(applicationContext, call.argument<String>("day"))
                    result.success(null)
                }

                "canScheduleExactAlarms" -> {
                    result.success(scheduler.canScheduleExactAlarms())
                }

                "openExactAlarmSettings" -> {
                    val intent = scheduler.exactAlarmSettingsIntent()
                    if (intent == null) {
                        result.success(false)
                    } else {
                        startActivity(intent)
                        result.success(true)
                    }
                }

                "adhanProblem" -> result.success(adhanProblem())

                "openSoundSettings" -> result.success(openSoundSettings())

                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBatteryOptimizations())
                }

                "openBatteryOptimizationSettings" -> {
                    result.success(openBatteryOptimizationSettings())
                }

                "openNotificationSettings" -> {
                    result.success(openNotificationSettings())
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "solatify/android_device",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "describe" ->
                    result.success("Android ${Build.VERSION.RELEASE}, ${Build.MANUFACTURER} ${Build.MODEL}")

                "sdk" -> result.success(Build.VERSION.SDK_INT)

                "timeToAct" -> result.success(timeToAct())

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "solatify/android_files",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "save" -> {
                    val name = call.argument<String>("name")
                    val type = call.argument<String>("type")
                    val contents = call.argument<String>("contents")
                    if (name == null || type == null || contents == null) {
                        result.error("invalid_arguments", "Missing file fields", null)
                        return@setMethodCallHandler
                    }
                    FileSaver.save(this, name, type, contents, result)
                }

                "open" ->
                    FileOpener.open(this, call.argument<List<String>>("types").orEmpty(), result)

                "takeLateAnswer" -> LateAnswer.take(result)

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "solatify/android_prayer_widget",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "syncPrayerWidget" -> {
                    @Suppress("UNCHECKED_CAST")
                    val payload = call.arguments as? Map<String, String>
                    if (payload == null) {
                        result.error("invalid_arguments", "Missing prayer widget payload", null)
                        return@setMethodCallHandler
                    }
                    PrayerWidgetStore.save(applicationContext, payload)
                    PrayerWidgetStore.refreshWidgets(applicationContext)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (FileSaver.onActivityResult(this, requestCode, resultCode, data)) return
        if (FileOpener.onActivityResult(this, requestCode, resultCode, data)) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        PrayedStore.onAdded = null
        AdhanPlaybackService.whenEnded(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** Works on the list of alarms one call after the other, off the main
     *  thread, which also draws the app. */
    private fun answerLater(result: MethodChannel.Result, work: () -> Any?) {
        alarmExecutor.execute {
            try {
                val answer = work()
                runOnUiThread { result.success(answer) }
            } catch (exception: Exception) {
                runOnUiThread { result.error("prayer_alarms_failed", exception.message, null) }
            }
        }
    }

    private fun prayerAlarmOf(arguments: Any?): PrayerAlarm? {
        val fields = arguments as? Map<*, *> ?: return null
        return PrayerAlarm(
            id = fields["id"] as? Int ?: return null,
            prayerKey = fields["prayerKey"] as? String ?: return null,
            title = fields["title"] as? String ?: return null,
            body = fields["body"] as? String ?: return null,
            scheduledAtMillis = fields["scheduledAtMillis"] as? Long ?: return null,
            isReminder = fields["isReminder"] as? Boolean ?: false,
            soundMode = fields["soundMode"] as? String ?: "adhan",
            language = fields["language"] as? String,
            logDate = fields["logDate"] as? String,
            endsAtMillis = fields["endsAtMillis"] as? Long ?: 0L,
        )
    }

    /** What keeps the user from hearing the whole adhan although its alarm and
     *  its notification are allowed; null when nothing does. */
    private fun adhanProblem(): String? {
        // Android 9 to 11 do not start the service of the adhan at all while
        // the app is restricted in the background; its notification sounds.
        // Android 12 and 13 start it after an exact alarm, but not as a
        // foreground service, and stop it after about a minute. From Android
        // 14 on the alarm of a clock is an exception to that.
        val isRestricted = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            getSystemService(ActivityManager::class.java).isBackgroundRestricted
        return when {
            isTotalSilence() -> "totalSilence"
            isRestricted && Build.VERSION.SDK_INT < Build.VERSION_CODES.S -> "byNotification"
            getSystemService(AudioManager::class.java)
                .getStreamVolume(AudioManager.STREAM_ALARM) == 0 -> "alarmVolumeZero"
            isRestricted && Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE -> "cutShort"
            else -> null
        }
    }

    /** The strictest kind of "Do not disturb". It mutes alarms as well. */
    private fun isTotalSilence(): Boolean =
        getSystemService(NotificationManager::class.java).currentInterruptionFilter ==
            NotificationManager.INTERRUPTION_FILTER_NONE

    /** Opens what makes the alarms audible again. */
    private fun openSoundSettings(): Boolean {
        val page = when {
            isTotalSilence() -> ZEN_MODE_SETTINGS
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q -> Settings.Panel.ACTION_VOLUME
            else -> Settings.ACTION_SOUND_SETTINGS
        }
        return listOf(page, Settings.ACTION_SOUND_SETTINGS).any {
            try {
                startActivity(Intent(it))
                true
            } catch (exception: ActivityNotFoundException) {
                false
            }
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
        return powerManager.isIgnoringBatteryOptimizations(packageName)
    }

    private fun openBatteryOptimizationSettings(): Boolean {
        return try {
            // The app's details page holds "App battery usage → Unrestricted",
            // which is what the in-app hint asks for. The direct
            // ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS prompt needs a
            // permission Google Play restricts, and prayer alarms already use
            // setAlarmClock, which Doze does not delay.
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
            true
        } catch (exception: Exception) {
            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(fallback)
            true
        }
    }

    private fun openNotificationSettings(): Boolean {
        return try {
            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
            }
            startActivity(intent)
            true
        } catch (exception: Exception) {
            val fallback = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(fallback)
            true
        }
    }

    private companion object {
        /** Lives as long as the process: the alarms still have to be written
         *  when the activity is closed right after a change. */
        val alarmExecutor = Executors.newSingleThreadExecutor()

        /** A day of the tracker, yyyy-MM-dd. */
        val DAY = Regex("\\d{4}-\\d{2}-\\d{2}")

        /** The page of "Do not disturb". Android has it since 6.0 but gives
         *  it no public name; [openSoundSettings] has another one ready. */
        const val ZEN_MODE_SETTINGS = "android.settings.ZEN_MODE_SETTINGS"
    }
}
