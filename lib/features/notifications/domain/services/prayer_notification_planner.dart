import 'package:flutter/foundation.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_sync_plan.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_ends_planner.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

const int _androidHorizonDays = 30;

/// Number of days (today included) scheduled ahead, so prayers keep firing
/// even if the app is not opened for a while. 5 prayers with an adhan and a
/// reminder are 10 a day, within [maxPendingNotifications].
int get prayerNotificationHorizonDays => _isAndroid ? _androidHorizonDays : 6;

/// iOS keeps at most 64 pending notifications and silently drops the rest;
/// Android refuses more than 500 alarms. Reached with the suhoor or other
/// reminders on top of everything else; the ones furthest ahead are then left
/// out.
int get maxPendingNotifications => _isAndroid ? 450 : 64;

/// Stands in for a prayer key in suhoor reminders.
const String suhoorNotificationKey = 'sahur';

/// Stands in for a prayer key in the notification that the adhan is about to
/// stop because nobody opened the app for so long.
const String adhanEndsNotificationKey = 'adzan_berhenti';
const int adhanEndsNotificationId = 8001;

/// Stands in for a prayer key in the notification that the adhan pauses
/// because the sun stops rising or setting, as near the poles.
const String adhanPausesNotificationKey = 'adzan_jeda';
const int adhanPausesNotificationId = 8002;

/// Stands in for a prayer key in the notification on the day before the times
/// come back.
const String adhanReturnsNotificationKey = 'adzan_kembali';
const int adhanReturnsNotificationId = 8003;

/// For [ramadanEndKey].
const int ramadanEndNotificationId = 8004;

/// Countries say it between Maghrib and about Isha.
const Duration _ramadanEndAfterIsha = Duration(minutes: 30);
const Duration _ramadanEndAfterMaghrib = Duration(hours: 2);

/// The first [day] with prayer times after a plan that ends in days without,
/// and when to ask to open the app for it: the day before.
typedef TimesAgain = ({DateTime day, DateTime noticeAt});

const Duration _noticeAfterDhuhr = Duration(minutes: 30);

const List<String> prayerNotificationKeys = [
  'subuh',
  'dzuhur',
  'ashar',
  'magrib',
  'isya',
];

const int _yesterday = -1;

/// Adhan IDs: today is 1001–1005, tomorrow 1011–1015, and so on. The prayers
/// of yesterday that begin after midnight are 991–995.
int adhanNotificationId(int dayIndex, int prayerIndex) =>
    1000 + dayIndex * 10 + prayerIndex + 1;

/// Reminder IDs: today is 5001–5005, tomorrow 5011–5015, and so on. The one
/// for the Isha of yesterday is 4995.
int reminderNotificationId(int dayIndex, int prayerIndex) =>
    5000 + dayIndex * 10 + prayerIndex + 1;

/// Suhoor reminder IDs: today is 6001, tomorrow 6011, and so on.
int suhoorNotificationId(int dayIndex) => 6000 + dayIndex * 10 + 1;

/// IDs used by earlier versions (tomorrow's Subuh and the reminders). They
/// must still be cancelled so alarms scheduled by an old build stop firing.
const Set<int> _legacyPrayerNotificationIds = {
  2001,
  3001,
  3002,
  3003,
  3004,
  3005,
  4001,
};

/// Every notification ID this app may have scheduled for prayers.
final Set<int> managedPrayerNotificationIds = {
  for (var day = 0; day < _androidHorizonDays; day++) ...[
    suhoorNotificationId(day),
    for (final reminder in ExtraReminder.values)
      extraReminderNotificationId(day, reminder),
    for (var prayer = 0; prayer < prayerNotificationKeys.length; prayer++) ...[
      adhanNotificationId(day, prayer),
      reminderNotificationId(day, prayer),
      prayerEndsNotificationId(day, prayer),
    ],
  ],
  adhanEndsNotificationId,
  adhanPausesNotificationId,
  adhanReturnsNotificationId,
  ramadanEndNotificationId,
  for (var prayer = 0; prayer < prayerNotificationKeys.length; prayer++) ...[
    adhanNotificationId(_yesterday, prayer),
    reminderNotificationId(_yesterday, prayer),
    prayerEndsNotificationId(_yesterday, prayer),
  ],
  ..._legacyPrayerNotificationIds,
};

/// Marks the managed IDs that are still pending on the platform as
/// "scheduled, contents unknown", so the next sync plan cancels whatever is
/// not wanted any more and reschedules the rest. Used for a full sync (app
/// start, resume, settings change) because the platform may hold alarms the
/// in-memory state does not know about. Only pending IDs are included, so
/// notifications already shown in the tray are not dismissed.
Map<int, String> unknownActivePrayerNotifications(Iterable<int> pendingIds) => {
  for (final id in pendingIds)
    if (managedPrayerNotificationIds.contains(id)) id: '',
};

String buildPrayerNotificationKey({
  required String prayerKey,
  required DateTime prayerTime,
  DateTime? notificationTime,
  bool isReminder = false,
  bool rings = false,
  KhatamPart? khatamPart,
  ({int day, int month})? hijriDay,
}) {
  final targetTime = notificationTime ?? prayerTime;
  final kind = switch (isReminder) {
    true when rings => 'ring',
    true => 'reminder',
    false => 'adhan',
  };
  // The text of the notification names the part or the date, so a new one is a
  // new notification.
  final part = khatamPart == null
      ? ''
      : ':${khatamPart.juz.join(',')}:${khatamPart.dueBy.toIso8601String()}';
  final date = hijriDay == null ? '' : ':${hijriDay.month}-${hijriDay.day}';
  return '${kind}_$prayerKey$part${date}_${prayerTime.toIso8601String()}_${targetTime.toIso8601String()}';
}

/// Requests for every enabled prayer still ahead of [now], for [today],
/// [tomorrow] and any [laterDays], capped at [prayerNotificationHorizonDays].
/// With [suhoorReminderMinutes], Ramadan days also get a reminder that long
/// before Fajr, whether or not Fajr itself has a notification, and the evening
/// of the 29th day one that asks if there is a 30th; with [suhoorRings] the
/// one before Fajr rings like an alarm clock. [lateTimes] are
/// the prayers of yesterday that begin after midnight. For
/// [extraReminders] see [buildExtraReminderRequests]; for the [unprayed] times
/// see [buildPrayerEndsRequests]. The day before the last
/// adhan comes a notification to open the app, which plans the next ones.
/// Where the sun stops rising or setting, one says so on the last day with
/// times, and with [timesAgain] another one comes the day before they return.
List<PrayerNotificationRequest> buildPrayerNotificationRequests({
  required Map<String, DateTime?> today,
  required Map<String, DateTime?> tomorrow,
  required DateTime now,
  List<Map<String, DateTime?>> laterDays = const [],
  Map<String, DateTime> lateTimes = const {},
  Map<String, bool> enabledPrayerNotifications =
      SettingsState.defaultEnabledPrayerNotifications,
  int preNotificationMinutes = SettingsState.defaultPreNotificationMinutes,
  int suhoorReminderMinutes = 0,
  bool suhoorRings = false,
  Set<ExtraReminder> extraReminders = const {},
  HijriCorrection hijri = const HijriCorrection(),
  HijriCorrection? undecidedHijri,
  KhatamPlan? khatamPlan,
  int khatamReminderMinutes = SettingsState.defaultKhatamReminderMinutes,
  DateTime? maghribYesterday,
  int lastThirdReminderMinutes = 0,
  List<PrayerWindow> unprayed = const [],
  int prayerEndsReminderMinutes =
      SettingsState.defaultPrayerEndsReminderMinutes,
  TimesAgain? timesAgain,
}) {
  final days = [
    today,
    tomorrow,
    ...laterDays,
  ].take(prayerNotificationHorizonDays).toList(growable: false);
  final requests = [
    ...buildExtraReminderRequests(
      days: days,
      now: now,
      reminders: extraReminders,
      hijri: hijri,
      undecidedHijri: undecidedHijri,
      khatamPlan: khatamPlan,
      khatamReminderMinutes: khatamReminderMinutes,
      maghribYesterday: maghribYesterday,
      lastThirdReminderMinutes: lastThirdReminderMinutes,
    ),
    ...buildPrayerEndsRequests(
      windows: unprayed,
      now: now,
      minutesBefore: prayerEndsReminderMinutes,
    ),
  ];

  void addPrayers(int day, Map<String, DateTime?> times, DateTime? logDate) {
    for (var prayer = 0; prayer < prayerNotificationKeys.length; prayer++) {
      final key = prayerNotificationKeys[prayer];
      if (enabledPrayerNotifications[key] == false) continue;
      final prayerTime = times[key];
      if (prayerTime == null || !prayerTime.isAfter(now)) continue;

      _addPrayerNotificationRequests(
        requests: requests,
        prayerKey: key,
        prayerTime: prayerTime,
        logDate: logDate,
        now: now,
        notificationId: adhanNotificationId(day, prayer),
        reminderNotificationId: reminderNotificationId(day, prayer),
        preNotificationMinutes: preNotificationMinutes,
      );
    }
  }

  final dhuhrToday = scheduleDate(today);
  addPrayers(
    _yesterday,
    lateTimes,
    dhuhrToday == null
        ? null
        : DateTime(dhuhrToday.year, dhuhrToday.month, dhuhrToday.day - 1),
  );
  for (var day = 0; day < days.length; day++) {
    final fajr = days[day]['subuh'];
    final date = scheduleDate(days[day]);
    if (suhoorReminderMinutes > 0 && fajr != null && date != null) {
      final reminderTime = fajr.subtract(
        Duration(minutes: suhoorReminderMinutes),
      );
      if (reminderTime.isAfter(now) && ramadanDay(date, hijri: hijri) != null) {
        requests.add(
          PrayerNotificationRequest(
            prayerKey: suhoorNotificationKey,
            prayerTime: fajr,
            notificationTime: reminderTime,
            notificationId: suhoorNotificationId(day),
            isReminder: true,
            rings: suhoorRings,
          ),
        );
      }
    }
    addPrayers(day, days[day], date);
  }
  if (suhoorReminderMinutes > 0) {
    if (_ramadanEndRequest(days: days, now: now, hijri: hijri)
        case final request?) {
      requests.add(request);
    }
  }

  int byTime(PrayerNotificationRequest a, PrayerNotificationRequest b) =>
      a.notificationTime.compareTo(b.notificationTime);
  requests.sort(byTime);
  final hasNotification = prayerNotificationKeys.any(
    (key) => enabledPrayerNotifications[key] != false,
  );
  final pause = [
    if (hasNotification) ...[
      ?_adhanPausesRequest(days: days, now: now, timesAgain: timesAgain),
      ?_adhanReturnsRequest(days: days, now: now, timesAgain: timesAgain),
    ],
  ];
  const adhanEnds = 1;
  final most = maxPendingNotifications - adhanEnds - pause.length;
  if (requests.length > most) requests.removeRange(most, requests.length);
  return [
    ...requests,
    ...pause,
    ?_adhanEndsRequest(requests, days: days, now: now),
  ]..sort(byTime);
}

/// Not once the user has answered. The suhoor reminder of that night depends
/// on it, and who does not open the app in the evening would miss it.
PrayerNotificationRequest? _ramadanEndRequest({
  required List<Map<String, DateTime?>> days,
  required DateTime now,
  required HijriCorrection hijri,
}) {
  for (final times in days) {
    final date = scheduleDate(times);
    if (date == null || ramadanDay(date, hijri: hijri) != 29) continue;
    if (hijri.ramadanLengths.containsKey(hijri.dateOf(date).hYear)) continue;
    final isha = times['isya'];
    final time =
        isha?.add(_ramadanEndAfterIsha) ??
        times['magrib']?.add(_ramadanEndAfterMaghrib);
    if (time == null || !time.isAfter(now)) continue;
    return PrayerNotificationRequest(
      prayerKey: ramadanEndKey,
      prayerTime: isha ?? time,
      notificationTime: time,
      notificationId: ramadanEndNotificationId,
      isReminder: true,
    );
  }
  return null;
}

PrayerNotificationRequest? _adhanPausesRequest({
  required List<Map<String, DateTime?>> days,
  required DateTime now,
  required TimesAgain? timesAgain,
}) {
  for (var day = 1; day < days.length; day++) {
    if (days[day].isNotEmpty) continue;
    final lastDhuhr = scheduleDate(days[day - 1]);
    if (lastDhuhr == null) continue;
    final time = lastDhuhr.add(_noticeAfterDhuhr);
    if (!time.isAfter(now)) continue;
    final timesAgainOn =
        days.skip(day).map(scheduleDate).nonNulls.firstOrNull ??
        timesAgain?.day;
    return PrayerNotificationRequest(
      prayerKey: adhanPausesNotificationKey,
      // Part of what tells two plans apart, like the day named in the text.
      prayerTime: timesAgainOn ?? lastDhuhr,
      notificationTime: time,
      notificationId: adhanPausesNotificationId,
      isReminder: true,
      timesAgainOn: timesAgainOn,
    );
  }
  return null;
}

PrayerNotificationRequest? _adhanReturnsRequest({
  required List<Map<String, DateTime?>> days,
  required DateTime now,
  required TimesAgain? timesAgain,
}) {
  // A plan that reaches the first day with times has its adhans already.
  if (timesAgain == null || days.last.isNotEmpty) return null;
  if (!timesAgain.noticeAt.isAfter(now)) return null;
  return PrayerNotificationRequest(
    prayerKey: adhanReturnsNotificationKey,
    prayerTime: timesAgain.day,
    notificationTime: timesAgain.noticeAt,
    notificationId: adhanReturnsNotificationId,
    isReminder: true,
  );
}

PrayerNotificationRequest? _adhanEndsRequest(
  List<PrayerNotificationRequest> requests, {
  required List<Map<String, DateTime?>> days,
  required DateTime now,
}) {
  // Today and tomorrow alone are not a whole plan.
  if (days.length <= 2) return null;
  final last = requests.where((request) => !request.isReminder).lastOrNull;
  if (last == null) return null;
  final lastDay = days.indexWhere(
    (day) => day[last.prayerKey] == last.prayerTime,
  );
  if (lastDay < 1) return null;
  // The sun does not rise or not set after it: opening the app changes
  // nothing.
  if (days.skip(lastDay + 1).any((day) => day.isEmpty)) return null;
  final time = days[lastDay - 1]['dzuhur']?.add(_noticeAfterDhuhr);
  if (time == null || !time.isAfter(now)) return null;
  return PrayerNotificationRequest(
    prayerKey: adhanEndsNotificationKey,
    prayerTime: last.prayerTime,
    notificationTime: time,
    notificationId: adhanEndsNotificationId,
    isReminder: true,
  );
}

void _addPrayerNotificationRequests({
  required List<PrayerNotificationRequest> requests,
  required String prayerKey,
  required DateTime prayerTime,
  required DateTime? logDate,
  required DateTime now,
  required int notificationId,
  required int reminderNotificationId,
  required int preNotificationMinutes,
}) {
  if (preNotificationMinutes > 0) {
    final reminderTime = prayerTime.subtract(
      Duration(minutes: preNotificationMinutes),
    );
    if (reminderTime.isAfter(now)) {
      requests.add(
        PrayerNotificationRequest(
          prayerKey: prayerKey,
          prayerTime: prayerTime,
          notificationTime: reminderTime,
          notificationId: reminderNotificationId,
          isReminder: true,
        ),
      );
    }
  }

  requests.add(
    PrayerNotificationRequest(
      prayerKey: prayerKey,
      prayerTime: prayerTime,
      notificationTime: prayerTime,
      notificationId: notificationId,
      logDate: logDate,
    ),
  );
}

/// When the notification for [key] (from [buildPrayerNotificationKey]) is
/// shown, or null if the key cannot be parsed.
DateTime? prayerNotificationTargetTime(String key) {
  final separator = key.lastIndexOf('_');
  if (separator < 0) return null;
  return DateTime.tryParse(key.substring(separator + 1));
}

/// [now], when given, keeps notifications that have already fired out of
/// [PrayerNotificationSyncPlan.notificationIdsToCancel]: cancelling them
/// would also remove them from the notification tray (on Android taking the
/// "stop adhan" action with it while the adhan is still playing).
///
/// [contents] is what all of them carry besides their time (sound, language,
/// place): when it changes, all are scheduled again.
PrayerNotificationSyncPlan buildPrayerNotificationSyncPlan({
  required Map<int, String> activeKeysById,
  required List<PrayerNotificationRequest> requests,
  DateTime? now,
  String contents = '',
}) {
  final desiredKeysById = <int, String>{
    for (final request in requests)
      request.notificationId:
          contents +
          buildPrayerNotificationKey(
            prayerKey: request.prayerKey,
            prayerTime: request.prayerTime,
            notificationTime: request.notificationTime,
            isReminder: request.isReminder,
            rings: request.rings,
            khatamPart: request.khatamPart,
            hijriDay: request.hijriDay,
          ),
  };

  bool alreadyFired(String key) {
    if (now == null) return false;
    final target = prayerNotificationTargetTime(key);
    return target != null && !target.isAfter(now);
  }

  final notificationIdsToCancel =
      activeKeysById.entries
          .where(
            (entry) =>
                desiredKeysById[entry.key] != entry.value &&
                !(desiredKeysById[entry.key] == null &&
                    alreadyFired(entry.value)),
          )
          .map((entry) => entry.key)
          .toList(growable: false)
        ..sort();

  final requestsToSchedule = requests
      .where((request) {
        final key = desiredKeysById[request.notificationId];
        return activeKeysById[request.notificationId] != key;
      })
      .toList(growable: false);

  return PrayerNotificationSyncPlan(
    requestsToSchedule: requestsToSchedule,
    notificationIdsToCancel: notificationIdsToCancel,
    desiredKeysById: desiredKeysById,
  );
}
