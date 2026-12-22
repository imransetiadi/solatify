import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/features/tracker/domain/entities/fasting_log.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_write_failure_provider.dart';

class FastingNotifier extends StateNotifier<FastingLog> {
  FastingNotifier(super.initial, {void Function()? onWriteFailed})
    : _onWriteFailed = onWriteFailed;

  /// In the settings box, so it is part of the backup.
  static const storageKey = 'ramadan_fasting';

  final void Function()? _onWriteFailed;

  Future<void> setDay(DateTime date, FastDay? day) =>
      _save(state.withDay(date, day));

  /// Follows days marked, or no longer marked, as menstruation or postnatal
  /// bleeding: a Ramadan day among them was not fasted. Answers the user
  /// gave themselves are left alone.
  Future<void> followExcusedDays({
    Iterable<DateTime> marked = const [],
    Iterable<DateTime> unmarked = const [],
  }) async {
    var log = state;
    for (final date in marked) {
      if (log.dayAt(date) != null) continue;
      log = log.withDay(
        date,
        const FastDay(fasted: false, reason: MissedFastReason.menstruation),
      );
    }
    for (final date in unmarked) {
      if (log.dayAt(date)?.reason != MissedFastReason.menstruation) continue;
      log = log.withDay(date, null);
    }
    if (!identical(log, state)) await _save(log);
  }

  Future<void> setOwed(int owed) => _save(state.withOwed(owed));

  Future<void> _save(FastingLog updated) async {
    final previous = state;
    state = updated;
    try {
      final box = await Hive.openBox<dynamic>(HiveConstants.settingsBox);
      await box.put(storageKey, updated.toJson());
    } catch (e) {
      debugPrint('Saving the fasting log failed: $e');
      if (!mounted) return;
      state = previous;
      _onWriteFailed?.call();
    }
  }
}

final fastingProvider = StateNotifierProvider<FastingNotifier, FastingLog>((
  ref,
) {
  final box = Hive.isBoxOpen(HiveConstants.settingsBox)
      ? Hive.box<dynamic>(HiveConstants.settingsBox)
      : null;
  return FastingNotifier(
    FastingLog.fromJson(box?.get(FastingNotifier.storageKey)),
    onWriteFailed: () => ref.read(trackerWriteFailureProvider.notifier).state++,
  );
});
