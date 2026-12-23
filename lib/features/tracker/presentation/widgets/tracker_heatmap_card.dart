import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/tracker/domain/entities/weekly_stats_entity.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Consistency calendar: the last 14 days, and month by month what was before
/// them. Each cell shows the day number and the percentage as text, so the
/// intensity color is never the only signal.
class TrackerHeatmapCard extends StatelessWidget {
  const TrackerHeatmapCard({
    super.key,
    required this.weeklyStatsAsync,
    required this.selectedDate,
    required this.onSelectDate,
    this.firstDate,
    this.month,
    this.monthAsync,
    this.onChangeMonth,
  });

  final AsyncValue<WeeklyStatsEntity> weeklyStatsAsync;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;

  /// The oldest day with a log; there is nothing to go back to before it.
  final DateTime? firstDate;

  /// First day of the month shown, or null for the last 14 days.
  final DateTime? month;
  final AsyncValue<List<TrackerHeatmapDayEntity>>? monthAsync;
  final ValueChanged<DateTime?>? onChangeMonth;

  @override
  Widget build(BuildContext context) {
    final isEnglish = trackerIsEnglish(context);
    final mutedColor = SolatifyColors.muted(context);
    final captionStyle = TextStyle(
      color: mutedColor,
      fontSize: SolatifyType.caption + 1,
    );

    final month = this.month;
    final days = month == null
        ? weeklyStatsAsync.whenData((stats) => stats.heatmap)
        : monthAsync == null || monthAsync!.isLoading && !monthAsync!.hasValue
        // For the moment until they are read, so that nothing jumps.
        ? AsyncValue.data(_blankDays(month))
        : monthAsync!;

    return GlassContainer(
      padding: ResponsiveLayout.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TrackerCardHeader(
            icon: Icons.calendar_month_outlined,
            title: isEnglish ? 'Consistency Calendar' : 'Kalender Konsistensi',
            subtitle: month == null
                ? _last14Days(isEnglish)
                : (isEnglish ? 'Month by month' : 'Per bulan'),
          ),
          const SizedBox(height: SolatifySpacing.md),
          days.when(
            skipLoadingOnReload: true,
            data: (days) => _HeatmapBody(
              days: days,
              month: month,
              firstDate: firstDate,
              onChangeMonth: onChangeMonth,
              selectedDate: selectedDate,
              onSelectDate: onSelectDate,
            ),
            loading: () => Text(
              isEnglish
                  ? 'Calculating consistency...'
                  : 'Menghitung konsistensi...',
              style: captionStyle,
            ),
            error: (_, _) => Text(
              isEnglish
                  ? 'The consistency calendar could not be loaded.'
                  : 'Kalender konsistensi belum dapat dimuat.',
              style: captionStyle,
            ),
          ),
        ],
      ),
    );
  }
}

String _last14Days(bool isEnglish) =>
    isEnglish ? 'Last 14 days' : '14 hari terakhir';

DateTime _monthOf(DateTime date) => DateTime(date.year, date.month);

List<TrackerHeatmapDayEntity> _blankDays(DateTime month) => [
  for (var day = month; day.month == month.month; day = addCalendarDays(day, 1))
    TrackerHeatmapDayEntity.of(day, null),
];

class _HeatmapBody extends StatelessWidget {
  const _HeatmapBody({
    required this.days,
    required this.month,
    required this.firstDate,
    required this.onChangeMonth,
    required this.selectedDate,
    required this.onSelectDate,
  });

  final List<TrackerHeatmapDayEntity> days;
  final DateTime? month;
  final DateTime? firstDate;
  final ValueChanged<DateTime?>? onChangeMonth;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final isEnglish = trackerIsEnglish(context);
    final mutedColor = SolatifyColors.muted(context);
    final activeDays = days.where((day) => day.progress > 0).length;
    final countedDays = days.where((day) => day.counts).length;
    final summary = isEnglish
        ? '$activeDays of $countedDays days have entries'
        : '$activeDays dari $countedDays hari ada catatan';
    final today = trackerDateOnly(DateTime.now());

    final month = this.month;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: month != null,
                child: Text(
                  month == null ? summary : _monthLabel(month, isEnglish),
                  style: TextStyle(
                    color: SolatifyColors.text(context),
                    fontSize: SolatifyType.body,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            ..._arrows(today, isEnglish),
          ],
        ),
        if (month == null && activeDays == 0 && countedDays > 0) ...[
          const SizedBox(height: 4),
          Text(
            isEnglish
                ? 'No entries yet. The calendar fills in as you check off worship.'
                : 'Belum ada catatan. Kalender akan terisi saat kamu menandai ibadah.',
            style: TextStyle(
              color: mutedColor,
              fontSize: SolatifyType.caption,
              height: 1.35,
            ),
          ),
        ],
        const SizedBox(height: SolatifySpacing.sm),
        if (month == null)
          Wrap(
            spacing: SolatifySpacing.xs + 2,
            runSpacing: SolatifySpacing.xs + 2,
            children: [for (final day in days) _cell(context, day, today)],
          )
        else
          _MonthGrid(
            days: days,
            cell: (day) => day.date.isAfter(today)
                ? _FutureCell(day: day.date.day)
                : _cell(context, day, today),
          ),
        const SizedBox(height: SolatifySpacing.sm),
        const _HeatmapLegend(),
      ],
    );
  }

  Widget _cell(
    BuildContext context,
    TrackerHeatmapDayEntity day,
    DateTime today,
  ) => _HeatmapCell(
    day: day,
    isSelected: trackerIsSameDay(day.date, selectedDate),
    isToday: trackerIsSameDay(day.date, today),
    onTap: () => _showDayDetail(context, day),
  );

  static String _monthLabel(DateTime month, bool isEnglish) =>
      DateFormat('MMMM yyyy', isEnglish ? 'en_US' : 'id_ID').format(month);

  /// Back to the months before, and forward again to the last 14 days. Not
  /// there until something is older than those.
  List<Widget> _arrows(DateTime today, bool isEnglish) {
    final month = this.month;
    final firstDate = this.firstDate;
    final onChangeMonth = this.onChangeMonth;
    final newestBefore = addCalendarDays(today, -14);
    final hasOlder = firstDate != null && !firstDate.isAfter(newestBefore);
    if (onChangeMonth == null || (month == null && !hasOlder)) return const [];

    final newest = _monthOf(newestBefore);
    final older = month == null
        ? newest
        : DateTime(month.year, month.month - 1);
    final canGoBack = hasOlder && (month == null || firstDate.isBefore(month));
    final newer = month == null || !month.isBefore(newest)
        ? null
        : DateTime(month.year, month.month + 1);

    return [
      IconButton(
        onPressed: canGoBack ? () => onChangeMonth(older) : null,
        tooltip: _monthLabel(older, isEnglish),
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      IconButton(
        onPressed: month == null ? null : () => onChangeMonth(newer),
        tooltip: newer == null
            ? _last14Days(isEnglish)
            : _monthLabel(newer, isEnglish),
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ];
  }

  void _showDayDetail(BuildContext context, TrackerHeatmapDayEntity day) {
    SolatifyHaptics.selection();
    final isSelected = trackerIsSameDay(day.date, selectedDate);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final isEnglish = trackerIsEnglish(context);
        final progressPercent = (day.progress * 100).round();
        final relative = trackerHistoryLabel(
          day.date,
          trackerDateOnly(DateTime.now()),
          isEnglish: isEnglish,
        );
        final dateLabel = month != null
            ? trackerLongDate(day.date, isEnglish: isEnglish, withYear: true)
            : '$relative · '
                  '${trackerWeekdayLong(day.date, isEnglish: isEnglish)}';

        return TrackerSheetFrame(
          title: isEnglish ? 'Day Details' : 'Detail Hari',
          showCloseButton: true,
          children: [
            Text(
              dateLabel,
              style: TextStyle(
                color: SolatifyColors.text(context),
                fontSize: SolatifyType.sectionTitle,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: SolatifySpacing.xs),
            Text(
              !day.counts
                  ? AppLocalizations.of(context).excusedDayTitle
                  : isEnglish
                  ? '$progressPercent% of the daily target recorded.'
                  : '$progressPercent% target harian tercatat di kalender konsistensi.',
              style: TextStyle(
                color: SolatifyColors.muted(context),
                fontSize: SolatifyType.caption + 1,
              ),
            ),
            if (day.counts) ...[
              const SizedBox(height: SolatifySpacing.md),
              Semantics(
                label: isEnglish
                    ? '$progressPercent percent complete'
                    : '$progressPercent persen tercatat',
                excludeSemantics: true,
                child: LinearProgressIndicator(
                  value: day.progress.clamp(0, 1).toDouble(),
                  color: SolatifyColors.success(context),
                  backgroundColor: SolatifyColors.raisedSurface(context),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
            const SizedBox(height: SolatifySpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isSelected
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        onSelectDate(day.date);
                      },
                icon: Icon(
                  isSelected
                      ? Icons.check_rounded
                      : Icons.event_available_outlined,
                ),
                label: Text(
                  isEnglish ? 'Select this date' : 'Pilih tanggal ini',
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The days of a month below the days of the week.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.days, required this.cell});

  final List<TrackerHeatmapDayEntity> days;
  final Widget Function(TrackerHeatmapDayEntity day) cell;

  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const SizedBox.shrink();
    final isEnglish = trackerIsEnglish(context);
    // 0 is Sunday; the same first day as in the date pickers.
    final firstWeekday = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    final before = (days.first.date.weekday - firstWeekday) % 7;
    final cells = [
      for (var i = 0; i < before; i++) null,
      ...days,
      for (var i = before + days.length; i % 7 != 0; i++) null,
    ];

    Widget row(List<Widget> children) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(width: _gap),
          Expanded(child: child),
        ],
      ],
    );

    return Column(
      children: [
        // Every day is read out with its weekday.
        ExcludeSemantics(
          child: row([
            for (var i = 0; i < 7; i++)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // 6 December 2026 is a Sunday.
                  trackerWeekdayShort(
                    DateTime(2026, 12, 6 + firstWeekday + i),
                    isEnglish: isEnglish,
                  ),
                  style: TextStyle(
                    color: SolatifyColors.muted(context),
                    fontSize: SolatifyType.caption,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ]),
        ),
        for (var start = 0; start < cells.length; start += 7) ...[
          const SizedBox(height: _gap),
          row([
            for (final day in cells.sublist(start, start + 7))
              day == null ? const SizedBox.shrink() : cell(day),
          ]),
        ],
      ],
    );
  }
}

/// A day that is still to come.
class _FutureCell extends StatelessWidget {
  const _FutureCell({required this.day});

  final int day;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        '$day',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: SolatifyColors.muted(context),
          fontSize: SolatifyType.caption + 1,
        ),
      ),
    ),
  );
}

/// Fill opacity for a given completion ratio (0..1).
double _heatAlpha(double progress) =>
    0.06 + (progress.clamp(0, 1).toDouble() * 0.36);

class _HeatmapCell extends StatelessWidget {
  const _HeatmapCell({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.onTap,
  });

  final TrackerHeatmapDayEntity day;
  final bool isSelected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isEnglish = trackerIsEnglish(context);
    final success = SolatifyColors.success(context);
    final accent = SolatifyColors.accent(context);
    final textColor = SolatifyColors.text(context);
    final percent = (day.progress * 100).round();
    final radius = BorderRadius.circular(SolatifyRadius.sm);
    final semanticsLabel = [
      trackerLongDate(day.date, isEnglish: isEnglish),
      if (isToday) isEnglish ? 'today' : 'hari ini',
      if (!day.counts)
        AppLocalizations.of(context).excusedDayTitle
      else
        isEnglish ? '$percent percent recorded' : '$percent persen tercatat',
    ].join(', ');

    return Semantics(
      button: true,
      selected: isSelected,
      label: semanticsLabel,
      hint: isEnglish ? 'Open day details' : 'Buka detail hari',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: AnimatedContainer(
            duration: SolatifyMotion.of(context, SolatifyMotion.fast),
            curve: SolatifyMotion.curve,
            constraints: const BoxConstraints(
              minWidth: SolatifyTapTarget.min,
              minHeight: SolatifyTapTarget.min + 8,
            ),
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
            decoration: BoxDecoration(
              color: success.withValues(alpha: _heatAlpha(day.progress)),
              borderRadius: radius,
              border: Border.all(
                color: isSelected
                    ? accent
                    : isToday
                    ? success
                    : SolatifyColors.border(context),
                width: isSelected || isToday ? 1.8 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${day.date.day}',
                  // Not in red when chosen: on the green of a completed day
                  // that is only 2:1. The red border shows the choice.
                  style: TextStyle(
                    color: textColor,
                    fontSize: SolatifyType.caption + 1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    day.counts ? '$percent%' : '–',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isToday)
                  Container(
                    margin: const EdgeInsets.only(top: 3),
                    width: 14,
                    height: 3,
                    decoration: BoxDecoration(
                      color: success,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeatmapLegend extends StatelessWidget {
  const _HeatmapLegend();

  @override
  Widget build(BuildContext context) {
    final isEnglish = trackerIsEnglish(context);
    final mutedColor = SolatifyColors.muted(context);
    final success = SolatifyColors.success(context);
    final labelStyle = TextStyle(
      color: mutedColor,
      fontSize: SolatifyType.caption,
      fontWeight: FontWeight.w600,
    );

    Widget swatch(double progress) => Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: success.withValues(alpha: _heatAlpha(progress)),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: SolatifyColors.border(context)),
      ),
    );

    return Semantics(
      label: isEnglish
          ? 'Legend: lighter means fewer entries, darker means more. '
                'Underlined cell is today.'
          : 'Keterangan: warna muda berarti sedikit catatan, warna pekat '
                'berarti banyak. Sel bergaris bawah adalah hari ini.',
      excludeSemantics: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: SolatifySpacing.xs,
        runSpacing: 4,
        children: [
          Text(isEnglish ? 'Less' : 'Sedikit', style: labelStyle),
          swatch(0),
          swatch(0.35),
          swatch(0.7),
          swatch(1),
          Text(isEnglish ? 'More' : 'Banyak', style: labelStyle),
          const SizedBox(width: SolatifySpacing.xs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 3,
                decoration: BoxDecoration(
                  color: success,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 4),
              Text(isEnglish ? 'Today' : 'Hari ini', style: labelStyle),
            ],
          ),
        ],
      ),
    );
  }
}
