import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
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
}) {
  Map<String, DateTime?> day(int offset) {
    DateTime at(int hour, int minute) =>
        DateTime(now.year, now.month, now.day + offset, hour, minute);
    return {
      'subuh': at(4, 12),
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
    hijriDayAdjustment: hijriDayAdjustment,
    khatamPlan: khatamPlan,
    khatamReminderMinutes: khatamReminderMinutes,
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

  test('ids are unique and can always be cancelled', () {
    final requests = _requests(
      tuesday,
      ExtraReminder.values.toSet(),
      prayers: true,
      khatamPlan: KhatamPlan(lastDay: DateTime(2027, 1, 20)),
    );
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
      text(thursdayFastKey, isEnglish: true),
      'Thursday fast | Tomorrow is Thursday. For those who wish to fast, '
      'Fajr is at 04:12.',
    );
    expect(
      '${NotificationService.getNotificationTitle(khatamKey, 'Jakarta')} | '
          '${NotificationService.getNotificationMessage(khatamKey, 'Jakarta', '20:00', khatamPart: 'Hari ini: juz 5')}',
      'Target khatam | Hari ini: juz 5. Ketuk untuk membuka Al-Qur\'an.',
    );
    for (final key in [
      morningDhikrKey,
      eveningDhikrKey,
      kahfKey,
      mondayFastKey,
      thursdayFastKey,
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
      for (final key in [morningDhikrKey, eveningDhikrKey, kahfKey, khatamKey])
        key: notificationRoute(key),
    });
    expect(notificationRoute(mondayFastKey), '/schedule');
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
