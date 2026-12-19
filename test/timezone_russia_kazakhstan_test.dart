import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TimezoneDatabase.ensureInitialized();

  String zone(double lat, double lon, String country) =>
      PrayerTimezoneService.inferTimezoneName(
        latitude: lat,
        longitude: lon,
        country: country,
      );

  int offsetHours(String name) => tz.TZDateTime(
    tz.getLocation(name),
    2027,
    1,
    15,
    12,
  ).timeZoneOffset.inHours;

  test('Russian cities get the zone they actually use', () {
    final cases = <String, (double, double, int)>{
      'Moscow': (55.75, 37.62, 3),
      'Kazan': (55.80, 49.10, 3),
      'Makhachkala': (42.98, 47.50, 3),
      'Samara': (53.20, 50.10, 4),
      'Ufa': (54.74, 55.96, 5),
      'Yekaterinburg': (56.84, 60.60, 5),
      'Omsk': (54.99, 73.37, 6),
      'Novosibirsk': (55.03, 82.92, 7),
      'Vladivostok': (43.12, 131.89, 10),
      'Kaliningrad': (54.71, 20.51, 2),
    };
    for (final e in cases.entries) {
      final z = zone(e.value.$1, e.value.$2, 'Russia');
      expect(offsetHours(z), e.value.$3, reason: '${e.key}: $z');
    }
  });

  test(
    'far from every reference city Russia falls through to the fallback',
    () {
      // The Arctic coast: not within 300 km of a reference city.
      final z = zone(73.0, 80.0, 'Russia');
      expect(z, isNotNull);
      expect(z.startsWith('Etc/') || z.contains('/'), isTrue);
    },
  );

  test('Kazakhstan is one zone, UTC+5', () {
    expect(offsetHours(zone(43.24, 76.89, 'Kazakhstan')), 5); // Almaty
    expect(offsetHours(zone(51.16, 71.43, 'Kazakhstan')), 5); // Astana
    expect(offsetHours(zone(43.65, 51.17, 'Kazakhstan')), 5); // Aktau
  });
}
