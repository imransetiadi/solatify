import 'package:solatify/features/quran/domain/khatam_plan.dart';

class PrayerNotificationRequest {
  const PrayerNotificationRequest({
    required this.prayerKey,
    required this.prayerTime,
    required this.notificationTime,
    required this.notificationId,
    this.isReminder = false,
    this.rings = false,
    this.logDate,
    this.khatamPart,
    this.hijriDay,
    this.timesAgainOn,
  });

  final String prayerKey;
  final DateTime prayerTime;
  final DateTime notificationTime;
  final int notificationId;
  final bool isReminder;

  /// Whether it rings like an alarm clock, whatever the sound of the others.
  final bool rings;

  /// The day of the tracker that a prayer belongs to, null for reminders except
  /// the one before the time of a prayer ends. An Isha that begins after
  /// midnight belongs to the day before.
  final DateTime? logDate;

  /// What to read that day, for the reminder of the target to finish the
  /// Qur'an.
  final KhatamPart? khatamPart;

  /// The day of the fast in the Hijri calendar of the app, for a fast that
  /// follows it.
  final ({int day, int month})? hijriDay;

  /// The day from which there are prayer times again, for the notification that
  /// the adhan pauses because the sun does not rise or not set.
  final DateTime? timesAgainOn;
}
