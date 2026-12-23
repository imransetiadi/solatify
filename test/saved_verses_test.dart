import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/quran/presentation/verse_search_provider.dart';

import 'support/contrast.dart';
import 'support/spoken.dart';

/// A saved verse is known by its words, not by its number.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Surah> surahs;
  late VerseText? Function(int surah, int verse) verseAt;
  setUpAll(() async {
    surahs = await BundledQuran().surahList();
    verseAt = await BundledQuran().verseLookup();
  });

  Future<void> open(
    WidgetTester tester,
    Set<String> saved, {
    String language = 'id',
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahListProvider.overrideWith((ref) => surahs),
          verseLookupProvider.overrideWith((ref) => verseAt),
          quranBookmarksProvider.overrideWith((ref) => _Bookmarks(saved)),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme,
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
          home: const QuranHomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(Tab, language == 'en' ? 'Saved' : 'Tersimpan'),
    );
    await tester.pumpAndSettle();
  }

  test('the text is that of the reader', () async {
    final yasin = (await BundledQuran().surah(36)).verses!;
    for (final verse in [2, 82, 83]) {
      final text = verseAt(36, verse)!;
      expect(text.arabic, yasin[verse - 1].arabic);
      expect(text.translation, yasin[verse - 1].translation);
    }
    // The Basmalah stands above verse 1 and is not part of it.
    expect(yasin.first.arabic, endsWith(' ${verseAt(36, 1)!.arabic}'));
    expect(verseAt(36, 84), isNull);
    expect(verseAt(115, 1), isNull);
  });

  testWidgets('each saved verse shows its translation, and its source', (
    tester,
  ) async {
    await open(tester, {'94:5', '2:282', '999:1'});
    expect(find.text(verseAt(94, 5)!.translation), findsOneWidget);
    final long = find.text(verseAt(2, 282)!.translation);
    expect(tester.widget<Text>(long).maxLines, 4);
    expect(find.text(BundledQuran.attributionId), findsOneWidget);

    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel(
        'Buka Surah ${surahs[93].name}, Ayat 5. ${verseAt(94, 5)!.translation}',
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('Arabic in English, which has no translation', (tester) async {
    await open(tester, {'94:5'}, language: 'en');
    expect(find.text(verseAt(94, 5)!.arabic), findsOneWidget);
    expect(find.text(verseAt(94, 5)!.translation), findsNothing);
    expect(find.text(BundledQuran.attributionEn), findsOneWidget);
  });

  testWidgets('no source when nothing is saved', (tester) async {
    await open(tester, {});
    expect(find.text('Belum Ada Penanda'), findsOneWidget);
    expect(find.text(BundledQuran.attributionId), findsNothing);
  });

  for (final (name, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    testWidgets('$name, large text: readable and read out once', (
      tester,
    ) async {
      for (final language in ['id', 'en']) {
        await open(
          tester,
          {'2:282', '18:75', '94:5'},
          language: language,
          textScale: 1.5,
          theme: theme,
        );
        expect(await faintTexts(tester), isEmpty);
        expect(spokenFaults(tester), isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    });
  }
}

class _Bookmarks extends QuranBookmarksNotifier {
  _Bookmarks(Set<String> keys) {
    state = QuranBookmarksState(bookmarkedKeys: keys);
  }
}
