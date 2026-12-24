import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/calculate_prayer_times.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// In the summer of Kazan, Kirov and Vorkuta the clock runs so far behind the
/// sun that Fajr begins before midnight, on the evening before its own date.
/// The schedule was then taken for one of another day: the countdown stopped
/// until midnight and everything was calculated again every half minute.
void main() {
  tzdata.initializeTimeZones();
  final moscow = tz.getLocation('Europe/Moscow');
  DateTime at(int day, int hour, [int minute = 0]) =>
      tz.TZDateTime(moscow, 2026, 7, day, hour, minute);

  PrayerTimesStateEntity timesAt(DateTime now) =>
      CalculatePrayerTimes(clock: () => now).execute(
        latitude: _vorkuta.latitude,
        longitude: _vorkuta.longitude,
        country: _vorkuta.country,
        timezoneName: _vorkuta.timezoneName,
        method: 'MWL',
        offsets: const {},
      );

  // The evening of 15 July 2026: Maghrib 22:14, Fajr of the 16th 22:39,
  // sunrise 23:26. The Isha of the 15th comes out at 22:50, after that Fajr.
  final evening = timesAt(at(15, 21));
  final fajr = evening.tomorrowTimes['subuh']!;

  test('the schedule is still of the day of its Dhuhr', () {
    expect(fajr, at(15, 22, 39));
    expect(evening.todayTimes['isya'], at(15, 22, 50));

    final after = timesAt(at(16, 0, 10)).todayTimes;
    expect(after['subuh'], fajr);
    expect(isPrayerScheduleStale(after, at(16, 0, 10)), isFalse);
    expect(isPrayerScheduleStale(after, at(15, 23)), isTrue);
    expect(nextScheduleRefresh(after, at(16, 0, 10)), at(17, 0, 1));
  });

  test('its adhan is planned for the evening', () {
    final adhans = buildPrayerNotificationRequests(
      today: evening.todayTimes,
      tomorrow: evening.tomorrowTimes,
      now: at(15, 21),
    ).where((request) => !request.isReminder);
    expect(
      adhans.where((request) => request.prayerKey == 'subuh').first.prayerTime,
      fajr,
    );
  });

  test('the reminder for a Monday fast comes on Sunday evening', () {
    final sunday = timesAt(at(19, 12));
    final fast = buildExtraReminderRequests(
      days: [sunday.todayTimes, sunday.tomorrowTimes],
      now: at(19, 12),
      reminders: {ExtraReminder.voluntaryFast},
    ).single;
    expect(fast.prayerKey, mondayFastKey);
    expect(fast.prayerTime.day, 19);
  });

  test('a day of Ramadan is counted by its own date', () {
    // 1 Ramadan 1447 is 18 February 2026.
    final moment = ramadanMomentAt(
      DateTime(2026, 2, 18, 10),
      today: {
        'subuh': DateTime(2026, 2, 17, 23, 40),
        'dzuhur': DateTime(2026, 2, 18, 12),
        'magrib': DateTime(2026, 2, 18, 17),
      },
      tomorrow: const {},
    )!;
    expect(moment.day, 1);
    expect(moment.goal, RamadanGoal.iftar);
  });

  group('on screen', () {
    late Directory tempDir;
    late DateTime now;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('fajr_before_midnight');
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
              (ref) => LocationNotifier(_Vorkuta(), UpdateLocation(_Vorkuta())),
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

    testWidgets('Home goes on with it before midnight', (tester) async {
      now = at(15, 22, 30);
      await open(tester, const HomeScreen());
      expect(find.text('Menuju Subuh'), findsOneWidget);
      expect(find.text('Saat ini waktu Magrib'), findsOneWidget);
      expect(find.bySemanticsLabel('Subuh, 22:39, Berikutnya'), findsOneWidget);

      now = at(15, 23);
      await open(tester, const HomeScreen());
      expect(find.text('Menuju Dzuhur'), findsOneWidget);
      expect(find.text('Saat ini waktu Subuh'), findsOneWidget);
      expect(find.bySemanticsLabel('Dzuhur, 10:51, Besok'), findsOneWidget);

      for (final (time, badge) in [
        (at(15, 23, 40), 'Besok'),
        (at(16, 0, 10), 'Berikutnya'),
      ]) {
        now = time;
        await open(tester, const HomeScreen());
        expect(find.text('Menuju Dzuhur'), findsOneWidget);
        expect(find.textContaining('23:26'), findsOneWidget);
        expect(find.bySemanticsLabel('Dzuhur, 10:51, $badge'), findsOneWidget);
      }
    });

    testWidgets('the schedule marks the same next prayer', (tester) async {
      now = at(15, 22, 30);
      await open(tester, const PrayerScheduleScreen());
      expect(find.text('Berikutnya'), findsNothing);

      now = at(16, 0, 10);
      await open(tester, const PrayerScheduleScreen());
      expect(
        find.bySemanticsLabel(RegExp('Dzuhur.*Berikutnya')),
        findsOneWidget,
      );
    });
  });
}

const _vorkuta = LocationEntity(
  latitude: 67.4988,
  longitude: 64.0525,
  city: 'Vorkuta',
  country: 'Russia',
  timezoneName: 'Europe/Moscow',
);

class _Vorkuta implements LocationRepository {
  @override
  Future<LocationEntity> getCachedLocation() async => _vorkuta;

  @override
  Future<LocationEntity?> getCurrentLocation() async => _vorkuta;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}
