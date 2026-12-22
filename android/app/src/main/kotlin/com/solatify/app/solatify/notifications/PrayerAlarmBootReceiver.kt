package com.solatify.app.solatify.notifications

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import kotlin.concurrent.thread

/** Android forgets the alarms at a restart and at an update of the app, and
 *  only takes exact ones from the moment the user allows them. */
class PrayerAlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action !in ACTIONS) return

        val pendingResult = goAsync()
        thread {
            try {
                val count = PrayerAlarmScheduler(context).rescheduleStoredAlarms()
                Log.d(TAG, "Rescheduled $count prayer alarms after $action")
            } finally {
                pendingResult.finish()
            }
        }
    }

    companion object {
        private const val TAG = "PrayerAlarmBootReceiver"

        private val ACTIONS = setOf(
            // Before the first unlock, and again after it.
            Intent.ACTION_LOCKED_BOOT_COMPLETED,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED,
        )
    }
}
