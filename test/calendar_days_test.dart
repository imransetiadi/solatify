import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_month.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

/// Every day of a year, so the days on which the clocks change are in it.
/// Those are only there in some timezones: run this with, for example,
/// `TZ=Europe/London`, or `TZ=Africa/Cairo` where they change at midnight.
void main() {
  final year = [
    for (var day = 0; day < 365; day++) DateTime(2027, 1, 1 + day, 0, 20),
  ];

  test('every date comes once, in order', () {
    for (var index = 0; index < year.length; index++) {
      expect(addCalendarDays(year.first, index), year[index]);
      expect(addCalendarDays(year.last, index - 364), year[index]);
      expect(calendarDaysBetween(year.first, year[index]), index);
      expect(calendarDaysBetween(year[index], year.first), -index);
    }
  });

  test('the start of a day leads to the start of the next one', () {
    var day = DateTime(2027);
    for (var index = 0; index < 730; index++) {
      expect(day, DateTime(2027, 1, 1 + index));
      expect(addCalendarDays(day, -index), DateTime(2027));
      day = addCalendarDays(day, 1);
    }
  });

  test('today is one of the days of its Hijri month', () {
    for (var index = 0; index < 365; index++) {
      final today = DateTime(2027, 1, 1 + index);
      final month = ScheduleMonth.of(today, MonthCalendar.hijri);
      expect(month.days, contains(today));
      expect(month.days.length, anyOf(29, 30));
    }
  });

  test('the time of day does not change the number of days', () {
    expect(
      calendarDaysBetween(DateTime(2027, 3, 27, 23, 59), DateTime(2027, 3, 29)),
      2,
    );
  });

  test('yesterday is called yesterday all year', () {
    for (var index = 1; index < year.length; index++) {
      expect(trackerHistoryLabel(year[index - 1], year[index]), 'Kemarin');
    }
  });
}
