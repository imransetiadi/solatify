import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_end.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The fasting day to show on Home, renewed every minute while it is open.
final ramadanMomentProvider = Provider.autoDispose<RamadanMoment?>((ref) {
  _watchMinutes(ref);
  final times = ref.watch(prayerTimesProvider);
  return ramadanMomentAt(
    ref.watch(clockProvider)(),
    today: times.todayTimes,
    tomorrow: times.tomorrowTimes,
    hijri: _watchHijri(ref),
  );
});

/// Whether Home asks if Ramadan has 29 or 30 days, or shows the answer.
final ramadanEndProvider = Provider.autoDispose<RamadanEnd?>((ref) {
  _watchMinutes(ref);
  return ramadanEndAt(
    ref.watch(clockProvider)(),
    today: ref.watch(prayerTimesProvider).todayTimes,
    hijri: _watchHijri(ref),
  );
});

/// Prayer times are whole minutes, so the minutes left to the next prayer and
/// to iftar change at the same instant.
void _watchMinutes(Ref ref) => ref.watch(
  countdownProvider.select(
    (state) => (state.nextPrayerKey, state.remainingDuration.inMinutes),
  ),
);

HijriCorrection _watchHijri(Ref ref) =>
    ref.watch(settingsProvider.select((settings) => settings.hijri));
