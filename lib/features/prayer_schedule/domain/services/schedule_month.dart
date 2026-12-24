import 'package:hijri/hijri_calendar.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';

/// Which calendar the months of a schedule follow.
enum MonthCalendar { gregorian, hijri }

/// The days of one month, in the calendar that the user looks at.
class ScheduleMonth {
  const ScheduleMonth._(this.calendar, this.days, this._hijri);

  /// The month of [calendar] that [day] is in. [hijri] moves the
  /// Hijri months the way the user set it.
  factory ScheduleMonth.of(
    DateTime day,
    MonthCalendar calendar, {
    HijriCorrection hijri = const HijriCorrection(),
  }) {
    final date = DateTime(day.year, day.month, day.day);
    if (calendar == MonthCalendar.gregorian) {
      return ScheduleMonth._(calendar, [
        for (var i = 1; i <= DateTime(day.year, day.month + 1, 0).day; i++)
          DateTime(day.year, day.month, i),
      ], hijri);
    }
    final first = addCalendarDays(date, 1 - hijri.dateOf(date).hDay);
    return ScheduleMonth._(calendar, [
      first,
      // A Hijri month has 29 or 30 days: it ends where the next one begins.
      for (
        var next = addCalendarDays(first, 1);
        hijri.dateOf(next).hDay != 1;
        next = addCalendarDays(next, 1)
      )
        next,
    ], hijri);
  }

  final MonthCalendar calendar;

  /// Dates without a time, in order.
  final List<DateTime> days;
  final HijriCorrection _hijri;

  ScheduleMonth get next => _monthOf(addCalendarDays(days.last, 1));
  ScheduleMonth get previous => _monthOf(addCalendarDays(days.first, -1));

  /// The same days as far as possible, in the other calendar.
  ScheduleMonth inCalendar(MonthCalendar other, {required DateTime around}) =>
      ScheduleMonth.of(
        days.contains(around) ? around : days[days.length ~/ 2],
        other,
        hijri: _hijri,
      );

  /// The Hijri date of [day] with the user's own correction, or null outside
  /// the years the calendar covers (1937 to 2077).
  HijriCalendar? hijriOf(DateTime day) {
    try {
      return _hijri.dateOf(day);
    } catch (_) {
      return null;
    }
  }

  ScheduleMonth _monthOf(DateTime day) =>
      ScheduleMonth.of(day, calendar, hijri: _hijri);
}
