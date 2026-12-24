import 'dart:io';

import 'package:adhan/adhan.dart' show HighLatitudeRule;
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
import 'package:solatify/features/prayer_schedule/data/prayer_calculation_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/prayer_times_state_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/calculate_prayer_times.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// From Isha until midnight the next prayer is tomorrow's Fajr, whose time is
/// not the one in today's schedule.
void main() {
  tzdata.initializeTimeZones();
  final london = tz.getLocation('Europe/London');
  late Directory tempDir;
  late DateTime now;

  setUp(() async {
    await initializeDateFormatting();
    tempDir = Directory.systemTemp.createTempSync('home_after_isha_test');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>(HiveService.settingsBoxName);
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
    await Hive.openBox<dynamic>(HiveService.trackerBoxName);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> openHome(WidgetTester tester, {String language = 'id'}) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          calculatePrayerTimesUseCaseProvider.overrideWithValue(
            _London(() => now),
          ),
        ],
        child: MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('id'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  // The clocks go back in the night of 24 to 25 October 2026: Fajr moves from
  // 05:48 to 04:49.
  testWidgets('Home shows the time of the Fajr of tomorrow', (tester) async {
    now = tz.TZDateTime(london, 2026, 10, 24, 22);
    await openHome(tester);

    expect(find.text('05:48'), findsNothing);
    // On the card and in the list.
    expect(find.text('04:49'), findsNWidgets(2));
    expect(find.text('07:49:00'), findsOneWidget);
    expect(find.bySemanticsLabel('Subuh, 04:49, Besok'), findsOneWidget);
    expect(find.text('Berikutnya'), findsNothing);
  });

  testWidgets('and says so in English', (tester) async {
    now = tz.TZDateTime(london, 2026, 10, 24, 22);
    await openHome(tester, language: 'en');
    expect(find.bySemanticsLabel('Fajr, 04:49, Tomorrow'), findsOneWidget);
  });

  testWidgets('before Isha and after midnight nothing is of tomorrow', (
    tester,
  ) async {
    now = tz.TZDateTime(london, 2026, 10, 24, 16);
    await openHome(tester);
    expect(find.bySemanticsLabel('Subuh, 05:48'), findsOneWidget);
    expect(find.text('Berikutnya'), findsOneWidget);
    expect(find.text('Besok'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    now = tz.TZDateTime(london, 2026, 10, 25, 3);
    await openHome(tester);
    expect(find.bySemanticsLabel('Subuh, 04:49, Berikutnya'), findsOneWidget);
    expect(find.text('Besok'), findsNothing);
  });
}

class _London extends CalculatePrayerTimes {
  const _London(this.clock);

  final DateTime Function() clock;

  @override
  PrayerTimesStateEntity execute({
    required double latitude,
    required double longitude,
    required String country,
    String? timezoneName,
    required String method,
    required Map<String, int> offsets,
    AsrMadhab asrMadhab = AsrMadhab.standard,
    HighLatitudeRule highLatitudeRule = HighLatitudeRule.middle_of_the_night,
  }) {
    Map<String, DateTime> on(int daysLater) =>
        PrayerCalculationService.calculatePrayerTimes(
          latitude: 51.5,
          longitude: -0.12,
          date: PrayerCalculationService.cityNoon(
            'Europe/London',
            clock(),
            daysLater,
          ),
          method: 'MWL',
          timezoneName: 'Europe/London',
        );
    return PrayerTimesStateEntity(todayTimes: on(0), tomorrowTimes: on(1));
  }
}
