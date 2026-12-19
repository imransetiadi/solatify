import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';

void main() {
  final cities = LocationService.defaultCities;

  test('there is no duplicate city in the same country', () {
    final keys = cities.map((c) => '${c.name}|${c.country}').toList();
    expect(keys.toSet().length, keys.length);
  });

  test('every city has valid coordinates', () {
    for (final c in cities) {
      expect(c.latitude, inInclusiveRange(-90, 90), reason: c.name);
      expect(c.longitude, inInclusiveRange(-180, 180), reason: c.name);
    }
  });

  test('every city resolves to a real timezone, not the fixed fallback', () {
    for (final c in cities) {
      final zone = PrayerTimezoneService.inferTimezoneName(
        latitude: c.latitude,
        longitude: c.longitude,
        country: c.country,
      );
      expect(zone.startsWith('Etc/'), isFalse, reason: '${c.name}: $zone');
    }
  });

  test('the world is covered beyond Indonesia', () {
    final countries = cities
        .map((c) => c.country)
        .where((c) => !c.contains('Indonesia'))
        .toSet();
    expect(countries.length, greaterThanOrEqualTo(40));
    expect(cities.any((c) => c.name == 'Istanbul'), isTrue);
    expect(cities.any((c) => c.name == 'Dhaka'), isTrue);
    expect(cities.any((c) => c.name == 'Lagos'), isTrue);
  });
}
