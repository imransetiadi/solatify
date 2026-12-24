import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';

/// Whether [date] is a day for a voluntary fast: not in Ramadan, on the two
/// Eids or on the three days of Tashriq.
bool isForVoluntaryFast(
  DateTime date, {
  HijriCorrection hijri = const HijriCorrection(),
}) {
  final day = hijri.dateOf(date);
  return switch (day.hMonth) {
    9 => false,
    10 => day.hDay != 1,
    12 => day.hDay < 10 || day.hDay > 13,
    _ => true,
  };
}
