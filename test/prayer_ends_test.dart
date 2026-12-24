import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_ends_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/services/night_times.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _plugin = MethodChannel('dexterous.com/flutter/local_notifications');
const _alarms = MethodChannel('solatify/android_prayer_alarms');

DateTime _at(int day, int hour, [int minute = 0]) =>
    DateTime(2027, 1, day, hour, minute);

Map<String, DateTime?> _times(int day) => {
  'subuh': _at(day, 4),
  'dzuhur': _at(day, 11, 50),
  'ashar': _at(day, 15, 14),
  'magrib': _at(day, 18),
  'isya': _at(day, 19, 16),
};

DateTime? _sunrise(Map<String, DateTime?> times) {
  final fajr = times['subuh']!;
  return DateTime(fajr.year, fajr.month, fajr.day, 5, 25);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  group('when the reminder comes', () {
    final windows = prayerWindows(
      yesterday: _times(4),
      days: [_times(5), _times(6)],
      sunriseOf: _sunrise,
    );
    Map<String, DateTime> plan({
      List<PrayerWindow>? of,
      int minutes = 30,
      DateTime? now,
    }) => {
      for (final request in buildPrayerEndsRequests(
        windows: of ?? windows,
        now: now ?? _at(5, 0),
        minutesBefore: minutes,
      ))
        '${request.notificationId}': request.notificationTime,
    };

    test('before sunrise, the next prayer or the middle of the night', () {
      expect(plan(), {
        '9001': _at(5, 4, 55),
        '9002': _at(5, 14, 44),
        '9003': _at(5, 17, 30),
        '9004': _at(5, 18, 46),
        // Halfway between 18:00 and 04:00 it is 23:00.
        '9005': _at(5, 22, 30),
        // Its middle of the night needs the day after.
        '9011': _at(6, 4, 55),
        '9012': _at(6, 14, 44),
        '9013': _at(6, 17, 30),
        '9014': _at(6, 18, 46),
      });
    });

    test('of a short time halfway, not right after the adhan', () {
      final times = plan(minutes: 60);
      expect(times['9002'], _at(5, 14, 14));
      // From 18:00 until 19:16.
      expect(times['9004'], _at(5, 18, 38));
    });

    test('not when that moment has passed', () {
      expect(plan(now: _at(5, 14, 44)).keys.first, '9003');
    });

    test('for the Isha of yesterday also after midnight', () {
      // A summer night in Madrid: from 21:48 until 04:50, halfway at 01:19.
      Map<String, DateTime?> summer(int day) => {
        'subuh': _at(day, 4, 50),
        'dzuhur': _at(day, 14, 17),
        'ashar': _at(day, 18, 33),
        'magrib': _at(day, 21, 48),
        'isya': _at(day, 23, 36),
      };
      final nights = prayerWindows(
        yesterday: summer(4),
        days: [summer(5), summer(6)],
        sunriseOf: _sunrise,
      );
      final times = plan(of: nights, now: _at(5, 0, 10));
      expect(times['8995'], _at(5, 0, 49));
      expect(times['9005'], _at(6, 0, 49));
      expect(
        nights.first.logDate.day,
        4,
        reason: 'it belongs to the day before',
      );
    });

    test('not for a prayer whose end is unknown or before it begins', () {
      final odd = prayerWindows(
        yesterday: const {},
        days: [
          {..._times(5), 'isya': _at(6, 0, 30)},
          _times(6),
          const {},
        ],
        sunriseOf: (_) => null,
      );
      expect(plan(of: odd).keys, [
        '9002',
        '9003',
        '9004',
        '9012',
        '9013',
        '9014',
      ]);
    });

    test('the middle of the night is never told too late', () {
      expect(
        middleOfNight(maghrib: _at(5, 17, 59), nextFajr: _at(6, 4, 2)),
        _at(5, 23),
      );
      expect(middleOfNight(maghrib: _at(5, 18), nextFajr: _at(5, 18)), isNull);
    });

    test('all of them can be cancelled again', () {
      expect(
        managedPrayerNotificationIds,
        containsAll([for (final id in plan().keys) int.parse(id), 8995]),
      );
    });
  });

  test('what it says', () {
    List<String> text(String prayer, {bool en = false, bool friday = false}) =>
        [
          NotificationService.getNotificationTitle(
            prayerEndsKey(prayer),
            'Semarang, Jawa Tengah',
            isEnglish: en,
            reminderMinutes: 30,
            isFriday: friday,
          ),
          NotificationService.getNotificationMessage(
            prayerEndsKey(prayer),
            'Semarang, Jawa Tengah',
            '15:14',
            isEnglish: en,
            reminderMinutes: 30,
            isFriday: friday,
          ),
        ];
    expect(text('subuh'), [
      'Sudah salat Subuh?',
      'Waktunya berakhir pukul 15:14, saat matahari terbit.',
    ]);
    expect(text('dzuhur'), [
      'Sudah salat Dzuhur?',
      'Waktunya berakhir pukul 15:14, saat masuk waktu Ashar.',
    ]);
    expect(text('dzuhur', friday: true).first, 'Sudah salat Dzuhur (Jumat)?');
    expect(text('ashar').last, endsWith('saat masuk waktu Magrib.'));
    expect(text('magrib').last, endsWith('saat masuk waktu Isya.'));
    // Scholars differ on when the time of Isha ends.
    expect(text('isya'), [
      'Sudah salat Isya?',
      'Pertengahan malam, dihitung dari Magrib sampai Subuh, pukul 15:14.',
    ]);
    expect(text('subuh', en: true), [
      'Have you prayed Fajr?',
      'Its time ends at 15:14, at sunrise.',
    ]);
    expect(text('ashar', en: true), [
      'Have you prayed Asr?',
      'Its time ends at 15:14, when Maghrib begins.',
    ]);
    expect(text('isya', en: true), [
      'Have you prayed Isha?',
      'The middle of the night, counted from Maghrib to Fajr, is at 15:14.',
    ]);
  });

  test('a tap leads to the tracker, on Android too', () {
    expect(notificationRoute(prayerEndsKey('dzuhur')), '/tracker');
    expect(prayerOfEndsKey('dzuhur'), isNull);

    final payload = notificationPayload(prayerEndsKey('isya'), _at(4, 0));
    expect(notificationRoute(payload), '/tracker?day=${dayKey(_at(4, 0))}');
    expect(prayerOfEndsKey(payload), 'isya');
    expect(notificationPayload('isya', _at(4, 0)), 'isya');
    final scheduler = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/'
      'PrayerAlarmScheduler.kt',
    ).readAsStringSync();
    expect(scheduler, contains('PRAYER_ENDS_PREFIX = "${prayerEndsKey('')}"'));
    expect(
      scheduler,
      contains('startsWith(PRAYER_ENDS_PREFIX)) TRACKER_ROUTE'),
    );
  });

  test('a period that is going on also covers the days to come', () {
    final days = const ExcusedDays(
      enabled: true,
    ).start(_at(4, 0), ongoing: true, today: _at(5, 9));
    expect(days.covers(_at(3, 12)), isFalse);
    expect(days.covers(_at(5, 12)), isTrue);
    expect(days.covers(_at(9, 12)), isTrue);
    expect(days.finishOn(_at(5, 0)).covers(_at(6, 12)), isFalse);
  });

  group('with the tracker', () {
    late Directory folder;
    late ProviderContainer app;
    // The alarms of the phone, by ID, and the questions left in its tray.
    final planned = <int, Map<Object?, Object?>>{};
    List<Object?>? unanswered;
    var now = DateTime(2027);

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 150));

    Map<int, String> questions() => {
      for (final MapEntry(key: id, value: alarm) in planned.entries)
        if (prayerOfEndsKey('${alarm['prayerKey']}') case final prayer?)
          id: '$prayer ${alarm['logDate']}',
    };

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      tzdata.initializeTimeZones();
      await initializeDateFormatting();
      folder = Directory.systemTemp.createTempSync('prayer_ends');
      Hive.init(folder.path);
      await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
      await Hive.openBox<dynamic>(HiveService.trackerBoxName);
      FlutterLocalNotificationsPlatform.instance =
          AndroidFlutterLocalNotificationsPlugin();
      planned.clear();
      unanswered = null;
      binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(_plugin, (call) async {
          return call.method == 'pendingNotificationRequests'
              ? <Object>[]
              : true;
        })
        ..setMockMethodCallHandler(_alarms, (call) async {
          switch (call.method) {
            case 'getPendingPrayerAlarmIds':
              return planned.keys.toList();
            case 'removePrayerEndsReminders':
              unanswered = (call.arguments as Map)['except'] as List<Object?>;
              return null;
            case 'syncPrayerAlarms':
              final arguments = call.arguments as Map<Object?, Object?>;
              (arguments['cancelIds']! as List<Object?>).forEach(
                planned.remove,
              );
              for (final alarm in arguments['alarms']! as List<Object?>) {
                final values = alarm! as Map<Object?, Object?>;
                planned[values['id']! as int] = values;
              }
              return <int>[];
          }
          return true;
        });
      final settings = Hive.box<dynamic>(HiveService.settingsBoxName);
      await settings.put('onboarding_completed', true);
      await settings.put('adhan_notifications_enabled', true);
      // Jakarta, the place of an app without another one.
      now = tz.TZDateTime(tz.getLocation('Asia/Jakarta'), 2027, 1, 5, 8);
      app = ProviderContainer(
        overrides: [clockProvider.overrideWithValue(() => now)],
      );
      app.listen(notificationSchedulerProvider, (_, _) {});
      await settle();
    });

    tearDown(() async {
      app.dispose();
      debugDefaultTargetPlatformOverride = null;
      binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(_plugin, null)
        ..setMockMethodCallHandler(_alarms, null);
      await Hive.close();
      folder.deleteSync(recursive: true);
    });

    Future<void> choose({required bool isOn}) async {
      await app
          .read(settingsProvider.notifier)
          .setExtraReminder(ExtraReminder.prayerEnds, isOn);
      await settle();
    }

    Future<void> tick(int day, String prayer, {bool isDone = true}) async {
      await app
          .read(trackerRepositoryProvider)
          .updatePrayerStatus(_at(day, 0), prayer, isDone);
      await settle();
    }

    test('nothing comes unless it is chosen', () async {
      expect(planned, isNotEmpty);
      expect(questions(), isEmpty);
      expect(unanswered, isNull);

      await choose(isOn: true);
      // Today without Fajr, whose time has ended, and six more days.
      expect(questions(), hasLength(4 + 6 * 5));
      expect(questions()[9002], 'dzuhur 2027-01-05');
      final dhuhr = planned[9002]!;
      expect(dhuhr['isReminder'], isTrue);
      expect(dhuhr['endsAtMillis'], planned[1003]!['scheduledAtMillis']);
      expect(
        dhuhr['scheduledAtMillis'],
        (dhuhr['endsAtMillis']! as int) - 30 * 60 * 1000,
      );
      expect(planned[1002]!['endsAtMillis'], isNull);

      await app
          .read(settingsProvider.notifier)
          .updatePrayerEndsReminderMinutes(15);
      await settle();
      expect(
        planned[9002]!['scheduledAtMillis'],
        (dhuhr['endsAtMillis']! as int) - 15 * 60 * 1000,
      );

      await choose(isOn: false);
      expect(questions(), isEmpty);
      expect(unanswered, isEmpty);
    });

    test('a ticked prayer is not asked for, until it is unticked', () async {
      await choose(isOn: true);
      await tick(5, 'dzuhur');
      expect(questions(), isNot(contains(9002)));
      expect(questions(), contains(9003));
      expect(questions(), contains(9012));
      // Its adhan still comes.
      expect(planned, contains(1002));

      await tick(5, 'dzuhur', isDone: false);
      expect(questions(), contains(9002));
    });

    test('ticked in the app, the question leaves the tray', () async {
      now = tz.TZDateTime(tz.getLocation('Asia/Jakarta'), 2027, 1, 5, 15);
      await choose(isOn: true);
      expect(unanswered, ['belum_dzuhur']);
      await tick(5, 'dzuhur');
      expect(unanswered, isEmpty);
    });

    test('nor is it asked on days without prayers', () async {
      await choose(isOn: true);
      final excusedDays = app.read(excusedDaysProvider.notifier);
      await excusedDays.save(
        const ExcusedDays(
          enabled: true,
        ).start(_at(5, 0), ongoing: true, today: now),
      );
      await settle();
      expect(questions(), isEmpty);
      expect(planned, contains(1002));

      await excusedDays.finishOn(_at(5, 0));
      await settle();
      expect(questions().values, everyElement(isNot(endsWith('2027-01-05'))));
      expect(questions(), hasLength(6 * 5));
    });
  });

  testWidgets('chosen in the settings, with how long before', (tester) async {
    final settings = _Settings();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsProvider.overrideWith((ref) => settings)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    final row = find.text('Sebelum waktu salat habis');
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    final time = find.text('Waktu pengingat salat');
    expect(time, findsNothing);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(settings.state.extraReminders, {ExtraReminder.prayerEnds});
    expect(find.text('30 menit sebelumnya'), findsOneWidget);

    await tester.ensureVisible(time);
    await tester.pumpAndSettle();
    await tester.tap(time);
    await tester.pumpAndSettle();
    await tester.tap(find.text('45 menit sebelumnya'));
    await tester.pumpAndSettle();
    expect(settings.state.prayerEndsReminderMinutes, 45);
  });
}

class _Settings extends SettingsNotifier {
  _Settings()
    : super(
        const SettingsRepositoryImpl(
          localDataSource: SettingsLocalDataSourceImpl(),
        ),
      ) {
    state = state.copyWith(adhanNotificationsEnabled: true);
  }
}
