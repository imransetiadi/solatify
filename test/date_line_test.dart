import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  Map<String, DateTime> timesOf(
    double latitude,
    double longitude,
    String timezoneName,
    DateTime day,
  ) => PrayerCalculationService.calculatePrayerTimes(
    latitude: latitude,
    longitude: longitude,
    date: PrayerCalculationService.noonOn(timezoneName, day),
    method: 'MWL',
    timezoneName: timezoneName,
    offsets: const {},
  );

  // Sunrise and sunset from api.sunrise-sunset.org, read on 2026-12-22. On
  // 13 December solar noon in Suva is at midnight UTC, within 10 seconds.
  for (final (place, latitude, longitude, zone, sunrise, sunset) in [
    (
      'Suva',
      -18.1416,
      178.4415,
      'Pacific/Fiji',
      DateTime.utc(2026, 11, 15, 17, 21, 51),
      DateTime.utc(2026, 11, 16, 6, 19, 37),
    ),
    (
      'Suva',
      -18.1416,
      178.4415,
      'Pacific/Fiji',
      DateTime.utc(2026, 12, 12, 17, 24, 1),
      DateTime.utc(2026, 12, 13, 6, 36, 18),
    ),
    (
      'Suva',
      -18.1416,
      178.4415,
      'Pacific/Fiji',
      DateTime.utc(2026, 6, 14, 18, 35, 11),
      DateTime.utc(2026, 6, 15, 5, 38, 7),
    ),
    (
      'Apia',
      -13.8333,
      -171.7667,
      'Pacific/Apia',
      DateTime.utc(2026, 11, 15, 16, 48, 54),
      DateTime.utc(2026, 11, 16, 5, 34, 33),
    ),
    (
      "Nuku'alofa",
      -21.1394,
      -175.2018,
      'Pacific/Tongatapu',
      DateTime.utc(2026, 6, 15, 18, 15, 50),
      DateTime.utc(2026, 6, 16, 5, 7, 1),
    ),
  ]) {
    final day = DateTime(sunset.year, sunset.month, sunset.day);
    test('$place on ${day.day}/${day.month} agrees with another source', () {
      final maghrib = timesOf(latitude, longitude, zone, day)['magrib']!;
      expect(maghrib.difference(sunset).inSeconds.abs(), lessThan(120));
      expect(maghrib.day, day.day);

      final terbit = PrayerCalculationService.calculateSunrise(
        latitude: latitude,
        longitude: longitude,
        date: PrayerCalculationService.noonOn(zone, day),
        method: 'MWL',
        timezoneName: zone,
      );
      expect(terbit.difference(sunrise).inSeconds.abs(), lessThan(120));
      expect(terbit.day, day.day);
    });
  }

  test('near the date line every day of the year has its own times', () {
    final towns = BundledTowns.parse(
      File('assets/places/towns.txt').readAsStringSync(),
    ).towns.where((town) => town.longitude.abs() > 165).toList();
    expect(towns.length, greaterThan(200));

    final wrong = <String>[];
    // One town for each degree of longitude in a time zone.
    final seen = <String>{};
    for (final town in towns) {
      final zone = town.timezoneName!;
      if (!seen.add('$zone ${town.longitude.round()}')) continue;
      Map<String, DateTime>? before;
      for (var n = 0; n < 366; n++) {
        final day = DateTime(2026, 1, 1 + n);
        final Map<String, DateTime> times;
        try {
          times = timesOf(town.latitude, town.longitude, zone, day);
        } on SunDoesNotRiseOrSet {
          before = null;
          continue;
        }
        final order = [
          times['subuh']!,
          times['dzuhur']!,
          ?times['ashar'],
          times['magrib']!,
          times['isya']!,
        ];
        final ascending = [
          for (var i = 1; i < order.length; i++) order[i].isAfter(order[i - 1]),
        ].every((later) => later);
        final step = before == null
            ? const Duration(days: 1)
            : times['dzuhur']!.difference(before['dzuhur']!);
        // Dhuhr moves by at most half a minute a day; adhan rounds it.
        if (times['dzuhur']!.day != day.day ||
            !ascending ||
            (step - const Duration(days: 1)).inMinutes.abs() > 2) {
          wrong.add('${town.name} ${day.day}/${day.month}: $order');
        }
        before = times;
      }
    }
    expect(seen.length, greaterThan(40));
    expect(wrong, isEmpty);
  });
}
