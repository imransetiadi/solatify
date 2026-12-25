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

/// In Fairbanks the sun sets after midnight on 46 days of the summer, up to
/// 00:48. That Maghrib belongs to the day before, so its adhan was cancelled
/// when the app was opened between midnight and sunset.
void main() {
  tzdata.initializeTimeZones();
  final alaska = tz.getLocation('America/Anchorage');
  DateTime at(int day, int hour, [int minute = 0]) =>
      tz.TZDateTime(alaska, 2026, 6, day, hour, minute);

  PrayerTimesStateEntity timesAt(DateTime now) =>
      CalculatePrayerTimes(clock: () => now).execute(
        latitude: _fairbanks.latitude,
        longitude: _fairbanks.longitude,
        country: _fairbanks.country,
        timezoneName: _fairbanks.timezoneName,
        method: 'MWL',
        offsets: const {},
      );

  final evening = timesAt(at(20, 23));
  final night = timesAt(at(21, 0, 10));
  final maghrib = evening.todayTimes['magrib']!;
  final isha = evening.todayTimes['isya']!;

  test('both prayers of yesterday stay known after midnight', () {
    expect(maghrib.day, 21);
    expect(maghrib.isAfter(at(21, 0, 30)), isTrue);
    expect(night.lateTimes, {'magrib': maghrib, 'isya': isha});
    expect(evening.lateTimes.keys, contains('isya'));
  });

  test('opening the app after midnight keeps both adhans', () {
    List<PrayerNotificationRequest> plan(
      PrayerTimesStateEntity times,
      DateTime now, {
      Map<String, bool> enabled = const {},
    }) => buildPrayerNotificationRequests(
      today: times.todayTimes,
      tomorrow: times.tomorrowTimes,
      lateTimes: times.lateTimes,
      now: now,
      enabledPrayerNotifications: enabled,
    );

    List<DateTime> adhans(List<PrayerNotificationRequest> requests) => [
      for (final request in requests)
        if (!request.isReminder) request.notificationTime,
    ];

    final now = at(21, 0, 10);
    final after = plan(night, now);
    expect(adhans(after).take(2), [maghrib, isha]);
    expect(adhans(after), containsAll(adhans(plan(evening, now))));
    expect(
      after.map((request) => request.notificationId).toSet(),
      hasLength(after.length),
    );
    expect(
      managedPrayerNotificationIds,
      containsAll(after.map((request) => request.notificationId)),
    );

    expect(
      adhans(plan(night, now, enabled: {'magrib': false})),
      isNot(contains(maghrib)),
    );
    expect(adhans(plan(night, maghrib)).first, isha);
  });

  test('the widget counts down to it', () {
    final slots = buildPrayerWidgetSlots(
      uses24Hours: true,
      todayTimes: night.todayTimes,
      tomorrowTimes: night.tomorrowTimes,
      yesterdayTimes: night.lateTimes,
    );
    expect(nextPrayerWidgetSlot(slots, at(21, 0, 10))!.time, maghrib);
    expect(nextPrayerWidgetSlot(slots, maghrib)!.time, isha);
  });

  group('on screen', () {
    late Directory tempDir;
    late DateTime now;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('maghrib_after_midnight');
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
              (ref) =>
                  LocationNotifier(_Fairbanks(), UpdateLocation(_Fairbanks())),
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

    testWidgets('it is Asr until then, and Maghrib only afterwards', (
      tester,
    ) async {
      now = at(21, 0, 10);
      await open(tester, const HomeScreen());
      expect(find.text('Menuju Magrib'), findsOneWidget);
      expect(find.text('Saat ini waktu Ashar'), findsOneWidget);
      final time = DateFormat('HH:mm').format(maghrib);
      expect(
        find.bySemanticsLabel('Magrib, $time, Berikutnya'),
        findsOneWidget,
      );

      now = maghrib.add(const Duration(minutes: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Saat ini waktu Magrib'), findsOneWidget);
      expect(find.text('Menuju Magrib'), findsNothing);
    });

    testWidgets('the schedule marks no other prayer as the next', (
      tester,
    ) async {
      now = at(21, 0, 10);
      await open(tester, const PrayerScheduleScreen());
      expect(find.text('Berikutnya'), findsNothing);
    });
  });
}

const _fairbanks = LocationEntity(
  latitude: 64.8378,
  longitude: -147.7164,
  city: 'Fairbanks',
  country: 'United States',
  timezoneName: 'America/Anchorage',
);

class _Fairbanks implements LocationRepository {
  @override
  Future<LocationEntity> getCachedLocation() async => _fairbanks;

  @override
  Future<LocationEntity?> getCurrentLocation() async => _fairbanks;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}
