import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:solatify/core/localization/app_localizations.dart';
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
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/get_started_screen.dart';
import 'package:solatify/features/mosque/presentation/screens/nearby_mosque_screen.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

/// The largest text the app allows (main.dart clamps the system setting to
/// 1.5x), in both languages and themes, on a small phone, a phone in
/// landscape and a tablet: every screen must lay out without overflow.
const double _maxAppTextScale = 1.5;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('large_text_layout_test');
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
    'Onboarding': () => const OnboardingScreen(),
    'Get started': () => const GetStartedScreen(),
    'Mosque': () => const NearbyMosqueScreen(),
    'Islamic content': () => const IslamicContentScreen(),
    'Surah': () => const SurahDetailScreen(surahId: 1),
  };

  // A small phone, a phone on its side and a tablet.
  const sizes = {
    'small phone': Size(320, 640),
    'landscape': Size(740, 360),
    'tablet': Size(1024, 1366),
  };

  for (final language in ['id', 'en'])
    for (final dark in [false, true])
      for (final size in sizes.entries)
        for (final entry in screens.entries) {
          testWidgets('${entry.key} fits at the largest text size '
              '($language, ${dark ? 'dark' : 'light'}, ${size.key})', (
            tester,
          ) async {
            await tester.runAsync(
              () => Hive.box<dynamic>(
                HiveService.settingsBoxName,
              ).put('language', language),
            );
            tester.view.physicalSize = size.value;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              ProviderScope(
                child: MaterialApp(
                  // The app's own localisations, so English really is English
                  // (without them AppLocalizations.of falls back to Indonesian).
                  locale: Locale(language),
                  supportedLocales: AppLocalizations.supportedLocales,
                  localizationsDelegates: const [
                    AppLocalizations.delegate,
                    GlobalMaterialLocalizations.delegate,
                    GlobalWidgetsLocalizations.delegate,
                    GlobalCupertinoLocalizations.delegate,
                  ],
                  theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: const TextScaler.linear(_maxAppTextScale),
                    ),
                    child: child!,
                  ),
                  home: entry.value(),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));

            expect(tester.takeException(), isNull);
          });
        }
}
