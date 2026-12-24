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
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_widget/presentation/prayer_widget_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const _note =
    'Matahari terlalu rendah untuk menghitungnya. Ikuti masjid setempat.';

/// Beside the days on which the sun does not rise, it only just reaches the
/// horizon. The library then puts Asr anywhere: at 01:26 in Tromsø on 23
/// November 2026, between a Dhuhr at 11:32 and a Maghrib at 12:37.
void main() {
  tzdata.initializeTimeZones();
  const places = {
    'Tromsø': (69.6492, 18.9553, 'Europe/Oslo'),
    'Murmansk': (68.9585, 33.0827, 'Europe/Moscow'),
    'Rovaniemi': (66.5039, 25.7294, 'Europe/Helsinki'),
    'Longyearbyen': (78.2232, 15.6267, 'Arctic/Longyearbyen'),
    'Reykjavik': (64.1466, -21.9426, 'Atlantic/Reykjavik'),
    'Ushuaia': (-54.8019, -68.3030, 'America/Argentina/Ushuaia'),
    'Jakarta': (-6.2088, 106.8456, 'Asia/Jakarta'),
  };

  Map<String, DateTime> timesOn(
    String place,
    DateTime day, {
    String method = 'MWL',
    AsrMadhab madhab = AsrMadhab.standard,
    Map<String, int> offsets = const {},
  }) {
    final (latitude, longitude, zone) = places[place]!;
    return PrayerCalculationService.calculatePrayerTimes(
      latitude: latitude,
      longitude: longitude,
      date: PrayerCalculationService.noonOn(zone, day),
      method: method,
      asrMadhab: madhab,
      timezoneName: zone,
      offsets: offsets,
    );
  }

  test('Asr is between Dhuhr and Maghrib, or left out, all year', () {
    int daysWithout(String place, AsrMadhab madhab, {String method = 'MWL'}) {
      var without = 0;
      for (var day = 0; day < 365; day++) {
        final date = DateTime(2026, 1, 1 + day);
        final Map<String, DateTime> times;
        try {
          times = timesOn(place, date, method: method, madhab: madhab);
        } on SunDoesNotRiseOrSet {
          continue;
        }
        expect(times, contains('magrib'));
        final asr = times['ashar'];
        if (asr == null) {
          without++;
          continue;
        }
        expect(asr.isAfter(times['dzuhur']!), isTrue, reason: '$place $date');
        expect(asr.isBefore(times['magrib']!), isTrue, reason: '$place $date');
      }
      return without;
    }

    for (final madhab in AsrMadhab.values) {
      for (final place in ['Tromsø', 'Murmansk', 'Rovaniemi', 'Longyearbyen']) {
        expect(daysWithout(place, madhab), inInclusiveRange(5, 25));
      }
      for (final place in ['Reykjavik', 'Ushuaia', 'Jakarta']) {
        expect(daysWithout(place, madhab), 0);
        expect(daysWithout(place, madhab, method: 'Kemenag'), 0);
      }
    }
  });

  test('the correction of the user does not make it disappear', () {
    final day = DateTime(2026, 11, 10);
    final times = timesOn('Tromsø', day);
    final asr = times['ashar']!;
    expect(asr.difference(times['dzuhur']!).inMinutes, lessThan(20));
    expect(timesOn('Tromsø', day, offsets: {'dzuhur': 20})['ashar'], asr);
    expect(
      timesOn('Tromsø', DateTime(2026, 11, 23), offsets: {'ashar': 30}),
      isNot(contains('ashar')),
    );
  });

  test('the other four still sound and stay in the widget', () {
    final today = timesOn('Tromsø', DateTime(2026, 11, 23));
    final tomorrow = timesOn('Tromsø', DateTime(2026, 11, 24));
    final now = tz.TZDateTime(tz.getLocation('Europe/Oslo'), 2026, 11, 23);
    final requests = buildPrayerNotificationRequests(
      today: today,
      tomorrow: tomorrow,
      now: now,
    );
    expect(
      [
        for (final request in requests)
          if (!request.isReminder) request.prayerKey,
      ],
      [
        for (var day = 0; day < 2; day++) ...[
          'subuh',
          'dzuhur',
          'magrib',
          'isya',
        ],
      ],
    );
    expect(
      buildPrayerWidgetSlots(
        uses24Hours: true,
        todayTimes: today,
        tomorrowTimes: tomorrow,
      ),
      hasLength(8),
    );
  });

  group('on screen', () {
    late Directory tempDir;
    late DateTime now;
    DateTime at(int hour, [int minute = 0]) => tz.TZDateTime(
      tz.getLocation('Europe/Oslo'),
      2026,
      11,
      23,
      hour,
      minute,
    );

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('asr_near_poles');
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

    Future<void> open(
      WidgetTester tester,
      Widget screen, {
      double width = 400,
    }) async {
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => now),
            locationProvider.overrideWith(
              (ref) => LocationNotifier(_Tromso(), UpdateLocation(_Tromso())),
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

    testWidgets('Home shows five prayers and goes from Dhuhr to Maghrib', (
      tester,
    ) async {
      now = at(12);
      await open(tester, const HomeScreen());
      expect(find.text('Saat ini waktu Dzuhur'), findsOneWidget);
      expect(find.text('Menuju Magrib'), findsOneWidget);
      expect(find.text('Isya'), findsOneWidget);
      expect(find.text(_note), findsOneWidget);
      expect(find.bySemanticsLabel('Ashar, $_note'), findsOneWidget);

      now = at(20);
      await open(tester, const HomeScreen());
      expect(find.text('Menuju Subuh'), findsOneWidget);
    });

    testWidgets('so does the schedule, also on a small phone', (tester) async {
      now = at(9);
      await open(tester, const PrayerScheduleScreen(), width: 320);
      expect(find.text('Ashar'), findsOneWidget);
      expect(find.text(_note), findsOneWidget);
      expect(find.bySemanticsLabel('Ashar, $_note'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Dzuhur.*Berikutnya')), findsOne);
    });

    testWidgets('the evening dhikr opens from Maghrib', (tester) async {
      // The page asks for the times once, when it opens.
      final screen = Consumer(
        builder: (context, ref, _) =>
            ref.watch(prayerTimesProvider).todayTimes.isEmpty
            ? const SizedBox()
            : const DhikrScreen(),
      );
      int tab() => tester
          .widget<DefaultTabController>(find.byType(DefaultTabController))
          .initialIndex;
      now = at(12);
      await open(tester, screen);
      expect(tab(), 0);
      now = at(13);
      await open(tester, screen);
      expect(tab(), 1);
    });
  });
}

class _Tromso implements LocationRepository {
  static const _place = LocationEntity(
    latitude: 69.6492,
    longitude: 18.9553,
    city: 'Tromsø',
    country: 'Norway',
    timezoneName: 'Europe/Oslo',
  );

  @override
  Future<LocationEntity> getCachedLocation() async => _place;

  @override
  Future<LocationEntity?> getCurrentLocation() async => _place;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}
