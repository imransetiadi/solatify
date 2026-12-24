import 'package:flutter/foundation.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/prayer_schedule/domain/services/night_times.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';

const String _prefix = 'belum_';

/// Stands in for [prayer] in the reminder that its time is about to end.
/// PrayerAlarmScheduler.kt knows it by the same first letters.
String prayerEndsKey(String prayer) => '$_prefix$prayer';

/// What a tap on a reminder hands to the app: its [key] and, for one that asks
/// about a prayer, the day of the tracker. Isha of yesterday can still be
/// asked about after midnight.
String notificationPayload(String key, DateTime? logDate) =>
    logDate == null || !key.startsWith(_prefix)
    ? key
    : '$key$_daySeparator${dayKey(logDate)}';

const String _daySeparator = '/';

/// The prayer that a reminder with [key] asks about, null for any other key.
/// [key] can also be a [notificationPayload].
String? prayerOfEndsKey(String key) => key.startsWith(_prefix)
    ? key.substring(_prefix.length).split(_daySeparator).first
    : null;

/// The day in a [notificationPayload], as dayKey writes it.
String? dayOfPayload(String payload) =>
    payload.startsWith(_prefix) && payload.contains(_daySeparator)
    ? payload.split(_daySeparator).last
    : null;

/// IDs: today is 9001–9005, tomorrow 9011–9015, and so on. The ones for
/// yesterday, whose Isha can still go on after midnight, are 8991–8995.
int prayerEndsNotificationId(int dayIndex, int prayerIndex) =>
    9000 + dayIndex * 10 + prayerIndex + 1;

/// Days (today included) planned ahead. Only the app knows what is ticked: who
/// has not opened it for longer would be asked about every prayer. An iPhone
/// also has little room for notifications.
int get prayerEndsHorizonDays =>
    defaultTargetPlatform == TargetPlatform.android ? 7 : 2;

/// The time of one prayer: from [begins] until [ends]. [day] counts from
/// today, [logDate] is the day of the tracker that it belongs to, and [id] is
/// that of its reminder.
typedef PrayerWindow = ({
  String prayer,
  DateTime begins,
  DateTime ends,
  int day,
  DateTime logDate,
  int id,
});

/// The times of the prayers of [yesterday] and of [days] (today, tomorrow and
/// so on). Fajr ends at sunrise, as [sunriseOf] tells it for the times of a
/// day; Dhuhr, Asr and Maghrib when the next prayer begins. Of Isha only the
/// part before the middle of the night is meant: scholars differ on when its
/// time ends. A prayer whose end is unknown, as near the poles, is left out.
List<PrayerWindow> prayerWindows({
  required Map<String, DateTime?> yesterday,
  required List<Map<String, DateTime?>> days,
  required DateTime? Function(Map<String, DateTime?> times) sunriseOf,
}) {
  final all = [yesterday, ...days];
  final windows = <PrayerWindow>[];
  for (final (index, times) in all.indexed) {
    final logDate = scheduleDate(times);
    if (logDate == null) continue;
    final maghrib = times['magrib'];
    final nextFajr = index + 1 < all.length ? all[index + 1]['subuh'] : null;
    final ends = {
      'subuh': sunriseOf(times),
      'dzuhur': times['ashar'],
      'ashar': maghrib,
      'magrib': times['isya'],
      'isya': maghrib == null || nextFajr == null
          ? null
          : middleOfNight(maghrib: maghrib, nextFajr: nextFajr),
    };
    // In the order of the day, like prayerNotificationKeys.
    for (final (prayerIndex, MapEntry(key: prayer, value: end))
        in ends.entries.indexed) {
      final begins = times[prayer];
      if (begins == null || end == null || !end.isAfter(begins)) continue;
      windows.add((
        prayer: prayer,
        begins: begins,
        ends: end,
        day: index - 1,
        logDate: logDate,
        id: prayerEndsNotificationId(index - 1, prayerIndex),
      ));
    }
  }
  return windows;
}

/// For every one of the [windows] a reminder [minutesBefore] its end. In a time so short that this would be soon after
/// the adhan, such as that of Maghrib, it comes halfway.
List<PrayerNotificationRequest> buildPrayerEndsRequests({
  required List<PrayerWindow> windows,
  required DateTime now,
  required int minutesBefore,
}) => [
  for (final window in windows)
    if (_reminderTime(window, minutesBefore) case final at when at.isAfter(now))
      PrayerNotificationRequest(
        prayerKey: prayerEndsKey(window.prayer),
        prayerTime: window.ends,
        notificationTime: at,
        notificationId: window.id,
        isReminder: true,
        logDate: window.logDate,
      ),
];

DateTime _reminderTime(PrayerWindow window, int minutesBefore) {
  final chosen = window.ends.subtract(Duration(minutes: minutesBefore));
  final halfway = window.begins.add(window.ends.difference(window.begins) ~/ 2);
  return halfway.isAfter(chosen) ? halfway : chosen;
}
