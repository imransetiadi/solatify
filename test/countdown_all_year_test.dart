import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/calculate_prayer_times.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// The countdown must always go to the first prayer after now, also where a
/// prayer begins on another date than its own, or the clocks change. The one
/// exception is an Isha that rounding puts a few minutes after Fajr.
void main() {
  tzdata.initializeTimeZones();

  for (final (city, latitude, longitude, zone) in [
    ('Jakarta', -6.2088, 106.8456, 'Asia/Jakarta'),
    ('Makkah', 21.4225, 39.8262, 'Asia/Riyadh'),
    // Fajr before midnight in summer.
    ('Kazan', 55.789, 49.122, 'Europe/Moscow'),
    ('Vorkuta', 67.4988, 64.0525, 'Europe/Moscow'),
    // Isha after midnight in summer.
    ('Paris', 48.8566, 2.3522, 'Europe/Paris'),
    ('Helsinki', 60.1695, 24.9354, 'Europe/Helsinki'),
    // Maghrib after midnight too.
    ('Fairbanks', 64.8378, -147.7164, 'America/Anchorage'),
    ('Reykjavik', 64.1355, -21.8954, 'Atlantic/Reykjavik'),
    // Days without sunrise or sunset.
    ('Tromso', 69.6489, 18.9551, 'Europe/Oslo'),
    // Near the date line.
    ('Suva', -18.1416, 178.4415, 'Pacific/Fiji'),
    ('Apia', -13.8333, -171.7667, 'Pacific/Apia'),
    // The clocks change at midnight.
    ('Cairo', 30.0444, 31.2357, 'Africa/Cairo'),
    ('Beirut', 33.8938, 35.5018, 'Asia/Beirut'),
    ('Santiago', -33.4489, -70.6693, 'America/Santiago'),
  ]) {
    test('$city, every day of 2026', () {
      final timeline = <(String, DateTime)>[];
      Map<String, DateTime>? before;
      for (var n = -1; n <= 368; n++) {
        final Map<String, DateTime> times;
        try {
          times = PrayerCalculationService.calculatePrayerTimes(
            latitude: latitude,
            longitude: longitude,
            date: PrayerCalculationService.noonOn(zone, DateTime(2026, 1, n)),
            method: 'MWL',
            timezoneName: zone,
            offsets: const {},
          );
        } on SunDoesNotRiseOrSet {
          before = null;
          continue;
        }
        // An Isha that comes well after the next Fajr is never waited for.
        final fajr = times['subuh']!;
        final isha = before?['isya'];
        if (isha != null && isha.difference(fajr).inMinutes > 5) {
          timeline.removeLast();
        }
        timeline.addAll([
          for (final MapEntry(:key, :value) in times.entries) (key, value),
        ]);
        before = times;
      }

      final wrong = <String>[];
      var checked = 0;
      void check(DateTime now, (String, DateTime) next) {
        final state = CalculatePrayerTimes(clock: () => now).execute(
          latitude: latitude,
          longitude: longitude,
          country: '',
          timezoneName: zone,
          method: 'MWL',
          offsets: const {},
        );
        if (state.todayTimes.isNotEmpty &&
            isPrayerScheduleStale(state.todayTimes, now)) {
          wrong.add('$now: the schedule is taken for an old one');
        }
        final slot = resolvePrayerSlot(
          now: now,
          today: state.todayTimes,
          tomorrow: state.tomorrowTimes,
          lateTimes: state.lateTimes,
        );
        // Nothing to count down to: the page says so.
        if (slot == null && (state.noTimesToday || state.noTimesFromTomorrow)) {
          return;
        }
        checked++;
        if (slot?.nextTime != next.$2) {
          wrong.add('$now: ${slot?.nextKey} ${slot?.nextTime}, not $next');
        }
      }

      for (var i = 1; i < timeline.length; i++) {
        final (_, begins) = timeline[i - 1];
        var (_, ends) = timeline[i];
        // Fajr ends the wait for an Isha that rounding puts after it.
        if (i + 1 < timeline.length && timeline[i + 1].$2.isBefore(ends)) {
          ends = timeline[i + 1].$2;
        }
        if (!begins.isBefore(ends)) continue;
        // When a prayer begins, a minute before the next one, and in between
        // at midnight, when another schedule takes over.
        final midnight = PrayerCalculationService.cityDayStart(zone, begins, 1);
        for (final now in {
          begins,
          ends.subtract(const Duration(minutes: 1)),
          midnight.subtract(const Duration(minutes: 1)),
          midnight,
        }) {
          if (now.isBefore(begins) || !now.isBefore(ends)) continue;
          check(now, timeline[i]);
        }
      }
      expect(wrong, isEmpty, reason: '${wrong.length} of $checked');
      expect(checked, greaterThan(2500));
    });
  }
}
