import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/performance/performance_tuning.dart';
import 'package:solatify/core/services/today_provider.dart';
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
  });

  /// The prayer whose time it is now, or empty between sunrise and Dhuhr,
  /// when no obligatory prayer is current.
  final String activePrayerName;
  final String nextPrayerName;
  final String nextPrayerKey;

  /// After Isha this is tomorrow's Fajr, not the one in today's times.
  final DateTime? nextPrayerAt;
  final Duration remainingDuration;
  final String formattedTime; // HH:mm:ss
}

/// The prayer in progress at [now] and the one that follows. `active` is empty
/// between sunrise and Dhuhr: Fajr ends at [sunrise], not at Dhuhr. Until
/// [lateIsha], the Isha of yesterday that begins after midnight, it is still
/// Maghrib. Null when no prayer follows that could be worked out: [today] is
/// empty and [tomorrowSubuh] null where the sun does not rise or not set.
@visibleForTesting
({String active, String next, String nextKey, DateTime nextTime})?
resolvePrayerSlot({
  required DateTime now,
  required Map<String, DateTime> today,
  required DateTime? tomorrowSubuh,
  DateTime? sunrise,
  DateTime? lateIsha,
}) {
  final subuh = today['subuh'];
  if (lateIsha != null &&
      now.isBefore(lateIsha) &&
      (subuh == null || now.isBefore(subuh))) {
    // Where the twilight lasts all night, the two begin together.
    final ishaComes = subuh == null || !lateIsha.isAfter(subuh);
    return (
      active: 'Magrib',
      next: ishaComes ? 'Isya' : 'Subuh',
      nextKey: ishaComes ? 'isya' : 'subuh',
      nextTime: ishaComes ? lateIsha : subuh,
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
    final time = today[key]!;
    if (now.isBefore(time)) {
      final fajrEnded =
          key == 'dzuhur' && sunrise != null && !now.isBefore(sunrise);
      return (
        active: fajrEnded ? '' : active,
        next: name,
        nextKey: key,
        nextTime: time,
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

    // Safety check: ensure all required keys exist before proceeding
    const requiredKeys = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];
    final hasAllToday = requiredKeys.every((k) => today.containsKey(k));
    final tomorrowSubuh = tomorrow['subuh'];

    if (!hasAllToday && !timesState.noTimesToday) return;

    // Prayer times are absolute instants (TZDateTime compares by instant), so
    // the device clock is enough here — no timezone database work per tick.
    final now = _ref.read(clockProvider)();

    // The schedule is out of date (e.g. the app slept past midnight and the
    // rollover timer was delayed). Ask for a fresh one instead of showing a
    // negative countdown.
    final outOfDate = tomorrowSubuh != null
        ? !now.isBefore(tomorrowSubuh)
        : hasAllToday && isPrayerScheduleStale(today, now);
    if (outOfDate) {
      _requestFreshSchedule();
      return;
    }

    final slot = resolvePrayerSlot(
      now: now,
      today: today,
      tomorrowSubuh: tomorrowSubuh,
      sunrise: _ref.read(todaySunriseProvider),
      lateIsha: timesState.lateIsha,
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
    _ref.read(prayerTimesProvider.notifier).refreshIfStale();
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
