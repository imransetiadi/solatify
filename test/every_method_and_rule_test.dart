import 'dart:io';

import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_offsets.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';

const _cities = [
  ('Jakarta', -6.2088, 106.8456, 'Asia/Jakarta'),
  ('Makkah', 21.4225, 39.8262, 'Asia/Riyadh'),
  ('London', 51.5085, -0.1257, 'Europe/London'),
  ('Punta Arenas', -53.15, -70.9167, 'America/Punta_Arenas'),
];

/// Whatever is chosen in Settings, there are prayer times.
void main() {
  Map<String, DateTime> times(
    (String, double, double, String) city,
    DateTime day, {
    required String method,
    required HighLatitudeRule rule,
  }) => PrayerCalculationService.calculatePrayerTimes(
    latitude: city.$2,
    longitude: city.$3,
    date: PrayerCalculationService.noonOn(city.$4, day),
    method: method,
    highLatitudeRule: rule,
    timezoneName: city.$4,
  );

  for (final method in calculationMethodLabels.keys) {
    for (final rule in HighLatitudeRule.values) {
      test('$method with ${rule.name}', () {
        for (final city in _cities) {
          for (final month in [3, 6, 9, 12]) {
            final day = times(
              city,
              DateTime(2026, month, 21),
              method: method,
              rule: rule,
            );
            expect(day.keys, prayerOffsetKeys, reason: '${city.$1}, $month');
          }
        }
      });
    }
  }

  // Umm al-Qura and Qatar have an angle for Fajr, but fixed minutes for Isha.
  for (final (method, angle) in [('Makkah', 18.5), ('Qatar', 18.0)]) {
    test('$method: the twilight angle limits Fajr, Isha keeps its minutes', () {
      final city = _cities[2];
      final day = times(
        city,
        DateTime(2026, 6, 21),
        method: method,
        rule: HighLatitudeRule.twilight_angle,
      );
      expect(
        day['isya']!.difference(day['magrib']!),
        const Duration(minutes: 90),
      );
      // From 21:21 to 04:43.
      final night = const Duration(hours: 7, minutes: 22) * (angle / 60);
      final sunrise = PrayerCalculationService.calculateSunrise(
        latitude: city.$2,
        longitude: city.$3,
        date: PrayerCalculationService.noonOn(city.$4, DateTime(2026, 6, 21)),
        method: method,
        highLatitudeRule: HighLatitudeRule.twilight_angle,
        timezoneName: city.$4,
      );
      expect(
        sunrise.difference(day['subuh']!).inMinutes,
        closeTo(night.inMinutes, 2),
      );
    });
  }

  group('chosen in Settings', () {
    late Directory folder;

    setUp(() async {
      folder = Directory.systemTemp.createTempSync('method_and_rule');
      Hive.init(folder.path);
      await initializeDateFormatting('id_ID', null);
      for (final name in ['settings', 'prayer_tracker', 'location_cache']) {
        await Hive.openBox<dynamic>(name);
      }
      final settings = Hive.box<dynamic>('settings');
      await settings.put('calculation_method', 'Makkah');
      await settings.put('high_latitude_rule', 'twilight');
    });

    tearDown(() async {
      await Hive.close();
      if (folder.existsSync()) folder.deleteSync(recursive: true);
    });

    testWidgets('the app starts with times and shows them', (tester) async {
      final app = ProviderContainer();
      addTearDown(app.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: app,
          child: const MaterialApp(home: PrayerScheduleScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(app.read(prayerTimesProvider).todayTimes, hasLength(5));
      expect(find.text('Magrib'), findsOneWidget);
    });
  });
}
