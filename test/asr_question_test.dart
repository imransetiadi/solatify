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
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/services/asr_school_question.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/asr_question_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_suggestion_card.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// In Pakistan, India, Bangladesh and Afghanistan most timetables have the
/// Hanafi Asr, 39 to 82 minutes after the standard one the app starts with.
void main() {
  tzdata.initializeTimeZones();

  test('the countries where it is asked', () {
    for (final country in [
      'Pakistan',
      'Mumbai, India',
      'Bangladesh',
      'Afghanistan',
      'Kabul, Afganistan',
    ]) {
      expect(asksWhenAsrBegins(country), isTrue, reason: country);
    }
    for (final country in [
      'Indonesia',
      'Malaysia',
      'Turkey',
      'United Kingdom',
      'Sri Lanka',
      '',
    ]) {
      expect(asksWhenAsrBegins(country), isFalse, reason: country);
    }
  });

  // Jamia Uloom-ul-Islamia Banuri Town (banuri.edu.pk/namaz-times) for Karachi
  // and Lahore, Ajker Patrika (ajkerpatrika.com) for Dhaka, read in 2026.
  test('with the Hanafi Asr the method of Karachi follows the timetables', () {
    const karachi = (24.8607, 67.0011, 'Asia/Karachi');
    const lahore = (31.5497, 74.3436, 'Asia/Karachi');
    const dhaka = (23.8103, 90.4125, 'Asia/Dhaka');
    const keys = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];
    for (final (place, month, day, times) in [
      (karachi, 1, 15, '05:58 12:41 16:28 18:04 19:24'),
      (karachi, 3, 15, '05:25 12:41 17:00 18:41 19:56'),
      (karachi, 6, 15, '04:13 12:32 17:15 19:23 20:52'),
      (karachi, 9, 15, '05:01 12:27 16:53 18:36 19:52'),
      (karachi, 12, 15, '05:47 12:27 16:09 17:45 19:06'),
      (lahore, 1, 15, '05:37 12:12 15:44 17:22 18:47'),
      (lahore, 6, 15, '03:18 12:03 16:59 19:09 20:48'),
      (lahore, 12, 15, '05:27 11:58 15:24 17:01 18:28'),
      (dhaka, 3, 20, '04:47 12:07 16:28 18:12 19:25'),
      (dhaka, 6, 20, '03:44 12:01 16:40 18:51 20:16'),
      (dhaka, 9, 23, '04:32 11:52 16:12 17:55 19:09'),
      (dhaka, 12, 20, '05:15 11:57 15:40 17:17 18:37'),
    ]) {
      final (latitude, longitude, zone) = place;
      Map<String, DateTime> under(AsrMadhab school) =>
          PrayerCalculationService.calculatePrayerTimes(
            latitude: latitude,
            longitude: longitude,
            date: DateTime(2026, month, day),
            method: 'Karachi',
            asrMadhab: school,
            timezoneName: zone,
          );
      int minute(DateTime time) {
        final local = tz.TZDateTime.from(time, tz.getLocation(zone));
        return local.hour * 60 + local.minute;
      }

      final printed = [
        for (final time in times.split(' '))
          int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3)),
      ];
      final hanafi = under(AsrMadhab.hanafi);
      for (final (i, key) in keys.indexed) {
        expect(
          minute(hanafi[key]!),
          closeTo(printed[i], 3),
          reason: '$key in $zone on $day/$month',
        );
      }
      expect(
        printed[2] - minute(under(AsrMadhab.standard)['ashar']!),
        inInclusiveRange(39, 82),
      );
    }
  });

  group('on screen', () {
    const source = SettingsLocalDataSourceImpl();
    late Directory tempDir;
    late Box<dynamic> box;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('asr_question');
      Hive.init(tempDir.path);
      box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
      await Hive.openBox<dynamic>(HiveService.trackerBoxName);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> live(
      String city,
      String country,
      double latitude,
      double longitude,
    ) => Hive.box<dynamic>(HiveService.locationBoxName).put(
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
      Widget screen = const PrayerScheduleScreen(),
      String language = 'id',
      Size size = const Size(400, 3000),
      double textScale = 1,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(
              () =>
                  tz.TZDateTime(tz.getLocation('Asia/Karachi'), 2026, 12, 1, 9),
            ),
          ],
          child: MaterialApp(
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
            home: screen,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(text));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    final question = find.byType(AsrQuestionCard);

    testWidgets('it comes after the method, and a tap answers it for good', (
      tester,
    ) async {
      await tester.runAsync(
        () => live('Karachi', 'Pakistan', 24.8607, 67.0011),
      );
      await open(tester);
      expect(find.byType(MethodSuggestionCard), findsOneWidget);
      expect(question, findsNothing);

      await tap(tester, 'Pakai');
      expect(question, findsOneWidget);
      expect(find.text('Kapan Ashar dimulai di masjidmu?'), findsOneWidget);
      expect(find.text('Ashar 15:22'), findsOneWidget);
      expect(find.text('Ashar 16:06'), findsOneWidget);
      // Asked, not decided.
      expect(find.text('15:22'), findsOneWidget);
      expect(source.getSettings().asrMadhab, 'standard');

      await tap(tester, 'Ashar 16:06');
      expect(question, findsNothing);
      expect(find.text('16:06'), findsOneWidget);
      expect(source.getSettings().asrMadhab, 'hanafi');

      await open(tester);
      expect(question, findsNothing);
    });

    testWidgets('a double tap on the offer does not answer it unread', (
      tester,
    ) async {
      await tester.runAsync(
        () => live('Karachi', 'Pakistan', 24.8607, 67.0011),
      );
      await open(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('Pakai'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump(const Duration(milliseconds: 150));
      expect(question, findsOneWidget);
      await tester.tap(find.text('Ashar 15:22'));
      await tester.pump(const Duration(seconds: 1));
      expect(question, findsOneWidget);
      expect(source.getSettings().asrMadhabChosen, isFalse);
    });

    testWidgets('the standard Asr is an answer too', (tester) async {
      await tester.runAsync(() async {
        await live('Kozhikode', 'India', 11.2588, 75.7804);
        await box.put('calculation_method', 'Karachi');
      });
      await open(tester);
      expect(question, findsOneWidget);
      expect(source.getSettings().asrMadhabChosen, isFalse);

      await tester.runAsync(() async {
        await tester.tap(find.textContaining('Syafi\'i'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(question, findsNothing);
      expect(source.getSettings().asrMadhab, 'standard');
      expect(source.getSettings().asrMadhabChosen, isTrue);

      await open(tester);
      expect(question, findsNothing);
    });

    testWidgets('nobody else is asked', (tester) async {
      for (final (city, country, latitude, longitude) in [
        ('Bandung', 'Indonesia', -6.9, 107.6),
        ('Istanbul', 'Turkey', 41.0, 28.97),
      ]) {
        await tester.runAsync(() async {
          await live(city, country, latitude, longitude);
          await box.put('method_suggestion_dismissed', true);
        });
        await open(tester);
        expect(question, findsNothing, reason: city);
      }
    });

    testWidgets('on Home as well, in English and with large letters', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await live('Dhaka', 'Bangladesh', 23.8103, 90.4125);
        await box.put('calculation_method', 'Karachi');
      });
      await open(
        tester,
        screen: const HomeScreen(),
        language: 'en',
        size: const Size(320, 4000),
        textScale: 2,
      );
      expect(question, findsOneWidget);
      expect(find.text('When does Asr begin at your mosque?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the setup asks it and shows the answer', (tester) async {
      await tester.runAsync(() => live('Lahore', 'Pakistan', 31.5497, 74.3436));
      await open(
        tester,
        screen: const OnboardingScreen(),
        // 360 x 640 without the bars of Android.
        size: const Size(360, 592),
      );
      for (final button in ['LANJUT', 'Lewati', 'Lewati dahulu']) {
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
      }
      expect(question, findsNothing);
      await tap(tester, 'Pakai');
      expect(question, findsOneWidget);

      await tester.ensureVisible(find.text('Hanafi'));
      await tap(tester, 'Hanafi');
      expect(question, findsNothing);
      expect(find.text('Perhitungan Ashar'), findsOneWidget);
      expect(source.getSettings().asrMadhab, 'hanafi');
    });
  });
}
