import 'package:adhan/adhan.dart';
import 'package:solatify/core/utils/calendar_days.dart';

/// Prints what must be the same on every phone, whatever its time zone. Run by
/// phone_zone_test.dart, once for each zone.
void main() {
  for (final (latitude, longitude) in const [
    (1.3521, 103.8198), // Singapore
    (31.5204, 74.3587), // Lahore
    (39.7392, -104.9903), // Denver
    (-33.8688, 151.2093), // Sydney
    (51.5074, -0.1278), // London
  ]) {
    for (final method in [
      CalculationMethod.muslim_world_league,
      CalculationMethod.moon_sighting_committee,
    ]) {
      for (var day = 0; day < 365; day++) {
        final date = DateTime.utc(2026, 1, 1 + day);
        final times = PrayerTimes(
          Coordinates(latitude, longitude),
          DateComponents.from(date),
          method.getParameters(),
        );
        final minutes = [
          for (final time in [
            times.fajr,
            times.sunrise,
            times.dhuhr,
            times.asr,
            times.maghrib,
            times.isha,
          ])
            time.difference(date).inMinutes,
        ];
        print('$latitude ${method.name} $date $minutes');
      }
    }
  }

  var day = DateTime(2026);
  for (var index = 0; index < 730; index++) {
    print('day $index ${day == DateTime(2026, 1, 1 + index)}');
    day = addCalendarDays(day, 1);
  }
}
