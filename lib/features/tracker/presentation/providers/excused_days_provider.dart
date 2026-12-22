import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/presentation/providers/fasting_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_write_failure_provider.dart';

class ExcusedDaysNotifier extends StateNotifier<ExcusedDays> {
  ExcusedDaysNotifier(
    super.initial, {
    required this.onDaysChanged,
    this.onWriteFailed,
    this.clock = DateTime.now,
  });

  /// In the settings box, so it is part of the backup.
  static const storageKey = 'tracker_excused_days';

  /// Days that got the mark and days that lost it.
  final Future<void> Function(List<DateTime> marked, List<DateTime> unmarked)
  onDaysChanged;
  final void Function()? onWriteFailed;
  final DateTime Function() clock;

  /// Marks the days since the last visit while a period is going on.
  Future<void> catchUp() => save(state.caughtUp(clock()));

  Future<void> setEnabled(bool enabled) => save(state.withEnabled(enabled));

  Future<void> start(DateTime date, {required bool ongoing}) =>
      save(state.start(date, ongoing: ongoing, today: clock()));

  Future<void> finishOn(DateTime date) => save(state.finishOn(date));

  Future<void> remove(DateTime date) => save(state.without(date));

  /// Also used to go back to an earlier state.
  Future<void> save(ExcusedDays updated) async {
    final previous = state;
    if (identical(updated, previous)) return;
    state = updated;
    try {
      final box = await Hive.openBox<dynamic>(HiveConstants.settingsBox);
      await box.put(storageKey, updated.toJson());
    } catch (e) {
      debugPrint('Saving the excused days failed: $e');
      if (!mounted) return;
      state = previous;
      onWriteFailed?.call();
      return;
    }
    if (!mounted) return;
    await onDaysChanged(
      _dates(updated.days.difference(previous.days)),
      _dates(previous.days.difference(updated.days)),
    );
  }

  static List<DateTime> _dates(Iterable<String> keys) => [
    for (final key in keys) DateTime.parse(key),
  ];
}

final excusedDaysProvider =
    StateNotifierProvider<ExcusedDaysNotifier, ExcusedDays>((ref) {
      final box = Hive.isBoxOpen(HiveConstants.settingsBox)
          ? Hive.box<dynamic>(HiveConstants.settingsBox)
          : null;
      final notifier = ExcusedDaysNotifier(
        ExcusedDays.fromJson(box?.get(ExcusedDaysNotifier.storageKey)),
        // On a Ramadan day the fasting log follows along.
        onDaysChanged: (marked, unmarked) {
          final adjustment = ref.read(settingsProvider).hijriDayAdjustment;
          bool inRamadan(DateTime date) =>
              ramadanDay(date, hijriDayAdjustment: adjustment) != null;
          return ref
              .read(fastingProvider.notifier)
              .followExcusedDays(
                marked: marked.where(inRamadan),
                unmarked: unmarked,
              );
        },
        onWriteFailed: () =>
            ref.read(trackerWriteFailureProvider.notifier).state++,
      );
      // Not while this provider is being built: it may change another one.
      Future.microtask(() {
        if (notifier.mounted) return notifier.catchUp();
      });
      return notifier;
    });
