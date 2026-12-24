import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_widget/domain/android_prayer_widget_service.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sync sends compact prayer widget payload to Android', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidPrayerWidgetService.channel, (
          call,
        ) async {
          calls.add(call);
          return true;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AndroidPrayerWidgetService.channel, null);
    });

    final service = AndroidPrayerWidgetService();
    final synced = await service.sync(
      const PrayerWidgetPayload(
        nextPrayerName: 'Magrib',
        nextPrayerTimeLabel: '18:04',
        countdownLabel: '00:12:30',
        locationLabel: 'Jakarta',
        hijriLabel: '12 Dzulhijjah 1447 H',
        schedule: 'Magrib|1700000000000|18:04',
        days: '1699981200000|11 Rajab 1448 H',
        countdownFormat: '%s lagi',
        expiredLabel: 'Buka Solatify untuk memperbarui jadwal',
      ),
    );

    expect(synced, isTrue);
    expect(calls.single.method, 'syncPrayerWidget');
    expect(calls.single.arguments, {
      'nextPrayerName': 'Magrib',
      'nextPrayerTimeLabel': '18:04',
      'countdownLabel': '00:12:30',
      'locationLabel': 'Jakarta',
      'hijriLabel': '12 Dzulhijjah 1447 H',
      'schedule': 'Magrib|1700000000000|18:04',
      'days': '1699981200000|11 Rajab 1448 H',
      'countdownFormat': '%s lagi',
      'expiredLabel': 'Buka Solatify untuk memperbarui jadwal',
    });
  });

  test('Android widget stops showing an old prayer once times run out', () {
    const dir = 'android/app/src/main/kotlin/com/solatify/app/solatify/widget';
    final store = File('$dir/PrayerWidgetStore.kt').readAsStringSync();
    final provider = File('$dir/PrayerWidgetProvider.kt').readAsStringSync();

    // The keys the app sends are the keys the widget reads.
    expect(store, contains('EXPIRED_LABEL = "expiredLabel"'));
    expect(store, contains('DAYS = "days"'));
    expect(store, contains('COUNTDOWN_FORMAT = "countdownFormat"'));
    expect(provider, contains('data.expiredLabel.isNotEmpty()'));
  });

  test('Android widget leaves out AM and PM where they do not fit', () {
    const dir = 'android/app/src/main/kotlin/com/solatify/app/solatify/widget';
    final store = File('$dir/PrayerWidgetStore.kt').readAsStringSync();
    final provider = File('$dir/PrayerWidgetProvider.kt').readAsStringSync();

    // The space that the app writes in front of them (see clock_time.dart).
    expect(store, contains(r"timeLabel.substringBefore('\u00A0')"));
    expect(provider, contains('SLOT_TIME_IDS[index], slot.shortTimeLabel'));
    expect(provider, contains('else next.shortTimeLabel'));
  });

  test('Android widget is redrawn after the clock or timezone changes', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('android.intent.action.TIME_SET'));
    expect(manifest, contains('android.intent.action.TIMEZONE_CHANGED'));
  });

  test('Android widget moves on by its own alarm and lets the phone sleep', () {
    const main = 'android/app/src/main';
    const code = '$main/kotlin/com/solatify/app/solatify';
    final info = File(
      '$main/res/xml/prayer_widget_info.xml',
    ).readAsStringSync();
    final provider = File(
      '$code/widget/PrayerWidgetProvider.kt',
    ).readAsStringSync();
    final scheduler = File(
      '$code/notifications/PrayerAlarmScheduler.kt',
    ).readAsStringSync();

    // Each update by Android wakes the phone: not more than a few a day.
    final period = RegExp(
      r'updatePeriodMillis="(\d+)"',
    ).firstMatch(info)!.group(1)!;
    expect(
      Duration(milliseconds: int.parse(period)),
      greaterThanOrEqualTo(const Duration(hours: 6)),
    );
    // Its own alarm is on time, but does not wake the phone.
    expect(
      provider,
      contains('setExactAndAllowWhileIdle(AlarmManager.RTC, triggerAt'),
    );
    expect(provider, isNot(contains('RTC_WAKEUP')));
    // Android deletes that alarm together with the permission.
    expect(
      scheduler.split('fun checkAlarms()').last,
      contains('PrayerWidgetStore.refreshWidgets(context)'),
    );
  });

  test('encodes each day with the moment it starts and its Hijri date', () {
    final start = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    expect(
      encodePrayerWidgetDays([
        PrayerWidgetDay(start: start, hijriLabel: '13 Rajab 1448 H'),
        PrayerWidgetDay(
          start: start.add(const Duration(days: 1)),
          hijriLabel: '14 Rajab 1448 H',
        ),
      ]),
      '1700000000000|13 Rajab 1448 H;1700086400000|14 Rajab 1448 H',
    );
  });

  test('sync returns false when Android channel fails', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidPrayerWidgetService.channel, (
          call,
        ) async {
          throw PlatformException(code: 'widget_error');
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(AndroidPrayerWidgetService.channel, null);
    });

    final service = AndroidPrayerWidgetService();
    final synced = await service.sync(PrayerWidgetPayload.empty());

    expect(synced, isFalse);
  });
}
