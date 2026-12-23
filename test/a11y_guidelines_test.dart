import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/islamic_tips/presentation/screens/islamic_tips_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/get_started_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_guide/presentation/screens/prayer_guide_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/month_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/qibla/presentation/screens/qibla_screen.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/settings/presentation/screens/notification_health_screen.dart';
import 'package:solatify/features/settings/presentation/screens/adhan_recordings_screen.dart';
import 'package:solatify/features/settings/presentation/screens/privacy_screen.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/tracker/domain/entities/weekly_stats_entity.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_heatmap_card.dart';

import 'support/contrast.dart';
import 'support/spoken.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const compass = EventChannel('solatify/compass');
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('a11y_guidelines_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranIndexBoxName,
      HiveService.quranDetailBoxName,
      HiveService.quranBookmarksBoxName,
    ]) {
      await Hive.openBox<dynamic>(name);
    }

    // The qibla page listens to the compass of the phone.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          compass,
          MockStreamHandler.inline(
            onListen: (_, events) =>
                events.error(code: 'unavailable', message: 'No compass'),
          ),
        );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(compass, null);
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  final screens = <String, Widget Function()>{
    'Home': () => const HomeScreen(),
    'Schedule': () => const PrayerScheduleScreen(),
    'Schedule on a Ramadan Friday': () =>
        PrayerScheduleScreen(initialDate: DateTime(2027, 2, 19)),
    'Month schedule': () => const MonthScheduleScreen(),
    'Settings': () => const SettingsScreen(),
    'Tracker': () => const TrackerScreen(),
    'Qibla': () => const QiblaScreen(),
    'Quran': () => const QuranHomeScreen(),
    'Hijri calendar': () => const HijriCalendarScreen(),
    'Dhikr': () => const DhikrScreen(startTab: DhikrTab.morning),
    'Dhikr after the prayer': () =>
        const DhikrScreen(startTab: DhikrTab.afterPrayer),
    'Dhikr counter': () => const DhikrScreen(startTab: DhikrTab.tally),
    'Duas': () => const DuasScreen(),
    'Asmaul Husna': () => const AsmaulHusnaScreen(),
    'Islamic tips': () => const IslamicTipsScreen(),
    'Prayer guide': () => const PrayerGuideScreen(),
    'Notification health': () => const NotificationHealthScreen(),
    'Content': () => const IslamicContentScreen(),
    'Privacy': () => const PrivacyScreen(),
    'Adhan recordings': () => const AdhanRecordingsScreen(),
    'Get started': () => const GetStartedScreen(),
    'Onboarding': () => const OnboardingScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key}: every tap target is labelled and 48dp', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: AppTheme.lightTheme, home: entry.value()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Screen readers need a name for everything tappable, and Material's
      // 48dp minimum (which also covers Apple's 44pt) keeps taps reliable.
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    });

    testWidgets('${entry.key}: nothing is read twice, buttons can be pressed', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      // Tall, because lists build only what is near the screen.
      tester.view.physicalSize = const Size(400, 3400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(theme: AppTheme.lightTheme, home: entry.value()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(spokenFaults(tester), isEmpty);
      semantics.dispose();
    });

    for (final (themeName, theme) in [
      ('light', AppTheme.lightTheme),
      ('dark', AppTheme.darkTheme),
    ]) {
      testWidgets('${entry.key}, $themeName: text stands out from its back', (
        tester,
      ) async {
        // Tall, because only text on the screen is measured.
        tester.view.physicalSize = const Size(400, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(theme: theme, home: entry.value()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        expect(await faintTexts(tester), isEmpty);
      });
    }
  }

  for (final (themeName, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    testWidgets('More menu, $themeName: the row of the open page is readable', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      goRouter.go(AppRoutes.tracker);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(theme: theme, routerConfig: goRouter),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Lainnya'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Catat salat harian & streak'), findsOneWidget);
      expect(
        await faintTexts(tester, within: find.byType(BottomSheet)),
        isEmpty,
      );
    });

    testWidgets('Tracker calendar, $themeName: chosen days are readable', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // The greener the day, the harder it is to read what is on it.
      for (final progress in [0.0, 0.5, 1.0]) {
        final day = DateTime(2026, 12, 10);
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: TrackerHeatmapCard(
                weeklyStatsAsync: AsyncData(
                  WeeklyStatsEntity(
                    completionRates: const {},
                    totalDone: 1,
                    heatmap: [
                      for (var i = 0; i < 14; i++)
                        TrackerHeatmapDayEntity(
                          date: day.add(Duration(days: i)),
                          progress: progress,
                        ),
                    ],
                  ),
                ),
                selectedDate: day,
                onSelectDate: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('10'), findsOneWidget);
        expect(await faintTexts(tester), isEmpty, reason: '$progress');
      }
    });

    testWidgets('Material parts, $themeName: readable while in use', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  // Room above: the label climbs onto the field's edge.
                  const SizedBox(height: 60),
                  const TextField(
                    decoration: InputDecoration(
                      labelText: 'Nomor ayat',
                      helperText: '1-286',
                    ),
                  ),
                  TextButton(
                    onPressed: () => showTimePicker(
                      context: context,
                      initialTime: const TimeOfDay(hour: 5, minute: 30),
                    ),
                    child: const Text('Jam'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(await faintTexts(tester), isEmpty);

      await tester.tap(find.text('Jam'));
      await tester.pumpAndSettle();
      expect(
        await faintTexts(tester, within: find.byType(TimePickerDialog)),
        isEmpty,
      );
    });
  }
}
