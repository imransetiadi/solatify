import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// On the first and last nights of the year on which it gets dark enough for
/// Isha, the sun only just reaches its angle. The adhan package then gave an
/// Isha that was up to hours off, see packages/adhan/README_SOLATIFY.md.
void main() {
  tzdata.initializeTimeZones();

  Map<String, DateTime> timesOn(
    double latitude,
    double longitude,
    String zone,
    DateTime day, {
    String method = 'MWL',
  }) => PrayerCalculationService.calculatePrayerTimes(
    latitude: latitude,
    longitude: longitude,
    date: PrayerCalculationService.noonOn(zone, day),
    method: method,
    timezoneName: zone,
    offsets: const {},
  );

  // When the sun is 17 degrees below the horizon, as MWL has it, from PyEphem
  // 4 (an independent calculation), in UTC. After each, what the app gave.
  for (final (city, latitude, longitude, zone, day, isha) in [
    // 01:07
    (
      'London',
      51.509,
      -0.126,
      'Europe/London',
      DateTime(2026, 7, 15),
      DateTime.utc(2026, 7, 15, 23, 50),
    ),
    // 00:21
    (
      'Birmingham',
      52.481,
      -1.9,
      'Europe/London',
      DateTime(2026, 7, 21),
      DateTime.utc(2026, 7, 21, 23, 49),
    ),
    // 00:20
    (
      'Edinburgh',
      55.952,
      -3.196,
      'Europe/London',
      DateTime(2026, 8, 5),
      DateTime.utc(2026, 8, 5, 23, 48),
    ),
    // 23:15
    (
      'Losser',
      52.261,
      7.004,
      'Europe/Amsterdam',
      DateTime(2027, 7, 20),
      DateTime.utc(2027, 7, 20, 23, 15),
    ),
    // 16:11
    (
      'Orkanger',
      63.307,
      9.85,
      'Europe/Oslo',
      DateTime(2025, 8, 28),
      DateTime.utc(2025, 8, 28, 22, 45),
    ),
    // 01:41
    (
      'Edmonton',
      53.55,
      -113.469,
      'America/Edmonton',
      DateTime(2026, 7, 26),
      DateTime.utc(2026, 7, 27, 7, 12),
    ),
    // 23:50
    (
      'Kazan',
      55.789,
      49.122,
      'Europe/Moscow',
      DateTime(2026, 8, 4),
      DateTime.utc(2026, 8, 4, 20, 28),
    ),
  ]) {
    test('Isha in $city on ${day.day}/${day.month}/${day.year}', () {
      final time = timesOn(latitude, longitude, zone, day)['isya']!;
      expect(time.difference(isha).inMinutes.abs(), lessThanOrEqualTo(2));
    });
  }

  test('the short day after the polar night has its own sunset', () {
    // PyEphem: 11:03 in Moscow time. On the 27th the app gave a Fajr at 17:06
    // and a Maghrib two days later.
    final times = timesOn(
      67.499,
      64.053,
      'Europe/Moscow',
      DateTime(2026, 12, 28),
    );
    final sunset = DateTime.utc(2026, 12, 28, 8, 3);
    expect(
      times['magrib']!.difference(sunset).inMinutes.abs(),
      lessThanOrEqualTo(2),
    );
  });

  for (final method in ['MWL', 'Kemenag', 'Tehran', 'Turkey']) {
    test('$method: the times move little from day to day, all year', () {
      final wrong = <String>[];
      for (final (city, latitude, longitude, zone) in [
        ('London', 51.509, -0.126, 'Europe/London'),
        ('Losser', 52.261, 7.004, 'Europe/Amsterdam'),
        ('Birmingham', 52.481, -1.9, 'Europe/London'),
        ('Edinburgh', 55.952, -3.196, 'Europe/London'),
        ('Kazan', 55.789, 49.122, 'Europe/Moscow'),
        ('Oslo', 59.913, 10.746, 'Europe/Oslo'),
        ('Orkanger', 63.307, 9.85, 'Europe/Oslo'),
        ('Fairbanks', 64.838, -147.716, 'America/Anchorage'),
        ('Tromso', 69.649, 18.956, 'Europe/Oslo'),
        ('Vorkuta', 67.499, 64.053, 'Europe/Moscow'),
        ('Molochnyy', 68.854, 33.015, 'Europe/Moscow'),
        ('Punta Arenas', -53.151, -70.917, 'America/Punta_Arenas'),
      ]) {
        Map<String, DateTime>? before;
        for (var n = 0; n < 730; n++) {
          final day = DateTime(2026, 1, 1 + n);
          final Map<String, DateTime> times;
          try {
            times = timesOn(latitude, longitude, zone, day, method: method);
          } on SunDoesNotRiseOrSet {
            before = null;
            continue;
          }
          final order = times.values.toList();
          for (var i = 1; i < order.length; i++) {
            if (order[i].isBefore(order[i - 1])) wrong.add('$city $day $order');
          }
          for (final MapEntry(:key, :value) in times.entries) {
            final last = before?[key];
            if (last == null) continue;
            final moved = value.difference(last) - const Duration(days: 1);
            if (moved.inMinutes.abs() > 60) {
              wrong.add('$city $day $key $last $value');
            }
          }
          before = times;
        }
      }
      expect(wrong, isEmpty);
    });
  }
}
