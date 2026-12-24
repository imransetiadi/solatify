import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/asmaul_husna/presentation/screens/asmaul_husna_screen.dart';
import 'package:solatify/features/dhikr/presentation/screens/dhikr_screen.dart';
import 'package:solatify/features/hijri_calendar/presentation/screens/hijri_calendar_screen.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/islamic_content/presentation/screens/islamic_content_screen.dart';
import 'package:solatify/features/islamic_tips/presentation/screens/islamic_tips_screen.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_guide/presentation/screens/prayer_guide_screen.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/month_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:solatify/features/qibla/presentation/screens/qibla_screen.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:solatify/features/quran/presentation/widgets/repeat_verses_dialog.dart';
import 'package:solatify/features/quran/presentation/widgets/sleep_timer_dialog.dart';
import 'package:solatify/features/settings/presentation/screens/adhan_recordings_screen.dart';
import 'package:solatify/features/settings/presentation/screens/notification_health_screen.dart';
import 'package:solatify/features/settings/presentation/screens/privacy_screen.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/settings/presentation/widgets/prayer_offset_dialog.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

import 'support/cut_texts.dart';

class _FakeAudio extends QuranAudioNotifier {
  _FakeAudio()
    : super.withoutPlayer(
        QuranAudioState(
          playingSurah: 2,
          playingSurahName: 'Al-Baqarah',
          playingVerse: 255,
          isPlaying: true,
          repeating: (first: 255, last: 286),
          stopsIn: 120,
        ),
      );
}

/// A page with something open over it.
class _Opened extends StatefulWidget {
  const _Opened(this.open);

  final void Function(BuildContext context) open;

  @override
  State<_Opened> createState() => _OpenedState();
}

class _OpenedState extends State<_Opened> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.open(context));
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// Every text has room on a small phone, with letters as wide as on Android.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const compass = EventChannel('solatify/compass');
  late Directory folder;
  late Surah surah;
  late TownSearch towns;

  setUpAll(() async {
    await loadPhoneFonts();
    surah = await BundledQuran().surah(2);
    towns = await BundledTowns().load();
  });

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('cut_texts');
    Hive.init(folder.path);
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranDetailBoxName,
      HiveService.quranBookmarksBoxName,
    ]) {
      await Hive.openBox<dynamic>(name);
    }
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
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });

  // Not the duas: their list shows only the first lines on purpose.
  final pages = <String, Widget Function()>{
    'Home': () => const HomeScreen(),
    'Schedule': () => const PrayerScheduleScreen(),
    'Schedule on a Ramadan Friday': () =>
        PrayerScheduleScreen(initialDate: DateTime(2027, 2, 19)),
    // The longest that the card can say, beside a city with a long name.
    'Schedule with another city': () =>
        PrayerScheduleScreen(initialDate: DateTime(2027, 6, 18)),
    'Month schedule': () => const MonthScheduleScreen(),
    'Settings': () => const SettingsScreen(),
    'Tracker': () => const TrackerScreen(),
    'Qibla': () => const QiblaScreen(),
    'Quran': () => const QuranHomeScreen(),
    'Reader': () => const SurahDetailScreen(surahId: 2),
    'Hijri calendar': () => const HijriCalendarScreen(),
    'Dhikr': () => const DhikrScreen(startTab: DhikrTab.morning),
    'Dhikr after the prayer': () =>
        const DhikrScreen(startTab: DhikrTab.afterPrayer),
    'Dhikr counter': () => const DhikrScreen(startTab: DhikrTab.tally),
    'Asmaul Husna': () => const AsmaulHusnaScreen(),
    'Islamic tips': () => const IslamicTipsScreen(),
    'Prayer guide': () => const PrayerGuideScreen(),
    'Notification health': () => const NotificationHealthScreen(),
    'Content': () => const IslamicContentScreen(),
    'Privacy': () => const PrivacyScreen(),
    'Adhan recordings': () => const AdhanRecordingsScreen(),
    'Onboarding': () => const OnboardingScreen(),
    'Correction of a prayer time': () => _Opened(
      (context) => showPrayerOffsetDialog(
        context: context,
        title: 'Koreksi Subuh',
        prayerKey: 'subuh',
        initialOffset: 3,
        standardTimes: {'subuh': DateTime(2026, 12, 22, 4)},
      ),
    ),
    'Cities': () => const _Opened(showManualLocationDialog),
    'Verses to repeat': () => _Opened(
      (context) => showDialog<void>(
        context: context,
        builder: (_) => const RepeatVersesDialog(
          initial: (first: 255, last: 286),
          totalVerses: 286,
        ),
      ),
    ),
    'Sleep timer': () => _Opened(
      (context) => showDialog<void>(
        context: context,
        builder: (_) => const SleepTimerDialog(stopsIn: 120),
      ),
    ),
    'More menu': () => Router.withConfig(config: goRouter),
  };
  // "12:09 PM" takes more room than "12:09".
  const pagesWithTimes = {
    'Home',
    'Schedule',
    'Schedule on a Ramadan Friday',
    'Schedule with another city',
    'Month schedule',
    'Settings',
    'Notification health',
    'Correction of a prayer time',
  };
  final looks = [
    for (final name in pages.keys)
      for (final uses24Hours in [
        true,
        if (pagesWithTimes.contains(name)) false,
      ])
        for (final language in ['id', 'en'])
          for (final textScale in [1.0, 1.5])
            (name, uses24Hours, language, textScale),
  ];

  for (final (name, uses24Hours, language, textScale) in looks) {
    final page = pages[name]!;
    testWidgets('$name, $language, text x$textScale, '
        '${uses24Hours ? 24 : 12} hours', (tester) async {
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = uses24Hours;
      await tester.runAsync(() async {
        await HiveService.saveSetting('language', language);
        if (name == 'Schedule with another city') {
          await HiveService.saveSetting('other_city', {
            'latitude': 53.6466,
            'longitude': -1.782,
            'city': 'Huddersfield and Kirklees',
            'country': 'England, United Kingdom',
            'timezone': 'Europe/London',
          });
          await HiveService.savePrayerOffsets({'subuh': 2});
        }
        await Hive.box<dynamic>(
          HiveService.quranBookmarksBoxName,
        ).put('last_read', {'surah': 2, 'verse': 1, 'surahName': 'Al-Baqarah'});
      });
      goRouter.go(AppRoutes.tracker);
      tester.view.physicalSize = const Size(360, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            surahDetailProvider.overrideWith(
              (ref, number) => Stream.value(surah),
            ),
            quranAudioProvider.overrideWith((ref) => _FakeAudio()),
            townSearchProvider.overrideWith((ref) => towns),
          ],
          child: MaterialApp(
            theme: phoneTheme(AppTheme.lightTheme),
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: page(),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await settle();
      if (name == 'More menu') {
        await tester.tap(find.text(language == 'en' ? 'More' : 'Lainnya').last);
        await settle();
      }
      expect(cutTexts(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
