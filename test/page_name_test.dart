import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';

import 'support/spoken.dart';

/// TalkBack says the name of a page when it opens. Without one it goes to the
/// first button in silence.
void main() {
  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    for (final name in [
      'settings',
      'prayer_tracker',
      'location_cache',
      'quran_bookmarks',
      'quran_detail_cache',
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
  });

  tearDown(Hive.close);

  Future<void> open(
    WidgetTester tester,
    Widget page, {
    String language = 'id',
  }) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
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
          home: page,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  for (final (page, indonesian, english)
      in [
            (const HomeScreen(), 'Solatify', 'Solatify'),
            (const PrayerScheduleScreen(), 'Jadwal Salat', 'Prayer Schedule'),
            (const SettingsScreen(), 'Pengaturan', 'Settings'),
            (const HijriCalendarScreen(), 'Kalender Hijriah', 'Hijri Calendar'),
            (const QuranHomeScreen(), "Al-Qur'an", "Al-Qur'an"),
            (const IslamicContentScreen(), 'Konten Islami', 'Islamic Content'),
            (const OnboardingScreen(), 'Solatify', 'Solatify'),
          ]
          as List<(Widget, String, String)>) {
    for (final (language, name) in [('id', indonesian), ('en', english)]) {
      testWidgets('${page.runtimeType} opens as "$name" ($language)', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await open(tester, page, language: language);

        expect(announcedName(tester), name);
        semantics.dispose();
      });
    }
  }

  testWidgets('the iPhone goes to the first text by itself', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final semantics = tester.ensureSemantics();
    await open(tester, const PrayerScheduleScreen());

    expect(announcedName(tester), isEmpty);
    expect(
      tester.getSemantics(find.text('Jadwal Salat')),
      isSemantics(label: 'Jadwal Salat', isHeader: true, namesRoute: false),
    );
    semantics.dispose();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the place on Home says what a tap does, not how to tap', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, const HomeScreen());

    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('^Lokasi: [^.]+\$'))),
      isSemantics(isButton: true, hasTapAction: true, hint: 'Ubah Lokasi'),
    );
    semantics.dispose();
  });
}
