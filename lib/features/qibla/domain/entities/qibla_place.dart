import 'dart:math' as math;

import 'package:adhan/adhan.dart';

/// A position measured by the phone.
class PhonePosition {
  const PhonePosition({
    required this.latitude,
    required this.longitude,
    this.accuracyMeters = 0,
  });

  final double latitude;
  final double longitude;

  /// How far the real position may be from this one.
  final double accuracyMeters;
}

enum QiblaPlaceStatus {
  /// The place of the prayer times.
  saved,

  /// Like [saved], but the phone was last seen elsewhere and does not find its
  /// position now.
  savedElsewhere,

  /// The phone is looking for its position. There is no direction meanwhile.
  measuring,

  /// The position of the phone.
  measured,

  /// The position is needed here, but the phone did not find it.
  notFound,

  /// The position is needed here, but the phone knows it only roughly.
  rough,

  /// Like [rough], because the user allowed no more than that.
  approximateOnly,
}

/// The place from which the direction to the Kaaba is taken.
class QiblaPlace {
  const QiblaPlace({
    required this.latitude,
    required this.longitude,
    required this.status,
    this.isNearKaaba = false,
  });

  final double latitude;
  final double longitude;
  final QiblaPlaceStatus status;

  /// Whether the direction differs from one part of the town to the next here.
  final bool isNearKaaba;

  /// False where any direction shown would be a guess.
  bool get hasDirection =>
      status == QiblaPlaceStatus.saved ||
      status == QiblaPlaceStatus.savedElsewhere ||
      status == QiblaPlaceStatus.measured;

  static const _kaabaLatitude = 21.4225241;
  static const _kaabaLongitude = 39.8261818;

  /// A town stands for one point of it. Closer to the Kaaba than this, that
  /// point can turn the direction by more than 5 degrees, in Makkah by any
  /// angle.
  static const double nearMeters = 100000;

  /// A phone further than this from the saved place is on a journey.
  static const double awayMeters = 100000;

  /// So is one where the direction is another one by more than this. 18
  /// kilometres are enough in Madinah, where [awayMeters] turn it by 17 degrees.
  static const double awayDegrees = 3;

  /// The error of a direction that is still shown, in degrees.
  static const double toleratedDegrees = 10;

  static bool isNear(double latitude, double longitude) =>
      metersToKaaba(latitude, longitude) < nearMeters;

  static double metersToKaaba(double latitude, double longitude) =>
      metersBetween(latitude, longitude, _kaabaLatitude, _kaabaLongitude);

  /// The direction to the Kaaba, in degrees clockwise from true north.
  static double directionFrom(double latitude, double longitude) =>
      Qibla(Coordinates(latitude, longitude)).direction;

  /// Whether the direction from here says nothing about the one at [position].
  bool isElsewhere(PhonePosition position) {
    final PhonePosition(latitude: lat, longitude: lng) = position;
    if (isNear(lat, lng)) return true;
    if (metersBetween(lat, lng, latitude, longitude) > awayMeters) return true;
    final turn =
        (directionFrom(lat, lng) - directionFrom(latitude, longitude)) % 360;
    return math.min(turn, 360 - turn) > awayDegrees;
  }

  /// How far the direction may be wrong, for the accuracy of [position].
  static double possibleError(PhonePosition position) {
    final distance = metersToKaaba(position.latitude, position.longitude);
    if (position.accuracyMeters >= distance) return 180;
    return math.asin(position.accuracyMeters / distance) * 180 / math.pi;
  }

  static double metersBetween(
    double latitude,
    double longitude,
    double otherLatitude,
    double otherLongitude,
  ) {
    const radius = 6371000.0;
    double radians(double degrees) => degrees * math.pi / 180;
    final byLatitude = math.sin(radians(otherLatitude - latitude) / 2);
    final byLongitude = math.sin(radians(otherLongitude - longitude) / 2);
    final a =
        byLatitude * byLatitude +
        math.cos(radians(latitude)) *
            math.cos(radians(otherLatitude)) *
            byLongitude *
            byLongitude;
    return 2 * radius * math.asin(math.sqrt(math.min(1, a)));
  }
}
