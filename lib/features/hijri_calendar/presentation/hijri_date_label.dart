import 'package:hijri/hijri_calendar.dart';

const List<String> _hijriMonthsId = [
  'Muharram',
  'Safar',
  'Rabiul Awal',
  'Rabiul Akhir',
  'Jumadil Awal',
  'Jumadil Akhir',
  'Rajab',
  'Syaban',
  'Ramadan',
  'Syawal',
  'Dzulqaidah',
  'Dzulhijjah',
];

const List<String> _hijriMonthsEn = [
  'Muharram',
  'Safar',
  'Rabi al-Awwal',
  'Rabi al-Thani',
  'Jumada al-Ula',
  'Jumada al-Akhirah',
  'Rajab',
  'Shaban',
  'Ramadan',
  'Shawwal',
  'Dhu al-Qadah',
  'Dhu al-Hijjah',
];

String hijriDateLabel({
  required int day,
  required int month,
  required int year,
  required bool isEnglish,
}) {
  final months = isEnglish ? _hijriMonthsEn : _hijriMonthsId;
  if (month < 1 || month > months.length) return '$day/$month/$year H';
  return '$day ${months[month - 1]} $year H';
}

/// How far away an event is, in days on the calendar.
String hijriCountdownLabel(int days, {required bool isEnglish}) {
  if (days <= 0) return isEnglish ? 'Today' : 'Hari ini';
  if (days == 1) return isEnglish ? 'Tomorrow' : 'Besok';
  return isEnglish ? 'In $days days' : '$days hari lagi';
}

/// The Hijri date of a calendar day, as the Hijri calendar screen counts it:
/// Umm al-Qura, moved by the user's own [dayAdjustment]. Null outside the
/// years the Umm al-Qura table covers.
String? hijriLabelOfDay(
  DateTime day, {
  required int dayAdjustment,
  required bool isEnglish,
}) {
  final shift = dayAdjustment.clamp(-2, 2);
  try {
    final hijri = HijriCalendar.fromDate(
      DateTime(day.year, day.month, day.day - shift),
    );
    return hijriDateLabel(
      day: hijri.hDay,
      month: hijri.hMonth,
      year: hijri.hYear,
      isEnglish: isEnglish,
    );
  } catch (_) {
    return null;
  }
}
