import 'package:solatify/core/utils/calendar_days.dart';

import '../entities/prayer_log_entity.dart';
import '../entities/weekly_stats_entity.dart';
import '../repositories/tracker_repository.dart';

class GetWeeklyStats {
  const GetWeeklyStats(this.repository);

  final TrackerRepository repository;

  /// Insight and label text is built in the user's language ([isEnglish]).
  /// Prayers not logged on an [isExcused] day are not missed ones, and the
  /// streak passes over it. The texts can be shared, so they never mention
  /// such days.
  ///
  /// The day of [endDate] is in progress: its prayers count once they are
  /// ticked, and in the average from when they have begun ([hasBegun]).
  Future<WeeklyStatsEntity> execute(
    DateTime endDate, {
    bool isEnglish = false,
    bool Function(DateTime date) isExcused = _never,
    bool Function(String prayer) hasBegun = _always,
  }) async {
    final logs = await repository.getWeeklyLogs(endDate);
    String t(String id, String en) => isEnglish ? en : id;

    final prayers = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];
    final habitKeys = [
      'tahajud',
      'dhuha',
      'shalawat',
      'sedekah',
      'puasa_sunnah',
      'murojaah',
    ];
    final rates = <String, double>{};
    final statusCounts = {for (final status in PrayerStatus.values) status: 0};
    int totalDone = 0;

    final logsByDate = {for (final log in logs) _dateKey(log.date): log};

    // Weekly figures use the last 7 days. Days without a log count as not
    // done, so rates are no longer inflated (one logged day used to read as
    // 100%). The window starts at the first tracked day, so a new user is
    // not penalised for days before they started.
    final today = _dateOnly(endDate);
    final weekLogs = [
      for (var index = 0; index < 7; index++)
        logsByDate[_dateKey(_daysBefore(today, index))],
    ].whereType<PrayerLogEntity>().toList();
    final weekDays = weekLogs.isEmpty
        ? 0
        : calendarDaysBetween(
                weekLogs
                    .map((log) => log.date)
                    .reduce((a, b) => a.isBefore(b) ? a : b),
                today,
              ) +
              1;
    final finishedDays = [
      for (var index = 1; index < weekDays; index++)
        if (!isExcused(_daysBefore(today, index))) index,
    ].length;
    var expectedSoFar = 0;

    for (final prayer in prayers) {
      final doneLogs = weekLogs.where((log) => log.isPrayerDone(prayer));
      final doneCount = doneLogs.length;
      final doneToday = doneLogs.any((log) => _dateOnly(log.date) == today);
      // Some prayers of today have not begun, and on the first or last
      // excused day some can still have been prayed.
      final expected =
          finishedDays +
          doneLogs.where((log) {
            final date = _dateOnly(log.date);
            return date == today || isExcused(date);
          }).length;
      expectedSoFar += expected;
      if (!doneToday && !isExcused(today) && hasBegun(prayer)) expectedSoFar++;
      if (weekDays == 0 || expected > 0) {
        rates[prayer] = expected == 0 ? 0.0 : (doneCount / expected) * 100;
      }
      totalDone += doneCount;

      for (final log in weekLogs.where((log) => log.isPrayerDone(prayer))) {
        final status = log.getPrayerStatus(prayer) ?? PrayerStatus.onTime;
        statusCounts[status] = (statusCounts[status] ?? 0) + 1;
      }
    }
    final dailyTargetCount = prayers.length + habitKeys.length;
    final heatmap = List.generate(14, (index) {
      final date = _daysBefore(endDate, index);
      final log = logsByDate[_dateKey(date)];
      final completedCount = log == null
          ? 0
          : prayers.where(log.isPrayerDone).length +
                habitKeys.where(log.isHabitDone).length;

      return TrackerHeatmapDayEntity(
        date: date,
        progress: dailyTargetCount == 0 ? 0 : completedCount / dailyTargetCount,
        isExcused: isExcused(date),
      );
    });

    final currentStreakDays = await _calculateCurrentStreak(
      today,
      prayers,
      habitKeys,
      isExcused,
    );
    final bestDayLabel = _bestDayLabel(
      endDate,
      weekLogs,
      prayers,
      habitKeys,
      isEnglish,
    );
    final allKept = finishedDays > 0 && rates.values.every((r) => r == 100);
    final strongestPrayer = weekLogs.isEmpty
        ? t('Mulai hari ini', 'Start today')
        : allKept
        ? t('Semua salat', 'All prayers')
        : _strongestPrayerLabel(rates, isEnglish);
    final weakestPrayer = weekLogs.isEmpty
        ? t('Pilih satu ibadah', 'Pick one practice')
        : _weakestPrayerLabel(rates, isEnglish);
    final todayExcused = isExcused(endDate);
    final smartInsightMessage = todayExcused && currentStreakDays == 0
        ? t(
            'Semoga Allah mudahkan langkahmu pekan ini.',
            'May Allah ease your steps this week.',
          )
        : weekLogs.isEmpty && currentStreakDays == 0
        ? t(
            'Mulai dari satu checklist hari ini untuk membangun ritme ibadah.',
            'Start with one checklist item today to build a rhythm of worship.',
          )
        : currentStreakDays > 0
        ? t(
            'MasyaAllah, kamu sedang menjaga streak $currentStreakDays hari.',
            'MashaAllah, you are keeping a $currentStreakDays-day streak.',
          )
        : t(
            'Belum ada streak aktif. Mulai lagi dari checklist hari ini.',
            'No active streak yet. Start again with today\'s checklist.',
          );
    final smartInsightAction = allKept && !todayExcused
        ? t(
            'Sampai kemarin semua salat tercatat lengkap. Lanjutkan hari ini.',
            'Every prayer up to yesterday is ticked. Keep it up today.',
          )
        : weekLogs.isEmpty || todayExcused || weakestPrayer == null
        ? t(
            'Pilih satu ibadah ringan, lalu tandai setelah selesai.',
            'Pick one light practice and tick it once it is done.',
          )
        : t(
            'Fokus kecil berikutnya: kuatkan $weakestPrayer agar pekan ini lebih seimbang.',
            'Next small focus: strengthen $weakestPrayer for a more balanced week.',
          );

    return WeeklyStatsEntity(
      completionRates: rates,
      totalDone: totalDone,
      averagePerDay: expectedSoFar == 0
          ? 0
          : totalDone / expectedSoFar * prayers.length,
      statusCounts: statusCounts,
      heatmap: heatmap,
      currentStreakDays: currentStreakDays,
      bestDayLabel: bestDayLabel,
      strongestItemLabel: strongestPrayer,
      weakestItemLabel: weakestPrayer,
      smartInsightMessage: smartInsightMessage,
      smartInsightAction: smartInsightAction,
      isEnglish: isEnglish,
    );
  }

  static bool _never(DateTime date) => false;
  static bool _always(String prayer) => true;

  /// How many days are read at a time to count the streak. Most streaks end
  /// within the first ones, so the days of years are not read for nothing.
  static const _streakStep = 120;

  /// Counts the days back from [today], however many they are. Today is in
  /// progress: until it is complete, the streak is that of yesterday instead
  /// of dropping to 0 every morning.
  Future<int> _calculateCurrentStreak(
    DateTime today,
    List<String> prayers,
    List<String> habitKeys,
    bool Function(DateTime date) isExcused,
  ) async {
    var streak = 0;
    for (var from = 0; ; from += _streakStep) {
      final logs = await repository.getLogsBack(
        _daysBefore(today, from),
        _streakStep,
      );
      final logsByDate = {for (final log in logs) _dateKey(log.date): log};
      var hasLogs = false;
      for (var index = from; index < from + _streakStep; index++) {
        final date = _daysBefore(today, index);
        final log = logsByDate[_dateKey(date)];
        if (log != null) hasLogs = true;
        if (isExcused(date)) continue;
        if (log != null && _completedCount(log, prayers, habitKeys) >= 3) {
          streak++;
        } else if (index > 0) {
          return streak;
        }
      }
      if (!hasLogs) return streak;
    }
  }

  String _bestDayLabel(
    DateTime endDate,
    List<PrayerLogEntity> logs,
    List<String> prayers,
    List<String> habitKeys,
    bool isEnglish,
  ) {
    final noData = isEnglish ? 'No data yet' : 'Belum ada data';
    if (logs.isEmpty) return noData;

    PrayerLogEntity? bestLog;
    var bestCount = -1;
    for (final log in logs) {
      final completedCount = _completedCount(log, prayers, habitKeys);
      if (completedCount > bestCount) {
        bestLog = log;
        bestCount = completedCount;
      }
    }
    if (bestLog == null) return noData;

    final bestDate = _dateOnly(bestLog.date);
    final today = _dateOnly(endDate);
    final yesterday = _daysBefore(today, 1);
    if (bestDate == today) return isEnglish ? 'Today' : 'Hari ini';
    if (bestDate == yesterday) return isEnglish ? 'Yesterday' : 'Kemarin';
    return '${bestDate.day}/${bestDate.month}/${bestDate.year}';
  }

  String _strongestPrayerLabel(Map<String, double> rates, bool isEnglish) {
    if (rates.isEmpty) return isEnglish ? 'Start today' : 'Mulai hari ini';

    var selectedKey = rates.keys.first;
    var selectedRate = rates[selectedKey] ?? 0;
    for (final entry in rates.entries) {
      if (entry.value > selectedRate) {
        selectedKey = entry.key;
        selectedRate = entry.value;
      }
    }
    return _prayerLabel(selectedKey, isEnglish);
  }

  /// Null when every prayer was kept.
  String? _weakestPrayerLabel(Map<String, double> rates, bool isEnglish) {
    if (rates.isEmpty) {
      return isEnglish ? 'Pick one practice' : 'Pilih satu ibadah';
    }

    String? selectedKey;
    var selectedRate = 100.0;
    for (final entry in rates.entries) {
      if (entry.value < 100 && entry.value <= selectedRate) {
        selectedKey = entry.key;
        selectedRate = entry.value;
      }
    }
    return selectedKey == null ? null : _prayerLabel(selectedKey, isEnglish);
  }

  int _completedCount(
    PrayerLogEntity log,
    List<String> prayers,
    List<String> habitKeys,
  ) {
    return prayers.where(log.isPrayerDone).length +
        habitKeys.where(log.isHabitDone).length;
  }

  String _prayerLabel(String key, bool isEnglish) {
    return switch (key) {
      'subuh' => isEnglish ? 'Fajr' : 'Subuh',
      'dzuhur' => isEnglish ? 'Dhuhr' : 'Dzuhur',
      'ashar' => isEnglish ? 'Asr' : 'Ashar',
      'magrib' => isEnglish ? 'Maghrib' : 'Magrib',
      'isya' => isEnglish ? 'Isha' : 'Isya',
      _ => key,
    };
  }

  /// [days] calendar days before [date] (DST-safe, unlike subtracting 24 h).
  DateTime _daysBefore(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day - days);

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  String _dateKey(DateTime date) {
    final normalized = _dateOnly(date);
    return '${normalized.year}-${normalized.month.toString().padLeft(2, '0')}-${normalized.day.toString().padLeft(2, '0')}';
  }
}
