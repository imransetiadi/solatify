import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/core/widgets/islamic/islamic_decorations.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_state_view.dart';
import 'package:solatify/features/hijri_calendar/domain/services/voluntary_fast.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_reminder_card.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/entities/weekly_stats_entity.dart';
import 'package:solatify/features/tracker/domain/prayer_check_window.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_date_selector.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_excused_day.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_fasting_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_habit_section.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_habit_sheets.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_heatmap_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_day_keeper.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_insight_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_owed_prayers_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_prayer_checklist.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_progress_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

class TrackerScreen extends ConsumerWidget {
  const TrackerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEnglish = trackerIsEnglish(context);
    final trackerAsync = ref.watch(trackerProvider);
    final weeklyStatsAsync = ref.watch(trackerWeeklyStatsProvider);
    final selectedDate = ref.watch(trackerSelectedDateProvider);
    // Kept while another day is loading and the calendar is not there.
    final calendarMonth = ref.watch(trackerCalendarMonthProvider);
    final hijri = ref.watch(
      settingsProvider.select((settings) => settings.hijri),
    );
    final fastingDay = ramadanDay(selectedDate, hijri: hijri);
    final customHabits = ref.watch(customHabitProvider);
    final customHabitTargets = ref.watch(customHabitTargetProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return TrackerDayKeeper(
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          foregroundColor: colorScheme.onSurface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shadowColor: Colors.transparent,
          title: Text(
            isEnglish ? 'Worship Tracker' : 'Tracker Ibadah',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
        ),
        body: IslamicBackground(
          child: ResponsiveCenter(
            child: SingleChildScrollView(
              // There is no place to go back to before the day has been read.
              key: ValueKey(trackerAsync.hasValue),
              restorationId: trackerAsync.hasValue ? 'list' : null,
              physics: const BouncingScrollPhysics(),
              padding: ResponsiveLayout.pagePadding(context).copyWith(
                top: SolatifySpacing.lg,
                bottom: SolatifySpacing.bottomNav,
              ),
              child: trackerAsync.when(
                data: (log) => _TrackerContent(
                  log: log,
                  selectedDate: selectedDate,
                  fastingDay: fastingDay,
                  offersVoluntaryFast: isForVoluntaryFast(
                    selectedDate,
                    hijri: hijri,
                  ),
                  customHabits: customHabits,
                  customHabitTargets: customHabitTargets,
                  weeklyStatsAsync: weeklyStatsAsync,
                  calendarMonth: calendarMonth,
                  onTogglePrayer: (prayer) =>
                      _togglePrayer(context, ref, log, prayer),
                  onUpdateStatus: (prayer, status) {
                    SolatifyHaptics.selection();
                    ref
                        .read(trackerProvider.notifier)
                        .updatePrayerStatusDetail(prayer, status);
                    ref.invalidate(trackerWeeklyStatsProvider);
                  },
                  onSelectDate: (date) {
                    SolatifyHaptics.selection();
                    ref.read(trackerSelectedDateProvider.notifier).state = date;
                    if (trackerIsSameDay(date, DateTime.now())) {
                      ref.invalidate(trackerCalendarMonthProvider);
                    }
                    ref.read(trackerProvider.notifier).loadLogForDate(date);
                    // The calendar stands far below what it changes.
                    final page = PrimaryScrollController.maybeOf(context);
                    if (page != null && page.hasClients) {
                      page.animateTo(
                        0,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  onToggleHabit: (habit) async {
                    SolatifyHaptics.light();
                    await ref.read(trackerProvider.notifier).toggleHabit(habit);
                    // Habits count towards the heatmap and the streak.
                    ref.invalidate(trackerWeeklyStatsProvider);
                  },
                  onAddHabit: (habitName, target, unit) {
                    SolatifyHaptics.selection();
                    ref.read(customHabitProvider.notifier).addHabit(habitName);
                    if (target != null) {
                      ref
                          .read(customHabitTargetProvider.notifier)
                          .setTarget(habitName, target: target, unit: unit);
                    }
                  },
                  onRenameHabit: (oldName, newName) {
                    SolatifyHaptics.selection();
                    ref
                        .read(customHabitProvider.notifier)
                        .renameHabit(oldName, newName);
                    ref
                        .read(customHabitTargetProvider.notifier)
                        .renameHabit(oldName, newName);
                    // Logs are keyed by name: move the history along with it,
                    // but only if the rename was accepted (not empty or taken).
                    final newKey = newName.trim();
                    final habits = ref.read(customHabitProvider);
                    if (newKey != oldName &&
                        habits.contains(newKey) &&
                        !habits.contains(oldName)) {
                      ref
                          .read(trackerProvider.notifier)
                          .renameHabitKey('custom:$oldName', 'custom:$newKey');
                    }
                  },
                  onDeleteHabit: (habitName) {
                    SolatifyHaptics.selection();
                    ref
                        .read(customHabitProvider.notifier)
                        .deleteHabit(habitName);
                    ref
                        .read(customHabitTargetProvider.notifier)
                        .deleteHabit(habitName);
                  },
                  onUpdateHabitProgress: (habit, progress) async {
                    SolatifyHaptics.selection();
                    final target = habit.startsWith('custom:')
                        ? customHabitTargets[habit.substring('custom:'.length)]
                              ?.target
                        : null;
                    await ref
                        .read(trackerProvider.notifier)
                        .updateHabitProgress(habit, progress, target: target);
                    ref.invalidate(trackerWeeklyStatsProvider);
                  },
                ),
                loading: () => SolatifyStateView.loading(
                  title: isEnglish
                      ? 'Loading worship tracker'
                      : 'Memuat tracker ibadah',
                  description: isEnglish
                      ? 'Preparing today\'s worship checklist.'
                      : 'Menyiapkan checklist ibadah hari ini.',
                  compact: true,
                ),
                error: (_, _) => SolatifyStateView.error(
                  title: isEnglish
                      ? 'Tracker could not be loaded'
                      : 'Tracker belum dapat dimuat',
                  description: isEnglish
                      ? 'Tap retry to load this date again.'
                      : 'Ketuk coba lagi untuk memuat ulang tanggal ini.',
                  actionLabel: isEnglish ? 'Retry' : 'Coba lagi',
                  onAction: () => ref
                      .read(trackerProvider.notifier)
                      .loadLogForDate(selectedDate),
                  compact: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Toggles a prayer, gives haptic feedback and offers an undo SnackBar.
  ///
  /// Undo re-toggles the same prayer on the same date and, when the prayer
  /// had a non-default status (late/qadha), restores that status too.
  void _togglePrayer(
    BuildContext context,
    WidgetRef ref,
    PrayerLogEntity log,
    String prayer,
  ) {
    final isEnglish = trackerIsEnglish(context);
    final wasDone = log.isPrayerDone(prayer);
    final previousStatus = log.getPrayerStatus(prayer);
    final logDate = log.date;
    final label = trackerPrayerLabel(context, prayer);

    if (!wasDone) {
      final now = DateTime.now();
      final todayTimes = ref.read(trackerTodayTimesProvider);
      final opensAt = prayerOpensAt(
        prayerKey: prayer,
        logDate: logDate,
        todayTimes: todayTimes,
        now: now,
      );
      if (opensAt != null) {
        SolatifyHaptics.light();
        // Before Subuh the last Isya still belongs to yesterday's page.
        final subuh = todayTimes['subuh'];
        final lastNight =
            prayer == 'isya' && subuh != null && now.isBefore(subuh);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                lastNight
                    ? AppLocalizations.of(context).trackerIshaLastNight
                    : AppLocalizations.of(
                        context,
                      ).trackerPrayerNotYet(prayer, context.clockTime(opensAt)),
              ),
            ),
          );
        return;
      }
    }

    if (wasDone) {
      SolatifyHaptics.light();
    } else {
      SolatifyHaptics.success();
    }
    ref.read(trackerProvider.notifier).togglePrayer(prayer);
    ref.invalidate(trackerWeeklyStatsProvider);

    final message = wasDone
        ? (isEnglish ? '$label unchecked' : '$label batal ditandai')
        : (isEnglish ? '$label marked done' : '$label ditandai selesai');

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 4),
          // A SnackBar with an action persists by default (Flutter 3.29+);
          // the undo offer should go away on its own.
          persist: false,
          action: SnackBarAction(
            label: isEnglish ? 'Undo' : 'Urungkan',
            onPressed: () async {
              if (!context.mounted) return;
              try {
                final notifier = ref.read(trackerProvider.notifier);
                final current = ref.read(trackerProvider).value;
                // Only undo if the user is still looking at the same date and
                // the prayer is still in the state we left it in.
                if (current == null ||
                    !trackerIsSameDay(current.date, logDate) ||
                    current.isPrayerDone(prayer) == wasDone) {
                  return;
                }
                await notifier.togglePrayer(prayer);
                if (wasDone &&
                    previousStatus != null &&
                    previousStatus != PrayerStatus.onTime) {
                  await notifier.updatePrayerStatusDetail(
                    prayer,
                    previousStatus,
                  );
                }
                ref.invalidate(trackerWeeklyStatsProvider);
                SolatifyHaptics.selection();
              } catch (error) {
                debugPrint('Tracker undo skipped: $error');
              }
            },
          ),
        ),
      );
  }
}

class _TrackerContent extends ConsumerWidget {
  const _TrackerContent({
    required this.log,
    required this.selectedDate,
    required this.fastingDay,
    required this.offersVoluntaryFast,
    required this.customHabits,
    required this.customHabitTargets,
    required this.weeklyStatsAsync,
    required this.calendarMonth,
    required this.onTogglePrayer,
    required this.onUpdateStatus,
    required this.onSelectDate,
    required this.onToggleHabit,
    required this.onAddHabit,
    required this.onRenameHabit,
    required this.onDeleteHabit,
    required this.onUpdateHabitProgress,
  });

  final PrayerLogEntity log;
  final DateTime selectedDate;

  /// Day of Ramadan of [selectedDate], or null outside Ramadan.
  final int? fastingDay;

  /// False when [selectedDate] is not a day for a voluntary fast.
  final bool offersVoluntaryFast;
  final List<String> customHabits;
  final Map<String, CustomHabitTarget> customHabitTargets;
  final AsyncValue<WeeklyStatsEntity> weeklyStatsAsync;

  /// Month shown in the consistency calendar, or null for the last 14 days.
  final DateTime? calendarMonth;
  final ValueChanged<String> onTogglePrayer;
  final void Function(String prayer, PrayerStatus status) onUpdateStatus;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<String> onToggleHabit;
  final TrackerAddHabit onAddHabit;
  final void Function(String oldName, String newName) onRenameHabit;
  final ValueChanged<String> onDeleteHabit;
  final void Function(String habitKey, int progress) onUpdateHabitProgress;

  bool get _hasOtherLogs =>
      HiveService.tryGetBox(HiveService.trackerBoxName)?.isNotEmpty ?? false;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final completedCount = trackerPrayerKeys
        .where((key) => log.prayers[key] ?? false)
        .length;
    final excusedDays = ref.watch(excusedDaysProvider);
    final isExcused = excusedDays.contains(selectedDate);
    final gap = ResponsiveLayout.itemGapFor(context) + 4;
    final fastingCard = TrackerFastingCard(
      date: selectedDate,
      ramadanDay: fastingDay,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TrackerDateSelector(
          selectedDate: selectedDate,
          onSelectDate: onSelectDate,
        ),
        SizedBox(height: gap),
        TrackerPrayerChecklist(
          log: log,
          onTogglePrayer: onTogglePrayer,
          onUpdateStatus: onUpdateStatus,
          notice: isExcused ? TrackerExcusedNotice(date: selectedDate) : null,
          // On the first and last day some prayers may still be prayed.
          showPrayers:
              !isExcused ||
              completedCount > 0 ||
              !excusedDays.isPartOfOngoing(selectedDate),
          footer: excusedDays.enabled && !isExcused
              ? TrackerExcusedButton(date: selectedDate)
              : null,
        ),
        SizedBox(height: gap),
        TrackerProgressCard(
          completedCount: completedCount,
          totalCount: trackerPrayerKeys.length,
          isToday: trackerIsSameDay(selectedDate, DateTime.now()),
          isExcused: isExcused,
        ),
        SizedBox(height: gap),
        // Part of the day's worship in Ramadan, a side note otherwise.
        if (fastingDay != null) ...[fastingCard, SizedBox(height: gap)],
        TrackerHabitSection(
          habits: log.habits,
          habitProgress: log.habitProgress,
          customHabits: customHabits,
          customHabitTargets: customHabitTargets,
          onToggleHabit: onToggleHabit,
          onAddHabit: onAddHabit,
          onRenameHabit: onRenameHabit,
          onDeleteHabit: onDeleteHabit,
          onUpdateHabitProgress: onUpdateHabitProgress,
          offersVoluntaryFast: offersVoluntaryFast,
        ),
        SizedBox(height: gap),
        if (fastingDay == null) ...[fastingCard, SizedBox(height: gap)],
        const TrackerOwedPrayersCard(),
        SizedBox(height: gap),
        // To look at, not to fill in: below everything that is ticked daily.
        TrackerHeatmapCard(
          weeklyStatsAsync: weeklyStatsAsync,
          selectedDate: selectedDate,
          onSelectDate: onSelectDate,
          firstDate: ref.watch(trackerFirstDateProvider).value,
          month: calendarMonth,
          monthAsync: calendarMonth == null
              ? null
              : ref.watch(trackerMonthProvider(calendarMonth!)),
          onChangeMonth: (month) {
            SolatifyHaptics.selection();
            ref.read(trackerCalendarMonthProvider.notifier).state = month;
          },
        ),
        SizedBox(height: gap),
        TrackerInsightCard(weeklyStatsAsync: weeklyStatsAsync),
        if (completedCount > 0 || _hasOtherLogs)
          BackupReminderCard(margin: EdgeInsets.only(top: gap)),
      ],
    );
  }
}
