import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/home/presentation/providers/countdown_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';

/// The prayers of today that can be ticked on Home, and whether they are.
/// Empty for somebody who does not use the tracker.
///
/// A prayer is in it once its time has come. (Asr and Isha can be ticked
/// earlier on the page Tracker, for a traveller who combines prayers.) On a
/// day without prayers only what was ticked before is in it.
final homeTicksProvider = Provider.autoDispose<Map<String, bool>>((ref) {
  final log = ref.watch(todayLogProvider).valueOrNull;
  if (log == null) return const {};
  final times = ref.watch(prayerTimesProvider.select((s) => s.todayTimes));
  // The schedule is that of the chosen city, where it can be another day.
  if (!DateUtils.isSameDay(scheduleDate(times), log.date)) return const {};
  final isExcused = ref.watch(
    excusedDaysProvider.select((days) => days.contains(log.date)),
  );
  // Again as soon as the next prayer begins.
  ref.watch(countdownProvider.select((state) => state.nextPrayerKey));
  final now = ref.read(clockProvider)();
  return {
    for (final MapEntry(key: prayer, value: time) in times.entries)
      if (log.isPrayerDone(prayer) || (!isExcused && !now.isBefore(time)))
        prayer: log.isPrayerDone(prayer),
  };
});
