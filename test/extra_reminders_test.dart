import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/prayer_schedule/domain/services/night_times.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/khatam_text.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/data/repositories/settings_repository_impl.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';

List<PrayerNotificationRequest> _requests(
  DateTime now,
  Set<ExtraReminder> reminders, {
  int hijriDayAdjustment = 0,
  int preNotificationMinutes = 0,
  bool prayers = false,
  KhatamPlan? khatamPlan,
  int khatamReminderMinutes = 20 * 60,
  int lastThirdReminderMinutes = 0,
  ({int hour, int minute}) fajr = (hour: 4, minute: 12),
}) {
  Map<String, DateTime?> day(int offset) {
    DateTime at(int hour, int minute) =>
        DateTime(now.year, now.month, now.day + offset, hour, minute);
    return {
      'subuh': at(fajr.hour, fajr.minute),
      'dzuhur': at(11, 54),
      'ashar': at(15, 20),
      'magrib': at(18, 7),
      'isya': at(19, 22),
    };
  }

  return buildPrayerNotificationRequests(
    today: day(0),
    tomorrow: day(1),
    laterDays: [for (var offset = 2; offset < 6; offset++) day(offset)],
    now: now,
    enabledPrayerNotifications: {
      for (final key in prayerNotificationKeys) key: prayers,
    },
    preNotificationMinutes: preNotificationMinutes,
    extraReminders: reminders,
    hijri: HijriCorrection(days: hijriDayAdjustment),
    khatamPlan: khatamPlan,
    khatamReminderMinutes: khatamReminderMinutes,
    maghribYesterday: day(-1)['magrib'],
    lastThirdReminderMinutes: lastThirdReminderMinutes,
  );
}

Map<String, List<DateTime>> _times(List<PrayerNotificationRequest> requests) {
  final times = <String, List<DateTime>>{};
  for (final request in requests) {
    (times[request.prayerKey] ??= []).add(request.notificationTime);
  }
  return times;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
  });

  // A Tuesday, 13 Rajab 1448.
  final tuesday = DateTime(2026, 12, 22);

  test('nothing comes unless chosen', () {
    expect(_requests(tuesday, const {}), isEmpty);
  });

  test('dhikr comes 30 minutes after Fajr and after Asr, every day', () {
    final times = _times(
      _requests(tuesday.add(const Duration(hours: 9)), {
        ExtraReminder.morningDhikr,
        ExtraReminder.eveningDhikr,
      }),
    );
    // This morning's has passed.
    expect(times[morningDhikrKey], hasLength(5));
    expect(times[morningDhikrKey]!.first, DateTime(2026, 12, 23, 4, 42));
    expect(times[eveningDhikrKey], hasLength(6));
    expect(times[eveningDhikrKey]!.first, DateTime(2026, 12, 22, 15, 50));
  });

  test('Al-Kahf comes on Friday morning only', () {
    expect(_times(_requests(tuesday, {ExtraReminder.kahf})), {
      kahfKey: [DateTime(2026, 12, 25, 8, 54)],
    });
  });

  test('the fast is announced the evening before, with its Fajr', () {
    final requests = _requests(tuesday, {ExtraReminder.voluntaryFast});
    expect(_times(requests), {
      thursdayFastKey: [DateTime(2026, 12, 23, 18, 37)],
    });
    expect(requests.single.prayerTime, DateTime(2026, 12, 24, 4, 12));

    expect(
      _times(_requests(DateTime(2026, 12, 25), {ExtraReminder.voluntaryFast})),
      {
        mondayFastKey: [DateTime(2026, 12, 27, 18, 37)],
      },
    );
  });

  test('no fast is announced in Ramadan, on Eid or on Tashriq', () {
    List<DateTime> evenings(DateTime from, {int adjustment = 0}) => [
      for (final request in _requests(from, {
        ExtraReminder.voluntaryFast,
      }, hijriDayAdjustment: adjustment))
        request.notificationTime,
    ];
    // Ramadan 1448: 8 February to 8 March 2027, both Mondays.
    expect(evenings(DateTime(2027, 2, 6)), isEmpty);
    expect(evenings(DateTime(2027, 3, 6)), [DateTime(2027, 3, 10, 18, 37)]);
    // One day later on the user's calendar: Monday the 8th is still Sha'ban.
    expect(evenings(DateTime(2027, 2, 6), adjustment: 1), [
      DateTime(2027, 2, 7, 18, 37),
    ]);
    // Eid al-Adha 1448 is on Sunday 16 May 2027, so Monday the 17th is a
    // day of Tashriq and Thursday the 20th is not.
    expect(evenings(DateTime(2027, 5, 15)), [DateTime(2027, 5, 19, 18, 37)]);
    // Moved by two days, Eid al-Fitr itself is a Thursday.
    expect(evenings(DateTime(2027, 3, 6), adjustment: 2), isEmpty);
  });

  group('target to finish the Qur\'an', () {
    // 30 juz in 30 days.
    final plan = KhatamPlan(lastDay: DateTime(2027, 1, 20));
    List<PrayerNotificationRequest> khatam(
      DateTime now,
      KhatamPlan? plan, {
      int minutes = 20 * 60,
    }) => _requests(
      now,
      {ExtraReminder.khatam},
      khatamPlan: plan,
      khatamReminderMinutes: minutes,
    );
    String text(PrayerNotificationRequest request, String language) =>
        khatamPartText(
          AppLocalizations(Locale(language)),
          request.khatamPart!,
          request.notificationTime,
        );

    test('comes at the chosen time with the part of that day', () {
      final requests = khatam(tuesday, plan, minutes: 5 * 60 + 45);
      expect(requests.map((request) => request.notificationTime), [
        for (var day = 22; day < 28; day++) DateTime(2026, 12, day, 5, 45),
      ]);
      expect(text(requests.first, 'id'), 'Hari ini: juz 1');
      // As if nothing is read until then: what is left, spread again.
      expect(text(requests[1], 'en'), 'Today: juz 1, 2');
      expect(
        khatam(
          tuesday.add(const Duration(hours: 21)),
          plan,
        ).first.notificationTime.day,
        23,
      );
    });

    test('a part of more than a week ends on a date, not a weekday', () {
      final read = {
        for (var juz = 1; juz < 29; juz++) juz: DateTime(2026, 12, 1),
      };
      String part(int daysLeft) => text(
        khatam(
          tuesday,
          KhatamPlan(
            lastDay: DateTime(2026, 12, 21 + daysLeft),
            finished: read,
          ),
        ).first,
        'id',
      );
      // Two juz are left, so each has half of the days.
      expect(part(14), 'Juz 29, sampai Senin');
      expect(part(16), 'Juz 29, sampai 29 Desember');
    });

    test('a tick stops today and plans the days after again', () {
      final now = DateTime(2026, 12, 22, 9);
      final before = khatam(now, plan);
      final after = khatam(now, plan.toggle(1, now));
      expect(after.first.notificationTime.day, 23);
      expect(text(after.first, 'id'), 'Hari ini: juz 2');

      final sync = buildPrayerNotificationSyncPlan(
        activeKeysById: buildPrayerNotificationSyncPlan(
          activeKeysById: const {},
          requests: before,
        ).desiredKeysById,
        requests: after,
        now: now,
      );
      expect(
        sync.notificationIdsToCancel,
        contains(before.first.notificationId),
      );
      expect(sync.requestsToSchedule, hasLength(after.length));
      expect(
        prayerNotificationTargetTime(sync.desiredKeysById.values.first),
        after.first.notificationTime,
      );
    });

    test('a juz with several days comes every day until it is ticked', () {
      final requests = khatam(
        tuesday,
        KhatamPlan(lastDay: DateTime(2027, 3, 21)),
      );
      expect(requests, hasLength(6));
      expect(text(requests.first, 'id'), 'Juz 1, sampai Kamis');
      expect(text(requests.first, 'en'), 'Juz 1, until Thursday');
    });

    test('nothing comes without a target, or when it is over', () {
      expect(khatam(tuesday, null), isEmpty);
      expect(
        khatam(tuesday, KhatamPlan(lastDay: DateTime(2026, 12, 21))),
        isEmpty,
      );
      expect(
        khatam(
          tuesday,
          KhatamPlan(
            lastDay: DateTime(2027, 1, 20),
            finished: {for (var juz = 1; juz <= 30; juz++) juz: tuesday},
          ),
        ),
        isEmpty,
      );
      // Two days left, then the target is past.
      expect(
        khatam(tuesday, KhatamPlan(lastDay: DateTime(2026, 12, 23))),
        hasLength(2),
      );
    });
  });

  group('last third of the night', () {
    // From 18:07 to 04:12 are 10:05 hours; two thirds of them end at 00:50:20.
    const nightly = {ExtraReminder.lastThird};
    List<DateTime> times(
      DateTime now, {
      int minutes = 0,
      ({int hour, int minute}) fajr = (hour: 4, minute: 12),
    }) => _times(
      _requests(now, nightly, lastThirdReminderMinutes: minutes, fajr: fajr),
    )[lastThirdKey]!;

    test('comes every night when it begins', () {
      expect(times(tuesday), [
        for (var day = 22; day < 28; day++) DateTime(2026, 12, day, 0, 51),
      ]);
      // Opened after it: from the next night on.
      expect(
        times(DateTime(2026, 12, 22, 1)).first,
        DateTime(2026, 12, 23, 0, 51),
      );
    });

    test('or a while before Fajr, but never before it begins', () {
      expect(times(tuesday, minutes: 60).first, DateTime(2026, 12, 22, 3, 12));
      expect(times(tuesday, minutes: 30).first, DateTime(2026, 12, 22, 3, 42));
      // A night of 2:33 hours, as in the north in June.
      const early = (hour: 20, minute: 40);
      final short = lastThirdOfNight(
        maghrib: DateTime(2026, 12, 21, 18, 7),
        nextFajr: DateTime(2026, 12, 21, 20, 40),
      );
      expect(short, DateTime(2026, 12, 21, 19, 49));
      final requests = buildExtraReminderRequests(
        days: [
          {'subuh': DateTime(2026, 12, 21, early.hour, early.minute)},
        ],
        now: DateTime(2026, 12, 21, 18, 30),
        reminders: nightly,
        maghribYesterday: DateTime(2026, 12, 21, 18, 7),
        lastThirdReminderMinutes: 60,
      );
      expect(requests.single.notificationTime, short);
      expect(requests.single.prayerTime, DateTime(2026, 12, 21, 20, 40));
    });

    test('not where a night has no beginning or end', () {
      final requests = buildExtraReminderRequests(
        days: [
          {'subuh': DateTime(2026, 12, 22, 4, 12)},
          const {},
          {'subuh': DateTime(2026, 12, 24, 4, 12)},
        ],
        now: tuesday,
        reminders: nightly,
      );
      expect(requests, isEmpty);
    });
  });

  group('fasts by the Hijri calendar', () {
    ({int day, int month}) hijriDayOf(PrayerNotificationRequest request) =>
        request.hijriDay!;

    test('Arafah, Tasua and Ashura are announced the evening before', () {
      // 9 Dhu al-Hijjah 1448 is Saturday, 15 May 2027.
      final arafah = _requests(DateTime(2027, 5, 12, 9), {
        ExtraReminder.yearlyFasts,
      }).single;
      expect(arafah.prayerKey, arafahFastKey);
      expect(arafah.notificationTime, DateTime(2027, 5, 14, 18, 37));
      expect(arafah.prayerTime, DateTime(2027, 5, 15, 4, 12));
      expect(hijriDayOf(arafah), (day: 9, month: 12));

      // 9 and 10 Muharram 1449 are 14 and 15 June 2027.
      final muharram = _requests(DateTime(2027, 6, 12, 9), {
        ExtraReminder.yearlyFasts,
      });
      expect(
        muharram.map((r) => (r.prayerKey, r.notificationTime, hijriDayOf(r))),
        [
          (tasuaFastKey, DateTime(2027, 6, 13, 18, 37), (day: 9, month: 1)),
          (ashuraFastKey, DateTime(2027, 6, 14, 18, 37), (day: 10, month: 1)),
        ],
      );
    });

    test('they move with the date where the user lives', () {
      final arafah = _requests(DateTime(2027, 5, 12, 9), {
        ExtraReminder.yearlyFasts,
      }, hijriDayAdjustment: 1).single;
      expect(arafah.notificationTime, DateTime(2027, 5, 15, 18, 37));
    });

    test('the white days are announced on three evenings', () {
      // 13 Muharram 1449 is 18 June 2027.
      final white = _requests(DateTime(2027, 6, 16, 9), {
        ExtraReminder.whiteDaysFast,
      });
      expect(white.map((r) => (r.prayerKey, r.notificationTime.day)), [
        for (final day in [17, 18, 19]) (whiteDaysFastKey, day),
      ]);
      expect(white.map(hijriDayOf), [
        for (final day in [13, 14, 15]) (day: day, month: 1),
      ]);
    });

    test('but not in Ramadan or on a day of Tashriq', () {
      // 13 Ramadan 1448 is 20 February 2027, 13 Dhu al-Hijjah 19 May.
      expect(
        _requests(DateTime(2027, 2, 18, 9), {ExtraReminder.whiteDaysFast}),
        isEmpty,
      );
      expect(
        _requests(DateTime(2027, 5, 17, 9), {
          ExtraReminder.whiteDaysFast,
        }).map(hijriDayOf),
        [(day: 14, month: 12), (day: 15, month: 12)],
      );
    });

    test('a Monday that is one of them has both, with ids of their own', () {
      final both = _requests(DateTime(2027, 6, 13, 9), {
        ExtraReminder.voluntaryFast,
        ExtraReminder.yearlyFasts,
      }).where((r) => r.notificationTime.day == 13);
      expect(both.map((r) => r.prayerKey), {mondayFastKey, tasuaFastKey});
      expect({for (final r in both) r.notificationId}, hasLength(2));
      expect(
        managedPrayerNotificationIds,
        containsAll([for (final r in both) r.notificationId]),
      );
    });

    test('in a night shorter than half an hour they come before Fajr', () {
      Map<String, DateTime?> day(int day) => {
        'subuh': DateTime(2028, 7, day, 0, 34),
        'dzuhur': DateTime(2028, 7, day, 12, 46),
        'magrib': DateTime(2028, 7, day + 1, 0, 14),
      };
      final requests = buildExtraReminderRequests(
        days: [day(12), day(13)],
        now: DateTime(2028, 7, 12, 9),
        reminders: {ExtraReminder.voluntaryFast},
      );
      expect(requests.single.prayerKey, thursdayFastKey);
      expect(requests.single.notificationTime, DateTime(2028, 7, 13, 0, 24));
    });

    test('another date is another notification', () {
      String keyOf(({int day, int month}) hijriDay) =>
          buildPrayerNotificationKey(
            prayerKey: whiteDaysFastKey,
            prayerTime: DateTime(2027, 6, 18, 4, 12),
            hijriDay: hijriDay,
          );
      expect(keyOf((day: 13, month: 1)), isNot(keyOf((day: 14, month: 1))));
      expect(
        prayerNotificationTargetTime(keyOf((day: 13, month: 1))),
        DateTime(2027, 6, 18, 4, 12),
      );
    });

    test('the text names the date and whose calendar it is', () {
      String text(String key, String date, {bool isEnglish = false}) => [
        NotificationService.getNotificationTitle(
          key,
          'Jakarta',
          isEnglish: isEnglish,
        ),
        NotificationService.getNotificationMessage(
          key,
          'Jakarta',
          '04:12',
          isEnglish: isEnglish,
          detail: date,
        ),
      ].join(' | ');
      expect(
        text(arafahFastKey, '9 Dzulhijjah'),
        'Puasa Arafah | Besok 9 Dzulhijjah. Bagi yang ingin berpuasa dan '
        'tidak sedang berhaji, Subuh pukul 04:12. Tanggal ini menurut '
        'kalender di aplikasi, bisa beda 1 hari dari penetapan di tempatmu.',
      );
      expect(
        text(ashuraFastKey, '10 Muharram', isEnglish: true),
        'Fast of Ashura | Tomorrow is 10 Muharram. For those who wish to '
        'fast, Fajr is at 04:12. This is the date in the app\'s calendar and '
        'may differ by a day from the one announced where you live.',
      );
      expect(
        text(whiteDaysFastKey, '13 Muharram'),
        startsWith('Puasa Ayyamul Bidh | Besok 13 Muharram. Bagi yang ingin '),
      );
      expect(text(tasuaFastKey, '9 Muharram'), startsWith('Puasa Tasua | '));
    });
  });

  test('ids are unique and can always be cancelled', () {
    final requests = _requests(
      tuesday,
      ExtraReminder.values.toSet(),
      prayers: true,
      khatamPlan: KhatamPlan(lastDay: DateTime(2027, 1, 20)),
    );
    expect({
      for (final request in requests) request.prayerKey,
    }, containsAll([lastThirdKey, khatamKey, kahfKey, thursdayFastKey]));
    final ids = requests.map((request) => request.notificationId);
    expect(ids.toSet(), hasLength(requests.length));
    expect(managedPrayerNotificationIds, containsAll(ids));
    // Never the sound of the adhan.
    for (final request in requests) {
      if (!prayerNotificationKeys.contains(request.prayerKey)) {
        expect(request.isReminder, isTrue);
      }
    }
  });

  test('with everything on, the nearest ones fit the limit of iOS', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final requests = _requests(
      tuesday,
      ExtraReminder.values.toSet(),
      prayers: true,
      preNotificationMinutes: 10,
      khatamPlan: KhatamPlan(lastDay: DateTime(2027, 1, 20)),
    );
    expect(requests, hasLength(maxPendingNotifications));
    // All kinds reach into the fifth day.
    expect(requests.last.notificationTime.day, greaterThanOrEqualTo(26));
  });

  test('titles and texts, in both languages', () {
    String text(String key, {bool isEnglish = false}) => [
      NotificationService.getNotificationTitle(
        key,
        'Jakarta',
        isEnglish: isEnglish,
        reminderMinutes: 5,
      ),
      NotificationService.getNotificationMessage(
        key,
        'Jakarta',
        '04:12',
        isEnglish: isEnglish,
        reminderMinutes: 5,
      ),
    ].join(' | ');

    expect(
      text(morningDhikrKey),
      'Dzikir pagi | Ketuk untuk membuka bacaan dzikir pagi.',
    );
    expect(
      text(mondayFastKey),
      'Puasa sunnah Senin | Besok Senin. Bagi yang ingin berpuasa, '
      'Subuh pukul 04:12.',
    );
    expect(
      NotificationService.getNotificationMessage(
        arafahFastKey,
        'Nuuk',
        '03:03',
        detail: '9 Dzulhijjah',
        afterMidnight: true,
      ),
      startsWith('Hari ini 9 Dzulhijjah. Bagi yang ingin berpuasa'),
    );
    expect(
      text(thursdayFastKey, isEnglish: true),
      'Thursday fast | Tomorrow is Thursday. For those who wish to fast, '
      'Fajr is at 04:12.',
    );
    expect(
      '${NotificationService.getNotificationTitle(khatamKey, 'Jakarta')} | '
          '${NotificationService.getNotificationMessage(khatamKey, 'Jakarta', '20:00', detail: 'Hari ini: juz 5')}',
      'Target khatam | Hari ini: juz 5. Ketuk untuk membuka Al-Qur\'an.',
    );
    expect(
      text(lastThirdKey),
      'Sepertiga malam terakhir | Berlangsung sampai Subuh pukul 04:12.',
    );
    expect(
      text(lastThirdKey, isEnglish: true),
      'Last third of the night | It lasts until Fajr at 04:12.',
    );
    for (final key in [
      morningDhikrKey,
      eveningDhikrKey,
      kahfKey,
      mondayFastKey,
      thursdayFastKey,
      lastThirdKey,
    ]) {
      expect(text(key), isNot(contains('Waktu')), reason: key);
      expect(text(key, isEnglish: true), isNot(contains('time')), reason: key);
    }
  });

  test('a tap opens the same page on Android and iOS', () {
    final scheduler = File(
      'android/app/src/main/kotlin/com/solatify/app/solatify/notifications/'
      'PrayerAlarmScheduler.kt',
    ).readAsStringSync();
    final native = {
      for (final match in RegExp(
        r'"(\w+)" to "(/[^"]+)"',
      ).allMatches(scheduler))
        match[1]!: match[2]!,
    };
    expect(native, {
      for (final key in [
        morningDhikrKey,
        eveningDhikrKey,
        kahfKey,
        khatamKey,
        ramadanEndKey,
        arafahFastKey,
        tasuaFastKey,
        ashuraFastKey,
        whiteDaysFastKey,
      ])
        key: notificationRoute(key),
    });
    expect(notificationRoute(ramadanEndKey), '/home');
    expect(notificationRoute(arafahFastKey), '/islamic-content/hijri-calendar');
    expect(notificationRoute(mondayFastKey), '/schedule');
    expect(notificationRoute(lastThirdKey), '/schedule');
    expect(notificationRoute('subuh'), '/schedule');
  });

  test('the choices are saved, and unknown ones ignored', () async {
    final dir = Directory.systemTemp.createTempSync('extra_reminders_test');
    addTearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });
    Hive.init(dir.path);
    final box = await Hive.openBox<dynamic>('settings');
    const source = SettingsLocalDataSourceImpl();
    expect(source.getSettings().extraReminders, isEmpty);

    final notifier = SettingsNotifier(
      const SettingsRepositoryImpl(localDataSource: source),
    );
    // Two switches tapped quickly, without waiting for the first.
    await Future.wait([
      notifier.setExtraReminder(ExtraReminder.kahf, true),
      notifier.setExtraReminder(ExtraReminder.eveningDhikr, true),
    ]);
    expect(source.getSettings().extraReminders, {
      ExtraReminder.kahf,
      ExtraReminder.eveningDhikr,
    });
    await notifier.setExtraReminder(ExtraReminder.kahf, false);
    expect(source.getSettings().extraReminders, {ExtraReminder.eveningDhikr});

    expect(source.getSettings().khatamReminderMinutes, 20 * 60);
    await notifier.updateKhatamReminderMinutes(0);
    expect(source.getSettings().khatamReminderMinutes, 0);
    await box.put('khatam_reminder_minutes', 24 * 60);
    expect(source.getSettings().khatamReminderMinutes, 20 * 60);

    expect(source.getSettings().lastThirdReminderMinutes, 0);
    await notifier.updateLastThirdReminderMinutes(45);
    expect(source.getSettings().lastThirdReminderMinutes, 45);
    await box.put('last_third_reminder_minutes', 7);
    expect(source.getSettings().lastThirdReminderMinutes, 0);

    expect(source.getSettings().prayerEndsReminderMinutes, 30);
    await notifier.updatePrayerEndsReminderMinutes(60);
    expect(source.getSettings().prayerEndsReminderMinutes, 60);
    await box.put('prayer_ends_reminder_minutes', 0);
    expect(source.getSettings().prayerEndsReminderMinutes, 30);

    await box.put('extra_reminders', ['al_kahf', 'something', 3]);
    expect(source.getSettings().extraReminders, {ExtraReminder.kahf});
    await box.put('extra_reminders', 'al_kahf');
    expect(source.getSettings().extraReminders, isEmpty);
  });

  for (final adhanOn in [true, false]) {
    testWidgets('switches with adhan notifications ${adhanOn ? 'on' : 'off'}', (
      tester,
    ) async {
      final settings = _Settings(adhanOn: adhanOn);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [settingsProvider.overrideWith((ref) => settings)],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Dzikir pagi'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Aktifkan notifikasi adzan di atas untuk memakainya.'),
        adhanOn ? findsNothing : findsOneWidget,
      );
      await tester.tap(find.text('Dzikir pagi'));
      await tester.pump();
      expect(settings.state.extraReminders, {
        if (adhanOn) ExtraReminder.morningDhikr,
      });
    });
  }

  testWidgets('when to remind of the last third', (tester) async {
    final settings = _Settings(adhanOn: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [settingsProvider.overrideWith((ref) => settings)],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    final row = find.text('Sepertiga malam terakhir');
    await tester.scrollUntilVisible(
      row,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    final time = find.text('Waktu pengingat sepertiga malam');
    expect(time, findsNothing);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(settings.state.extraReminders, {ExtraReminder.lastThird});
    expect(find.text('Saat dimulai'), findsOneWidget);

    await tester.ensureVisible(time);
    await tester.pumpAndSettle();
    await tester.tap(time);
    await tester.pumpAndSettle();
    await tester.tap(find.text('45 menit sebelum Subuh'));
    await tester.pumpAndSettle();
    expect(settings.state.lastThirdReminderMinutes, 45);
    expect(find.text('45 menit sebelum Subuh'), findsOneWidget);
  });

  for (final hasTarget in [true, false]) {
    testWidgets('khatam reminder ${hasTarget ? 'with' : 'without'} a target', (
      tester,
    ) async {
      final settings = _Settings(adhanOn: true);
      final today = DateTime.now();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith((ref) => settings),
            khatamPlanProvider.overrideWith(
              (ref) => _Khatam(
                hasTarget
                    ? KhatamPlan(lastDay: today.add(const Duration(days: 20)))
                    : null,
              ),
            ),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      final row = find.text('Target khatam');
      await tester.scrollUntilVisible(
        row,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Buat target khatam dulu di halaman Qur\'an.'),
        hasTarget ? findsNothing : findsOneWidget,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        settings.state.extraReminders,
        hasTarget ? {ExtraReminder.khatam} : isEmpty,
      );
      final time = find.text('Jam pengingat khatam');
      if (!hasTarget) {
        expect(time, findsNothing);
        return;
      }
      expect(find.text('20:00'), findsOneWidget);
      await tester.ensureVisible(time);
      await tester.pumpAndSettle();
      await tester.tap(time);
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(settings.state.khatamReminderMinutes, 20 * 60);
    });
  }
}

class _Khatam extends KhatamPlanNotifier {
  _Khatam(KhatamPlan? plan) {
    state = plan;
  }
}

class _Settings extends SettingsNotifier {
  _Settings({required bool adhanOn})
    : super(
        const SettingsRepositoryImpl(
          localDataSource: SettingsLocalDataSourceImpl(),
        ),
      ) {
    state = state.copyWith(adhanNotificationsEnabled: adhanOn);
  }
}
