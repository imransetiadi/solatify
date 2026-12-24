import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/data/datasources/hijri_calendar_local_data_source.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/notifications/data/services/notification_service.dart';
import 'package:solatify/features/notifications/domain/entities/prayer_notification_request.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/notifications/domain/services/prayer_notification_planner.dart';
import 'package:solatify/features/notifications/presentation/providers/notification_scheduler_provider.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_end.dart';
import 'package:solatify/features/prayer_schedule/domain/services/ramadan_moment.dart';
import 'package:solatify/features/prayer_schedule/domain/services/schedule_month.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/ramadan_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/ramadan_end_card.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'support/contrast.dart';

/// Ramadan has 29 or 30 days, and countries differ in it. In the Umm al-Qura
/// calendar Ramadan 1448 is 8 February to 8 March 2027, 29 days.
void main() {
  tzdata.initializeTimeZones();

  String dateOf(HijriCorrection hijri, DateTime day) {
    final date = hijri.dateOf(day);
    return '${date.hDay}/${date.hMonth}/${date.hYear}';
  }

  const longer = HijriCorrection(ramadanLengths: {1448: 30});

  group('the dates', () {
    test('a 30th day moves Eid, and the next month takes it up', () {
      const calendar = HijriCorrection();
      expect(dateOf(calendar, DateTime(2027, 3, 9)), '1/10/1448');

      expect(dateOf(longer, DateTime(2027, 2, 7)), '30/8/1448');
      expect(dateOf(longer, DateTime(2027, 2, 8)), '1/9/1448');
      expect(dateOf(longer, DateTime(2027, 3, 8)), '29/9/1448');
      expect(dateOf(longer, DateTime(2027, 3, 9)), '30/9/1448');
      expect(dateOf(longer, DateTime(2027, 3, 10)), '1/10/1448');
      // Shawwal has 30 days in the calendar and 29 here.
      expect(dateOf(longer, DateTime(2027, 4, 7)), '29/10/1448');
      for (final day in [DateTime(2027, 4, 8), DateTime(2027, 5, 16)]) {
        expect(dateOf(longer, day), dateOf(calendar, day));
      }
    });

    test('Indonesia in 1446 (2025): 30 days, two months later as before', () {
      const indonesia = HijriCorrection(ramadanLengths: {1446: 30});
      expect(indonesia.civilDateOf(1446, 9, 1), DateTime(2025, 3, 1));
      expect(indonesia.civilDateOf(1446, 10, 1), DateTime(2025, 3, 31));
      expect(indonesia.civilDateOf(1446, 12, 1), DateTime(2025, 5, 28));
      expect(indonesia.civilDateOf(1446, 12, 10), DateTime(2025, 6, 6));
    });

    test('Indonesia in 1445 (2024): a day later, and 29 days', () {
      const indonesia = HijriCorrection(days: 1, ramadanLengths: {1445: 29});
      expect(indonesia.civilDateOf(1445, 9, 1), DateTime(2024, 3, 12));
      expect(dateOf(indonesia, DateTime(2024, 4, 9)), '29/9/1445');
      expect(dateOf(indonesia, DateTime(2024, 4, 10)), '1/10/1445');
    });

    test('an answer that is as the calendar changes nothing', () {
      const same = HijriCorrection(ramadanLengths: {1448: 29});
      for (var day = 0; day < 120; day++) {
        final date = DateTime(2027, 2, 1 + day);
        expect(dateOf(same, date), dateOf(const HijriCorrection(), date));
      }
    });

    test('in every year each month has 29 or 30 days, without a gap, and the '
        'next year begins as in the calendar', () {
      final calendar = HijriCalendar();
      for (var year = 1400; year < 1500; year++) {
        for (final length in [29, 30]) {
          final hijri = HijriCorrection(ramadanLengths: {year: length});
          final start = calendar.hijriToGregorian(year, 9, 1);
          var day = DateTime(start.year, start.month, start.day);
          for (var month = 9; month <= 12; month++) {
            var last = 0;
            while (hijri.dateOf(day).hMonth == month) {
              final date = hijri.dateOf(day);
              expect(date.hDay, last + 1, reason: '$day');
              expect(hijri.civilDateOf(year, month, date.hDay), day);
              last = date.hDay;
              day = addCalendarDays(day, 1);
            }
            expect(
              last,
              month == 9 ? length : isIn([29, 30]),
              reason: 'month $month of $year with $length days',
            );
          }
          expect(dateOf(hijri, day), '1/1/${year + 1}');
          expect(
            dateOf(const HijriCorrection(), day),
            '1/1/${year + 1}',
            reason: '$year with $length days',
          );
        }
      }
    });

    test('the events and the month table follow', () {
      DateTime eid(HijriCorrection hijri) => buildHijriEvents(
        DateTime(2027, 3, 1),
        hijri: hijri,
      ).firstWhere((event) => event.hijriMonth == 10).gregorianDate;
      expect(eid(const HijriCorrection()), DateTime(2027, 3, 9));
      expect(eid(longer), DateTime(2027, 3, 10));

      ScheduleMonth monthOf(DateTime day) =>
          ScheduleMonth.of(day, MonthCalendar.hijri, hijri: longer);
      final ramadan = monthOf(DateTime(2027, 3, 9));
      expect(ramadan.days, hasLength(30));
      expect(ramadan.days.first, DateTime(2027, 2, 8));
      expect(ramadan.next.days, hasLength(29));
      expect(ramadan.next.next.days.first, DateTime(2027, 4, 8));
    });
  });

  Map<String, DateTime> timesOf(DateTime day) => {
    'subuh': DateTime(day.year, day.month, day.day, 4, 38),
    'dzuhur': DateTime(day.year, day.month, day.day, 12, 8),
    'ashar': DateTime(day.year, day.month, day.day, 15, 20),
    'magrib': DateTime(day.year, day.month, day.day, 18, 17),
    'isya': DateTime(day.year, day.month, day.day, 19, 28),
  };

  group('the question', () {
    RamadanEnd? at(DateTime now, [HijriCorrection? hijri]) => ramadanEndAt(
      now,
      today: timesOf(now),
      hijri: hijri ?? const HijriCorrection(),
    );

    test('from Maghrib of the 29th day to the next Maghrib', () {
      expect(at(DateTime(2027, 3, 8, 18, 16)), isNull);
      final evening = at(DateTime(2027, 3, 8, 18, 17))!;
      expect(evening.hijriYear, 1448);
      expect(evening.isTomorrow, isTrue);
      expect(evening.length, isNull);
      expect(at(DateTime(2027, 3, 9, 3))!.isTomorrow, isFalse);
      expect(at(DateTime(2027, 3, 9, 18, 16)), isNotNull);
      expect(at(DateTime(2027, 3, 9, 18, 17)), isNull);
      expect(at(DateTime(2027, 2, 20, 20)), isNull);
      expect(at(DateTime(2026, 12, 24, 20)), isNull);
    });

    test('at the same time once it is answered', () {
      for (final length in [29, 30]) {
        final hijri = HijriCorrection(ramadanLengths: {1448: length});
        expect(at(DateTime(2027, 3, 8, 18, 16), hijri), isNull);
        expect(at(DateTime(2027, 3, 8, 18, 17), hijri)!.length, length);
        expect(at(DateTime(2027, 3, 9, 18, 16), hijri)!.length, length);
        expect(at(DateTime(2027, 3, 9, 18, 17), hijri), isNull);
      }
    });

    test('also where the calendar has 30 days or begins on another day', () {
      // Ramadan 1447: 18 February to 19 March 2026.
      expect(at(DateTime(2026, 3, 18, 19)), isNotNull);
      expect(at(DateTime(2026, 3, 19, 19)), isNull);
      const later = HijriCorrection(days: 1);
      expect(at(DateTime(2027, 3, 8, 19), later), isNull);
      expect(at(DateTime(2027, 3, 9, 19), later), isNotNull);
    });

    test('not without a time of Maghrib', () {
      expect(ramadanEndAt(DateTime(2027, 3, 8, 19), today: {}), isNull);
    });
  });

  group('the 30th day', () {
    test('counts down to the end of suhoor and to iftar', () {
      RamadanMoment? at(DateTime now, HijriCorrection hijri) => ramadanMomentAt(
        now,
        today: timesOf(now),
        tomorrow: timesOf(addCalendarDays(now, 1)),
        hijri: hijri,
      );
      expect(at(DateTime(2027, 3, 8, 20), const HijriCorrection()), isNull);
      final night = at(DateTime(2027, 3, 8, 20), longer)!;
      expect((night.day, night.isTomorrow), (30, true));
      expect(night.goal, RamadanGoal.suhoorEnds);
      final noon = at(DateTime(2027, 3, 9, 12), longer)!;
      expect((noon.day, noon.goal), (30, RamadanGoal.iftar));
      expect(at(DateTime(2027, 3, 9, 20), longer), isNull);
    });

    test('has the suhoor reminder, and an Eid does not', () {
      List<DateTime> suhoor(DateTime now, HijriCorrection hijri) => [
        for (final request in buildPrayerNotificationRequests(
          today: timesOf(now),
          tomorrow: timesOf(addCalendarDays(now, 1)),
          laterDays: [
            for (var day = 2; day < 6; day++)
              timesOf(addCalendarDays(now, day)),
          ],
          now: now,
          suhoorReminderMinutes: 45,
          hijri: hijri,
        ))
          if (request.prayerKey == suhoorNotificationKey)
            request.notificationTime,
      ];
      final evening = DateTime(2027, 3, 8, 20);
      expect(suhoor(evening, const HijriCorrection()), isEmpty);
      expect(suhoor(evening, longer), [DateTime(2027, 3, 9, 3, 53)]);

      // 1447 has 30 days in the calendar.
      final before = DateTime(2026, 3, 18, 20);
      const shorter = HijriCorrection(ramadanLengths: {1447: 29});
      expect(suhoor(before, const HijriCorrection()), [
        DateTime(2026, 3, 19, 3, 53),
      ]);
      expect(suhoor(before, shorter), isEmpty);
    });
  });

  group('the notification that asks', () {
    PrayerNotificationRequest? askedFrom(
      DateTime now, {
      HijriCorrection hijri = const HijriCorrection(),
      int suhoorMinutes = 45,
      bool withIsha = true,
    }) {
      Map<String, DateTime> times(int day) {
        final times = timesOf(addCalendarDays(now, day));
        if (!withIsha) times.remove('isya');
        return times;
      }

      final asked = [
        for (final request in buildPrayerNotificationRequests(
          today: times(0),
          tomorrow: times(1),
          laterDays: [for (var day = 2; day < 6; day++) times(day)],
          now: now,
          suhoorReminderMinutes: suhoorMinutes,
          hijri: hijri,
        ))
          if (request.prayerKey == ramadanEndKey) request,
      ];
      expect(asked.length, lessThan(2));
      return asked.firstOrNull;
    }

    test('comes half an hour after Isha of the 29th day', () {
      final evening = DateTime(2027, 3, 8, 19, 58);
      for (final now in [
        DateTime(2027, 3, 4, 9),
        DateTime(2027, 3, 8, 19, 57),
      ]) {
        expect(askedFrom(now)!.notificationTime, evening);
      }
      expect(askedFrom(evening), isNull);
      expect(askedFrom(DateTime(2027, 2, 10)), isNull);
      // Without a time of Isha, as in the north in summer.
      expect(
        askedFrom(DateTime(2027, 3, 8, 9), withIsha: false)!.notificationTime,
        DateTime(2027, 3, 8, 20, 17),
      );
      // Ramadan 1447 has 30 days in the calendar.
      expect(
        askedFrom(DateTime(2026, 3, 16, 9))!.notificationTime,
        DateTime(2026, 3, 18, 19, 58),
      );
    });

    test('only with the suhoor reminder, and not once answered', () {
      final now = DateTime(2027, 3, 8, 9);
      expect(askedFrom(now, suhoorMinutes: 0), isNull);
      for (final length in [29, 30]) {
        expect(
          askedFrom(
            now,
            hijri: HijriCorrection(ramadanLengths: {1448: length}),
          ),
          isNull,
        );
      }
      // An answer about another year is none.
      expect(
        askedFrom(
          now,
          hijri: const HijriCorrection(ramadanLengths: {1447: 29}),
        ),
        isNotNull,
      );
    });

    test('says what it is about, and has an ID that can be cancelled', () {
      String title(bool isEnglish) => NotificationService.getNotificationTitle(
        ramadanEndKey,
        'Surabaya',
        isEnglish: isEnglish,
        reminderMinutes: 30,
      );
      expect(title(false), 'Besok masih puasa?');
      expect(title(true), 'Is tomorrow still a day of fasting?');
      expect(
        NotificationService.getNotificationMessage(
          ramadanEndKey,
          'Surabaya',
          '19:28',
        ),
        'Ketuk untuk menjawab, supaya pengingat sahur tepat harinya.',
      );
      expect(managedPrayerNotificationIds, contains(ramadanEndNotificationId));
    });

    test('leaves the tray once answered on Home', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      FlutterLocalNotificationsPlatform.instance =
          AndroidFlutterLocalNotificationsPlugin();
      const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
      final removed = <Object?>[];
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
            ..setMockMethodCallHandler(plugin, (call) async {
              if (call.method != 'cancel') return true;
              removed.add((call.arguments as Map<Object?, Object?>)['id']);
              return null;
            });
      for (final box in [
        HiveService.settingsBoxName,
        HiveService.locationBoxName,
      ]) {
        await Hive.openBox<dynamic>(box, bytes: Uint8List(0));
      }
      final app = ProviderContainer();
      addTearDown(() async {
        app.dispose();
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(plugin, null);
        await Hive.close();
      });
      app.listen(notificationSchedulerProvider, (_, _) {});
      Future<void> settle() =>
          Future<void>.delayed(const Duration(milliseconds: 100));
      await settle();
      removed.clear();

      final settings = app.read(settingsProvider.notifier);
      await settings.setRamadanLength(1448, 30);
      await settle();
      expect(removed, [ramadanEndNotificationId]);
      await settings.setRamadanLength(1448, null);
      await settle();
      expect(removed, hasLength(1));
    });
  });

  group('on Home', () {
    late Box<dynamic> settings;
    late DateTime now;

    // Home shows Jakarta until a city is chosen.
    DateTime jakarta(int month, int day, int hour) =>
        DateTime.utc(2027, month, day, hour - 7).toLocal();

    setUp(() async {
      await initializeDateFormatting();
      settings = await Hive.openBox<dynamic>(
        HiveService.settingsBoxName,
        bytes: Uint8List(0),
      );
      await Hive.openBox<dynamic>(
        HiveService.locationBoxName,
        bytes: Uint8List(0),
      );
      await Hive.openBox<dynamic>(
        HiveService.trackerBoxName,
        bytes: Uint8List(0),
      );
    });
    tearDown(Hive.close);

    Future<void> openHome(
      WidgetTester tester, {
      String language = 'id',
      ThemeData? theme,
      Size size = const Size(400, 2600),
      double textScale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clockProvider.overrideWithValue(() => now)],
          child: MaterialApp(
            theme: theme ?? AppTheme.lightTheme,
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: textScale,
              maxScaleFactor: textScale,
              child: child!,
            ),
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> tap(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('still fasting: day 30, Eid a day later, and it can be '
        'changed', (tester) async {
      now = jakarta(3, 8, 20);
      await openHome(tester);
      expect(find.text('Besok masih puasa?'), findsOneWidget);
      expect(find.byType(RamadanCard), findsNothing);
      expect(find.text('Besok, Selasa, 9 Maret'), findsOneWidget);

      await tap(tester, 'Masih puasa');
      expect(find.text('Pilihanmu: besok masih puasa.'), findsOneWidget);
      expect(find.text('Besok Ramadan hari ke-30'), findsOneWidget);
      // The countdown stands above the answer.
      expect(
        tester.getTopLeft(find.byType(RamadanCard)).dy,
        lessThan(tester.getTopLeft(find.byType(RamadanEndCard)).dy),
      );
      expect(find.text('2 hari lagi, Rabu, 10 Maret'), findsOneWidget);
      expect(const SettingsLocalDataSourceImpl().getSettings().ramadanLengths, {
        1448: 30,
      });

      await tap(tester, 'Ubah jawaban');
      expect(find.text('Besok masih puasa?'), findsOneWidget);
      await tap(tester, 'Besok Idul Fitri');
      expect(find.text('Pilihanmu: besok Idul Fitri.'), findsOneWidget);
      expect(find.byType(RamadanCard), findsNothing);
      expect(find.text('Besok, Selasa, 9 Maret'), findsOneWidget);
    });

    testWidgets('the day itself, in English', (tester) async {
      now = jakarta(3, 9, 9);
      await openHome(tester, language: 'en');
      expect(find.text('Is today still a day of fasting?'), findsOneWidget);
      expect(find.text('Today is Eid'), findsOneWidget);
      await tap(tester, 'Still fasting');
      expect(
        find.text('You chose: today is still a day of fasting.'),
        findsOneWidget,
      );
      expect(find.text('Ramadan day 30'), findsOneWidget);
      expect(find.text('Tomorrow, Wednesday, 10 March'), findsOneWidget);
    });

    testWidgets('no question on other days', (tester) async {
      for (final day in [
        jakarta(3, 7, 20),
        jakarta(3, 8, 12),
        jakarta(3, 9, 20),
      ]) {
        now = day;
        await openHome(tester);
        expect(find.byType(RamadanEndCard), findsNothing, reason: '$day');
      }
    });

    testWidgets('a broken stored answer is left out', (tester) async {
      await tester.runAsync(
        () => settings.put('ramadan_lengths', {
          '1448': 31,
          'x': 30,
          '1447': 30,
          '1446': '30',
        }),
      );
      expect(const SettingsLocalDataSourceImpl().getSettings().ramadanLengths, {
        1447: 30,
      });
    });

    for (final (name, theme) in [
      ('light', AppTheme.lightTheme),
      ('dark', AppTheme.darkTheme),
    ]) {
      testWidgets('it can be read and fits the largest text, $name', (
        tester,
      ) async {
        now = jakarta(3, 8, 20);
        await openHome(tester, theme: theme);
        expect(
          await faintTexts(tester, within: find.byType(RamadanEndCard)),
          isEmpty,
        );
        await openHome(
          tester,
          theme: theme,
          size: const Size(320, 3600),
          textScale: 1.5,
        );
        expect(find.byType(RamadanEndCard), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
