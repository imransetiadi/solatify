import 'package:hijri/hijri_calendar.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';

/// The day of Ramadan (1 to 30) that [civilDate], a date in the city, is on
/// the Umm al-Qura calendar moved by the user's [hijriDayAdjustment]. Null
/// outside Ramadan. As on the Hijri calendar screen, +1 makes the month
/// start one day later.
int? ramadanDay(DateTime civilDate, {int hijriDayAdjustment = 0}) {
  final hijri = hijriDate(civilDate, hijriDayAdjustment: hijriDayAdjustment);
  return hijri.hMonth == 9 ? hijri.hDay : null;
}

/// [civilDate] on the Umm al-Qura calendar, moved by [hijriDayAdjustment].
HijriCalendar hijriDate(DateTime civilDate, {int hijriDayAdjustment = 0}) =>
    HijriCalendar.fromDate(
      DateTime(
        civilDate.year,
        civilDate.month,
        civilDate.day - hijriDayAdjustment,
      ),
    );

/// What someone fasting is waiting for.
enum RamadanGoal { suhoorEnds, iftar }

/// The fasting day under way or, from Maghrib on, the one to come.
class RamadanMoment {
  const RamadanMoment({
    required this.day,
    required this.fajr,
    required this.maghrib,
    required this.goal,
    required this.remaining,
    this.isTomorrow = false,
  });

  final int day;
  final DateTime fajr;
  final DateTime maghrib;
  final RamadanGoal goal;
  final Duration remaining;

  /// True from Maghrib to midnight, when the times are for the next date.
  final bool isTomorrow;
}

/// The moment at [now], or null when no fasting day is under way or next:
/// outside Ramadan, and after Maghrib of its last day. The evening before
/// day 1 already counts, as suhoor is that night.
RamadanMoment? ramadanMomentAt(
  DateTime now, {
  required Map<String, DateTime> today,
  required Map<String, DateTime> tomorrow,
  int hijriDayAdjustment = 0,
}) {
  RamadanMoment? on(Map<String, DateTime> times, {required bool isTomorrow}) {
    final fajr = times['subuh'];
    final maghrib = times['magrib'];
    final date = scheduleDate(times);
    if (fajr == null || maghrib == null || date == null) return null;
    if (!now.isBefore(maghrib)) return null;
    final day = ramadanDay(date, hijriDayAdjustment: hijriDayAdjustment);
    if (day == null) return null;
    final beforeFajr = now.isBefore(fajr);
    return RamadanMoment(
      day: day,
      fajr: fajr,
      maghrib: maghrib,
      goal: beforeFajr ? RamadanGoal.suhoorEnds : RamadanGoal.iftar,
      remaining: (beforeFajr ? fajr : maghrib).difference(now),
      isTomorrow: isTomorrow,
    );
  }

  final maghribToday = today['magrib'];
  if (maghribToday == null) return null;
  return now.isBefore(maghribToday)
      ? on(today, isTomorrow: false)
      : on(tomorrow, isTomorrow: true);
}
