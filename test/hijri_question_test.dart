import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/hijri_calendar/data/datasources/hijri_calendar_local_data_source.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_months.dart';
import 'package:solatify/features/hijri_calendar/domain/services/official_calendar.dart';
import 'package:solatify/features/hijri_calendar/presentation/providers/hijri_question_provider.dart';
import 'package:solatify/features/hijri_calendar/presentation/widgets/hijri_question_card.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/schedule_question_card.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

/// Dhu al-Hijjah 1448 begins on 7 May 2027 by Umm al-Qura, which the app starts
/// with, and on 8 May in the calendars of Indonesia and Malaysia. Eid al-Adha
/// is on 16 May in one and on 17 May in the others.
void main() {
  const indonesia = HijriCorrection(months: HijriMonths.indonesia);

  test('the countries with a calendar of their own in the app', () {
    for (final (country, months) in [
      ('Indonesia', HijriMonths.indonesia),
      ('Jawa Timur, Indonesia', HijriMonths.indonesia),
      ('Selangor, Malaysia', HijriMonths.malaysiaSingapore),
      ('Singapura', HijriMonths.malaysiaSingapore),
      ('Singapore', HijriMonths.malaysiaSingapore),
      ('Arab Saudi', null),
      ('Brunei', null),
      ('Mumbai, India', null),
      ('', null),
    ]) {
      expect(officialHijriMonths(country), months, reason: country);
    }
  });

  group('the days on two dates', () {
    List<String> on(
      DateTime today, {
      HijriCorrection own = const HijriCorrection(),
    }) => [
      for (final (:own, :official) in worshipOnTwoDates(
        own: buildHijriEvents(today, hijri: own),
        official: buildHijriEvents(today, hijri: indonesia),
        today: today,
      ))
        '${own.hijriDay}/${own.hijriMonth}: ${own.gregorianDate.day} or '
            '${official.gregorianDate.day}',
    ];

    test('from ten days before the first date until the last is over', () {
      const both = ['9/12: 15 or 16', '10/12: 16 or 17'];
      expect(on(DateTime(2027, 5, 4)), isEmpty);
      expect(on(DateTime(2027, 5, 5)), both);
      expect(on(DateTime(2027, 5, 16)), both);
      expect(on(DateTime(2027, 5, 17)), ['10/12: 16 or 17']);
      expect(on(DateTime(2027, 5, 18)), isEmpty);
    });

    test('none in a year in which both agree', () {
      // Eid al-Adha 1449 is on 5 May 2028 in both.
      for (var day = 20; day < 40; day++) {
        expect(on(DateTime(2028, 4, day)), isEmpty);
      }
    });

    test('none for who follows the official calendar already', () {
      expect(on(DateTime(2027, 5, 10), own: indonesia), isEmpty);
    });
  });

  group('the reminders of a fast', () {
    // Thursday 20 May 2027 is the 14th by Umm al-Qura, a white day, and the
    // 13th in Indonesia: the last day of Tashriq.
    List<(String, int)> planned({HijriCorrection? undecided}) => [
      for (final request in buildExtraReminderRequests(
        days: [
          for (var day = 12; day < 25; day++)
            {
              'subuh': DateTime(2027, 5, day, 4, 35),
              'dzuhur': DateTime(2027, 5, day, 11, 53),
              'magrib': DateTime(2027, 5, day, 17, 48),
            },
        ],
        now: DateTime(2027, 5, 12, 8),
        reminders: {
          ExtraReminder.voluntaryFast,
          ExtraReminder.yearlyFasts,
          ExtraReminder.whiteDaysFast,
        },
        undecidedHijri: undecided,
      ))
        (request.prayerKey, request.prayerTime.day),
    ];

    test('none calls to fast on a day of Tashriq of the country', () {
      expect(planned(), [
        (thursdayFastKey, 13),
        (arafahFastKey, 15),
        (thursdayFastKey, 20),
        (whiteDaysFastKey, 20),
        (whiteDaysFastKey, 21),
        (mondayFastKey, 24),
      ]);
      expect(planned(undecided: indonesia), [
        (thursdayFastKey, 13),
        (arafahFastKey, 15),
        (whiteDaysFastKey, 21),
        (mondayFastKey, 24),
      ]);
    });
  });

  group('on screen', () {
    const source = SettingsLocalDataSourceImpl();
    late Directory tempDir;
    late Box<dynamic> box;
    late ProviderContainer container;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('hijri_question');
      Hive.init(tempDir.path);
      box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> live(
      String city,
      String country, [
      double latitude = -6.9175,
      double longitude = 107.6191,
    ]) => Hive.box<dynamic>(HiveService.locationBoxName).put(
      'current',
      <String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
        'city': city,
        'country': country,
      },
    );

    Future<void> open(
      WidgetTester tester, {
      DateTime? now,
      String language = 'id',
      Size size = const Size(400, 900),
      double textScale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(
            () => now ?? DateTime(2027, 5, 10, 9),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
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
            home: Scaffold(
              body: SingleChildScrollView(
                child: ScheduleQuestionCard(day: DateTime(2027, 5, 10)),
              ),
            ),
          ),
        ),
      );
      // The place is read, then the days of the year are worked out.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(text));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    final question = find.byType(HijriQuestionCard);

    testWidgets('both dates are shown, and Kemenag can be picked', (
      tester,
    ) async {
      await tester.runAsync(() => live('Bandung', 'Jawa Barat, Indonesia'));
      await open(tester);
      expect(find.text('Kalender Hijriah mana yang kamu ikuti?'), findsOne);
      expect(
        find.text(
          'Hari Arafah: Minggu, 16 Mei\nHari Raya Idul Adha: Senin, 17 Mei',
        ),
        findsOne,
      );
      expect(
        find.text(
          'Hari Arafah: Sabtu, 15 Mei\nHari Raya Idul Adha: Minggu, 16 Mei',
        ),
        findsOne,
      );
      // Asked, not decided.
      expect(source.getSettings().hijriMonths, HijriMonths.ummAlQura);
      expect(
        container.read(undecidedOfficialMonthsProvider),
        HijriMonths.indonesia,
      );

      await tap(tester, 'Indonesia (Kemenag)');
      expect(question, findsNothing);
      expect(source.getSettings().hijriMonths, HijriMonths.indonesia);
      expect(container.read(undecidedOfficialMonthsProvider), isNull);
    });

    testWidgets('who keeps Umm al-Qura is not asked again', (tester) async {
      await tester.runAsync(() => live('Bandung', 'Jawa Barat, Indonesia'));
      await open(tester);
      await tap(tester, 'Umm al-Qura (dipakai sekarang)');
      expect(question, findsNothing);
      expect(source.getSettings().hijriMonths, HijriMonths.ummAlQura);
      expect(source.getSettings().hijriMonthsChosen, isTrue);

      await open(tester);
      expect(question, findsNothing);
      expect(container.read(undecidedOfficialMonthsProvider), isNull);
    });

    testWidgets('a double tap on the question before does not answer it', (
      tester,
    ) async {
      await tester.runAsync(() => live('Bandung', 'Jawa Barat, Indonesia'));
      await open(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('id'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: ScheduleQuestionCard(day: DateTime(2027, 5, 10)),
            ),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(question, findsOne);
      await tester.tap(find.text('Indonesia (Kemenag)'));
      await tester.pump(const Duration(seconds: 1));
      expect(question, findsOne);
      expect(source.getSettings().hijriMonthsChosen, isFalse);
    });

    testWidgets('in English, in Malaysia', (tester) async {
      await tester.runAsync(() async {
        await box.put('calculation_method', 'JAKIM');
        await live('Kuala Lumpur', 'Malaysia', 3.139, 101.6869);
      });
      await open(tester, language: 'en');
      expect(find.text('Which Hijri calendar do you follow?'), findsOne);
      expect(find.text('Malaysia and Singapore'), findsOne);
      expect(find.text('Umm al-Qura (in use now)'), findsOne);
      expect(
        find.text('Day of Arafah: Sunday, May 16\nEid al-Adha: Monday, May 17'),
        findsNothing,
      );
      expect(
        find.text('Day of Arafah: Sunday, 16 May\nEid al-Adha: Monday, 17 May'),
        findsOne,
      );
    });

    testWidgets('not elsewhere, on other days, for a place nobody chose, or '
        'after an adjustment', (tester) async {
      await open(tester);
      expect(question, findsNothing, reason: 'no place yet');

      await tester.runAsync(() async {
        await box.put('calculation_method', 'Makkah');
        await live('Makkah', 'Arab Saudi', 21.4225, 39.8262);
      });
      await open(tester);
      expect(question, findsNothing, reason: 'Makkah');

      await tester.runAsync(() async {
        await box.put('calculation_method', 'Kemenag');
        await live('Bandung', 'Jawa Barat, Indonesia');
      });
      await open(tester, now: DateTime(2027, 5, 4, 9));
      expect(question, findsNothing, reason: 'too early');

      await tester.runAsync(() => box.put('hijri_day_adjustment', 1));
      await open(tester);
      expect(question, findsNothing, reason: 'moved by hand');
    });

    testWidgets('it steps aside while Home asks whether Ramadan goes on', (
      tester,
    ) async {
      // Eid al-Fitr 1448 is on 9 March by Umm al-Qura, on 10 March by Kemenag.
      await tester.runAsync(() => live('Bandung', 'Jawa Barat, Indonesia'));
      DateTime bandung(int day, int hour) =>
          DateTime.utc(2027, 3, day, hour - 7).toLocal();
      for (final (now, isAsked) in [
        (bandung(8, 12), true),
        (bandung(8, 20), false),
        (bandung(9, 12), false),
        (bandung(9, 20), true),
      ]) {
        await open(tester, now: now);
        expect(question, isAsked ? findsOne : findsNothing, reason: '$now');
      }

      // The answer there holds for both calendars.
      await tester.runAsync(
        () => container
            .read(settingsProvider.notifier)
            .setRamadanLength(1448, 30),
      );
      await open(tester, now: bandung(9, 20));
      expect(question, findsNothing);
    });

    testWidgets('it fits a small phone with the largest text', (tester) async {
      await tester.runAsync(() => live('Bandung', 'Jawa Barat, Indonesia'));
      for (final language in ['id', 'en']) {
        await open(
          tester,
          language: language,
          size: const Size(320, 568),
          textScale: 1.5,
        );
        expect(question, findsOne);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('to pick the calendar in use keeps the adjustment', (
      tester,
    ) async {
      await tester.runAsync(() => box.put('hijri_day_adjustment', 1));
      await open(tester);
      final settings = container.read(settingsProvider.notifier);
      await tester.runAsync(
        () => settings.updateHijriMonths(HijriMonths.ummAlQura),
      );
      expect(source.getSettings().hijriDayAdjustment, 1);
      expect(source.getSettings().hijriMonthsChosen, isTrue);
      await tester.runAsync(
        () => settings.updateHijriMonths(HijriMonths.indonesia),
      );
      expect(source.getSettings().hijriDayAdjustment, 0);
    });
  });
}
