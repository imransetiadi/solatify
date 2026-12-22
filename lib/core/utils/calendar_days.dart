/// [date] moved by [days] on the calendar, at the same time of day.
///
/// Adding `Duration(days: 1)` adds 24 hours, which skips or repeats a date
/// where the clocks change: that day has 23 or 25 hours.
DateTime addCalendarDays(DateTime date, int days) => DateTime(
  date.year,
  date.month,
  date.day + days,
  date.hour,
  date.minute,
  date.second,
);

/// How many days [to] is after [from] on the calendar, whatever the time.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
