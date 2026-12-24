import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/performance/performance_tuning.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/services/high_latitude_night.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';

class CountdownState {
  factory CountdownState.initial() {
    return CountdownState(
      activePrayerName: '-',
      nextPrayerName: '-',
      nextPrayerKey: '',
      remainingDuration: Duration.zero,
      formattedTime: '00:00:00',
    );
  }

  CountdownState({
    required this.activePrayerName,
    required this.nextPrayerName,
    required this.nextPrayerKey,
    required this.remainingDuration,
    required this.formattedTime,
    this.nextPrayerAt,
    this.sunrise,
  });

  /// The prayer whose time it is now, or empty between sunrise and Dhuhr,
  /// when no obligatory prayer is current.
  final String activePrayerName;
  final String nextPrayerName;
  final String nextPrayerKey;

  /// After Isha this is tomorrow's Fajr, not the one in today's times.
  final DateTime? nextPrayerAt;

  /// The one that ended Fajr, when [activePrayerName] is empty.
  final DateTime? sunrise;
  final Duration remainingDuration;
  final String formattedTime; // HH:mm:ss
}

/// The prayer in progress at [now] and the one that follows. `active` is empty
/// between sunrise and Dhuhr: Fajr ends at [sunrise], not at Dhuhr. The
/// prayers of yesterday that begin after midnight, [lateTimes], come first.
/// Where the Fajr of [tomorrow] begins before midnight, it is current from then
/// on. Where the twilight lasts all night, Isha is named after Maghrib although
/// Fajr begins at the same moment. Null when no prayer follows that could be worked out: [today] and
/// [tomorrow] are empty where the sun does not rise or not set.
@visibleForTesting
({
  String active,
  String next,
  String nextKey,
  DateTime nextTime,
  DateTime? sunrise,
})?
resolvePrayerSlot({
  required DateTime now,
  required Map<String, DateTime> today,
  required Map<String, DateTime> tomorrow,
  DateTime? sunrise,
  DateTime? tomorrowSunrise,
  Map<String, DateTime> lateTimes = const {},
}) {
  final tomorrowSubuh = tomorrow['subuh'];
  final tomorrowDzuhur = tomorrow['dzuhur'];
  if (tomorrowSubuh != null &&
      tomorrowDzuhur != null &&
      !now.isBefore(tomorrowSubuh)) {
    return _untilDzuhur(now, tomorrowDzuhur, sunrise: tomorrowSunrise);
  }
  final subuh = today['subuh'];
  for (final (key, name, before) in const [
    ('magrib', 'Magrib', 'Ashar'),
    ('isya', 'Isya', 'Magrib'),
  ]) {
    final time = lateTimes[key];
    if (time == null || !now.isBefore(time)) continue;
    if (subuh != null && !now.isBefore(subuh)) break;
    final comes =
        subuh == null ||
        !time.isAfter(subuh) ||
        (key == 'isya' && ishaComesNext((isha: time, fajr: subuh)));
    return (
      active: before,
      next: comes ? name : 'Subuh',
      nextKey: comes ? key : 'subuh',
      nextTime: comes ? time : subuh,
      sunrise: null,
    );
  }
  if (subuh == null) return null;
  const names = {
    'subuh': 'Subuh',
    'dzuhur': 'Dzuhur',
    'ashar': 'Ashar',
    'magrib': 'Magrib',
    'isya': 'Isya',
  };
  var active = 'Isya';
  for (final MapEntry(key: key, value: name) in names.entries) {
    final time = today[key];
    if (time == null) continue;
    if (now.isBefore(time)) {
      if (key == 'dzuhur') return _untilDzuhur(now, time, sunrise: sunrise);
      if (tomorrowSubuh != null &&
          !ishaComesNext((isha: time, fajr: tomorrowSubuh))) {
        break;
      }
      return (
        active: active,
        next: name,
        nextKey: key,
        nextTime: time,
        sunrise: null,
      );
    }
    active = name;
  }
  if (tomorrowSubuh == null) return null;
  return (
    active: active,
    next: 'Subuh',
    nextKey: 'subuh',
    nextTime: tomorrowSubuh,
    sunrise: null,
  );
}

/// The slot after Fajr has begun: current until [sunrise], then none is.
({
  String active,
  String next,
  String nextKey,
  DateTime nextTime,
  DateTime? sunrise,
})
_untilDzuhur(DateTime now, DateTime dzuhur, {DateTime? sunrise}) {
  final ended = sunrise != null && !now.isBefore(sunrise);
  return (
    active: ended ? '' : 'Subuh',
    next: 'Dzuhur',
    nextKey: 'dzuhur',
    nextTime: dzuhur,
    sunrise: ended ? sunrise : null,
  );
}

class CountdownNotifier extends StateNotifier<CountdownState>
    with WidgetsBindingObserver {
  CountdownNotifier(this._ref) : super(CountdownState.initial()) {
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
  }

  /// Nothing shows the countdown in the background, but the process can stay
  /// alive there (Quran recitation); stop ticking so it does not wake the
  /// CPU every second, and catch up as soon as the app is visible again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      _startTimer();
    } else if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden) {
      _timer?.cancel();
      _timer = null;
    }
  }

  final Ref _ref;
  Timer? _timer;

  void _startTimer() {
    _timer?.cancel();
    _updateCountdown(); // Run immediately
    _timer = Timer.periodic(
      PerformanceTuning.countdownTickInterval,
      (_) => _updateCountdown(),
    );
  }

  void _updateCountdown() {
    final timesState = _ref.read(prayerTimesProvider);
    final today = timesState.todayTimes;
    final tomorrow = timesState.tomorrowTimes;

    // Not calculated yet.
    if (today.isEmpty && !timesState.noTimesToday) return;

    final now = _ref.read(clockProvider)();

    // The schedule is out of date (e.g. the app slept past midnight and the
    // rollover timer was delayed). Ask for a fresh one instead of showing a
    // negative countdown.
    final outOfDate = today.isNotEmpty
        ? isPrayerScheduleStale(today, now)
        : tomorrow.isNotEmpty && !isPrayerScheduleStale(tomorrow, now);
    if (outOfDate) {
      _requestFreshSchedule();
      return;
    }

    final slot = resolvePrayerSlot(
      now: now,
      today: today,
      tomorrow: tomorrow,
      sunrise: _ref.read(todaySunriseProvider),
      tomorrowSunrise: _ref.read(tomorrowSunriseProvider),
      lateTimes: timesState.lateTimes,
    );
    if (slot == null) {
      if (state.nextPrayerKey.isNotEmpty) state = CountdownState.initial();
      return;
    }

    final rawDiff = slot.nextTime.difference(now);
    final diff = rawDiff.isNegative ? Duration.zero : rawDiff;

    // Format duration
    final hours = diff.inHours.toString().padLeft(2, '0');
    final minutes = (diff.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (diff.inSeconds % 60).toString().padLeft(2, '0');

    state = CountdownState(
      activePrayerName: slot.active,
      nextPrayerName: slot.next,
      nextPrayerKey: slot.nextKey,
      nextPrayerAt: slot.nextTime,
      sunrise: slot.sunrise,
      remainingDuration: diff,
      formattedTime: '$hours:$minutes:$seconds',
    );
  }

  DateTime? _lastRefreshRequest;

  void _requestFreshSchedule() {
    final now = DateTime.now();
    final last = _lastRefreshRequest;
    // Throttle: the timer ticks every second while the refresh is running.
    if (last != null && now.difference(last) < const Duration(seconds: 30)) {
      return;
    }
    _lastRefreshRequest = now;
    // Not at once: this also runs while the page that opens the countdown is
    // being built, and the schedule must not change under it.
    Future<void>.microtask(() {
      if (!mounted) return;
      _ref.read(prayerTimesProvider.notifier).refreshIfStale();
      _updateCountdown();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

/// Auto-disposed so the 1-second timer only runs while something on screen
/// (Home) is listening, instead of ticking app-wide forever.
final countdownProvider =
    StateNotifierProvider.autoDispose<CountdownNotifier, CountdownState>((ref) {
      return CountdownNotifier(ref);
    });
