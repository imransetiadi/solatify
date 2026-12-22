import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter/foundation.dart';

import '../../data/prayer_calculation_service.dart';
import '../../data/prayer_timezone_service.dart';
import '../entities/prayer_times_state_entity.dart';

class CalculatePrayerTimes {
  const CalculatePrayerTimes();

  /// Today's and tomorrow's times at the place. Worked out at once, with
  /// nothing to wait for, so results cannot arrive out of order.
  PrayerTimesStateEntity execute({
    required double latitude,
    required double longitude,
    required String country,
    String? timezoneName,
    required String method,
    required Map<String, int> offsets,
    AsrMadhab asrMadhab = AsrMadhab.standard,
    HighLatitudeRule highLatitudeRule = HighLatitudeRule.middle_of_the_night,
  }) {
    try {
      final now = DateTime.now();
      timezoneName ??= PrayerTimezoneService.inferTimezoneName(
        latitude: latitude,
        longitude: longitude,
        country: country,
      );

      final today = PrayerCalculationService.calculatePrayerTimes(
        latitude: latitude,
        longitude: longitude,
        date: now,
        method: method,
        timezoneName: timezoneName,
        offsets: offsets,
        asrMadhab: asrMadhab,
        highLatitudeRule: highLatitudeRule,
      );

      final tomorrow = PrayerCalculationService.calculatePrayerTimes(
        latitude: latitude,
        longitude: longitude,
        date: PrayerCalculationService.cityNoon(timezoneName, now, 1),
        method: method,
        timezoneName: timezoneName,
        offsets: offsets,
        asrMadhab: asrMadhab,
        highLatitudeRule: highLatitudeRule,
      );

      return PrayerTimesStateEntity(todayTimes: today, tomorrowTimes: tomorrow);
    } catch (e) {
      debugPrint('Prayer time calculation failed: $e');
      // Last-resort safe state — UI handles empty maps gracefully.
      return const PrayerTimesStateEntity(todayTimes: {}, tomorrowTimes: {});
    }
  }
}
