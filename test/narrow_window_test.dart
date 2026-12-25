import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

import 'support/cut_texts.dart';

/// A third of a tablet or of an unfolded phone. Android goes down to 220.
void main() {
  late Surah surah;
  setUpAll(() async {
    await loadPhoneFonts();
    surah = await BundledQuran().surah(112);
  });

  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranDetailBoxName,
      HiveService.quranBookmarksBoxName,
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
    await HiveService.saveSetting('owed_prayers', {'subuh': 12});
  });
  tearDown(Hive.close);

  final pages = <String, Widget>{
    'schedule': const PrayerScheduleScreen(),
    'tracker': const TrackerScreen(),
    'reader': const SurahDetailScreen(surahId: 112),
  };
  for (final MapEntry(key: name, value: page) in pages.entries) {
    for (final textScale in [1.0, 1.5]) {
      testWidgets('$name, text x$textScale', (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final width in [220.0, 240.0]) {
          tester.view.physicalSize = Size(width, 5000);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                surahDetailProvider.overrideWith(
                  (ref, number) => Stream.value(surah),
                ),
              ],
              child: MaterialApp(
                theme: phoneTheme(AppTheme.lightTheme),
                locale: const Locale('id'),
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
                home: page,
              ),
            ),
          );
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull, reason: '$width');
          final last = switch (name) {
            'schedule' => find.text('Ubah'),
            'tracker' => find.text('Sudah qadha 1'),
            _ => find.byTooltip('Bagikan ayat').first,
          };
          expect(tester.getRect(last).right, lessThan(width));
        }
      });
    }
  }
}
