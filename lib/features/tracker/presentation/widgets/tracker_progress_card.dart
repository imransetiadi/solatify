import 'package:flutter/material.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Hero metric for [date]: how many of the five prayers are logged.
class TrackerProgressCard extends StatelessWidget {
  const TrackerProgressCard({
    super.key,
    required this.completedCount,
    required this.totalCount,
    required this.date,
    required this.today,
    this.isExcused = false,
  });

  final int completedCount;
  final int totalCount;
  final DateTime date;
  final DateTime today;

  /// A day without prayers, see `ExcusedDays`: no "0%" for it.
  final bool isExcused;

  @override
  Widget build(BuildContext context) {
    final isEnglish = trackerIsEnglish(context);
    final isToday = trackerIsSameDay(date, today);
    final isYesterday = calendarDaysBetween(date, today) == 1;
    final day = isToday || isYesterday
        ? trackerHistoryLabel(date, today, isEnglish: isEnglish)
        : trackerLongDate(date, isEnglish: isEnglish);
    final progress = totalCount == 0 ? 0.0 : completedCount / totalCount;
    final percentage = (progress * 100).round();
    final isComplete = totalCount > 0 && completedCount == totalCount;
    final success = SolatifyColors.success(context);
    final textColor = SolatifyColors.text(context);
    final mutedColor = SolatifyColors.muted(context);

    final l = AppLocalizations.of(context);
    final showsExcused = isExcused && completedCount == 0;

    final message = showsExcused
        ? l.excusedDayMessage
        : isComplete
        ? (isEnglish
              ? 'MasyaAllah, may Allah keep you steadfast.'
              : 'MasyaAllah, semoga Allah mudahkan untuk terus istiqamah.')
        : isToday && completedCount == 0
        ? (isEnglish
              ? 'Start with one check today. May Allah ease your steps.'
              : 'Mulai dari satu tanda hari ini. Semoga Allah mudahkan langkahmu.')
        : (isEnglish
              ? 'May Allah ease your steps.'
              : 'Semoga Allah mudahkan langkahmu.');

    return Semantics(
      container: true,
      liveRegion: true,
      label: showsExcused
          ? '${l.excusedDayTitle}. $message'
          : isEnglish
          ? '$day: $completedCount of $totalCount prayers logged, '
                '$percentage percent'
          : '$day: $completedCount dari $totalCount salat tertandai, '
                '$percentage persen',
      excludeSemantics: true,
      child: GlassContainer(
        padding: ResponsiveLayout.cardPadding,
        borderColor: isComplete ? success.withValues(alpha: 0.5) : null,
        child: Row(
          children: [
            SizedBox.square(
              dimension: 84,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress),
                duration: SolatifyMotion.of(context, SolatifyMotion.slow),
                curve: SolatifyMotion.curve,
                builder: (context, value, _) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: value,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        backgroundColor: SolatifyColors.raisedSurface(context),
                        valueColor: AlwaysStoppedAnimation<Color>(success),
                      ),
                      Center(
                        child: isComplete || showsExcused
                            ? Icon(
                                isComplete
                                    ? Icons.check_rounded
                                    : Icons.spa_outlined,
                                size: 34,
                                color: success,
                              )
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Text(
                                    '$percentage%',
                                    style: TextStyle(
                                      color: textColor,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(width: SolatifySpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    switch ((isEnglish, isToday, isYesterday)) {
                      (true, true, _) => 'Today\'s Progress',
                      (true, _, true) => 'Yesterday\'s Progress',
                      (true, _, _) => 'Progress on $day',
                      (false, true, _) => 'Progress Hari Ini',
                      (false, _, _) => 'Progress $day',
                    },
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: SolatifyType.caption + 1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    showsExcused
                        ? l.excusedDayTitle
                        : isEnglish
                        ? '$completedCount/$totalCount prayers logged'
                        : '$completedCount/$totalCount salat tertandai',
                    style: TextStyle(
                      color: textColor,
                      fontSize: SolatifyType.heroTitle,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: SolatifySpacing.xs),
                  Text(
                    message,
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: SolatifyType.caption + 1,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
