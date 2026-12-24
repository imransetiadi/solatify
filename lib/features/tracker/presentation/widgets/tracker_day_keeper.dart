import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/navigation/kept_day.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Keeps the chosen day of the tracker when Android ends the app in the
/// background. Somebody who fills in yesterday and takes a call meanwhile
/// would otherwise go on ticking on the page of today.
class TrackerDayKeeper extends ConsumerStatefulWidget {
  const TrackerDayKeeper({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<TrackerDayKeeper> createState() => _TrackerDayKeeperState();
}

class _TrackerDayKeeperState extends ConsumerState<TrackerDayKeeper>
    with RestorationMixin {
  late final RestorableChosenDay _kept = RestorableChosenDay(
    now: DateTime.now,
    initial: _unlessToday(ref.read(trackerSelectedDateProvider)),
  );

  static DateTime? _unlessToday(DateTime day) =>
      trackerIsSameDay(day, DateTime.now()) ? null : day;

  @override
  String get restorationId => 'tracker';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_kept, 'day');
    final day = _kept.value;
    if (day == null ||
        trackerIsSameDay(day, ref.read(trackerSelectedDateProvider))) {
      return;
    }
    // The providers cannot change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(trackerSelectedDateProvider.notifier).state = day;
      ref.read(trackerProvider.notifier).loadLogForDate(day);
    });
  }

  @override
  void dispose() {
    _kept.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      trackerSelectedDateProvider,
      (_, day) => _kept.value = _unlessToday(day),
    );
    return widget.child;
  }
}
