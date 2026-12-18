import 'dart:math' as math;

import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/qibla/data/repositories/native_compass_qibla_heading_repository.dart';

const _kaabaLat = 21.4225;
const _kaabaLng = 39.8262;

/// Independent great-circle initial bearing (spherical earth), 0-360.
double _referenceBearing(double lat, double lng) {
  final phi1 = lat * math.pi / 180;
  final phi2 = _kaabaLat * math.pi / 180;
  final dLambda = (_kaabaLng - lng) * math.pi / 180;
  final y = math.sin(dLambda) * math.cos(phi2);
  final x =
      math.cos(phi1) * math.sin(phi2) -
      math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

double _angleDiff(double a, double b) {
  final d = (a - b).abs() % 360;
  return d > 180 ? 360 - d : d;
}

void main() {
  group('Qibla bearing across the world', () {
    const cities = <String, (double, double)>{
      'Jakarta': (-6.2088, 106.8456),
      'Banda Aceh': (5.5483, 95.3238),
      'Jayapura': (-2.5337, 140.7181),
      'Kuala Lumpur': (3.139, 101.6869),
      'Dhaka': (23.8103, 90.4125),
      'Istanbul': (41.0082, 28.9784),
      'Cairo': (30.0444, 31.2357),
      'Lagos': (6.5244, 3.3792),
      'Cape Town': (-33.9249, 18.4241),
      'London': (51.5074, -0.1278),
      'New York': (40.7128, -74.006),
      'Los Angeles': (34.0522, -118.2437),
      'Sao Paulo': (-23.5505, -46.6333),
      'Sydney': (-33.8688, 151.2093),
      'Auckland': (-36.8509, 174.7645),
      'Reykjavik': (64.1466, -21.9426),
    };

    for (final entry in cities.entries) {
      test('${entry.key} matches the great-circle bearing', () {
        final (lat, lng) = entry.value;
        final qibla = Qibla(Coordinates(lat, lng)).direction;
        expect(qibla, inInclusiveRange(0, 360));
        expect(
          _angleDiff(qibla, _referenceBearing(lat, lng)),
          lessThan(0.5),
          reason: entry.key,
        );
      });
    }

    test('standing at the Kaaba does not produce NaN', () {
      final qibla = Qibla(Coordinates(_kaabaLat, _kaabaLng)).direction;
      expect(qibla.isNaN, isFalse);
    });
  });

  group('compass event parsing edge cases', () {
    test('negative heading wraps into 0-360', () {
      final heading = NativeCompassQiblaHeadingRepository.parseCompassEvent({
        'heading': -10.0,
      });
      expect(heading.degrees, closeTo(350.0, 1e-9));
    });

    test('a NaN heading means no heading', () {
      final heading = NativeCompassQiblaHeadingRepository.parseCompassEvent({
        'heading': double.nan,
      });
      expect(heading.degrees, isNull);
    });
  });
}
