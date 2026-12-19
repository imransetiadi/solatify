import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Kemenag RI published Terbit (sunrise), Bimas Islam data via
/// api.myquran.com, fetched 2026-12-19, same cities and dates as
/// prayer_method_standard_test.dart.
const _terbit = <String, String>{
  'jakarta|2026/01/15': '05:45',
  'jakarta|2026/04/15': '05:50',
  'jakarta|2026/07/15': '06:02',
  'jakarta|2026/11/08': '05:22',
  'surabaya|2026/01/15': '05:20',
  'surabaya|2026/04/15': '05:28',
  'surabaya|2026/07/15': '05:40',
  'surabaya|2026/11/08': '04:57',
  'makassar|2026/01/15': '05:57',
  'makassar|2026/04/15': '05:59',
  'makassar|2026/07/15': '06:10',
  'makassar|2026/11/08': '05:33',
  'medan|2026/01/15': '06:33',
  'medan|2026/04/15': '06:16',
  'medan|2026/07/15': '06:19',
  'medan|2026/11/08': '06:07',
  'jayapura|2026/01/15': '05:36',
  'jayapura|2026/04/15': '05:33',
  'jayapura|2026/07/15': '05:40',
  'jayapura|2026/11/08': '05:11',
  'denpasar|2026/01/15': '06:08',
  'denpasar|2026/04/15': '06:19',
  'denpasar|2026/07/15': '06:32',
  'denpasar|2026/11/08': '05:46',
  'bandaaceh|2026/01/15': '06:50',
  'bandaaceh|2026/04/15': '06:28',
  'bandaaceh|2026/07/15': '06:29',
  'bandaaceh|2026/11/08': '06:22',
};

const _cities = <String, (double, double, String)>{
  'jakarta': (-6.2088, 106.8456, 'Asia/Jakarta'),
  'surabaya': (-7.2575, 112.7521, 'Asia/Jakarta'),
  'makassar': (-5.1477, 119.4327, 'Asia/Makassar'),
  'medan': (3.5952, 98.6722, 'Asia/Jakarta'),
  'jayapura': (-2.5916, 140.6690, 'Asia/Jayapura'),
  'denpasar': (-8.6705, 115.2126, 'Asia/Makassar'),
  'bandaaceh': (5.5483, 95.3238, 'Asia/Jakarta'),
};

DateTime _sunrise(String city, String date, String method) {
  final (lat, lng, zone) = _cities[city]!;
  final p = date.split('/').map(int.parse).toList();
  return PrayerCalculationService.calculateSunrise(
    latitude: lat,
    longitude: lng,
    date: DateTime.utc(p[0], p[1], p[2], 5),
    method: method,
    timezoneName: zone,
  );
}

void main() {
  tzdata.initializeTimeZones();

  test('Kemenag sunrise matches published Terbit to within a minute', () {
    var exact = 0;
    _terbit.forEach((key, reference) {
      final [city, date] = key.split('|');
      final got = _sunrise(city, date, 'Kemenag');
      final ref = reference.split(':').map(int.parse).toList();
      final diff = got.hour * 60 + got.minute - (ref[0] * 60 + ref[1]);
      expect(diff.abs(), lessThanOrEqualTo(1), reason: key);
      if (diff == 0) exact++;
    });
    // 19 of 28 when calibrated; guard against drifting back.
    expect(exact / _terbit.length, greaterThanOrEqualTo(0.6));
  });

  test('other methods use the plain astronomical sunrise', () {
    final got = _sunrise('jakarta', '2026/11/08', 'MWL');
    final (lat, lng, zone) = _cities['jakarta']!;
    final reference = PrayerTimes(
      Coordinates(lat, lng),
      DateComponents(2026, 11, 8),
      CalculationMethod.muslim_world_league.getParameters(),
    ).sunrise;
    expect(got.toUtc(), reference.toUtc());
    expect(tz.getLocation(zone), isNotNull);
  });

  test('sunrise falls between Fajr and Dhuhr', () {
    for (final method in ['Kemenag', 'MWL', 'Makkah', 'Turkey']) {
      final (lat, lng, zone) = _cities['jakarta']!;
      final date = DateTime.utc(2026, 11, 8, 5);
      final times = PrayerCalculationService.calculatePrayerTimes(
        latitude: lat,
        longitude: lng,
        date: date,
        method: method,
        timezoneName: zone,
      );
      final sunrise = _sunrise('jakarta', '2026/11/08', method);
      expect(sunrise.isAfter(times['subuh']!), isTrue, reason: method);
      expect(sunrise.isBefore(times['dzuhur']!), isTrue, reason: method);
    }
  });
}
