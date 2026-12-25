import 'package:solatify/core/utils/english_count.dart';

import 'prayer_log_entity.dart';

class TrackerHeatmapDayEntity {
  const TrackerHeatmapDayEntity({
    required this.date,
    required this.progress,
    this.isExcused = false,
  });

  /// What was ticked on [date], of which [log] is null when nothing was. The
  /// voluntary fast is left out on a day that is not for it
  /// ([hasVoluntaryFast]), so that such a day can be a full one as well.
  TrackerHeatmapDayEntity.of(
    this.date,
    PrayerLogEntity? log, {
    this.isExcused = false,
    bool hasVoluntaryFast = true,
  }) : progress =
           (log?.completedCount ?? 0) /
           (PrayerLogEntity.prayerKeys.length +
               PrayerLogEntity.habitKeys.length -
               (hasVoluntaryFast ||
                       (log?.isHabitDone(PrayerLogEntity.voluntaryFastKey) ??
                           false)
                   ? 0
                   : 1));

  final DateTime date;
  final double progress;

  /// Marked by the user as a day without prayers, see `ExcusedDays`.
  final bool isExcused;

  /// False for an excused day with nothing logged: it is not an empty day.
  bool get counts => !isExcused || progress > 0;
}

class WeeklyStatsEntity {
  const WeeklyStatsEntity({
    required this.completionRates, // e.g. {'subuh': 85.0, ...}
    required this.totalDone,
    this.averagePerDay = 0,
    this.statusCounts = const {},
    this.heatmap = const [],
    this.currentStreakDays = 0,
    this.bestDayLabel = 'Belum ada data',
    this.strongestItemLabel = 'Mulai hari ini',
    this.weakestItemLabel = 'Pilih satu ibadah',
    this.smartInsightMessage = 'Mulai dari satu checklist hari ini.',
    this.smartInsightAction = 'Pilih satu ibadah ringan untuk dijaga.',
    this.isEnglish = false,
  });

  final Map<String, double> completionRates;
  final int totalDone;

  /// Of the days since the user began, today as far as it has gone.
  final double averagePerDay;
  final Map<PrayerStatus, int> statusCounts;
  final List<TrackerHeatmapDayEntity> heatmap;
  final int currentStreakDays;
  final String bestDayLabel;
  final String strongestItemLabel;

  /// Null when nothing needs more care.
  final String? weakestItemLabel;
  final String smartInsightMessage;
  final String smartInsightAction;

  /// Language the labels above were written in.
  final bool isEnglish;

  String get shareSummaryText {
    if (isEnglish) {
      return [
        'Weekly Worship Progress',
        'Prayers done: $totalDone',
        'Streak: ${englishCount(currentStreakDays, 'day')}',
        'Best day: $bestDayLabel',
        'Strongest: $strongestItemLabel',
        if (weakestItemLabel != null) 'Needs focus: $weakestItemLabel',
        '',
        smartInsightMessage,
        smartInsightAction,
        '',
        'Made with Solatify',
      ].join('\n');
    }
    return [
      'Progress Ibadah Mingguan',
      'Total salat: $totalDone',
      'Streak: $currentStreakDays hari',
      'Hari terbaik: $bestDayLabel',
      'Terkuat: $strongestItemLabel',
      if (weakestItemLabel != null) 'Perlu fokus: $weakestItemLabel',
      '',
      smartInsightMessage,
      smartInsightAction,
      '',
      'Dibuat dengan Solatify',
    ].join('\n');
  }
}
