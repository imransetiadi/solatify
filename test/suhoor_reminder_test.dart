import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';

/// Umm al-Qura: 1 Ramadan 1448 is 8 February 2027, 1 Shawwal is 9 March.
List<PrayerNotificationRequest> _requests(
  DateTime now, {
  int minutes = 45,
  int hijriDayAdjustment = 0,
  int preNotificationMinutes = 0,
  Map<String, bool> enabled = const {},
}) {
  Map<String, DateTime?> day(int offset) {
    DateTime at(int hour, int minute) =>
        DateTime(now.year, now.month, now.day + offset, hour, minute);
    return {
      'subuh': at(4, 38),
      'dzuhur': at(12, 8),
      'ashar': at(15, 20),
      'magrib': at(18, 17),
      'isya': at(19, 28),
    };
  }

  return buildPrayerNotificationRequests(
    today: day(0),
    tomorrow: day(1),
    laterDays: [for (var offset = 2; offset < 6; offset++) day(offset)],
    now: now,
    enabledPrayerNotifications: enabled,
    preNotificationMinutes: preNotificationMinutes,
    suhoorReminderMinutes: minutes,
    hijri: HijriCorrection(days: hijriDayAdjustment),
  );
}

List<DateTime> _suhoor(List<PrayerNotificationRequest> requests) => [
  for (final request in requests)
    if (request.prayerKey == suhoorNotificationKey) request.notificationTime,
];

void main() {
  test('every Ramadan night ahead gets one, others none', () {
    // 5 February: the 8th to the 10th are within the six days.
    expect(_suhoor(_requests(DateTime(2027, 2, 5, 9))), [
      DateTime(2027, 2, 8, 3, 53),
      DateTime(2027, 2, 9, 3, 53),
      DateTime(2027, 2, 10, 3, 53),
    ]);
    // 7 March: only the 8th is left.
    expect(_suhoor(_requests(DateTime(2027, 3, 7, 9))), [
      DateTime(2027, 3, 8, 3, 53),
    ]);
    expect(_suhoor(_requests(DateTime(2026, 12, 22, 9))), isEmpty);
  });

  test('it is off unless chosen', () {
    expect(_suhoor(_requests(DateTime(2027, 2, 20), minutes: 0)), isEmpty);
  });

  test('it follows the Hijri day adjustment', () {
    final nights = _suhoor(
      _requests(DateTime(2027, 2, 5, 9), hijriDayAdjustment: 1),
    );
    expect(nights.first, DateTime(2027, 2, 9, 3, 53));
  });

  test('a time already past is skipped', () {
    final nights = _suhoor(_requests(DateTime(2027, 2, 20, 4)));
    expect(nights.first, DateTime(2027, 2, 21, 3, 53));
  });

  test('it does not depend on the Fajr notification', () {
    final requests = _requests(
      DateTime(2027, 2, 20),
      enabled: {'subuh': false},
    );
    expect(_suhoor(requests), hasLength(6));
    expect(requests.any((r) => r.prayerKey == 'subuh'), isFalse);
  });

  test('it never sounds like the adhan and can always be cancelled', () {
    for (final request in _requests(DateTime(2027, 2, 20))) {
      if (request.prayerKey == suhoorNotificationKey) {
        expect(request.isReminder, isTrue);
      }
      expect(managedPrayerNotificationIds, contains(request.notificationId));
    }
  });

  test('with everything on, the nearest ones fit the limit of iOS', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final requests = _requests(
      DateTime(2027, 2, 20),
      preNotificationMinutes: 10,
    );
    expect(requests, hasLength(maxPendingNotifications));
    expect(_suhoor(requests), hasLength(6));
    expect(
      requests.map((r) => r.notificationId).toSet(),
      hasLength(maxPendingNotifications),
    );
    // Dropped: the last Isha, six days from now, its reminder, and the adhan
    // of the last Maghrib for the notification that the adhan ends.
    expect(requests.last.prayerKey, 'magrib');
  });

  test('the choice is saved, and an unknown value reads as off', () async {
    final dir = Directory.systemTemp.createTempSync('suhoor_reminder_test');
    addTearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });
    Hive.init(dir.path);
    final box = await Hive.openBox<dynamic>('settings');
    const source = SettingsLocalDataSourceImpl();
    expect(source.getSettings().suhoorReminderMinutes, 0);
    await source.updateSuhoorReminderMinutes(60);
    expect(source.getSettings().suhoorReminderMinutes, 60);
    await box.put('suhoor_reminder_minutes', 7);
    expect(source.getSettings().suhoorReminderMinutes, 0);
  });
}
