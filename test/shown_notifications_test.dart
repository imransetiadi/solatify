import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';

/// Which notifications Android takes out of the tray by itself. The Kotlin
/// side cannot run here; these keep it in step with the app.
void main() {
  String kotlin(String name) => File(
    'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/'
    '$name.kt',
  ).readAsStringSync();

  test('planning again leaves the prayer that has just begun in the tray', () {
    // "Tomorrow's Fajr" of yesterday is the one shown today, and tomorrow has
    // the same id: an id says nothing about how old a notification is.
    final scheduler = kotlin('PrayerAlarmScheduler');
    expect(scheduler, contains('dismissOldNotifications(context)'));
    expect(scheduler, isNot(contains('activeNotifications')));
  });

  test('the reminders that end at Fajr go when it begins', () {
    final keys = RegExp(
      r'UNTIL_FAJR_KEYS = setOf\(([^)]*)\)',
    ).firstMatch(kotlin('PrayerAlarmReceiver'))![1]!;
    expect(
      {for (final key in RegExp(r'"(\w+)"').allMatches(keys)) key[1]},
      {suhoorNotificationKey, lastThirdKey, ramadanEndKey},
    );
    expect(prayerNotificationKeys.first, 'subuh');
    expect(
      kotlin('PrayerAlarmReceiver'),
      contains('begunPrayer == "subuh" && prayerKey in UNTIL_FAJR_KEYS'),
    );
  });
}
