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

/// Without internet it has only the copy inside the app.
class _Repository extends QuranRepository {
  _Repository(this.bundled);
  final Surah bundled;
  bool internet = false;
  int asked = 0;

  @override
  Future<Surah> getSurahDetail(int number) async {
    asked++;
    if (!internet) return bundled;
    return Surah(
      number: number,
      name: bundled.name,
      translation: bundled.translation,
      numberOfVerses: 1,
      revelation: bundled.revelation,
      verses: [
        Verse(
          number: 1,
          arabic: bundled.verses!.last.arabic,
          latin: _latin,
          translation: 'terjemahan',
          translationEn: _english,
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

  late Surah ikhlas;
  setUpAll(() async => ikhlas = await BundledQuran().surah(112));

  Future<_Repository> start(WidgetTester tester, String language) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _Repository(ikhlas);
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
                  builder: (_) => const SurahDetailScreen(surahId: 112),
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
    expect(find.text(_latin), findsOneWidget);
    expect(find.text(_english), findsOneWidget);

    await closeSurah(tester);
    await openSurah(tester);
    expect(find.text(_english), findsOneWidget);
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
}
