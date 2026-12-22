import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The real text: verses of one line next to verses of a whole page.
  final surahs = <int, Surah>{};
  setUpAll(() async {
    final bundled = BundledQuran();
    for (final number in [2, 18, 112]) {
      surahs[number] = await bundled.surah(number);
    }
  });

  Future<void> open(WidgetTester tester, int surah, {int? verse}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahDetailProvider.overrideWith((ref, number) => surahs[number]!),
        ],
        child: MaterialApp(
          locale: const Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SurahDetailScreen(surahId: surah, initialScrollVerse: verse),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Distance from the top of the list to the number badge of [verse].
  double topOf(WidgetTester tester, int verse) =>
      tester.getTopLeft(find.text('$verse')).dy -
      tester.getTopLeft(find.byType(CustomScrollView)).dy;

  for (final (surah, verse) in [(2, 255), (2, 286), (2, 2), (18, 50)]) {
    testWidgets('$surah:$verse opens at verse $verse', (tester) async {
      await open(tester, surah, verse: verse);
      expect(topOf(tester, verse), inInclusiveRange(0, 60));
      final total = surahs[surah]!.numberOfVerses;
      expect(find.text('Ayat $verse / $total'), findsOneWidget);
    });
  }

  testWidgets('a verse past the end opens the last one', (tester) async {
    await open(tester, 18, verse: 500);
    expect(topOf(tester, 110), inInclusiveRange(0, 60));
    expect(find.text('Ayat 110 / 110'), findsOneWidget);
  });

  testWidgets('without a verse, or at verse 1, it opens at the title', (
    tester,
  ) async {
    for (final verse in [null, 1]) {
      await open(tester, 18, verse: verse);
      expect(find.textContaining('110 AYAT'), findsOneWidget);
      expect(find.text('Ayat 1 / 110'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the progress follows the verse on screen, in both '
      'directions', (tester) async {
    await open(tester, 2, verse: 255);
    final list = find.byType(CustomScrollView);

    int shown() {
      final text = tester.widget<Text>(find.textContaining(' / 286')).data!;
      return int.parse(text.split(' ')[1]);
    }

    for (final step in [-900.0, -900.0, 2500.0, 2500.0]) {
      await tester.drag(list, Offset(0, step));
      await tester.pumpAndSettle();
      final verse = shown();
      // The verse named has started, the next one has not reached the top.
      final next = find.text('${verse + 1}');
      if (next.evaluate().isNotEmpty) {
        expect(topOf(tester, verse + 1), greaterThan(150));
      }
      final badge = find.text('$verse');
      if (badge.evaluate().isNotEmpty) {
        expect(topOf(tester, verse), lessThan(260));
      }
    }
    expect(shown(), lessThan(255));
  });

  testWidgets('the end of the surah counts as its last verse', (tester) async {
    await open(tester, 18, verse: 105);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -9000));
    await tester.pumpAndSettle();
    expect(find.text('Ayat 110 / 110'), findsOneWidget);
  });
}
