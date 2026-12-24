import 'package:flutter/foundation.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';

const int _ramadan = 9;
const int _monthsFromRamadan = 4;

/// The Hijri calendar that the user follows: whose months it has and how the
/// months where they live differ from it.
@immutable
class HijriCorrection {
  const HijriCorrection({
    int days = 0,
    this.ramadanLengths = const {},
    this.months = HijriMonths.ummAlQura,
  }) : days = days < -2 ? -2 : (days > 2 ? 2 : days);

  /// The calendar that [days] and [ramadanLengths] correct.
  final HijriMonths months;

  /// Moves every date, by two days at most: +1 makes each month begin a day
  /// later.
  final int days;

  /// How many days Ramadan had, 29 or 30, by Hijri year, as the user said.
  /// The months after it move along until one of them can take up the
  /// difference, so the end of the year is as in the calendar again.
  final Map<int, int> ramadanLengths;

  /// The Hijri date of [civilDate].
  HijriCalendar dateOf(DateTime civilDate) {
    final hijri = months.dateOf(
      DateTime(civilDate.year, civilDate.month, civilDate.day - days),
    );
    if (hijri.hMonth < _ramadan || !ramadanLengths.containsKey(hijri.hYear)) {
      return hijri;
    }
    var day = hijri.hDay;
    for (var month = _ramadan; month < hijri.hMonth; month++) {
      day += months.lengthOf(hijri.hYear, month);
    }
    var month = _ramadan;
    for (final length in _lengthsFromRamadan(hijri.hYear)) {
      if (day <= length) break;
      day -= length;
      month++;
    }
    return hijri
      ..hMonth = month
      ..hDay = day;
  }

  /// The calendar day on which a Hijri date falls.
  DateTime civilDateOf(int year, int month, int day) {
    if (month <= _ramadan || !ramadanLengths.containsKey(year)) {
      final first = months.firstDayOf(year, month);
      return DateTime(first.year, first.month, first.day + day - 1 + days);
    }
    final start = months.firstDayOf(year, _ramadan);
    final before = _lengthsFromRamadan(
      year,
    ).take(month - _ramadan).fold(0, (sum, length) => sum + length);
    return DateTime(
      start.year,
      start.month,
      start.day + before + day - 1 + days,
    );
  }

  /// Days in Ramadan and the months after it.
  List<int> _lengthsFromRamadan(int year) {
    final lengths = [
      for (var i = 0; i < _monthsFromRamadan; i++)
        months.lengthOf(year, _ramadan + i),
    ];
    var late = ramadanLengths[year]! - lengths.first;
    lengths.first += late;
    for (var i = 1; i < lengths.length && late != 0; i++) {
      final length = lengths[i] - late;
      // A month has 29 or 30 days.
      if (length < 29 || length > 30) continue;
      lengths[i] = length;
      late = 0;
    }
    return lengths;
  }

  @override
  bool operator ==(Object other) =>
      other is HijriCorrection &&
      other.months == months &&
      other.days == days &&
      mapEquals(other.ramadanLengths, ramadanLengths);

  @override
  int get hashCode => Object.hash(
    months,
    days,
    Object.hashAllUnordered(
      ramadanLengths.entries.map(
        (entry) => Object.hash(entry.key, entry.value),
      ),
    ),
  );
}
