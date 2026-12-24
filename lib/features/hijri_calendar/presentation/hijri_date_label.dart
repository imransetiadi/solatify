import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';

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
  final yearLabel = hijriYearLabel(year, isEnglish: isEnglish);
  if (month < 1 || month > 12) return '$day/$month/$yearLabel';
  return '$day ${hijriMonthName(month, isEnglish: isEnglish)} $yearLabel';
}

/// "1448 H" in Indonesian, "1448 AH" in English.
String hijriYearLabel(int year, {required bool isEnglish}) =>
    '$year ${isEnglish ? 'AH' : 'H'}';

/// [month] from 1 (Muharram) to 12.
String hijriMonthName(int month, {required bool isEnglish}) =>
    (isEnglish ? _hijriMonthsEn : _hijriMonthsId)[month - 1];

/// How far away an event is, in days on the calendar.
String hijriCountdownLabel(int days, {required bool isEnglish}) {
  if (days <= 0) return isEnglish ? 'Today' : 'Hari ini';
  if (days == 1) return isEnglish ? 'Tomorrow' : 'Besok';
  return isEnglish ? 'In $days days' : '$days hari lagi';
}

/// The Hijri date of a calendar day, as the Hijri calendar screen counts it:
/// Umm al-Qura with the user's own correction. Null outside the years the
/// Umm al-Qura table covers.
String? hijriLabelOfDay(
  DateTime day, {
  required HijriCorrection hijri,
  required bool isEnglish,
}) {
  try {
    final date = hijri.dateOf(day);
    return hijriDateLabel(
      day: date.hDay,
      month: date.hMonth,
      year: date.hYear,
      isEnglish: isEnglish,
    );
  } catch (_) {
    return null;
  }
}
