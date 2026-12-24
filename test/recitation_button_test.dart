import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/recitation_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';

import 'support/contrast.dart';
import 'support/spoken.dart';

/// Keeping a recitation from the list of surahs, and deleting it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<Surah> surahs;
  setUpAll(() async => surahs = await BundledQuran().surahList());

  late _Recitations recitations;

  Future<void> pump(
    WidgetTester tester, {
    Map<int, SurahRecitation> kept = const {},
    Set<String> bookmarks = const {},
    String language = 'id',
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    recitations = _Recitations(RecitationsState(bySurah: kept));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahListProvider.overrideWith((ref) => surahs),
          quranBookmarksProvider.overrideWith((ref) => _Bookmarks(bookmarks)),
          recitationsProvider.overrideWith((ref) => recitations),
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
  }

  const all = {
    1: SurahRecitation(
      status: RecitationStatus.kept,
      verses: 7,
      bytes: 1400000,
    ),
    2: SurahRecitation(status: RecitationStatus.downloading, verses: 12),
    3: SurahRecitation(status: RecitationStatus.waiting),
    4: SurahRecitation(
      status: RecitationStatus.stopped,
      verses: 20,
      bytes: 8000000,
    ),
  };

  testWidgets('the size stands on the button, a tap starts it', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final button = find.bySemanticsLabel(
      'Simpan murotal Al-Fatihah di HP, 0,8 MB',
    );
    expect(button, findsOneWidget);
    expect(find.text('0,8 MB'), findsOneWidget);
    expect(find.text('121 MB'), findsOneWidget);
    await tester.tap(button);
    expect(recitations.did, ['keep 1 of 114']);
    // The surah is still opened by its card, not by the button.
    expect(find.byType(QuranHomeScreen), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the size is known when a search shows few surahs', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    await tester.enterText(find.byType(TextField).first, 'ikhlas');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^Simpan murotal Al-Ikhl')));
    expect(recitations.did, ['keep 112 of 114']);
    handle.dispose();
  });

  testWidgets('each state has its own sign and action', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, kept: all);
    expect(find.bySemanticsLabel(RegExp('Murotal Al-Fatihah')), findsOneWidget);
    expect(find.text('Tersimpan'), findsNWidgets(2)); // and the tab
    await tester.tap(find.bySemanticsLabel(RegExp('^Hentikan .*Baqarah')));
    await tester.tap(find.bySemanticsLabel(RegExp('^Hentikan .*Antre')));
    await tester.tap(find.bySemanticsLabel(RegExp('^Lanjutkan unduhan An-N')));
    expect(find.text('12/286'), findsOneWidget);
    expect(recitations.did, ['stop 2', 'stop 3', 'keep 4 of 114']);
    handle.dispose();
  });

  testWidgets('a failure is told once, with a button to try again', (
    tester,
  ) async {
    await pump(tester);
    recitations.fail(RecitationFailure.connection);
    await tester.pumpAndSettle();
    expect(find.textContaining('Unduhan murotal terhenti'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    expect(recitations.did, ['go on']);
    await tester.pumpAndSettle();
    recitations.fail(RecitationFailure.space);
    await tester.pumpAndSettle();
    expect(find.textContaining('ruang di HP'), findsOneWidget);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('the saved tab lists them with their space', (tester) async {
    await pump(tester, kept: all, bookmarks: {'2:255'});
    await tester.tap(find.widgetWithText(Tab, 'Tersimpan'));
    await tester.pumpAndSettle();
    expect(find.text('Murotal tanpa internet'), findsOneWidget);
    expect(find.text('4 surah · 9,4 MB'), findsOneWidget);
    expect(find.text('Ayat 255'), findsOneWidget);
    expect(find.byTooltip('Hapus murotal Al-Fatihah'), findsNothing);
    await tester.tap(find.text('Murotal tanpa internet'));
    await tester.pumpAndSettle();
    expect(find.text('20 dari 176 ayat · 8 MB'), findsOneWidget);

    await tester.tap(find.byTooltip('Hapus murotal Al-Fatihah'));
    await tester.pumpAndSettle();
    expect(spokenFaults(tester), isEmpty);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(recitations.did, isEmpty);
    await tester.tap(find.byTooltip('Hapus murotal Al-Fatihah'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(recitations.did, ['delete 1']);
  });

  testWidgets('without saved verses the list is open', (tester) async {
    await pump(tester, kept: all, language: 'en');
    await tester.tap(find.widgetWithText(Tab, 'Saved'));
    await tester.pumpAndSettle();
    expect(find.text('Recitation without internet'), findsOneWidget);
    expect(find.byTooltip('Delete the recitation of An-Nisa\''), findsAny);
  });

  for (final (name, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    testWidgets('large text fits and can be read, $name', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, kept: all, textScale: 1.5, theme: theme);
      expect(tester.takeException(), isNull);
      expect(await faintTexts(tester), isEmpty);
      expect(spokenFaults(tester), isEmpty);
      await tester.tap(find.widgetWithText(Tab, 'Tersimpan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(await faintTexts(tester), isEmpty);
      expect(spokenFaults(tester), isEmpty);
      handle.dispose();
    });
  }
}

class _Recitations extends RecitationsNotifier {
  _Recitations(RecitationsState initial) : super(_NoFiles()) {
    state = initial;
  }

  final List<String> did = [];

  void fail(RecitationFailure failure) => state = RecitationsState(
    bySurah: state.bySurah,
    failure: failure,
    failureCount: state.failureCount + 1,
  );

  @override
  void keep(Surah surah, List<Surah> surahs) =>
      did.add('keep ${surah.number} of ${surahs.length}');

  @override
  Future<void> stop(int surah) async => did.add('stop $surah');

  @override
  Future<void> delete(int surah) async => did.add('delete $surah');

  @override
  void goOn({bool isAgain = false}) => did.add('go on');
}

class _NoFiles extends RecitationStore {
  @override
  Future<Map<int, KeptFiles>> all() async => const {};
}

class _Bookmarks extends QuranBookmarksNotifier {
  _Bookmarks(Set<String> keys) {
    state = QuranBookmarksState(bookmarkedKeys: keys);
  }
}
