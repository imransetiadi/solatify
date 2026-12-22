import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/duas/presentation/screens/duas_screen.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/islamic_tips/presentation/screens/islamic_tips_screen.dart';
import 'package:solatify/features/prayer_guide/presentation/screens/prayer_guide_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/qibla/presentation/screens/qibla_screen.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/settings/presentation/screens/notification_health_screen.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('a11y_guidelines_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    // The prayer-schedule cache box stays closed: Home writes today's
    // schedule into it, and that real file write never finishes under the
    // widget test's fake clock, which would hang Hive.close() in tearDown.
    // The cache does not affect layout.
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
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  final screens = <String, Widget Function()>{
    'Home': () => const HomeScreen(),
    'Schedule': () => const PrayerScheduleScreen(),
    'Schedule on a Ramadan Friday': () =>
        PrayerScheduleScreen(initialDate: DateTime(2027, 2, 19)),
    'Settings': () => const SettingsScreen(),
    'Tracker': () => const TrackerScreen(),
    'Qibla': () => const QiblaScreen(),
    'Quran': () => const QuranHomeScreen(),
    'Hijri calendar': () => const HijriCalendarScreen(),
    'Dhikr': () => const DhikrScreen(startWithEvening: false),
    'Duas': () => const DuasScreen(),
    'Asmaul Husna': () => const AsmaulHusnaScreen(),
    'Islamic tips': () => const IslamicTipsScreen(),
    'Prayer guide': () => const PrayerGuideScreen(),
    'Notification health': () => const NotificationHealthScreen(),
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
  }
}
