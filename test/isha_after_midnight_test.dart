import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/calculate_prayer_times.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// In the summer of northern Europe Isha begins after midnight. It belongs to
/// the day before, so after midnight it is in neither today's nor tomorrow's
/// times, and its adhan used to be cancelled when the app was opened.
void main() {
  tzdata.initializeTimeZones();
  final paris = tz.getLocation('Europe/Paris');
  DateTime at(int month, int day, int hour, [int minute = 0]) =>
      tz.TZDateTime(paris, 2026, month, day, hour, minute);

  PrayerTimesStateEntity timesAt(DateTime now, {String method = 'MWL'}) =>
      CalculatePrayerTimes(clock: () => now).execute(
        latitude: _paris.latitude,
        longitude: _paris.longitude,
        country: _paris.country,
        timezoneName: _paris.timezoneName,
        method: method,
        offsets: const {},
      );

  // 10 June 2026 in Paris: Isha at 00:54 of the 11th, Fajr at 02:05.
  final evening = timesAt(at(6, 10, 23));
  final night = timesAt(at(6, 11, 0, 10));
  final isha = evening.todayTimes['isya']!;

  test('the Isha of yesterday stays known after midnight', () {
    expect(isha.day, 11);
    expect(isha.isAfter(at(6, 11, 0, 10)), isTrue);
    expect(night.todayTimes['subuh']!.day, 11);
    expect(night.lateTimes, {'isya': isha});
    // Nowhere else, and not where Isha comes before midnight.
    expect(night.todayTimes['isya']!.day, 12);
    expect(timesAt(at(2, 10, 0, 10)).lateTimes, isEmpty);
  });

  group('adhan', () {
    List<PrayerNotificationRequest> plan(
      PrayerTimesStateEntity times,
      DateTime now, {
      Map<String, bool> enabled = const {},
      int reminder = 0,
    }) => buildPrayerNotificationRequests(
      today: times.todayTimes,
      tomorrow: times.tomorrowTimes,
      lateTimes: times.lateTimes,
      now: now,
      enabledPrayerNotifications: enabled,
      preNotificationMinutes: reminder,
    );

    test('opening the app after midnight keeps the one of that Isha', () {
      final now = at(6, 11, 0, 10);
      final before = plan(evening, at(6, 10, 23), reminder: 10);
      final after = plan(night, now, reminder: 10);
      expect(after.map((r) => r.notificationTime), contains(isha));
      expect(
        after.map((r) => r.notificationTime),
        contains(isha.subtract(const Duration(minutes: 10))),
      );
      final ids = after.map((r) => r.notificationId).toSet();
      expect(ids, hasLength(after.length));
      expect(managedPrayerNotificationIds, containsAll(ids));

      // What is planned at the end, by time: nothing of before is lost.
      final sync = buildPrayerNotificationSyncPlan(
        activeKeysById: {
          for (final request in before)
            request.notificationId: buildPrayerNotificationKey(
              prayerKey: request.prayerKey,
              prayerTime: request.prayerTime,
              notificationTime: request.notificationTime,
              isReminder: request.isReminder,
            ),
        },
        requests: after,
        now: now,
      );
      final planned = sync.desiredKeysById.values.toSet();
      for (final request in before) {
        if (!request.notificationTime.isAfter(now)) continue;
        expect(
          planned,
          contains(
            buildPrayerNotificationKey(
              prayerKey: request.prayerKey,
              prayerTime: request.prayerTime,
              notificationTime: request.notificationTime,
              isReminder: request.isReminder,
            ),
          ),
        );
      }
    });

    test('not when it has begun or Isha is turned off', () {
      bool planned(List<PrayerNotificationRequest> requests) =>
          requests.any((request) => request.prayerTime == isha);
      expect(planned(plan(night, isha)), isFalse);
      expect(
        planned(plan(night, at(6, 11, 0, 10), enabled: {'isya': false})),
        isFalse,
      );
    });
  });

  test('the widget shows it, and five times on each day', () {
    final slots = buildPrayerWidgetSlots(
      uses24Hours: true,
      todayTimes: night.todayTimes,
      tomorrowTimes: night.tomorrowTimes,
      yesterdayTimes: night.lateTimes,
    );
    expect(nextPrayerWidgetSlot(slots, at(6, 11, 0, 10))!.time, isha);
    expect(slots.where((slot) => slot.time.day == 11), hasLength(5));
  });

  test('where Isha and Fajr begin together, it is Maghrib until then', () {
    final today = {
      for (final (index, key) in const [
        'subuh',
        'dzuhur',
        'ashar',
        'magrib',
        'isya',
      ].indexed)
        key: at(6, 21, 1 + index * 5, 5),
    };
    ({String active, String next}) slotAt(DateTime now, DateTime lateIsha) {
      final slot = resolvePrayerSlot(
        now: now,
        today: today,
        tomorrow: {'subuh': at(6, 22, 1, 5), 'dzuhur': at(6, 22, 13)},
        lateTimes: {'isya': lateIsha},
      )!;
      return (active: slot.active, next: slot.next);
    }

    final together = at(6, 21, 1, 5);
    expect(slotAt(at(6, 21, 0, 30), together), (
      active: 'Magrib',
      next: 'Isya',
    ));
    expect(slotAt(together, together), (active: 'Subuh', next: 'Dzuhur'));
    // Rounding can put Isha a minute after Fajr: still the next prayer.
    final after = at(6, 21, 1, 6);
    expect(slotAt(at(6, 21, 0, 30), after), (active: 'Magrib', next: 'Isya'));
    expect(slotAt(together, after), (active: 'Subuh', next: 'Dzuhur'));
    // Not when a fixed time after Maghrib puts it long after Fajr.
    final late = at(6, 21, 1, 25);
    expect(slotAt(at(6, 21, 0, 30), late), (active: 'Magrib', next: 'Subuh'));
  });

  group('on screen', () {
    late Directory tempDir;
    late DateTime now;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('isha_after_midnight');
      Hive.init(tempDir.path);
      final box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await box.put('calculation_method', 'MWL');
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
      await Hive.openBox<dynamic>(HiveService.trackerBoxName);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> open(WidgetTester tester, Widget screen) async {
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => now),
            locationProvider.overrideWith(
              (ref) => LocationNotifier(_Paris(), UpdateLocation(_Paris())),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('id'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: screen,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    final ishaText = DateFormat('HH:mm').format(isha);

    testWidgets('Home counts down to it', (tester) async {
      now = at(6, 11, 0, 10);
      await open(tester, const HomeScreen());
      expect(find.text('Menuju Isya'), findsOneWidget);
      expect(find.text('Saat ini waktu Magrib'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Isya, $ishaText, Berikutnya'),
        findsOneWidget,
      );

      now = isha.add(const Duration(minutes: 1));
      await open(tester, const HomeScreen());
      expect(find.text('Menuju Subuh'), findsOneWidget);
      expect(find.text('Saat ini waktu Isya'), findsOneWidget);
    });

    testWidgets('the schedule marks no other prayer as the next', (
      tester,
    ) async {
      now = at(6, 11, 0, 10);
      await open(tester, const PrayerScheduleScreen());
      expect(find.text('Berikutnya'), findsNothing);

      now = isha.add(const Duration(minutes: 1));
      await open(tester, const PrayerScheduleScreen());
      expect(
        find.bySemanticsLabel(RegExp('Subuh.*Berikutnya')),
        findsOneWidget,
      );
    });

    testWidgets('nor the Fajr that begins in the same minute', (tester) async {
      await tester.runAsync(
        () => Hive.box<dynamic>(
          HiveService.settingsBoxName,
        ).put('calculation_method', 'Karachi'),
      );
      now = at(6, 21, 0, 10);
      final times = timesAt(now, method: 'Karachi');
      expect(times.lateTimes['isya'], times.todayTimes['subuh']);

      await open(tester, const HomeScreen());
      expect(find.text('Menuju Isya'), findsOneWidget);
      await open(tester, const PrayerScheduleScreen());
      expect(find.text('Berikutnya'), findsNothing);
    });
  });
}

const _paris = LocationEntity(
  latitude: 48.8566,
  longitude: 2.3522,
  city: 'Paris',
  country: 'France',
  timezoneName: 'Europe/Paris',
);

class _Paris implements LocationRepository {
  @override
  Future<LocationEntity> getCachedLocation() async => _paris;

  @override
  Future<LocationEntity?> getCurrentLocation() async => _paris;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}
