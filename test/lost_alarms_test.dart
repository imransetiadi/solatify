import 'dart:io';

import 'package:flutter/material.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/notifications/domain/entities/adhan_problem.dart';

/// Android 12 deletes all exact alarms when their permission goes. The Kotlin
/// side that finds out cannot run here; these keep its texts and its parts in
/// step.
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
