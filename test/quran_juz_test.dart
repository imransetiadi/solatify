import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/juz.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Surah> surahs;
  setUpAll(() async => surahs = await BundledQuran().surahList());
  int versesIn(int surah) => surahs[surah - 1].numberOfVerses;

  test('the 30 juz cover all 6,236 verses, each once', () {
    expect(juzStarts, hasLength(30));
    int position(VerseRef ref) {
      expect(ref.verse, inInclusiveRange(1, versesIn(ref.surah)));
      var before = 0;
      for (var surah = 1; surah < ref.surah; surah++) {
        before += versesIn(surah);
      }
      return before + ref.verse;
    }

    var next = 1;
    for (var juz = 1; juz <= 30; juz++) {
      expect(position(juzStarts[juz - 1]), next, reason: 'juz $juz');
      next = position(juzEnd(juz, versesIn)) + 1;
    }
    expect(next, 6237);
  });

  test('well-known starts', () {
    expect(juzStartingAt(1, 1), 1);
    expect(juzStartingAt(2, 142), 2);
    expect(juzStartingAt(17, 1), 15);
    expect(juzStartingAt(67, 1), 29);
    expect(juzStartingAt(78, 1), 30);
    expect(juzStartingAt(2, 255), isNull);
  });

  Future<List<String>> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const QuranHomeScreen()),
        GoRoute(
          path: '/quran/surah/:id',
          builder: (_, state) {
            opened.add(state.uri.toString());
            return const SizedBox();
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [surahListProvider.overrideWith((ref) => surahs)],
        child: MaterialApp.router(
          locale: const Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('a juz in the list opens at its first verse', (tester) async {
    final opened = await pumpHome(tester);
    await tester.tap(find.text('Juz'));
    await tester.pumpAndSettle();
    expect(find.text('Al-Fatihah 1 – Al-Baqarah 141'), findsOneWidget);
    await tester.tap(find.text('Juz 3'));
    await tester.pumpAndSettle();
    expect(opened, ['/quran/surah/2?scroll_to=253']);
  });

  testWidgets('searching from the juz list shows the surahs found', (
    tester,
  ) async {
    await pumpHome(tester);
    await tester.tap(find.text('Juz'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'kahfi');
    await tester.pumpAndSettle();
    expect(find.text('Al-Kahf').hitTestable(), findsOneWidget);
  });
}
