import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/qibla/domain/entities/sun_position.dart';

/// Reference values from PyEphem 4.2.1 (VSOP87), without refraction:
/// place, UTC time, latitude, longitude, azimuth, altitude.
const _reference = <(String, String, double, double, double, double)>[
  ('Jakarta', '2026-12-22 01:00Z', -6.2088, 106.8456, 113.82, 32.00),
  ('Jakarta', '2026-12-22 08:30Z', -6.2088, 106.8456, 245.71, 34.73),
  ('Jakarta', '2026-06-21 06:00Z', -6.2088, 106.8456, 332.16, 56.30),
  ('Jakarta', '2027-05-28 09:18Z', -6.2088, 106.8456, 295.18, 18.75),
  ('Jakarta', '2026-09-23 23:00Z', -6.2088, 106.8456, 89.96, 3.81),
  ('Kuala Lumpur', '2026-12-22 01:00Z', 3.139, 101.6869, 117.22, 23.30),
  ('Kuala Lumpur', '2026-12-22 08:30Z', 3.139, 101.6869, 238.39, 34.92),
  ('Kuala Lumpur', '2026-06-21 06:00Z', 3.139, 101.6869, 332.78, 66.97),
  ('Kuala Lumpur', '2027-05-28 09:18Z', 3.139, 101.6869, 292.57, 27.26),
  ('London', '2026-12-22 08:30Z', 51.5074, -0.1278, 133.45, 2.19),
  ('London', '2026-06-21 06:00Z', 51.5074, -0.1278, 74.48, 17.80),
  ('London', '2027-03-20 15:00Z', 51.5074, -0.1278, 229.94, 27.00),
  ('London', '2027-05-28 09:18Z', 51.5074, -0.1278, 118.98, 46.92),
  ('London', '2030-10-10 12:00Z', 51.5074, -0.1278, 183.65, 31.66),
  ('New York', '2027-03-20 15:00Z', 40.7128, -74.006, 137.55, 40.50),
  ('New York', '2028-02-29 21:00Z', 40.7128, -74.006, 242.21, 18.29),
  ('New York', '2030-10-10 12:00Z', 40.7128, -74.006, 107.90, 9.86),
  ('Sydney', '2026-12-22 01:00Z', -33.8688, 151.2093, 51.77, 74.32),
  ('Sydney', '2026-12-22 08:30Z', -33.8688, 151.2093, 245.60, 5.81),
  ('Sydney', '2026-06-21 06:00Z', -33.8688, 151.2093, 305.92, 8.65),
  ('Sydney', '2028-02-29 21:00Z', -33.8688, 151.2093, 89.00, 15.06),
  ('Sydney', '2026-09-23 23:00Z', -33.8688, 151.2093, 58.44, 38.47),
  ('Cape Town', '2026-12-22 08:30Z', -33.9249, 18.4241, 79.32, 58.80),
  ('Cape Town', '2027-03-20 15:00Z', -33.9249, 18.4241, 286.75, 23.34),
  ('Cape Town', '2027-05-28 09:18Z', -33.9249, 18.4241, 23.33, 31.00),
  ('Cape Town', '2030-10-10 12:00Z', -33.9249, 18.4241, 318.68, 56.25),
  ('Reykjavik', '2026-06-21 06:00Z', 64.1466, -21.9426, 60.10, 11.86),
  ('Reykjavik', '2027-03-20 15:00Z', 64.1466, -21.9426, 203.28, 23.90),
  ('Reykjavik', '2027-05-28 09:18Z', 64.1466, -21.9426, 106.12, 31.41),
  ('Reykjavik', '2030-10-10 12:00Z', 64.1466, -21.9426, 160.49, 17.71),
  ('Istanbul', '2026-12-22 08:30Z', 41.0082, 28.9784, 157.10, 22.06),
  ('Istanbul', '2026-06-21 06:00Z', 41.0082, 28.9784, 89.11, 36.28),
  ('Istanbul', '2027-03-20 15:00Z', 41.0082, 28.9784, 257.97, 13.34),
  ('Istanbul', '2027-05-28 09:18Z', 41.0082, 28.9784, 151.62, 68.40),
  ('Istanbul', '2030-10-10 12:00Z', 41.0082, 28.9784, 219.61, 33.82),
];

double _difference(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

void main() {
  for (final (place, time, lat, lng, azimuth, altitude) in _reference) {
    test('sun over $place at $time', () {
      final sun = SunPosition.at(
        DateTime.parse(time),
        latitude: lat,
        longitude: lng,
      );
      expect(sun.azimuth, inInclusiveRange(0, 360));
      expect(_difference(sun.azimuth, azimuth), lessThan(0.1));
      expect(sun.altitude, closeTo(altitude, 0.05));
    });
  }

  test('local and UTC times for the same moment agree', () {
    final utc = DateTime.utc(2026, 12, 22, 1);
    final a = SunPosition.at(utc, latitude: -6.2, longitude: 106.8);
    final b = SunPosition.at(utc.toLocal(), latitude: -6.2, longitude: 106.8);
    expect(a.azimuth, b.azimuth);
  });

  test('when the sun is above the Kaaba, it stands in the Qibla direction', () {
    // The sun passes over Makkah on 28 May around 09:18 UTC, so anywhere it
    // is visible then its azimuth must equal the Qibla bearing.
    final moment = DateTime.utc(2027, 5, 28, 9, 18);
    final overMakkah = SunPosition.at(
      moment,
      latitude: 21.4225,
      longitude: 39.8262,
    );
    expect(overMakkah.altitude, greaterThan(89.5));

    for (final (lat, lng) in const [
      (-6.2088, 106.8456), // Jakarta
      (3.139, 101.6869), // Kuala Lumpur
      (51.5074, -0.1278), // London
      (6.5244, 3.3792), // Lagos
    ]) {
      final sun = SunPosition.at(moment, latitude: lat, longitude: lng);
      final qibla = Qibla(Coordinates(lat, lng)).direction;
      expect(_difference(sun.azimuth, qibla), lessThan(0.5));
    }
  });

  test('only a sun that gives a readable shadow is usable', () {
    SunPosition at(double altitude) =>
        SunPosition(azimuth: 90, altitude: altitude);
    expect(at(-10).isUsableForDirection, isFalse);
    expect(at(2.9).isUsableForDirection, isFalse);
    expect(at(3).isUsableForDirection, isTrue);
    expect(at(70).isUsableForDirection, isTrue);
    expect(at(74).isUsableForDirection, isFalse);
  });
}
