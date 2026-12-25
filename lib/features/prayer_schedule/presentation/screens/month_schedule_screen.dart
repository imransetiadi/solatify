import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/solatify_haptics.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/widgets/responsive_layout.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/core/widgets/solatify_screen_scaffold.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_month.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/month_schedule_picture.dart';
import 'package:solatify/features/prayer_schedule/presentation/month_schedule_table.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// The prayer times of a whole month in one table, to look ahead and to share
/// as a picture.
class MonthScheduleScreen extends ConsumerStatefulWidget {
  const MonthScheduleScreen({super.key});

  @override
  ConsumerState<MonthScheduleScreen> createState() =>
      _MonthScheduleScreenState();
}

class _MonthScheduleScreenState extends ConsumerState<MonthScheduleScreen>
    with RestorationMixin {
  /// How many months the arrows go back and ahead.
  static const int _farthest = 24;

  final RestorableEnum<MonthCalendar> _calendar = RestorableEnum(
    MonthCalendar.gregorian,
    values: MonthCalendar.values,
  );

  /// Any day of the month that is shown; null for the month of today.
  final RestorableDateTimeN _around = RestorableDateTimeN(null);
  final RestorableInt _monthsAway = RestorableInt(0);
  bool _isSharing = false;

  @override
  String get restorationId => 'month';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_calendar, 'calendar');
    registerForRestoration(_around, 'around');
    registerForRestoration(_monthsAway, 'months away');
  }

  @override
  void dispose() {
    _calendar.dispose();
    _around.dispose();
    _monthsAway.dispose();
    super.dispose();
  }

  void _go(ScheduleMonth month, int step, {required DateTime today}) {
    SolatifyHaptics.selection();
    setState(() => _show(month, step, today: today));
  }

  /// The month of today goes on with the days, also when the user came back to
  /// it; any other one stays.
  void _show(ScheduleMonth month, int step, {required DateTime today}) {
    final isOfToday = month.days.contains(today);
    _around.value = isOfToday ? null : month.days.first;
    _monthsAway.value = isOfToday ? 0 : _monthsAway.value + step;
  }

  void _useCalendar(
    ScheduleMonth month,
    MonthCalendar calendar, {
    required DateTime today,
  }) {
    SolatifyHaptics.selection();
    setState(() {
      _show(month.inCalendar(calendar, around: today), 0, today: today);
      _calendar.value = calendar;
    });
  }

  Future<void> _share(MonthScheduleTable table) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final fontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    // On an iPad the sheet points at the button.
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & const Size(1, 1);
    SolatifyHaptics.selection();
    setState(() => _isSharing = true);
    try {
      final bytes = await drawMonthSchedule(
        table: table,
        heading: l.prayerSchedule,
        fontFamily: fontFamily,
      );
      final name =
          'solatify-${table.title.toLowerCase().replaceAll(' ', '-')}.png';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png', name: name)],
          fileNameOverrides: [name],
          sharePositionOrigin: origin,
        ),
      );
    } catch (error) {
      debugPrint('Month schedule not shared: $error');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l.pictureNotShared)));
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final location = ref.watch(locationProvider);
    final settings = ref.watch(settingsProvider);
    // Today in the city, like on the schedule of one day. The schedule of Home
    // is renewed at midnight there, which can be hours from that of the phone.
    ref.watch(todayProvider);
    ref.watch(prayerTimesProvider);
    final today = DateUtils.dateOnly(
      PrayerCalculationService.cityNoon(
        PrayerTimezoneService.forLocation(location),
        ref.read(clockProvider)(),
        0,
      ),
    );
    final month = ScheduleMonth.of(
      _around.value ?? today,
      _calendar.value,
      hijri: settings.hijri,
    );
    final table = buildMonthScheduleTable(
      month: month,
      location: location,
      settings: settings,
      l: l,
      uses24Hours: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final muted = SolatifyColors.muted(context);

    return SolatifyScreenScaffold(
      title: l.monthSchedule,
      backRoute: AppRoutes.schedule,
      padding: EdgeInsets.zero,
      actions: [
        IconButton(
          onPressed: _isSharing ? null : () => _share(table),
          tooltip: l.shareAsPicture,
          icon: Icon(Icons.adaptive.share),
        ),
      ],
      child: ListView(
        restorationId: 'list',
        padding: ResponsiveLayout.pagePadding(
          context,
        ).copyWith(bottom: ResponsiveLayout.bottomSafeGap),
        children: [
          if (month.hijriOf(today) != null)
            Center(
              child: SegmentedButton<MonthCalendar>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: MonthCalendar.gregorian,
                    label: Text(l.calendarMonth),
                  ),
                  ButtonSegment(
                    value: MonthCalendar.hijri,
                    label: Text(l.hijriMonth),
                  ),
                ],
                selected: {_calendar.value},
                onSelectionChanged: (selection) =>
                    _useCalendar(month, selection.single, today: today),
              ),
            ),
          const SizedBox(height: ResponsiveLayout.itemGap),
          Row(
            children: [
              IconButton(
                onPressed: _monthsAway.value > -_farthest
                    ? () => _go(month.previous, -1, today: today)
                    : null,
                tooltip: l.previousMonth,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Column(
                    children: [
                      Text(
                        table.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: SolatifyColors.text(context),
                          fontSize: SolatifyType.sectionTitle,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        table.subtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: muted,
                          fontSize: SolatifyType.caption,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: _monthsAway.value < _farthest
                    ? () => _go(month.next, 1, today: today)
                    : null,
                tooltip: l.nextMonth,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            table.place,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: SolatifyType.caption),
          ),
          const SizedBox(height: ResponsiveLayout.itemGap),
          _MonthTable(table: table, today: today),
          const SizedBox(height: ResponsiveLayout.itemGap),
          for (final note in table.notes)
            Padding(
              padding: const EdgeInsets.only(bottom: SolatifySpacing.xs),
              child: Text(
                note,
                style: TextStyle(
                  color: muted,
                  fontSize: SolatifyType.caption,
                  height: 1.35,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MonthTable extends StatelessWidget {
  const _MonthTable({required this.table, required this.today});

  final MonthScheduleTable table;
  final DateTime today;

  static const double _textSize = 12;

  /// Small enough for "Dzuhur" and "Magrib" beside the others.
  static const double _headerSize = 10.5;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(_textSize) / 12;
    final accent = SolatifyColors.accent(context);
    final text = SolatifyColors.text(context);
    final border = SolatifyColors.border(context);
    final todayLabel = AppLocalizations.of(context).today;

    return LayoutBuilder(
      builder: (context, constraints) {
        // With large text the table gets wider than the page and scrolls.
        final width = math.max(
          constraints.maxWidth,
          MonthScheduleTable.minWidth * textScale,
        );
        final widths = table.columnWidths(width);

        Widget row(
          List<String> cells, {
          required Color color,
          required bool isBold,
          double textSize = _textSize,
        }) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              for (final (index, cell) in cells.indexed)
                SizedBox(
                  width: widths[index],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    // "Maghrib" gets smaller instead of being cut.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        cell,
                        maxLines: 1,
                        style: TextStyle(
                          color: color,
                          fontSize: textSize,
                          fontWeight: isBold || index == 0
                              ? FontWeight.w700
                              : FontWeight.w400,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                ExcludeSemantics(
                  child: row(
                    table.columns,
                    color: accent,
                    isBold: true,
                    textSize: _headerSize,
                  ),
                ),
                for (final day in table.rows)
                  Semantics(
                    label: day.date == today
                        ? '$todayLabel, ${day.label}'
                        : day.label,
                    excludeSemantics: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: day.date == today
                            ? accent.withValues(alpha: 0.14)
                            : day.date.weekday == DateTime.friday
                            ? SolatifyColors.softSurface(context)
                            : null,
                        border: Border(top: BorderSide(color: border)),
                      ),
                      child: row(
                        day.cells,
                        color: text,
                        isBold: day.date == today,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
