import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';

/// The time in which it is decided whether Ramadan has 29 or 30 days: from
/// Maghrib of its 29th day to the next Maghrib. Countries differ in it, also
/// from the calendar of the app.
class RamadanEnd {
  const RamadanEnd({
    required this.hijriYear,
    required this.isTomorrow,
    this.length,
  });

  final int hijriYear;

  /// The day in question, the 30th or Eid, is tomorrow and not today.
  final bool isTomorrow;

  /// The user's answer, 29 or 30 days. Null until they gave one.
  final int? length;
}

/// The end of Ramadan at [now], or null when it is not the time for it.
RamadanEnd? ramadanEndAt(
  DateTime now, {
  required Map<String, DateTime> today,
  HijriCorrection hijri = const HijriCorrection(),
}) {
  final maghrib = today['magrib'];
  final date = scheduleDate(today);
  if (maghrib == null || date == null) return null;
  final isTomorrow = !now.isBefore(maghrib);
  final lastFast = isTomorrow ? date : addCalendarDays(date, -1);
  if (ramadanDay(lastFast, hijri: hijri) != 29) return null;
  final year = hijri.dateOf(lastFast).hYear;
  return RamadanEnd(
    hijriYear: year,
    isTomorrow: isTomorrow,
    length: hijri.ramadanLengths[year],
  );
}
