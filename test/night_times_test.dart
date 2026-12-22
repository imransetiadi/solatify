import 'dart:io';

import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/night_times.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

const _cities = <String, (double, double, String)>{
  'Jakarta': (-6.2088, 106.8456, 'Asia/Jakarta'),
  'Makkah': (21.4225, 39.8262, 'Asia/Riyadh'),
  'New York': (40.7128, -74.0060, 'America/New_York'),
  'London': (51.5074, -0.1278, 'Europe/London'),
  'Cape Town': (-33.9249, 18.4241, 'Africa/Johannesburg'),
};

DateTime? _lastThird(String city, DateTime date, {String method = 'MWL'}) {
  final (lat, lng, zone) = _cities[city]!;
  Map<String, DateTime> on(DateTime day) =>
      PrayerCalculationService.calculatePrayerTimes(
        latitude: lat,
        longitude: lng,
        date: day,
        method: method,
        timezoneName: zone,
      );
  return lastThirdOfNight(
    maghrib: on(date)['magrib']!,
    nextFajr: on(date.add(const Duration(days: 1)))['subuh']!,
  );
}

void main() {
  tzdata.initializeTimeZones();

  group('last third of the night', () {
    test('starts after two thirds of the time from Maghrib to Fajr', () {
      expect(
        lastThirdOfNight(
          maghrib: DateTime(2026, 12, 22, 18),
          nextFajr: DateTime(2026, 12, 23, 4, 30),
        ),
        DateTime(2026, 12, 23, 1),
      );
    });

    test('is rounded up, so the minute shown lies inside it', () {
      // 10 h 31 min: two thirds are 7 h 0 min 40 s.
      expect(
        lastThirdOfNight(
          maghrib: DateTime(2026, 12, 22, 18),
          nextFajr: DateTime(2026, 12, 23, 4, 31),
        ),
        DateTime(2026, 12, 23, 1, 1),
      );
    });

    test('agrees with the adhan library around the world and the year', () {
      for (final MapEntry(key: city, value: (lat, lng, _)) in _cities.entries) {
        for (var month = 1; month <= 12; month++) {
          final reference = SunnahTimes(
            PrayerTimes(
              Coordinates(lat, lng),
              DateComponents(2027, month, 14),
              CalculationMethod.muslim_world_league.getParameters(),
            ),
          ).lastThirdOfTheNight;
          final got = _lastThird(city, DateTime.utc(2027, month, 14, 12))!;
          expect(
            got.difference(reference).inMinutes.abs(),
            lessThanOrEqualTo(1),
            reason: '$city, month $month: $got, $reference',
          );
        }
      }
    });

    test('counts real hours in the night the clock changes', () {
      // New York, 14 March 2027: 02:00 becomes 03:00.
      final before = _lastThird('New York', DateTime.utc(2027, 3, 12, 17))!;
      final change = _lastThird('New York', DateTime.utc(2027, 3, 13, 17))!;
      expect(
        change.toUtc().difference(before.toUtc()).inMinutes,
        closeTo(24 * 60, 2),
      );
      expect(change.day, 14);
    });

    test('has none where the times enclose no night', () {
      final maghrib = DateTime(2026, 6, 21, 23);
      expect(lastThirdOfNight(maghrib: maghrib, nextFajr: maghrib), isNull);
      expect(
        lastThirdOfNight(
          maghrib: maghrib,
          nextFajr: maghrib.add(const Duration(days: 1)),
        ),
        isNull,
      );
    });
  });

  group('schedule page', () {
    late Directory dir;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('night_times');
      Hive.init(dir.path);
      await initializeDateFormatting('id_ID', null);
      for (final box in [
        'settings',
        'prayer_tracker',
        'location_cache',
        'prayer_schedules',
      ]) {
        await Hive.openBox<dynamic>(box);
      }
    });

    tearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });

    Future<void> open(WidgetTester tester, String language) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('id'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: PrayerScheduleScreen(initialDate: DateTime(2026, 12, 22, 12)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows it under Isha, with what it is', (tester) async {
      await open(tester, 'id');
      final line = find.textContaining('Sepertiga malam terakhir');
      expect(line, findsOneWidget);
      expect(
        tester.getTopLeft(line).dy,
        greaterThan(tester.getBottomLeft(find.text('Isya')).dy),
      );

      final expected = _lastThird(
        'Jakarta',
        DateTime.utc(2026, 12, 22, 5),
        method: 'Kemenag',
      )!;
      final clock =
          '${expected.hour.toString().padLeft(2, '0')}:'
          '${expected.minute.toString().padLeft(2, '0')}';
      expect(find.text(clock), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Sepertiga malam terakhir, $clock. '
          'Sampai Subuh, malam dihitung dari Magrib.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('in English', (tester) async {
      await open(tester, 'en');
      expect(
        find.text(
          'Last third of the night · '
          'Until Fajr, the night counted from Maghrib.',
        ),
        findsOneWidget,
      );
    });
  });
}
