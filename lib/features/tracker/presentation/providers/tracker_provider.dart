import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/hijri_calendar/domain/services/voluntary_fast.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import '../../data/datasources/tracker_local_data_source.dart';
import '../../data/repositories/tracker_repository_impl.dart';
import '../../domain/entities/prayer_log_entity.dart';
import '../../domain/entities/weekly_stats_entity.dart';
import '../../domain/repositories/tracker_repository.dart';
import '../../domain/services/day_key.dart';
import '../../domain/usecases/get_weekly_stats.dart';
import 'excused_days_provider.dart';

final trackerLocalDataSourceProvider = Provider<TrackerLocalDataSource>((ref) {
  return const TrackerLocalDataSourceImpl();
});

final trackerRepositoryProvider = Provider<TrackerRepository>((ref) {
  final localDataSource = ref.watch(trackerLocalDataSourceProvider);
  return TrackerRepositoryImpl(localDataSource: localDataSource);
});

class TrackerNotifier extends StateNotifier<AsyncValue<PrayerLogEntity>> {
  TrackerNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadTodayLog();
  }

  final TrackerRepository _repository;

  /// A save failed: show the log as it was before the change and report the
  /// failure, instead of replacing the whole checklist with an error view.
  void _rollBack(PrayerLogEntity previous, Object error) {
    debugPrint('Tracker save failed: $error');
    if (!mounted) return;
    state = AsyncValue.data(previous);
    HiveService.reportSaveFailure(error);
  }

  /// Moves a renamed custom habit's history to its new name and reloads the
  /// day on screen so its ticks and progress stay visible.
  Future<void> renameHabitKey(String oldKey, String newKey) async {
    try {
      await _repository.renameHabitKey(oldKey, newKey);
      final current = state.value;
      if (current != null && mounted) await loadLogForDate(current.date);
    } catch (e) {
      debugPrint('Renaming habit history failed: $e');
      HiveService.reportSaveFailure(e);
    }
  }

  Future<void> loadTodayLog() async {
    await loadLogForDate(DateTime.now());
  }

  Future<void> loadLogForDate(DateTime date) async {
    state = const AsyncValue.loading();
    try {
      final log = await _repository.getLogByDate(date);
      state = AsyncValue.data(log);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> togglePrayer(String prayerKey) async {
    final currentLog = state.value;
    if (currentLog == null) return;

    final newStatus = !currentLog.isPrayerDone(prayerKey);

    // Optimistic UI update
    final updatedPrayers = Map<String, bool>.from(currentLog.prayers);
    final updatedStatuses = Map<String, PrayerStatus>.from(
      currentLog.prayerStatuses,
    );
    updatedPrayers[prayerKey] = newStatus;
    if (newStatus) {
      updatedStatuses[prayerKey] = PrayerStatus.onTime;
    } else {
      updatedStatuses.remove(prayerKey);
    }
    state = AsyncValue.data(
      currentLog.copyWith(
        prayers: updatedPrayers,
        prayerStatuses: updatedStatuses,
      ),
    );

    try {
      await _repository.updatePrayerStatus(
        currentLog.date,
        prayerKey,
        newStatus,
      );
    } catch (e) {
      _rollBack(currentLog, e);
    }
  }

  Future<void> updatePrayerStatusDetail(
    String prayerKey,
    PrayerStatus status,
  ) async {
    final currentLog = state.value;
    if (currentLog == null) return;

    final updatedLog = currentLog.copyWithStatus(prayerKey, status);
    state = AsyncValue.data(updatedLog);

    try {
      await _repository.updatePrayerStatusDetail(
        currentLog.date,
        prayerKey,
        status,
      );
    } catch (e) {
      _rollBack(currentLog, e);
    }
  }

  Future<void> toggleHabit(String habitKey) async {
    final currentLog = state.value;
    if (currentLog == null) return;

    final isDone = !currentLog.isHabitDone(habitKey);
    final updatedLog = currentLog.copyWithHabit(habitKey, isDone);
    state = AsyncValue.data(updatedLog);

    try {
      await _repository.updateHabitStatus(currentLog.date, habitKey, isDone);
    } catch (e) {
      _rollBack(currentLog, e);
    }
  }

  Future<void> updateHabitProgress(
    String habitKey,
    int progress, {
    int? target,
  }) async {
    final currentLog = state.value;
    if (currentLog == null) return;

    final updatedLog = currentLog.copyWithHabitProgress(
      habitKey,
      progress,
      target: target,
    );
    state = AsyncValue.data(updatedLog);

    try {
      await _repository.updateHabitProgress(
        currentLog.date,
        habitKey,
        updatedLog.getHabitProgress(habitKey),
        target: target,
      );
    } catch (e) {
      _rollBack(currentLog, e);
    }
  }
}

final trackerProvider =
    StateNotifierProvider<TrackerNotifier, AsyncValue<PrayerLogEntity>>((ref) {
      final repository = ref.watch(trackerRepositoryProvider);
      return TrackerNotifier(repository);
    });

/// The day that the page Tracker shows.
class TrackerDayNotifier extends StateNotifier<DateTime> {
  TrackerDayNotifier() : super(_today());

  static DateTime _today() => DateUtils.dateOnly(DateTime.now());

  /// The shown day was today when it was chosen.
  bool _followsToday = true;

  void show(DateTime day) {
    _followsToday = DateUtils.isSameDay(day, _today());
    state = day;
  }

  /// Moves on to the new day after a night in the background, unless the user
  /// was looking at another one or has just opened yesterday.
  void catchUp() {
    if (_followsToday) state = _today();
  }
}

final trackerSelectedDateProvider =
    StateNotifierProvider<TrackerDayNotifier, DateTime>(
      (ref) => TrackerDayNotifier(),
    );

/// Shows [day] on the page Tracker, whether it is open or about to open.
void showTrackerDay(ProviderContainer container, DateTime day) {
  container.read(trackerSelectedDateProvider.notifier).show(day);
  unawaited(container.read(trackerProvider.notifier).loadLogForDate(day));
}

final trackerWeeklyStatsProvider = FutureProvider<WeeklyStatsEntity>((ref) {
  final repository = ref.watch(trackerRepositoryProvider);
  final isEnglish = ref.watch(
    settingsProvider.select((settings) => settings.language == 'en'),
  );
  final excusedDays = ref.watch(excusedDaysProvider);
  final todayTimes = ref.watch(trackerTodayTimesProvider);
  final hijri = ref.watch(settingsProvider.select((s) => s.hijri));
  final now = ref.watch(clockProvider)();
  return GetWeeklyStats(repository).execute(
    now,
    isEnglish: isEnglish,
    isExcused: excusedDays.contains,
    hasVoluntaryFast: (date) => isForVoluntaryFast(date, hijri: hijri),
    // A time that is unknown, near the poles, counts as begun.
    hasBegun: (prayer) => !now.isBefore(todayTimes[prayer] ?? now),
  );
});

/// After the logs of [dates] were written without [trackerProvider]: the page
/// Tracker, if it is open, shows them as they are now.
Future<void> showLogsAgain(Ref ref, Iterable<DateTime> dates) async {
  if (ref.exists(trackerProvider)) {
    final shown = ref.read(trackerProvider).valueOrNull?.date;
    if (shown == null || dates.any((date) => dayKey(date) == dayKey(shown))) {
      await ref
          .read(trackerProvider.notifier)
          .loadLogForDate(shown ?? ref.read(trackerSelectedDateProvider));
    }
  }
  if (ref.exists(trackerWeeklyStatsProvider)) {
    ref.invalidate(trackerWeeklyStatsProvider);
  }
}

/// The log of today, wherever it is written. Null for somebody who has never
/// used the tracker: other pages then do not speak of it.
class TodayLogNotifier extends AutoDisposeAsyncNotifier<PrayerLogEntity?> {
  @override
  Future<PrayerLogEntity?> build() async {
    final repository = ref.watch(trackerRepositoryProvider);
    final today = ref.watch(todayProvider);
    final changes = repository.changes.listen((_) => ref.invalidateSelf());
    ref.onDispose(changes.cancel);
    return await repository.getFirstDate() == null
        ? null
        : repository.getLogByDate(today);
  }

  /// Returns whether it was saved. [status] is what a prayer had before it was
  /// unticked by mistake. Without a [day] it is a prayer of today.
  Future<bool> setPrayer(
    String prayerKey, {
    required bool isDone,
    PrayerStatus? status,
    DateTime? day,
  }) async {
    final date = day ?? state.valueOrNull?.date;
    if (date == null) return false;
    final repository = ref.read(trackerRepositoryProvider);
    try {
      if (isDone && status != null) {
        await repository.updatePrayerStatusDetail(date, prayerKey, status);
      } else {
        await repository.updatePrayerStatus(date, prayerKey, isDone);
      }
    } catch (e) {
      debugPrint('Tracker save failed: $e');
      HiveService.reportSaveFailure(e);
      return false;
    }
    await showLogsAgain(ref, [date]);
    return true;
  }
}

final todayLogProvider =
    AsyncNotifierProvider.autoDispose<TodayLogNotifier, PrayerLogEntity?>(
      TodayLogNotifier.new,
    );

/// The month shown in the consistency calendar, by its first day; null for the
/// last 14 days.
final trackerCalendarMonthProvider = StateProvider.autoDispose<DateTime?>(
  (ref) => null,
);

/// The oldest day with a log: the calendar goes back as far as that.
final trackerFirstDateProvider = FutureProvider<DateTime?>((ref) {
  // Again whenever something was ticked or restored.
  ref.watch(trackerWeeklyStatsProvider);
  return ref.watch(trackerRepositoryProvider).getFirstDate();
});

/// Every day of the month that begins on the given date.
final trackerMonthProvider = FutureProvider.autoDispose
    .family<List<TrackerHeatmapDayEntity>, DateTime>((ref, month) async {
      ref.watch(trackerWeeklyStatsProvider);
      final excusedDays = ref.watch(excusedDaysProvider);
      final hijri = ref.watch(settingsProvider.select((s) => s.hijri));
      final last = DateTime(month.year, month.month + 1, 0);
      final logs = await ref
          .watch(trackerRepositoryProvider)
          .getLogsBack(last, last.day);
      final byDay = {for (final log in logs) log.date.day: log};
      return [
        for (var day = 1; day <= last.day; day++)
          TrackerHeatmapDayEntity.of(
            DateTime(month.year, month.month, day),
            byDay[day],
            isExcused: excusedDays.contains(
              DateTime(month.year, month.month, day),
            ),
            hasVoluntaryFast: isForVoluntaryFast(
              DateTime(month.year, month.month, day),
              hijri: hijri,
            ),
          ),
      ];
    });

class CustomHabitNotifier extends StateNotifier<List<String>> {
  CustomHabitNotifier(super.initialHabits, {this.persistChanges = false});

  static const storageKey = 'tracker_custom_habits';

  final bool persistChanges;

  void addHabit(String habitName) {
    final normalized = habitName.trim();
    if (normalized.isEmpty || state.contains(normalized)) return;

    state = [...state, normalized];
    if (persistChanges) unawaited(_persist());
  }

  void renameHabit(String oldName, String newName) {
    final normalized = newName.trim();
    if (normalized.isEmpty || !state.contains(oldName)) return;
    if (normalized != oldName && state.contains(normalized)) return;

    state = [for (final habit in state) habit == oldName ? normalized : habit];
    if (persistChanges) unawaited(_persist());
  }

  void deleteHabit(String habitName) {
    if (!state.contains(habitName)) return;

    state = state.where((habit) => habit != habitName).toList(growable: false);
    if (persistChanges) unawaited(_persist());
  }

  Future<void> _persist() => HiveService.saveSetting(storageKey, state);
}

final customHabitProvider =
    StateNotifierProvider<CustomHabitNotifier, List<String>>((ref) {
      final box = Hive.isBoxOpen(HiveConstants.settingsBox)
          ? Hive.box<dynamic>(HiveConstants.settingsBox)
          : null;
      final stored = box?.get(CustomHabitNotifier.storageKey);
      final habits = stored is List
          ? stored.whereType<String>().toList(growable: false)
          : const <String>[];
      return CustomHabitNotifier(habits, persistChanges: true);
    });

class CustomHabitTarget {
  const CustomHabitTarget({required this.target, required this.unit});

  factory CustomHabitTarget.fromJson(Map<dynamic, dynamic> json) {
    final rawTarget = json['target'];
    final rawUnit = json['unit'];
    final target = rawTarget is int
        ? rawTarget
        : int.tryParse('$rawTarget') ?? 0;
    final unit = rawUnit is String && rawUnit.trim().isNotEmpty
        ? rawUnit.trim()
        : 'kali';

    return CustomHabitTarget(target: target, unit: unit);
  }

  final int target;
  final String unit;

  Map<String, dynamic> toJson() => {'target': target, 'unit': unit};
}

class CustomHabitTargetNotifier
    extends StateNotifier<Map<String, CustomHabitTarget>> {
  CustomHabitTargetNotifier(
    super.initialTargets, {
    this.persistChanges = false,
  });

  static const storageKey = 'tracker_custom_habit_targets';

  final bool persistChanges;

  void setTarget(
    String habitName, {
    required int target,
    required String unit,
  }) {
    final normalizedName = habitName.trim();
    final normalizedUnit = unit.trim().isEmpty ? 'kali' : unit.trim();
    if (normalizedName.isEmpty || target <= 0) return;

    state = {
      ...state,
      normalizedName: CustomHabitTarget(target: target, unit: normalizedUnit),
    };
    if (persistChanges) unawaited(_persist());
  }

  void renameHabit(String oldName, String newName) {
    final target = state[oldName];
    final normalized = newName.trim();
    if (target == null || normalized.isEmpty) return;
    if (normalized != oldName && state.containsKey(normalized)) return;

    final updatedTargets = Map<String, CustomHabitTarget>.from(state)
      ..remove(oldName)
      ..[normalized] = target;
    state = updatedTargets;
    if (persistChanges) unawaited(_persist());
  }

  void deleteHabit(String habitName) {
    if (!state.containsKey(habitName)) return;

    final updatedTargets = Map<String, CustomHabitTarget>.from(state)
      ..remove(habitName);
    state = updatedTargets;
    if (persistChanges) unawaited(_persist());
  }

  Future<void> _persist() => HiveService.saveSetting(
    storageKey,
    state.map((key, value) => MapEntry(key, value.toJson())),
  );
}

final customHabitTargetProvider =
    StateNotifierProvider<
      CustomHabitTargetNotifier,
      Map<String, CustomHabitTarget>
    >((ref) {
      final box = Hive.isBoxOpen(HiveConstants.settingsBox)
          ? Hive.box<dynamic>(HiveConstants.settingsBox)
          : null;
      final stored = box?.get(CustomHabitTargetNotifier.storageKey);
      final targets = <String, CustomHabitTarget>{};
      if (stored is Map) {
        for (final entry in stored.entries) {
          final key = entry.key;
          final value = entry.value;
          if (key is String && value is Map) {
            final target = CustomHabitTarget.fromJson(value);
            if (target.target > 0) targets[key] = target;
          }
        }
      }
      return CustomHabitTargetNotifier(targets, persistChanges: true);
    });

/// Today's prayer times, used to keep a prayer from being checked before its
/// time.
final trackerTodayTimesProvider = Provider<Map<String, DateTime>>(
  (ref) => ref.watch(prayerTimesProvider).todayTimes,
);
