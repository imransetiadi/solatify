import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/sajdah.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final surahs = <int, Surah>{};
  setUpAll(() async {
    for (final number in {for (final place in sajdahVerses) place.surah, 112}) {
      surahs[number] = await BundledQuran().surah(number);
    }
  });

  Future<void> open(
    WidgetTester tester,
    int surah,
    int verse, {
    String language = 'id',
    double width = 390,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          surahDetailProvider.overrideWith(
            (ref, number) => Stream.value(surahs[number]!),
          ),
        ],
        child: MaterialApp(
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
          home: SurahDetailScreen(surahId: surah, initialScrollVerse: verse),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('there are 15, in 14 surahs, all of them verses that exist', () {
    expect(sajdahVerses, hasLength(15));
    expect({for (final place in sajdahVerses) place.surah}, hasLength(14));
    for (final (:surah, :verse) in sajdahVerses) {
      expect(verse, lessThanOrEqualTo(surahs[surah]!.numberOfVerses));
    }
  });

  test('each of them speaks of prostration, or the verse before it', () {
    // The root of the word in the Arabic text, without its marks. Where the
    // verse goes on after the word, the sign stands at the end of the thought.
    String letters(int surah, int verse) => surahs[surah]!
        .verses![verse - 1]
        .arabic
        .replaceAll(RegExp('[^\u0621-\u064a]'), '');
    for (final (:surah, :verse) in sajdahVerses) {
      final text = [
        for (var v = verse - 2; v <= verse; v++)
          if (v > 0) letters(surah, v),
      ].join();
      expect(
        text,
        // At Sad 38:24 the word is "bowing".
        surah == 38 ? contains('راكعا') : matches('سجد|سجود|سجدا'),
        reason: '$surah:$verse',
      );
    }
  });

  testWidgets('the label stands below the verse and says where it is from', (
    tester,
  ) async {
    await open(tester, 32, 15);
    final label = find.text('Ayat sajdah');
    expect(label, findsOneWidget);
    final arabic = find.text(surahs[32]!.verses![14].arabic);
    expect(
      tester.getTopLeft(label).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(arabic).dy),
    );

    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(find.textContaining('menurut daftar Tanzil'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('both verses of Al-Hajj have it, others do not', (tester) async {
    for (final verse in [18, 77]) {
      await open(tester, 22, verse);
      expect(find.text('Ayat sajdah'), findsOneWidget, reason: '22:$verse');
    }
    await open(tester, 22, 30);
    expect(find.text('Ayat sajdah'), findsNothing);
    await open(tester, 112, 1);
    expect(find.text('Ayat sajdah'), findsNothing);
  });

  testWidgets('a screen reader hears a button without the sign', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, 96, 19, language: 'en');
    expect(
      tester.getSemantics(find.text('Verse of prostration')),
      isSemantics(
        label: 'Verse of prostration',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('fits a small phone with large letters', (tester) async {
    await open(tester, 84, 21, language: 'en', width: 360, textScale: 1.5);
    final label = find.text('Verse of prostration');
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
