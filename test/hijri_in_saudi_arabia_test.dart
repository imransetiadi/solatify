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
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/hijri_calendar/presentation/widgets/upcoming_event_card.dart';
import 'package:solatify/features/home/presentation/providers/home_hijri_event_provider.dart';
import 'package:solatify/features/notifications/domain/services/extra_reminder_planner.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:solatify/features/settings/domain/entities/extra_reminder.dart';

/// A pilgrim from Indonesia in Makkah. The day of Arafah 1448 is on 15 May 2027
/// by Umm al-Qura and on 16 May by Kemenag, which their app follows.
void main() {
  const indonesia = HijriCorrection(months: HijriMonths.indonesia);

  test('which places are in Saudi Arabia', () {
    for (final (country, isThere) in [
      ('Arab Saudi', true),
      ('Makkah, Arab Saudi', true),
      ('Saudi Arabia', true),
      ('Jawa Barat, Indonesia', false),
      ('Uni Emirat Arab', false),
      ('Yordania', false),
      ('', false),
    ]) {
      expect(isInSaudiArabia(country), isThere, reason: country);
    }
  });

  test('the days of worship on another date there', () {
    Map<int, int> dates(DateTime today) => {
      for (final MapEntry(:key, :value) in otherWorshipDates(
        own: buildHijriEvents(today, hijri: indonesia),
        other: buildHijriEvents(today),
      ).entries)
        if (value.year == 2027 && value.month == 5) key: value.day,
    };
    final before = dates(DateTime(2027, 5, 10));
    expect(before.values, unorderedEquals([15, 16]));
    // On the days themselves too, and not those of the next year.
    expect(dates(DateTime(2027, 5, 16)), before);
    expect(dates(DateTime(2027, 5, 17)), before);
    expect(
      otherWorshipDates(
        own: buildHijriEvents(DateTime(2027, 5, 10)),
        other: buildHijriEvents(DateTime(2027, 5, 10)),
      ),
      isEmpty,
    );
  });

  test('no reminder calls to fast on Eid there', () {
    List<(String, int)> planned({HijriCorrection? other}) => [
      for (final request in buildExtraReminderRequests(
        days: [
          for (var day = 12; day < 25; day++)
            {
              'subuh': DateTime(2027, 5, day, 4, 15),
              'dzuhur': DateTime(2027, 5, day, 12, 18),
              'magrib': DateTime(2027, 5, day, 18, 53),
            },
        ],
        now: DateTime(2027, 5, 12, 8),
        reminders: {ExtraReminder.voluntaryFast, ExtraReminder.yearlyFasts},
        hijri: indonesia,
        otherHijri: other,
      ))
        (request.prayerKey, request.prayerTime.day),
    ];

    // Sunday 16 May is Arafah by Kemenag and Eid al-Adha in Makkah.
    expect(planned(), [
      (thursdayFastKey, 13),
      (arafahFastKey, 16),
      (mondayFastKey, 24),
    ]);
    expect(planned(other: const HijriCorrection()), [
      (thursdayFastKey, 13),
      (mondayFastKey, 24),
    ]);
  });

  group('on screen', () {
    const source = SettingsLocalDataSourceImpl();
    late Directory tempDir;
    late ProviderContainer container;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('hijri_saudi');
      Hive.init(tempDir.path);
      await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> live(
      WidgetTester tester, {
      bool inMakkah = true,
      HijriMonths months = HijriMonths.indonesia,
      int days = 0,
    }) => tester.runAsync(() async {
      await source.updateHijriMonths(months);
      await source.updateHijriDayAdjustment(days);
      await Hive.box<dynamic>(
        HiveService.locationBoxName,
      ).put('current', <String, dynamic>{
        'latitude': inMakkah ? 21.4225 : -6.9175,
        'longitude': inMakkah ? 39.8262 : 107.6191,
        'city': inMakkah ? 'Makkah' : 'Bandung',
        'country': inMakkah ? 'Arab Saudi' : 'Jawa Barat, Indonesia',
      });
    });

    Future<void> open(
      WidgetTester tester,
      Widget page, {
      required DateTime now,
      String language = 'id',
      Size size = const Size(400, 900),
      double textScale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      container = ProviderContainer(
        overrides: [clockProvider.overrideWithValue(() => now)],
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
            home: page,
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
    }

    final home = Scaffold(
      body: SingleChildScrollView(
        child: Consumer(
          builder: (context, ref, _) =>
              UpcomingEventCard(event: ref.watch(homeHijriEventProvider)),
        ),
      ),
    );
    final note = find.textContaining('Umm al-Qura)');

    testWidgets('Home names the date in Saudi Arabia under their own', (
      tester,
    ) async {
      await live(tester);
      for (final (day, own, there) in [
        (13, '3 hari lagi, Minggu, 16 Mei', 'Sabtu, 15 Mei'),
        (15, 'Besok, Minggu, 16 Mei', 'Sabtu, 15 Mei'),
        (16, 'Hari ini, Minggu, 16 Mei', 'Sabtu, 15 Mei'),
        (17, 'Hari ini, Senin, 17 Mei', 'Minggu, 16 Mei'),
      ]) {
        await open(tester, home, now: DateTime(2027, 5, day, 9));
        expect(find.text(own), findsOne);
        expect(find.text('Di Arab Saudi: $there (Umm al-Qura)'), findsOne);
      }
      // Their own calendar is not changed.
      expect(source.getSettings().hijriMonths, HijriMonths.indonesia);
    });

    testWidgets('and not to anybody else', (tester) async {
      final now = DateTime(2027, 5, 15, 9);
      await live(tester, inMakkah: false);
      await open(tester, home, now: now);
      expect(find.byType(UpcomingEventCard), findsOne);
      expect(find.text('Besok, Minggu, 16 Mei'), findsOne);
      expect(note, findsNothing, reason: 'back home');
      expect(container.read(otherHijriMonthsProvider), isNull);

      await live(tester, months: HijriMonths.ummAlQura);
      await open(tester, home, now: now);
      expect(find.text('Hari ini, Sabtu, 15 Mei'), findsOne);
      expect(note, findsNothing, reason: 'follows it already');
      expect(container.read(otherHijriMonthsProvider), isNull);

      await live(tester, days: -1);
      await open(tester, home, now: now);
      expect(note, findsNothing, reason: 'moved by hand');
      expect(container.read(otherHijriMonthsProvider), isNull);

      await live(tester);
      await open(tester, home, now: now);
      expect(note, findsOne);
      expect(container.read(otherHijriMonthsProvider), HijriMonths.ummAlQura);
    });

    testWidgets('the Hijri calendar names it at each such day', (tester) async {
      await live(tester);
      await open(
        tester,
        const HijriCalendarScreen(),
        now: DateTime(2027, 5, 10, 9),
        size: const Size(400, 1600),
      );
      expect(find.text('Di Arab Saudi: Sabtu, 15 Mei (Umm al-Qura)'), findsOne);
      expect(
        find.text('Di Arab Saudi: Minggu, 16 Mei (Umm al-Qura)'),
        findsOne,
      );

      await live(tester, inMakkah: false);
      await open(
        tester,
        const HijriCalendarScreen(),
        now: DateTime(2027, 5, 10, 9),
        size: const Size(400, 1600),
      );
      expect(find.textContaining('Minggu, 16 Mei 2027'), findsOne);
      expect(note, findsNothing);
    });

    testWidgets('it fits a small phone with the largest text', (tester) async {
      await live(tester);
      for (final language in ['id', 'en']) {
        for (final page in [home, const HijriCalendarScreen()]) {
          await open(
            tester,
            page,
            now: DateTime(2027, 5, 15, 9),
            language: language,
            size: const Size(320, 568),
            textScale: 1.5,
          );
          expect(tester.takeException(), isNull);
        }
      }
      await open(tester, home, now: DateTime(2027, 5, 15, 9), language: 'en');
      expect(
        find.text('In Saudi Arabia: Saturday, 15 May (Umm al-Qura)'),
        findsOne,
      );
    });
  });
}
