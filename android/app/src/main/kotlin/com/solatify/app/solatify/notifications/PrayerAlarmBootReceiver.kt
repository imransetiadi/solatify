package com.solatify.app.solatify.notifications

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import kotlin.concurrent.thread

/** Android forgets the alarms at a restart and at an update of the app, takes
 *  exact ones only from the moment the user allows them, and deletes them when
 *  that permission goes. */
class PrayerAlarmBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action !in ACTIONS && action != PrayerAlarmScheduler.ACTION_WATCH) return

        val scheduler = PrayerAlarmScheduler(context)
        removeSecondSetOfAlarms(context, scheduler.getStoredAlarms())

        val pendingResult = goAsync()
        thread {
            try {
                if (action == PrayerAlarmScheduler.ACTION_WATCH) {
                    scheduler.checkAlarms()
                    return@thread
                }
                val nowExact =
                    action == AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED
                if (nowExact) dismissNotOnTime(context)
                // An inexact alarm may still have been on its way.
                val count = scheduler.rescheduleStoredAlarms(showMissed = nowExact)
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
