/// [date] moved by [days] on the calendar, at the same time of day.
///
/// Adding `Duration(days: 1)` adds 24 hours, which skips or repeats a date
/// where the clocks change: that day has 23 or 25 hours.
///
/// In Egypt, Lebanon and Chile they go forward at midnight, so one day of the
/// year begins at 1:00. The start of a day always leads to the start of
/// another one, and not to 1:00 on every day after that.
DateTime addCalendarDays(DateTime date, int days) {
  final DateTime(:year, :month, :day) = date;
  if (date == DateTime(year, month, day)) {
    return DateTime(year, month, day + days);
  }
  return DateTime(year, month, day + days, date.hour, date.minute, date.second);
}

/// How many days [to] is after [from] on the calendar, whatever the time.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
