import 'dart:math' as math;

/// Where the sun stands in the sky, used to find the Qibla on phones without
/// a compass.
class SunPosition {
  const SunPosition({required this.azimuth, required this.altitude});

  /// The sun at [time] for a place on earth. Uses the low-precision formulas
  /// of the Astronomical Almanac, good to about 0.01° between 1950 and 2050.
  factory SunPosition.at(
    DateTime time, {
    required double latitude,
    required double longitude,
  }) {
    // Days since noon on 1 January 2000 (J2000.0).
    final days =
        time.millisecondsSinceEpoch / Duration.millisecondsPerDay - 10957.5;

    final meanAnomaly = _radians(357.528 + 0.9856003 * days);
    final eclipticLongitude = _radians(
      280.460 +
          0.9856474 * days +
          1.915 * math.sin(meanAnomaly) +
          0.020 * math.sin(2 * meanAnomaly),
    );
    final obliquity = _radians(23.439 - 0.0000004 * days);
    final rightAscension = math.atan2(
      math.cos(obliquity) * math.sin(eclipticLongitude),
      math.cos(eclipticLongitude),
    );
    final declination = math.asin(
      math.sin(obliquity) * math.sin(eclipticLongitude),
    );

    final siderealTime = _radians(280.46061837 + 360.98564736629 * days);
    final hourAngle = siderealTime + _radians(longitude) - rightAscension;
    final phi = _radians(latitude);

    final altitude = math.asin(
      math.sin(phi) * math.sin(declination) +
          math.cos(phi) * math.cos(declination) * math.cos(hourAngle),
    );
    final azimuth = math.atan2(
      -math.sin(hourAngle) * math.cos(declination),
      math.sin(declination) * math.cos(phi) -
          math.cos(declination) * math.sin(phi) * math.cos(hourAngle),
    );

    return SunPosition(
      azimuth: (azimuth * 180 / math.pi) % 360,
      altitude: altitude * 180 / math.pi,
    );
  }

  /// Lower than this the sun is usually behind houses and trees.
  static const double minUsableAltitude = 3;

  /// Higher than this shadows are too short to read a direction from.
  static const double maxUsableAltitude = 70;

  /// Degrees clockwise from true north (0–360).
  final double azimuth;

  /// Degrees above the horizon; negative at night.
  final double altitude;

  /// Whether a shadow shows clearly enough where the sun is.
  bool get isUsableForDirection =>
      altitude >= minUsableAltitude && altitude <= maxUsableAltitude;

  static double _radians(double degrees) => degrees * math.pi / 180;
}
