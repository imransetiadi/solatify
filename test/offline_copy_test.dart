import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/quran_repository.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

const _latin = 'latin of the full copy';
const _english = 'English of the full copy';

/// Without internet it has only the copy inside the app. The full surah comes
/// after [delay].
class _Repository extends QuranRepository {
  _Repository(this.bundled);
  final Surah bundled;
  bool internet = false;
  Duration delay = Duration.zero;
  int asked = 0;

  @override
  Stream<Surah> readSurah(int number) async* {
    asked++;
    yield bundled;
    if (!internet) return;
    await Future<void>.delayed(delay);
    yield Surah(
      number: number,
      name: bundled.name,
      translation: bundled.translation,
      numberOfVerses: bundled.numberOfVerses,
      revelation: bundled.revelation,
      verses: [
        for (final verse in bundled.verses!)
          Verse(
            number: verse.number,
            arabic: verse.arabic,
            latin: '$_latin ${verse.number}',
            translation: verse.translation,
            translationEn: '$_english ${verse.number}',
            audioUrl: '',
          ),
      ],
    );
  }
}

class _SilentAudio extends QuranAudioNotifier {
  _SilentAudio() : super.withoutPlayer(QuranAudioState());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Surah ikhlas, kahf;
  setUpAll(() async {
    ikhlas = await BundledQuran().surah(112);
    kahf = await BundledQuran().surah(18);
  });

  Future<_Repository> start(
    WidgetTester tester,
    String language, {
    Surah? surah,
    int? verse,
  }) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _Repository(surah ?? ikhlas);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quranRepositoryProvider.overrideWithValue(repository),
          quranAudioProvider.overrideWith((ref) => _SilentAudio()),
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
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SurahDetailScreen(
                    surahId: repository.bundled.number,
                    initialScrollVerse: verse,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    return repository;
  }

  Future<void> openSurah(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> closeSurah(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(SurahDetailScreen))).pop();
    await tester.pumpAndSettle();
  }

  testWidgets('the full surah comes at the next opening with internet', (
    tester,
  ) async {
    final repository = await start(tester, 'en');
    await openSurah(tester);
    expect(find.text(ikhlas.verses!.first.translation), findsOneWidget);

    await closeSurah(tester);
    await openSurah(tester);
    expect(find.text(ikhlas.verses!.first.translation), findsOneWidget);
    expect(repository.asked, 2, reason: 'no internet yet, but asked again');

    await closeSurah(tester);
    repository.internet = true;
    await openSurah(tester);
    expect(find.text('$_latin 1'), findsOneWidget);
    expect(find.text('$_english 1'), findsOneWidget);

    await closeSurah(tester);
    await openSurah(tester);
    expect(find.text('$_english 1'), findsOneWidget);
    expect(repository.asked, 3, reason: 'the full surah is kept');
  });

  for (final language in ['id', 'en']) {
    testWidgets('$language: the sheet says what the offline copy lacks', (
      tester,
    ) async {
      final l = AppLocalizations(Locale(language));
      final repository = await start(tester, language);
      await openSurah(tester);
      await tester.tap(find.text('Aa'));
      await tester.pumpAndSettle();
      expect(find.text(l.noTransliterationOffline), findsOneWidget);
      // The copy has the Indonesian translation.
      expect(
        find.text(l.noEnglishOffline),
        language == 'en' ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);

      Navigator.of(tester.element(find.text(l.repeatVerses))).pop();
      await tester.pumpAndSettle();
      await closeSurah(tester);
      repository.internet = true;
      await openSurah(tester);
      await tester.tap(find.text('Aa'));
      await tester.pumpAndSettle();
      expect(find.text(l.repeatVerses), findsOneWidget);
      expect(find.text(l.noTransliterationOffline), findsNothing);
      expect(find.text(l.noEnglishOffline), findsNothing);
    });
  }

  /// How far verse [number] is from the top of the screen.
  double topOf(WidgetTester tester, int number) =>
      tester.getTopLeft(find.text('$number')).dy;

  testWidgets('the full surah takes the place of the copy', (tester) async {
    final repository = await start(tester, 'en')
      ..internet = true
      ..delay = const Duration(seconds: 3);
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(ikhlas.verses!.first.translation), findsOneWidget);

    // The sheet tells what is there now.
    final l = AppLocalizations(const Locale('en'));
    await tester.tap(find.text('Aa'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l.noEnglishOffline), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text(l.noEnglishOffline), findsNothing);
    expect(find.text('$_english 1'), findsOneWidget);
    expect(repository.asked, 1);
  });

  for (final (verse, scrolled) in [
    (null, 0.0),
    (null, 900.0),
    (50, 0.0),
    (50, 700.0),
    (50, -500.0),
  ]) {
    testWidgets('from ${verse ?? 'the title'}, scrolled by $scrolled: what is '
        'read stays where it is', (tester) async {
      await start(tester, 'en', surah: kahf, verse: verse)
        ..internet = true
        ..delay = const Duration(seconds: 20);
      await tester.tap(find.text('open'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      if (scrolled != 0) {
        await tester.timedDrag(
          find.byType(CustomScrollView),
          Offset(0, -scrolled),
          const Duration(seconds: 1),
        );
        await tester.pumpAndSettle();
      }
      final listTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
      int? read;
      for (var n = 1; n <= 110 && read == null; n++) {
        if (find.text('$n').evaluate().isEmpty) continue;
        if (topOf(tester, n) >= listTop) read = n;
      }
      final before = topOf(tester, read!);
      expect(find.textContaining(_latin), findsNothing);

      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();
      expect(find.text('$_latin $read'), findsOneWidget);
      expect(topOf(tester, read), moreOrLessEquals(before, epsilon: 1));
    });
  }
}
