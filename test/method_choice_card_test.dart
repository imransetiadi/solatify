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
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_choice_card.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The mosques of the United Kingdom follow different timetables: the app
/// shows what two methods make of the day and leaves the choice to the user.
void main() {
  tzdata.initializeTimeZones();
  const source = SettingsLocalDataSourceImpl();
  late Directory tempDir;
  late DateTime now;

  setUp(() async {
    await initializeDateFormatting();
    tempDir = Directory.systemTemp.createTempSync('method_choice_card');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
    await Hive.openBox<dynamic>(HiveService.trackerBoxName);
    now = tz.TZDateTime(tz.getLocation('Europe/London'), 2026, 12, 24, 15);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    Widget screen = const PrayerScheduleScreen(),
    String country = 'Britania Raya',
    String method = 'Kemenag',
    String language = 'id',
    Size size = const Size(400, 3000),
    double textScale = 1,
  }) async {
    await tester.runAsync(() async {
      await Hive.box<dynamic>(
        HiveService.settingsBoxName,
      ).put('calculation_method', method);
      await Hive.box<dynamic>(HiveService.locationBoxName).put('current', {
        'latitude': 51.5074,
        'longitude': -0.1278,
        'city': 'London',
        'country': country,
      });
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clockProvider.overrideWithValue(() => now)],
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

  Future<void> answer(WidgetTester tester, String label) async {
    await tester.runAsync(() async {
      await tester.tap(find.text(label));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  final card = find.byType(MethodChoiceCard);

  testWidgets('both methods with the times of the day, none preferred', (
    tester,
  ) async {
    await open(tester, country: 'England, Britania Raya');
    expect(
      find.text('Masjid di Britania Raya memakai jadwal yang berbeda-beda'),
      findsOneWidget,
    );
    expect(find.text('Moonsighting Committee'), findsOneWidget);
    expect(find.text('Subuh 06:24, Isya 17:33'), findsOneWidget);
    expect(find.text('Muslim World League'), findsOneWidget);
    expect(find.text('Subuh 06:01, Isya 17:53'), findsOneWidget);
    expect(find.text('Tetap Kemenag RI'), findsOneWidget);
    expect(source.getSettings().calculationMethod, 'Kemenag');

    await answer(tester, 'Moonsighting Committee');
    expect(card, findsNothing);
    expect(source.getSettings().calculationMethod, 'MoonsightingCommittee');
    expect(find.text('06:24'), findsOneWidget);
  });

  testWidgets('keeping the present method is an answer too', (tester) async {
    await open(tester, language: 'en', country: 'United Kingdom');
    expect(
      find.text('Mosques in the United Kingdom use different times'),
      findsOneWidget,
    );
    await answer(tester, 'Keep Kemenag RI');
    expect(card, findsNothing);
    expect(source.getSettings().calculationMethod, 'Kemenag');

    // Also on Home, and after the app is started again.
    await open(tester, country: 'United Kingdom', screen: const HomeScreen());
    expect(card, findsNothing);
  });

  testWidgets('no question for who uses one of them, nor in other countries', (
    tester,
  ) async {
    await open(tester, method: 'MWL');
    expect(card, findsNothing);
    await open(tester, country: 'Prancis');
    expect(card, findsNothing);
    expect(find.text('Pakai'), findsOneWidget);
  });

  testWidgets('the setup asks before the summary, on a small phone too', (
    tester,
  ) async {
    await open(
      tester,
      screen: const OnboardingScreen(),
      size: const Size(360, 592),
    );
    for (final button in ['LANJUT', 'Lewati', 'Lewati dahulu']) {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
    }
    expect(
      find
          .text('Masjid di Britania Raya memakai jadwal yang berbeda-beda')
          .hitTestable(),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Muslim World League'));
    await tester.pumpAndSettle();
    await answer(tester, 'Muslim World League');
    expect(card, findsNothing);
    // The summary names it.
    expect(find.text('Muslim World League'), findsOneWidget);
  });

  for (final screen in const [PrayerScheduleScreen(), HomeScreen()]) {
    for (final language in ['id', 'en']) {
      testWidgets('it fits at the largest text ($screen, $language)', (
        tester,
      ) async {
        await open(
          tester,
          screen: screen,
          language: language,
          size: const Size(320, 3000),
          textScale: 1.5,
        );
        expect(card, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
