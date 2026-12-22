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
