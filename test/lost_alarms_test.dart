import 'dart:io';

import 'package:flutter/material.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/notifications/domain/entities/adhan_problem.dart';

/// No prayer may lose its alarm: Android 12 deletes all exact ones when their
/// permission goes, and the app can be closed while it plans them again. The
/// Kotlin side cannot run here; these keep its texts and its parts in step.
void main() {
  String kotlin(String name) => File(
    'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/'
    '$name.kt',
  ).readAsStringSync();

  test('the notice has the words of the one on Home', () {
    final notice = kotlin('NotOnTimeNotice');
    for (final language in ['id', 'en']) {
      final l = AppLocalizations(Locale(language));
      for (final withAdhan in [true, false]) {
        expect(
          notice,
          contains(
            '"${l.adhanProblemTitle(AdhanProblem.notOnTime, withAdhan: withAdhan)}"',
          ),
        );
      }
      expect(
        notice,
        contains('"${l.adhanProblemReason(AdhanProblem.notOnTime)} '),
      );
    }
  });

  test('a prayer that is planned again keeps its alarm all the time', () {
    final scheduler = kotlin('PrayerAlarmScheduler');
    final beforeSetting = scheduler.substring(
      scheduler.indexOf('fun sync('),
      scheduler.indexOf('for (alarm in wanted)'),
    );
    expect(
      beforeSetting,
      contains('(replacedIds - wantedIds).forEach(::cancelPendingIntent)'),
    );
    expect(
      'cancelPendingIntent'.allMatches(beforeSetting),
      hasLength(1),
      reason:
          'cancelling all first leaves days without an adhan when the '
          'app is closed at that moment',
    );
  });

  test('an app that hangs does not hold up the adhan', () {
    final scheduler = kotlin('PrayerAlarmScheduler');
    final alarmIntent = scheduler.substring(
      scheduler.indexOf('private fun alarmIntent('),
      scheduler.indexOf('private fun buildPendingIntentForId('),
    );
    expect(alarmIntent, contains('FLAG_RECEIVER_FOREGROUND'));
  });

  test('an adhan refused right after a start of the phone calls again', () {
    final service = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/service/'
      'AdhanPlaybackService.kt',
    ).readAsStringSync();
    final start = service.substring(
      service.indexOf('startForeground('),
      service.indexOf('playAdhan()'),
    );
    expect(start, contains('catch (exception: IllegalStateException)'));
    expect(start, contains('::callAgain'));
    expect(kotlin('PrayerAlarmReceiver'), contains('.putExtras(alarm)'));

    final wait = RegExp(
      r'CALL_AGAIN_AFTER = ([\d_]+)L',
    ).firstMatch(kotlin('PrayerAlarmScheduler'))!.group(1)!;
    expect(
      int.parse(wait.replaceAll('_', '')),
      greaterThan(10000),
      reason:
          'Android allows the start of the phone 20 seconds and an alarm 10; '
          'the alarm counts only when it ends later',
    );
  });

  test('every change of the alarms moves the one that watches over them', () {
    final scheduler = kotlin('PrayerAlarmScheduler');
    final sync = scheduler.substring(
      scheduler.indexOf('fun sync('),
      scheduler.indexOf('private fun setAlarm('),
    );
    final cancelAll = scheduler.substring(scheduler.indexOf('fun cancelAll('));
    expect(sync, contains('watchOverAlarms()'));
    expect(
      cancelAll.substring(0, cancelAll.indexOf('\n    }')),
      contains('watchOverAlarms()'),
    );
    // Inexact: an exact one would be deleted with the others.
    expect(
      scheduler,
      contains(
        'alarmManager.setAndAllowWhileIdle('
        'AlarmManager.RTC_WAKEUP, next, watch)',
      ),
    );
    expect(kotlin('PrayerAlarmBootReceiver'), contains('checkAlarms()'));
  });
}
