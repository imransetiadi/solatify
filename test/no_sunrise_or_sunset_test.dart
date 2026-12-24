import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/calculate_prayer_times.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_widget/domain/android_prayer_widget_service.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _title = 'Waktu salat tidak bisa dihitung di sini';

/// In Tromsø the sun does not set from 18 May to 25 July and does not rise
/// from 27 November to 14 January, so there is nothing to work the prayer
/// times out from. The app used to show an error or wait for ever.
void main() {
  tzdata.initializeTimeZones();
  final oslo = tz.getLocation('Europe/Oslo');
  DateTime at(int month, int day, [int hour = 12, int minute = 0]) =>
      tz.TZDateTime(oslo, 2026, month, day, hour, minute);

  PrayerTimesStateEntity timesAt(DateTime now) =>
      CalculatePrayerTimes(clock: () => now).execute(
        latitude: _tromso.latitude,
        longitude: _tromso.longitude,
        country: _tromso.country,
        timezoneName: _tromso.timezoneName,
        method: 'MWL',
        offsets: const {},
      );

  group('times', () {
    test('none in summer and winter, and it is known why', () {
      for (final now in [at(6, 21), at(12, 21)]) {
        final times = timesAt(now);
        expect(times.noTimesToday, isTrue);
        expect(times.todayTimes, isEmpty);
        expect(times.tomorrowTimes, isEmpty);
        expect(times.noTimesFromTomorrow, isFalse);
      }
      expect(timesAt(at(3, 21)).noTimesToday, isFalse);
    });

    test('the last day keeps its own', () {
      final times = timesAt(at(5, 17));
      expect(times.todayTimes, hasLength(5));
      expect(times.noTimesToday, isFalse);
      expect(times.noTimesFromTomorrow, isTrue);

      // Its Isha begins after midnight, on the first day without times.
      final night = timesAt(at(5, 18, 0, 5));
      expect(night.noTimesToday, isTrue);
      expect(night.lateTimes['isya'], times.todayTimes['isya']);
    });

    test('they are back on the first day the sun sets again', () {
      final before = timesAt(at(7, 25));
      expect(before.noTimesToday, isTrue);
      expect(before.tomorrowTimes, hasLength(5));

      final times = timesAt(at(7, 26));
      expect(times.todayTimes, hasLength(5));
      expect(times.lateTimes, isEmpty);
      expect(times.noTimesFromTomorrow, isFalse);
    });
  });

  group('app', () {
    late Directory tempDir;
    late DateTime now;
    late List<Map<Object?, Object?>> alarmSyncs;
    late List<Map<Object?, Object?>> widgetSyncs;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('no_sunrise_or_sunset');
      Hive.init(tempDir.path);
      final box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await box.put('calculation_method', 'MWL');
      await box.put('onboarding_completed', true);
      await box.put('adhan_notifications_enabled', true);
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
      await Hive.openBox<dynamic>(HiveService.trackerBoxName);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    List<Override> overrides(LocationEntity place) => [
      clockProvider.overrideWithValue(() => now),
      locationProvider.overrideWith(
        (ref) => LocationNotifier(_Place(place), UpdateLocation(_Place(place))),
      ),
    ];

    group('in the background', () {
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
      const alarms = MethodChannel('solatify/android_prayer_alarms');

      setUp(() {
        alarmSyncs = [];
        widgetSyncs = [];
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        FlutterLocalNotificationsPlatform.instance =
            AndroidFlutterLocalNotificationsPlugin();
        messenger
          ..setMockMethodCallHandler(plugin, (call) async {
            return call.method == 'pendingNotificationRequests'
                ? <Object>[]
                : true;
          })
          ..setMockMethodCallHandler(alarms, (call) async {
            switch (call.method) {
              case 'getPendingPrayerAlarmIds':
                return <int>[];
              case 'syncPrayerAlarms':
                alarmSyncs.add(call.arguments as Map<Object?, Object?>);
                return <int>[];
            }
            return true;
          })
          ..setMockMethodCallHandler(AndroidPrayerWidgetService.channel, (
            call,
          ) async {
            widgetSyncs.add(call.arguments as Map<Object?, Object?>);
            return true;
          });
      });

      tearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger
          ..setMockMethodCallHandler(plugin, null)
          ..setMockMethodCallHandler(alarms, null)
          ..setMockMethodCallHandler(AndroidPrayerWidgetService.channel, null);
      });

      Future<ProviderContainer> start(LocationEntity place) async {
        final container = ProviderContainer(overrides: overrides(place));
        addTearDown(container.dispose);
        container
          ..listen(notificationSchedulerProvider, (_, _) {})
          ..listen(prayerWidgetSyncProvider, (_, _) {});
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return container;
      }

      List<int> planned(Map<Object?, Object?> sync) => [
        for (final alarm in sync['alarms']! as List<Object?>)
          (alarm! as Map<Object?, Object?>)['id']! as int,
      ];

      Map<Object?, Object?>? plannedAlarm(int id) =>
          (alarmSyncs.last['alarms']! as List<Object?>)
              .cast<Map<Object?, Object?>>()
              .where((alarm) => alarm['id'] == id)
              .singleOrNull;

      DateTime timeOf(Map<Object?, Object?> alarm) =>
          tz.TZDateTime.fromMillisecondsSinceEpoch(
            oslo,
            alarm['scheduledAtMillis']! as int,
          );

      test('moving there cancels every adhan of the city before', () async {
        now = at(12, 21);
        final container = await start(_oslo);
        final before = planned(alarmSyncs.last);
        expect(before, contains(adhanNotificationId(1, 0)));

        await container
            .read(locationProvider.notifier)
            .setManualCity(
              const OfflineCity(
                name: 'Tromsø',
                country: 'Norway',
                latitude: 69.6492,
                longitude: 18.9553,
              ),
            );
        await Future<void>.delayed(const Duration(milliseconds: 200));
        // Opening the app in the season without times plans those after it.
        final sync = alarmSyncs.last;
        expect(sync['cancelIds'], containsAll(before.where((id) => id < 2000)));
        expect(
          planned(sync).where((id) => id < adhanNotificationId(20, 0)),
          isEmpty,
        );
      });

      test('the adhan goes on up to the last day', () async {
        now = at(5, 17, 9);
        await start(_tromso);
        final ids = planned(alarmSyncs.last);
        // Dhuhr to Isha of today, and nothing says to open the app for more.
        expect(ids.where((id) => id < adhanEndsNotificationId), [
          for (var i = 1; i < 5; i++) adhanNotificationId(0, i),
        ]);
        expect(ids, isNot(contains(adhanEndsNotificationId)));
      });

      test(
        'on the last day the user hears that it pauses, and how long',
        () async {
          now = at(5, 5, 9);
          await start(_tromso);
          final notice = plannedAlarm(adhanPausesNotificationId)!;
          // Half an hour after the last Dhuhr, on 17 May.
          final time = timeOf(notice);
          expect((time.month, time.day, time.hour), (5, 17, 13));
          expect(notice['title'], 'Mulai besok tidak ada adzan');
          expect(notice['body'], contains('Tromsø'));
          expect(notice['body'], contains('Ikuti jadwal masjid setempat.'));
          expect(notice['body'], contains('mulai 26 Juli.'));
          expect(notice['isReminder'], isTrue);
        },
      );

      test(
        'the day before it can return, the user is asked to open the app',
        () async {
          // Known from the day the app was last opened, before or in the pause.
          for (final opened in [at(5, 5, 9), at(5, 17, 9), at(6, 20, 9)]) {
            now = opened;
            await start(_tromso);
            final notice = plannedAlarm(adhanReturnsNotificationId)!;
            final time = timeOf(notice);
            expect((time.month, time.day, time.hour), (7, 25, 12));
            expect(notice['title'], 'Besok adzan bisa berbunyi lagi');
            alarmSyncs.clear();
          }
          // In the pause nothing else is planned.
          now = at(6, 20, 9);
          await start(_tromso);
          expect(planned(alarmSyncs.last), [adhanReturnsNotificationId]);
        },
      );

      test('no such notices where the sun rises and sets', () async {
        now = at(6, 20, 9);
        await start(_oslo);
        expect(plannedAlarm(adhanPausesNotificationId), isNull);
        expect(plannedAlarm(adhanReturnsNotificationId), isNull);
      });

      test('and starts by itself when the season ends', () async {
        now = at(7, 20, 9);
        await start(_tromso);
        final ids = planned(alarmSyncs.last);
        expect(ids, contains(adhanNotificationId(6, 1)));
        expect(ids.where((id) => id < adhanNotificationId(6, 0)), isEmpty);
        // The plan has those adhans already: nobody has to open the app first.
        expect(ids, isNot(contains(adhanReturnsNotificationId)));
        expect(ids, contains(adhanEndsNotificationId));
      });

      test('the widget says that there are no times', () async {
        now = at(6, 21);
        await start(_tromso);
        expect(widgetSyncs.last['schedule'], isEmpty);
        expect(widgetSyncs.last['expiredLabel'], _title);
        expect(widgetSyncs.last['nextPrayerName'], '-');
      });

      test('the widget stops at the last day with times', () async {
        now = at(5, 14);
        await start(_tromso);
        final schedule = widgetSyncs.last['schedule']! as String;
        final isha = timesAt(at(5, 17)).todayTimes['isya']!;
        expect(
          schedule.split(';').last,
          startsWith('Isya|${isha.millisecondsSinceEpoch}|'),
        );
        expect(widgetSyncs.last['expiredLabel'], _title);

        now = at(3, 1);
        await start(_tromso);
        expect(
          widgetSyncs.last['expiredLabel'],
          'Buka Solatify untuk memperbarui jadwal',
        );
      });
    });

    group('on screen', () {
      Future<void> open(WidgetTester tester, Widget screen) async {
        tester.view.physicalSize = const Size(400, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          ProviderScope(
            overrides: overrides(_tromso),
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

      testWidgets('Home says why, and lets another city be chosen', (
        tester,
      ) async {
        now = at(6, 21);
        await open(tester, const HomeScreen());
        expect(find.text(_title), findsOneWidget);
        expect(
          find.textContaining('Hari ini matahari di Tromsø'),
          findsOneWidget,
        );
        expect(find.text('Menyiapkan jadwal salat'), findsNothing);
        expect(find.text('Jadwal Salat'), findsNothing);

        await tester.tap(find.text('Pilih kota'));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(TextField), findsOneWidget);
      });

      testWidgets('Home keeps the last Isha, then says from when', (
        tester,
      ) async {
        now = at(5, 17, 15);
        await open(tester, const HomeScreen());
        expect(find.text('Menuju Ashar'), findsOneWidget);
        expect(find.text(_title), findsNothing);

        // Maghrib at 00:29 and Isha at 00:41, counted down to although the new
        // day has no times.
        now = at(5, 18, 0, 10);
        await open(tester, const HomeScreen());
        expect(find.text('Menuju Magrib'), findsOneWidget);
        now = at(5, 18, 0, 35);
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Menuju Isya'), findsOneWidget);
        now = at(5, 18, 0, 45);
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Menuju Isya'), findsNothing);
        expect(find.text(_title), findsOneWidget);

        // In November the last Isha is before midnight.
        now = at(11, 26, 20);
        await open(tester, const HomeScreen());
        expect(
          find.textContaining('Mulai besok matahari di Tromsø'),
          findsOneWidget,
        );
        expect(find.text('Jadwal Salat'), findsOneWidget);
      });

      testWidgets('the schedule says so for each day it is true of', (
        tester,
      ) async {
        now = at(5, 17, 15);
        await open(tester, const PrayerScheduleScreen());
        expect(find.text('Dzuhur'), findsOneWidget);
        expect(find.text(_title), findsNothing);

        await tester.tap(find.text('18'));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Dzuhur'), findsNothing);
        expect(
          find.textContaining('Pada tanggal ini matahari di Tromsø'),
          findsOneWidget,
        );

        now = at(12, 21);
        await open(tester, const PrayerScheduleScreen());
        expect(
          find.textContaining('Hari ini matahari di Tromsø'),
          findsOneWidget,
        );
      });

      testWidgets('a day of Ramadan without times opens too', (tester) async {
        final date = DateTime(2032, 12, 15);
        expect(ramadanDay(date), isNotNull);
        now = at(6, 21);
        await open(tester, PrayerScheduleScreen(initialDate: date));
        expect(find.text(_title), findsOneWidget);
      });
    });
  });
}

const _tromso = LocationEntity(
  latitude: 69.6492,
  longitude: 18.9553,
  city: 'Tromsø',
  country: 'Norway',
  timezoneName: 'Europe/Oslo',
);

const _oslo = LocationEntity(
  latitude: 59.9139,
  longitude: 10.7522,
  city: 'Oslo',
  country: 'Norway',
  timezoneName: 'Europe/Oslo',
);

class _Place implements LocationRepository {
  const _Place(this.place);

  final LocationEntity place;

  @override
  Future<LocationEntity> getCachedLocation() async => place;

  @override
  Future<LocationEntity?> getCurrentLocation() async => place;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}
