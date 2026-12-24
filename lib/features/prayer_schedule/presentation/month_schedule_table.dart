import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/clock_time.dart';
import 'package:solatify/features/hijri_calendar/presentation/hijri_date_label.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/calculation_method_options.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_month.dart';
import 'package:solatify/features/prayer_schedule/presentation/schedule_footnote.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

/// One day of a [MonthScheduleTable].
class MonthScheduleRow {
  const MonthScheduleRow({
    required this.date,
    required this.cells,
    required this.label,
  });

  final DateTime date;

  /// One text for each of [MonthScheduleTable.columns].
  final List<String> cells;

  /// The whole row in words, for a screen reader.
  final String label;
}

/// The texts of a month of prayer times, for the page and for the picture.
class MonthScheduleTable {
  const MonthScheduleTable({
    required this.calendar,
    required this.title,
    required this.subtitle,
    required this.place,
    required this.columns,
    required this.rows,
    required this.notes,
  });

  final MonthCalendar calendar;

  /// "Januari 2027", or "Ramadan 1448 H".
  final String title;

  /// The same days in the other calendar.
  final String subtitle;
  final String place;

  /// The two dates come first, the one that the month goes by in front.
  final List<String> columns;
  final List<MonthScheduleRow> rows;

  /// Where the times and dates come from, one sentence or two each.
  final List<String> notes;

  /// How many columns at the start are dates.
  static const int dateColumns = 2;

  /// The narrowest table that shows every text at the size of a caption.
  static const double minWidth = 326;

  /// Widths of the columns that together fill [total]. A date with its day of
  /// the week needs more room than a time, a day number less.
  List<double> columnWidths(double total) {
    final weights = [
      if (calendar == MonthCalendar.hijri) ...[22.0, 64.0] else ...[52.0, 24.0],
      for (var i = dateColumns; i < columns.length; i++) 40.0,
    ];
    final sum = weights.reduce((a, b) => a + b);
    return [for (final weight in weights) total * weight / sum];
  }

  /// What stands where there is no time: near the poles.
  static const String noTime = '–';
}

MonthScheduleTable buildMonthScheduleTable({
  required ScheduleMonth month,
  required LocationEntity location,
  required SettingsState settings,
  required AppLocalizations l,
  required bool uses24Hours,
}) {
  final locale = l.isEnglish ? 'en_US' : 'id_ID';
  final timezoneName = PrayerTimezoneService.forLocation(location);
  final rule = HighLatitudeRuleKey.fromKey(settings.highLatitudeRule);
  final isHijri = month.calendar == MonthCalendar.hijri;
  final fullDate = DateFormat('EEEE, d MMMM', locale);
  // In a Hijri month the days fall in two calendar months.
  final shortDate = DateFormat(isHijri ? 'EEE d/M' : 'EEE d', locale);

  Map<String, DateTime> timesOn(DateTime day) {
    try {
      final noon = PrayerCalculationService.noonOn(timezoneName, day);
      return {
        ...PrayerCalculationService.calculatePrayerTimes(
          latitude: location.latitude,
          longitude: location.longitude,
          date: noon,
          method: settings.calculationMethod,
          asrMadhab: AsrMadhab.fromKey(settings.asrMadhab),
          highLatitudeRule: rule,
          timezoneName: timezoneName,
          offsets: settings.prayerOffsets,
        ),
        _sunrise: PrayerCalculationService.calculateSunrise(
          latitude: location.latitude,
          longitude: location.longitude,
          date: noon,
          method: settings.calculationMethod,
          highLatitudeRule: rule,
          timezoneName: timezoneName,
        ),
      };
    } on SunDoesNotRiseOrSet {
      return const {};
    } catch (e) {
      debugPrint('No times for $day: $e');
      return const {};
    }
  }

  String nameOf(String key) => key == _sunrise ? l.sunrise : l.prayerName(key);

  MonthScheduleRow rowOf(DateTime day) {
    final times = timesOn(day);
    final hijri = month.hijriOf(day);
    final hijriDay = hijri == null ? '' : '${hijri.hDay}';
    final civilDay = shortDate.format(day);
    return MonthScheduleRow(
      date: day,
      cells: [
        if (isHijri) ...[hijriDay, civilDay] else ...[civilDay, hijriDay],
        for (final key in _timeKeys)
          if (times[key] case final at?)
            formatShortClockTime(at, uses24Hours: uses24Hours)
          else
            MonthScheduleTable.noTime,
      ],
      label: [
        fullDate.format(day),
        if (hijri != null)
          hijriDateLabel(
            day: hijri.hDay,
            month: hijri.hMonth,
            year: hijri.hYear,
            isEnglish: l.isEnglish,
          ),
        for (final key in _timeKeys)
          if (times[key] case final at?)
            '${nameOf(key)} ${formatClockTime(at, uses24Hours: uses24Hours)}',
      ].join(', '),
    );
  }

  final first = month.days.first;
  final last = month.days.last;
  final hijriTitle = _hijriTitle(month, l);
  return MonthScheduleTable(
    calendar: month.calendar,
    title: isHijri ? hijriTitle : DateFormat('MMMM yyyy', locale).format(first),
    subtitle: isHijri
        ? '${DateFormat('d MMMM', locale).format(first)} – '
              '${DateFormat('d MMMM yyyy', locale).format(last)}'
        : hijriTitle,
    place: location.label,
    columns: [
      if (isHijri) ...[
        l.hijriColumn,
        l.dateColumn,
      ] else ...[
        l.dateColumn,
        l.hijriColumn,
      ],
      for (final key in _timeKeys) nameOf(key),
    ],
    rows: [for (final day in month.days) rowOf(day)],
    notes: [
      l.calculatedWith(
        calculationMethodLabels[settings.calculationMethod] ??
            settings.calculationMethod,
      ),
      [
        if (AsrMadhab.fromKey(settings.asrMadhab) == AsrMadhab.hanafi)
          l.hanafiAsr,
        ...scheduleFootnote(l, settings),
      ].join(' '),
      l.hijriDatesNote(settings.hijriMonths),
    ].where((note) => note.isNotEmpty).toList(),
  );
}

const String _sunrise = 'terbit';
const List<String> _timeKeys = [
  'subuh',
  _sunrise,
  'dzuhur',
  'ashar',
  'magrib',
  'isya',
];

/// "Ramadan 1448 H", or "Rajab – Syaban 1448 H" for a calendar month, which
/// always reaches into two or three Hijri months.
String _hijriTitle(ScheduleMonth month, AppLocalizations l) {
  final first = month.hijriOf(month.days.first);
  final last = month.hijriOf(month.days.last);
  if (first == null || last == null) return '';
  String name(int hijriMonth) =>
      hijriMonthName(hijriMonth, isEnglish: l.isEnglish);
  final lastYear = hijriYearLabel(last.hYear, isEnglish: l.isEnglish);
  if (first.hMonth == last.hMonth) return '${name(first.hMonth)} $lastYear';
  final year = first.hYear == last.hYear ? '' : ' ${first.hYear}';
  return '${name(first.hMonth)}$year – ${name(last.hMonth)} $lastYear';
}
