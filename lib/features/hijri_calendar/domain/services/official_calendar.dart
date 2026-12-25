import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_event.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';

/// The calendar that the government of [country] publishes, where the app has
/// one besides Umm al-Qura. Null elsewhere.
HijriMonths? officialHijriMonths(String country) =>
    switch (suggestCalculationMethod(country)) {
      'Kemenag' => HijriMonths.indonesia,
      'JAKIM' || 'Singapore' => HijriMonths.malaysiaSingapore,
      _ => null,
    };

/// Whether [country] keeps the days of worship by Umm al-Qura, the calendar the
/// app starts with. Pilgrims are there on those days, and their app may follow
/// the calendar of their own country.
bool isInSaudiArabia(String country) =>
    suggestCalculationMethod(country) == 'Makkah';

/// The date in [other] of every day of worship that [own], the same years in
/// another calendar, puts on a different one, by the id of the event.
Map<int, DateTime> otherWorshipDates({
  required List<HijriEvent> own,
  required List<HijriEvent> other,
}) {
  final otherById = {for (final event in other) event.id: event.gregorianDate};
  return {
    for (final event in own)
      if (event.hasWorship)
        if (otherById[event.id] case final date?
            when calendarDaysBetween(event.gregorianDate, date) != 0)
          event.id: date,
  };
}

/// A day of worship on its date in one calendar and in another.
typedef DayOnTwoDates = ({HijriEvent own, HijriEvent official});

/// How long before a day of worship the app asks which calendar counts: with
/// time to answer before the first reminder of a fast.
const int hijriQuestionDaysAhead = 10;

/// The next day of worship that [own] and [official], the same years in two
/// calendars, put on different dates: from [hijriQuestionDaysAhead] days before
/// the earlier date until the later one is over. The day after it comes along,
/// as Eid al-Adha does with Arafah. Empty most of the year.
List<DayOnTwoDates> worshipOnTwoDates({
  required List<HijriEvent> own,
  required List<HijriEvent> official,
  required DateTime today,
}) {
  final officialById = {for (final event in official) event.id: event};
  final days = <DayOnTwoDates>[
    for (final event in own)
      if (event.hasWorship)
        if (officialById[event.id] case final other?
            when calendarDaysBetween(
                  event.gregorianDate,
                  other.gregorianDate,
                ) !=
                0)
          (own: event, official: other),
  ];
  int daysTo(HijriEvent event) =>
      calendarDaysBetween(today, event.gregorianDate);
  days
    ..removeWhere((day) => daysTo(day.own) < 0 && daysTo(day.official) < 0)
    ..sort((a, b) => a.own.gregorianDate.compareTo(b.own.gregorianDate));
  if (days.isEmpty) return const [];
  final next = days.first;
  if (daysTo(next.own) > hijriQuestionDaysAhead &&
      daysTo(next.official) > hijriQuestionDaysAhead) {
    return const [];
  }
  return [
    for (final day in days)
      if (daysTo(day.own) - daysTo(next.own) <= 1) day,
  ];
}
