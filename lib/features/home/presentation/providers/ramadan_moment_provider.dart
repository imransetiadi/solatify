import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The fasting day to show on Home, renewed every minute while it is open.
final ramadanMomentProvider = Provider.autoDispose<RamadanMoment?>((ref) {
  // Prayer times are whole minutes, so the minutes left to the next prayer
  // and to iftar change at the same instant.
  ref.watch(
    countdownProvider.select(
      (state) => (state.nextPrayerKey, state.remainingDuration.inMinutes),
    ),
  );
  final times = ref.watch(prayerTimesProvider);
  return ramadanMomentAt(
    DateTime.now(),
    today: times.todayTimes,
    tomorrow: times.tomorrowTimes,
    hijriDayAdjustment: ref.watch(
      settingsProvider.select((settings) => settings.hijriDayAdjustment),
    ),
  );
});
