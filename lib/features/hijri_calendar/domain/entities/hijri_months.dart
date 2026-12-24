import 'package:hijri/hijri_calendar.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/official_hijri_months.dart';

/// Whose calendar says when a Hijri month begins.
enum HijriMonths {
  /// Saudi Arabia's calendar, for the years 1356 to 1500.
  ummAlQura('umm_al_qura'),

  /// The calendar of Indonesia's Ministry of Religious Affairs.
  indonesia('indonesia'),

  /// The calendar that Malaysia (JAKIM) and Singapore (MUIS) publish.
  malaysiaSingapore('malaysia_singapore');

  const HijriMonths(this.key);

  /// The value in the stored settings.
  final String key;

  static HijriMonths fromKey(Object? key) =>
      values.firstWhere((months) => months.key == key, orElse: () => ummAlQura);

  static final _OfficialMonths _indonesian = _OfficialMonths(
    indonesianHijriMonths,
  );
  static final _OfficialMonths _malaysian = _OfficialMonths(
    malaysianHijriMonths,
  );

  /// Null where Umm al-Qura is used from the first year to the last.
  _OfficialMonths? get _table => switch (this) {
    ummAlQura => null,
    indonesia => _indonesian,
    malaysiaSingapore => _malaysian,
  };

  /// The Hijri date of [civilDate]. Throws an [ArgumentError] outside the
  /// years of Umm al-Qura.
  HijriCalendar dateOf(DateTime civilDate) =>
      _table?.dateOf(civilDate) ?? HijriCalendar.fromDate(civilDate);

  /// The calendar day on which a Hijri month begins.
  DateTime firstDayOf(int year, int month) =>
      _table?.firstDayOf(year, month) ??
      HijriCalendar().hijriToGregorian(year, month, 1);

  /// How many days a Hijri month has, 29 or 30.
  int lengthOf(int year, int month) =>
      _table?.lengthOf(year, month) ??
      HijriCalendar().getDaysInMonth(year, month);
}

/// The months of a table in official_hijri_months.dart. Null for whatever
/// lies outside of it.
class _OfficialMonths {
  _OfficialMonths(List<String> years)
    : _lengths = [
        for (final digit in years.join().split('')) digit == '9' ? 29 : 30,
      ] {
    var day = 0;
    for (final length in _lengths) {
      _starts.add(day);
      day += length;
    }
    _days = day;
  }

  /// Days in each month, from the first month of the table on.
  final List<int> _lengths;

  /// How many days after the first day of the table each month begins.
  final List<int> _starts = [];
  late final int _days;

  HijriCalendar? dateOf(DateTime civilDate) {
    final day = DateTime.utc(
      civilDate.year,
      civilDate.month,
      civilDate.day,
    ).difference(officialHijriFirstDay).inDays;
    if (day < 0 || day >= _days) return null;
    // No month is longer than 30 days, so this one is never too late.
    var i = day ~/ 30;
    while (day >= _starts[i] + _lengths[i]) {
      i++;
    }
    final month = officialHijriFirstMonth - 1 + i;
    return HijriCalendar()
      ..hYear = officialHijriFirstYear + month ~/ 12
      ..hMonth = month % 12 + 1
      ..hDay = day - _starts[i] + 1;
  }

  DateTime? firstDayOf(int year, int month) {
    final i = _indexOf(year, month);
    if (i == null) return null;
    final first = officialHijriFirstDay;
    return DateTime(first.year, first.month, first.day + _starts[i]);
  }

  int? lengthOf(int year, int month) {
    final i = _indexOf(year, month);
    return i == null ? null : _lengths[i];
  }

  int? _indexOf(int year, int month) {
    final i =
        (year - officialHijriFirstYear) * 12 + month - officialHijriFirstMonth;
    return i < 0 || i >= _lengths.length ? null : i;
  }
}
