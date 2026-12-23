import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';

/// Android notifications for a prayer have a button "Sudah salat". Android
/// cannot write in the tracker, so it keeps what was ticked until the app
/// fetches it here: when it starts, when it comes back to the screen and, while
/// it is open, at once.
class PrayedTicksNotifier extends Notifier<void> {
  Future<void> _lastFetch = Future.value();

  @override
  void build() {
    final notifications = NotificationService()
      ..listenForAndroidPrayedTicks(fetch);
    ref
      ..onDispose(() => notifications.listenForAndroidPrayedTicks(null))
      ..listen(
        excusedDaysProvider,
        (_, days) => notifications.hideAndroidPrayedButtonThrough(
          _lastDayWithoutPrayers(days),
        ),
        fireImmediately: true,
      );
    fetch();
  }

  /// One after the other: two at the same time would both count the same
  /// ticks as done.
  Future<void> fetch() => _lastFetch = _lastFetch.then((_) => _fetch());

  Future<void> _fetch() async {
    final notifications = NotificationService();
    final ticks = await notifications.waitingAndroidPrayedTicks();
    if (ticks.isEmpty) return;

    try {
      final repository = ref.read(trackerRepositoryProvider);
      for (final tick in ticks) {
        await repository.updatePrayerStatus(tick.date, tick.prayerKey, true);
      }
    } catch (e) {
      // They stay on the Android side for the next time.
      debugPrint('Saving the ticked prayers failed: $e');
      return;
    }
    await notifications.forgetAndroidPrayedTicks(ticks.length);

    if (ref.exists(trackerProvider)) {
      final shown = ref.read(trackerProvider).valueOrNull?.date;
      if (shown == null ||
          ticks.any((tick) => dayKey(tick.date) == dayKey(shown))) {
        await ref
            .read(trackerProvider.notifier)
            .loadLogForDate(shown ?? ref.read(trackerSelectedDateProvider));
      }
    }
    if (ref.exists(trackerWeeklyStatsProvider)) {
      ref.invalidate(trackerWeeklyStatsProvider);
    }
  }

  /// The tracker expects no prayers up to and including this day. A period
  /// that is going on has no end until the user says so.
  static DateTime? _lastDayWithoutPrayers(ExcusedDays days) {
    if (!days.enabled || days.days.isEmpty) return null;
    if (days.isOngoing) return DateTime(9999, 12, 31);
    // Keys sort by date.
    return DateTime.parse(
      days.days.reduce((a, b) => a.compareTo(b) > 0 ? a : b),
    );
  }
}

final prayedTicksProvider = NotifierProvider<PrayedTicksNotifier, void>(
  PrayedTicksNotifier.new,
);
