import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

import 'support/cut_texts.dart';

class _FakeAudio extends QuranAudioNotifier {
  _FakeAudio() : super.withoutPlayer(QuranAudioState());

  void recite(int verse) => state = QuranAudioState(
    playingSurah: 2,
    playingSurahName: 'Al-Baqarah',
    playingVerse: verse,
    isPlaying: true,
  );
}

const _upright = Size(360, 640);
const _sideways = Size(640, 360);

/// The reader on a phone that is turned, with the fonts of a phone: how long
/// a line is decides what is seen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Surah surah;
  setUpAll(() async {
    await loadPhoneFonts();
    surah = await BundledQuran().surah(2);
  });

  Future<_FakeAudio> open(WidgetTester tester, Size size, int verse) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);
    final audio = _FakeAudio();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahDetailProvider.overrideWith((ref, _) => Stream.value(surah)),
          quranAudioProvider.overrideWith((_) => audio),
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
          home: SurahDetailScreen(surahId: 2, initialScrollVerse: verse),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return audio;
  }

  final list = find.byType(CustomScrollView);

  Rect arabicOf(WidgetTester tester, int verse) => tester.getRect(
    find.text(surah.verses![verse - 1].arabic, skipOffstage: false),
  );

  Rect translationOf(WidgetTester tester, int verse) => tester.getRect(
    find.textContaining(
      surah.verses![verse - 1].translation,
      findRichText: true,
      skipOffstage: false,
    ),
  );

  /// How much of the text of [verse] is above the list.
  double read(WidgetTester tester, int verse) {
    final top = tester.getTopLeft(list).dy;
    final arabic = arabicOf(tester, verse);
    final end = translationOf(tester, verse).bottom;
    return (top - arabic.top) / (end - arabic.top);
  }

  for (final (name, size) in [
    ('a small phone', const Size(568, 320)),
    ('a phone', _sideways),
    ('a long phone', const Size(800, 360)),
  ]) {
    testWidgets('on $name on its side the recited text can be read', (
      tester,
    ) async {
      final audio = await open(tester, size, 250);
      for (var verse = 250; verse <= 270; verse++) {
        audio.recite(verse);
        await tester.pumpAndSettle();
        final top = tester.getTopLeft(list).dy;
        final panel = tester
            .getTopLeft(
              find.ancestor(
                of: find.byTooltip('Hentikan'),
                matching: find.byType(Row),
              ),
            )
            .dy;
        final arabic = arabicOf(tester, verse);
        expect(arabic.top, greaterThanOrEqualTo(top - 0.5), reason: '$verse');
        // Two lines of Arabic, or one on the smallest phone.
        final lines = size.height < 360 ? 1 : 2;
        const line = 28 * 2.0;
        expect(
          panel - arabic.top,
          greaterThanOrEqualTo((lines * line).clamp(0, arabic.height)),
          reason: '$verse',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final (name, before, after) in [
    ('onto its side', _upright, _sideways),
    ('upright', _sideways, _upright),
  ]) {
    testWidgets('turning the phone $name keeps the line', (tester) async {
      for (final verse in [20, 102, 177, 255]) {
        await open(tester, before, verse);
        for (final share in [0.2, 0.5, 0.8]) {
          final height =
              translationOf(tester, verse).bottom - arabicOf(tester, verse).top;
          final position = tester
              .state<ScrollableState>(
                find.descendant(of: list, matching: find.byType(Scrollable)),
              )
              .position;
          position.jumpTo(
            position.pixels + (share - read(tester, verse)) * height,
          );
          await tester.pumpAndSettle();
          expect(read(tester, verse), moreOrLessEquals(share, epsilon: 0.01));

          tester.view.physicalSize = after;
          await tester.pumpAndSettle();
          expect(
            read(tester, verse),
            moreOrLessEquals(share, epsilon: 0.05),
            reason: '$verse, $share',
          );

          tester.view.physicalSize = before;
          await tester.pumpAndSettle();
          expect(
            read(tester, verse),
            moreOrLessEquals(share, epsilon: 0.02),
            reason: '$verse, $share, there and back',
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'a window that is made narrower little by little keeps the line',
    (tester) async {
      await open(tester, const Size(900, 500), 102);
      await tester.drag(list, const Offset(0, -260));
      await tester.pumpAndSettle();
      final share = read(tester, 102);
      expect(share, inInclusiveRange(0.1, 0.9));

      for (var width = 890.0; width >= 360; width -= 10) {
        tester.view.physicalSize = Size(width, 500);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(read(tester, 102), moreOrLessEquals(share, epsilon: 0.05));
    },
  );

  testWidgets('turning the phone keeps the recited verse in sight', (
    tester,
  ) async {
    final audio = await open(tester, _upright, 100);
    for (var verse = 100; verse <= 103; verse++) {
      audio.recite(verse);
      await tester.pumpAndSettle();
    }
    for (final size in [_sideways, _upright, _sideways]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final top = tester.getTopLeft(list).dy;
      expect(arabicOf(tester, 103).top, inInclusiveRange(top - 0.5, top + 100));
    }
    audio.recite(104);
    await tester.pumpAndSettle();
    expect(
      arabicOf(tester, 104).top,
      greaterThanOrEqualTo(tester.getTopLeft(list).dy - 0.5),
    );
  });
}
