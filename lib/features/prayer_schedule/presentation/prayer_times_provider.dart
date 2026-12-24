import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_item_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/calculate_prayer_times.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../settings/presentation/providers/settings_provider.dart';
import 'location_provider.dart';

// UseCase
final calculatePrayerTimesUseCaseProvider = Provider<CalculatePrayerTimes>(
  (ref) => CalculatePrayerTimes(clock: ref.watch(clockProvider)),
);

class PrayerTimesNotifier extends StateNotifier<PrayerTimesStateEntity> {
  PrayerTimesNotifier(this._ref, this._calculatePrayerTimes)
    : super(const PrayerTimesStateEntity(todayTimes: {}, tomorrowTimes: {})) {
    _locationSubscription = _ref.listen<LocationEntity>(locationProvider, (
      previous,
      next,
    ) {
      if (mounted) _recalculate();
    });
    _settingsSubscription = _ref.listen<SettingsState>(settingsProvider, (
      previous,
      next,
    ) {
      if (!mounted) return;

      if (previous?.calculationMethod != next.calculationMethod ||
          previous?.asrMadhab != next.asrMadhab ||
          previous?.highLatitudeRule != next.highLatitudeRule ||
          previous?.prayerOffsets != next.prayerOffsets) {
        _recalculate();
      }
    });
    _recalculate();
  }

  final Ref _ref;
  final CalculatePrayerTimes _calculatePrayerTimes;
  Timer? _dateRefreshTimer;
  ProviderSubscription<LocationEntity>? _locationSubscription;
  ProviderSubscription<SettingsState>? _settingsSubscription;

  void _recalculate() {
    try {
      final location = _ref.read(locationProvider);
      // Until the saved place is read, [locationProvider] stands on Jakarta.
      // Home, the widget and the adhan alarms all follow this schedule, so
      // wait: reading the place calls this again.
      if (location.isLoading && state.todayTimes.isEmpty) return;
      final settings = _ref.read(settingsProvider);

      state = _calculatePrayerTimes.execute(
        latitude: location.latitude,
        longitude: location.longitude,
        country: location.country,
        timezoneName: location.timezoneName,
        method: settings.calculationMethod,
        offsets: settings.prayerOffsets,
        asrMadhab: AsrMadhab.fromKey(settings.asrMadhab),
        highLatitudeRule: HighLatitudeRuleKey.fromKey(
          settings.highLatitudeRule,
        ),
      );

      _scheduleDateRefresh();
    } catch (e) {
      // Keep the previous schedule; the next resume or tick retries.
      debugPrint('Prayer time recalculation failed: $e');
    }
  }

  /// Recalculates when the stored schedule no longer describes "today" at the
  /// prayer location. Called on app resume and when the countdown runs past
  /// tomorrow's Subuh, because Dart timers can be delayed while the device
  /// sleeps and the midnight rollover may not have fired.
  void refreshIfStale() {
    if (isPrayerScheduleStale(state.todayTimes, _ref.read(clockProvider)())) {
      _recalculate();
    }
  }

  static const Duration _minRefreshDelay = Duration(seconds: 30);

  void _scheduleDateRefresh() {
    _dateRefreshTimer?.cancel();
    final now = _ref.read(clockProvider)();
    final delay = _nextRefresh(now).difference(now);
    // Never re-arm with no delay: if a recalculation still produced a stale
    // schedule, retrying immediately would spin in a tight loop (each pass
    // resyncs every notification).
    _dateRefreshTimer = Timer(
      delay < _minRefreshDelay ? _minRefreshDelay : delay,
      _recalculate,
    );
  }

  DateTime _nextRefresh(DateTime now) {
    if (!state.noTimesToday) return nextScheduleRefresh(state.todayTimes, now);
    // No times to tell the day of the city from.
    final timezoneName = PrayerTimezoneService.forLocation(
      _ref.read(locationProvider),
    );
    return PrayerCalculationService.cityDayStart(
      timezoneName,
      now,
      1,
    ).add(const Duration(minutes: 1));
  }

  @override
  void dispose() {
    _dateRefreshTimer?.cancel();
    _locationSubscription?.close();
    _settingsSubscription?.close();
    super.dispose();
  }
}

/// True when [todayTimes] is missing or is for a different calendar day than
/// [now] at the prayer location (times are `TZDateTime`s in that location).
bool isPrayerScheduleStale(Map<String, DateTime> todayTimes, DateTime now) {
  final date = scheduleDate(todayTimes);
  if (date == null) return true;
  return !DateUtils.isSameDay(
    date is tz.TZDateTime ? tz.TZDateTime.from(now, date.location) : now,
    date,
  );
}

/// 00:01 of the next day at the prayer location — not the device's midnight,
/// which can be hours off when the selected city is in another timezone.
DateTime nextScheduleRefresh(Map<String, DateTime> todayTimes, DateTime now) {
  final date = scheduleDate(todayTimes);
  if (date is tz.TZDateTime) {
    return tz.TZDateTime(
      date.location,
      date.year,
      date.month,
      date.day + 1,
      0,
      1,
    );
  }
  return DateTime(now.year, now.month, now.day + 1, 0, 1);
}

final prayerTimesProvider =
    StateNotifierProvider<PrayerTimesNotifier, PrayerTimesStateEntity>((ref) {
      final calculateUseCase = ref.watch(calculatePrayerTimesUseCaseProvider);
      return PrayerTimesNotifier(ref, calculateUseCase);
    });

/// Today's sunrise at the prayer location: the end of Fajr time. Null while
/// the schedule is loading or when it does not fall between Fajr and Dhuhr
/// (polar latitudes), so callers can simply ignore it.
final todaySunriseProvider = Provider<DateTime?>(
  (ref) => _sunriseOf(ref, ref.watch(prayerTimesProvider).todayTimes),
);

/// Tomorrow's, which can also come before midnight (Vorkuta).
final tomorrowSunriseProvider = Provider<DateTime?>(
  (ref) => _sunriseOf(ref, ref.watch(prayerTimesProvider).tomorrowTimes),
);

DateTime? _sunriseOf(Ref ref, Map<String, DateTime> times) {
  final (method, highLatitudeRule) = ref.watch(
    settingsProvider.select((s) => (s.calculationMethod, s.highLatitudeRule)),
  );
  return sunriseAfterFajr(
    times,
    location: ref.watch(locationProvider),
    method: method,
    highLatitudeRule: highLatitudeRule,
  );
}

/// The sunrise between Fajr and Dhuhr of a day with these [times].
DateTime? sunriseAfterFajr(
  Map<String, DateTime?> times, {
  required LocationEntity location,
  required String method,
  required String highLatitudeRule,
}) {
  final subuh = times['subuh'];
  final dzuhur = times['dzuhur'];
  if (subuh == null || dzuhur is! tz.TZDateTime) return null;
  try {
    final sunrise = PrayerCalculationService.calculateSunrise(
      latitude: location.latitude,
      longitude: location.longitude,
      date: dzuhur,
      method: method,
      highLatitudeRule: HighLatitudeRuleKey.fromKey(highLatitudeRule),
      timezoneName: dzuhur.location.name,
    );
    return sunrise.isAfter(subuh) && sunrise.isBefore(dzuhur) ? sunrise : null;
  } catch (e) {
    debugPrint('Sunrise unavailable: $e');
    return null;
  }
}

final prayerListProvider = Provider<List<PrayerItemEntity>>((ref) {
  final timesState = ref.watch(prayerTimesProvider);
  final times = timesState.todayTimes;

  if (times.isEmpty) return [];

  const config = [
    ['Subuh', 'subuh'],
    ['Dzuhur', 'dzuhur'],
    ['Ashar', 'ashar'],
    ['Magrib', 'magrib'],
    ['Isya', 'isya'],
  ];

  return [
    for (final c in config)
      PrayerItemEntity(name: c[0], time: times[c[1]], key: c[1]),
  ];
});
