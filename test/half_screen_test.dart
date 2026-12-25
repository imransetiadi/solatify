import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/widgets/quran_mini_player.dart';

import 'support/cut_texts.dart';

/// The bars below a page in half a split screen, where every line counts.
void main() {
  setUpAll(loadPhoneFonts);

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
  });
  tearDown(Hive.close);

  Future<void> open(
    WidgetTester tester,
    Size size, {
    required String language,
    required double textScale,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    goRouter.go(AppRoutes.islamicTips);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          quranAudioProvider.overrideWith(
            (_) => QuranAudioNotifier.withoutPlayer(
              QuranAudioState(
                playingSurah: 67,
                playingSurahName: 'Al-Mulk',
                playingVerse: 2,
              ),
            ),
          ),
        ],
        child: MaterialApp.router(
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
          routerConfig: goRouter,
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  const names = {
    'id': ['Beranda', 'Jadwal', "Qur'an", 'Konten', 'Lainnya'],
    'en': ['Home', 'Schedule', "Qur'an", 'Content', 'More'],
  };

  for (final MapEntry(key: language, value: labels) in names.entries) {
    testWidgets('the names in the bottom bar stay whole ($language)', (
      tester,
    ) async {
      for (final width in [220.0, 256.0, 320.0, 360.0, 412.0]) {
        for (final textScale in [1.0, 1.3, 1.5]) {
          await open(
            tester,
            Size(width, 640),
            language: language,
            textScale: textScale,
          );
          final bar = find.byType(NavigationBar);
          for (final label in labels) {
            final text = find.descendant(of: bar, matching: find.text(label));
            final paragraph = tester.renderObject<RenderParagraph>(
              find.descendant(of: text, matching: find.byType(RichText)),
            );
            final reason = '$label, $width, x$textScale';
            // One line, as wide as it wants to be.
            expect(
              paragraph.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(paragraph.constraints.maxWidth),
              reason: reason,
            );
            // Not smaller than it has to be.
            if (width >= 360) {
              expect(paragraph.text.style!.fontSize, 11.5, reason: reason);
            }
          }
          expect(tester.takeException(), isNull);
        }
      }
    });
  }

  testWidgets('the small player is slim in half a screen', (tester) async {
    double height() => tester.getSize(find.byType(QuranMiniPlayer)).height;
    await open(tester, const Size(360, 640), language: 'id', textScale: 1);
    expect(height(), greaterThan(70));
    for (final size in const [Size(360, 315), Size(320, 280), Size(256, 320)]) {
      await open(tester, size, language: 'id', textScale: 1);
      expect(height(), lessThan(60), reason: '$size');
      expect(find.text('QS. Al-Mulk'), findsOneWidget);
      expect(cutTexts(tester), isNot(contains('QS. Al-Mulk')));
      expect(find.byTooltip('Putar'), findsOneWidget);
      expect(find.byTooltip('Hentikan murotal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
