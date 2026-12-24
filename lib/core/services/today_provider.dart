import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The clock of the phone. A provider so tests can set the time.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The calendar day of the phone, moved on at midnight and when the app comes
/// back. Phones keep an app alive for days, so a page that only asks for the
/// date when it is built stays on yesterday.
class TodayNotifier extends StateNotifier<DateTime>
    with WidgetsBindingObserver {
  TodayNotifier(this._now) : super(DateUtils.dateOnly(_now())) {
    WidgetsBinding.instance.addObserver(this);
    _waitForMidnight();
  }

  final DateTime Function() _now;
  Timer? _timer;

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    // The timer may not have run while the phone slept.
    if (lifecycle == AppLifecycleState.resumed) _check();
  }

  void _check() {
    final today = DateUtils.dateOnly(_now());
    if (today != state) state = today;
    _waitForMidnight();
  }

  void _waitForMidnight() {
    _timer?.cancel();
    final now = _now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(midnight.difference(now), _check);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

/// Today at 00:00. Auto-disposed, so it is asked again when a page opens.
final todayProvider =
    StateNotifierProvider.autoDispose<TodayNotifier, DateTime>(
      (ref) => TodayNotifier(ref.watch(clockProvider)),
    );

/// The clock of the phone, minute by minute, for a page that shows what time it
/// is. It stands still in the background and is right again when the app comes
/// back.
class MinuteNotifier extends StateNotifier<DateTime>
    with WidgetsBindingObserver {
  MinuteNotifier(this._now) : super(_now()) {
    WidgetsBinding.instance.addObserver(this);
    _waitForNextMinute();
  }

  final DateTime Function() _now;
  Timer? _timer;

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      _show();
    } else if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden) {
      _timer?.cancel();
    }
  }

  void _show() {
    state = _now();
    _waitForNextMinute();
  }

  void _waitForNextMinute() {
    _timer?.cancel();
    final past = _now().millisecondsSinceEpoch % Duration.millisecondsPerMinute;
    _timer = Timer(
      Duration(milliseconds: Duration.millisecondsPerMinute - past),
      _show,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

final minuteProvider =
    StateNotifierProvider.autoDispose<MinuteNotifier, DateTime>(
      (ref) => MinuteNotifier(ref.watch(clockProvider)),
    );
