import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/domain/services/voluntary_fast.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/prayer_ends_planner.dart';
import 'package:solatify/features/prayer_schedule/domain/services/night_times.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_date.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

/// Stand in for a prayer key, like the suhoor reminder.
const String morningDhikrKey = 'zikir_pagi';
const String eveningDhikrKey = 'zikir_petang';
const String kahfKey = 'al_kahf';
const String mondayFastKey = 'puasa_senin';
const String thursdayFastKey = 'puasa_kamis';
const String arafahFastKey = 'puasa_arafah';
const String tasuaFastKey = 'puasa_tasua';
const String ashuraFastKey = 'puasa_asyura';
const String whiteDaysFastKey = 'puasa_ayyamul_bidh';
const String khatamKey = 'khatam';
const String lastThirdKey = 'sepertiga_malam';

/// Asks on the evening of the 29th day of Ramadan whether there is a 30th.
const String ramadanEndKey = 'akhir_ramadan';

/// Leaves time for the prayer itself.
const Duration _afterPrayer = Duration(minutes: 30);
const Duration _kahfBeforeDhuhr = Duration(hours: 3);

/// IDs: today is 7001–7006, tomorrow 7011–7016, and so on.
int extraReminderNotificationId(int dayIndex, ExtraReminder reminder) =>
    7000 + dayIndex * 10 + reminder.index + 1;

/// The page that a tap on a notification opens; [key] can also be a
/// [notificationPayload]. PrayerAlarmScheduler.kt holds the same list for
/// Android.
String notificationRoute(String key) => switch (key) {
  morningDhikrKey || eveningDhikrKey => AppRoutes.dhikr,
  kahfKey => AppRoutes.quranSurah(18),
  khatamKey => AppRoutes.quran,
  ramadanEndKey => AppRoutes.home,
  arafahFastKey ||
  tasuaFastKey ||
  ashuraFastKey ||
  whiteDaysFastKey => AppRoutes.hijriCalendar,
  _ when prayerOfEndsKey(key) != null => switch (dayOfPayload(key)) {
    final day? => AppRoutes.trackerOn(day),
    null => AppRoutes.tracker,
  },
  _ => AppRoutes.schedule,
};

/// The chosen [reminders] still ahead of [now]. [days] are the prayer times
/// of today, tomorrow and so on.
///
/// - Dhikr: 30 minutes after Fajr and after Asr.
/// - Al-Kahf: on Friday, three hours before Dhuhr.
/// - Voluntary fasts (Monday and Thursday; Arafah, Tasua and Ashura; the
///   white days): 30 minutes after Maghrib the evening before, or halfway
///   to Fajr in a night shorter than that, except when
///   that day is in Ramadan or a day on which one does not fast, also by
///   [otherHijri]: the calendar of the country they are in, where it counts
///   beside their own.
/// - Target to finish the Qur'an: at [khatamReminderMinutes] after midnight
///   on the clock of the phone, on days when [khatamPlan] has something left
///   to read. Later days are worked out as if nothing is ticked until then;
///   a tick plans them again.
/// - Last third of the night: when it begins, or [lastThirdReminderMinutes]
///   before Fajr. The night before today needs [maghribYesterday].
List<PrayerNotificationRequest> buildExtraReminderRequests({
  required List<Map<String, DateTime?>> days,
  required DateTime now,
  required Set<ExtraReminder> reminders,
  HijriCorrection hijri = const HijriCorrection(),
  HijriCorrection? otherHijri,
  KhatamPlan? khatamPlan,
  int khatamReminderMinutes = SettingsState.defaultKhatamReminderMinutes,
  DateTime? maghribYesterday,
  int lastThirdReminderMinutes = 0,
}) {
  final requests = <PrayerNotificationRequest>[];

  for (var day = 0; day < days.length; day++) {
    void add(
      ExtraReminder reminder,
      String key, {
      required DateTime prayerTime,
      required DateTime at,
      KhatamPart? khatamPart,
      ({int day, int month})? hijriDay,
    }) {
      if (!at.isAfter(now)) return;
      requests.add(
        PrayerNotificationRequest(
          prayerKey: key,
          prayerTime: prayerTime,
          notificationTime: at,
          notificationId: extraReminderNotificationId(day, reminder),
          isReminder: true,
          khatamPart: khatamPart,
          hijriDay: hijriDay,
        ),
      );
    }

    final times = days[day];
    for (final reminder in reminders) {
      switch (reminder) {
        case ExtraReminder.morningDhikr:
          final fajr = times['subuh'];
          if (fajr == null) continue;
          add(
            reminder,
            morningDhikrKey,
            prayerTime: fajr,
            at: fajr.add(_afterPrayer),
          );
        case ExtraReminder.eveningDhikr:
          final asr = times['ashar'];
          if (asr == null) continue;
          add(
            reminder,
            eveningDhikrKey,
            prayerTime: asr,
            at: asr.add(_afterPrayer),
          );
        case ExtraReminder.kahf:
          final dhuhr = times['dzuhur'];
          if (dhuhr == null || dhuhr.weekday != DateTime.friday) continue;
          add(
            reminder,
            kahfKey,
            prayerTime: dhuhr,
            at: dhuhr.subtract(_kahfBeforeDhuhr),
          );
        case ExtraReminder.voluntaryFast ||
            ExtraReminder.yearlyFasts ||
            ExtraReminder.whiteDaysFast:
          // The text names the Fajr of the fasting day, so the last day
          // that is planned gets no reminder yet.
          if (day + 1 >= days.length) continue;
          final maghrib = times['magrib'];
          final fajr = days[day + 1]['subuh'];
          final fastDay = scheduleDate(days[day + 1]);
          if (maghrib == null || fajr == null || fastDay == null) continue;
          if (!isForVoluntaryFast(fastDay, hijri: hijri)) continue;
          if (otherHijri != null &&
              !isForVoluntaryFast(fastDay, hijri: otherHijri)) {
            continue;
          }
          final date = hijri.dateOf(fastDay);
          final hijriDay = (day: date.hDay, month: date.hMonth);
          final isWeekly = reminder == ExtraReminder.voluntaryFast;
          final key = switch (reminder) {
            ExtraReminder.yearlyFasts => _yearlyFastKey(hijriDay),
            ExtraReminder.whiteDaysFast =>
              hijriDay.day >= 13 && hijriDay.day <= 15
                  ? whiteDaysFastKey
                  : null,
            _ => _weeklyFastKey(fastDay),
          };
          if (key == null) continue;
          final at = maghrib.add(_afterPrayer);
          add(
            reminder,
            key,
            prayerTime: fajr,
            at: at.isBefore(fajr)
                ? at
                : maghrib.add(fajr.difference(maghrib) ~/ 2),
            hijriDay: isWeekly ? null : hijriDay,
          );
        case ExtraReminder.khatam:
          final at = DateTime(
            now.year,
            now.month,
            now.day + day,
            0,
            khatamReminderMinutes,
          );
          final part = khatamPlan?.partOn(at);
          if (part == null || part.juz.isEmpty) continue;
          add(reminder, khatamKey, prayerTime: at, at: at, khatamPart: part);
        case ExtraReminder.lastThird:
          final maghrib = day == 0 ? maghribYesterday : days[day - 1]['magrib'];
          final fajr = times['subuh'];
          if (maghrib == null || fajr == null) continue;
          final start = lastThirdOfNight(maghrib: maghrib, nextFajr: fajr);
          if (start == null) continue;
          final beforeFajr = fajr.subtract(
            Duration(minutes: lastThirdReminderMinutes),
          );
          add(
            reminder,
            lastThirdKey,
            prayerTime: fajr,
            // In a very short night the last third begins after that.
            at: lastThirdReminderMinutes == 0 || beforeFajr.isBefore(start)
                ? start
                : beforeFajr,
          );
        case ExtraReminder.prayerEnds:
          break; // Five a day: see buildPrayerEndsRequests.
      }
    }
  }
  return requests;
}

String? _weeklyFastKey(DateTime day) => switch (day.weekday) {
  DateTime.monday => mondayFastKey,
  DateTime.thursday => thursdayFastKey,
  _ => null,
};

String? _yearlyFastKey(({int day, int month}) hijriDay) => switch (hijriDay) {
  (day: 9, month: 12) => arafahFastKey,
  (day: 9, month: 1) => tasuaFastKey,
  (day: 10, month: 1) => ashuraFastKey,
  _ => null,
};
