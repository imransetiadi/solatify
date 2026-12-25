import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/widgets/glass_container.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

/// A slip of the finger costs neither the place of the reader nor a saved
/// verse.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Surah ikhlas;
  late List<Surah> surahs;
  late Box<dynamic> box;
  setUpAll(() async {
    ikhlas = await BundledQuran().surah(112);
    surahs = await BundledQuran().surahList();
  });
  setUp(() async {
    box = await Hive.openBox<dynamic>(
      HiveService.quranBookmarksBoxName,
      bytes: Uint8List(0),
    );
  });
  tearDown(() => box.close());

  Future<ProviderContainer> open(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahListProvider.overrideWith((ref) => surahs),
          surahDetailProvider.overrideWith((_, _) => Stream.value(ikhlas)),
          quranAudioProvider.overrideWith(
            (_) => QuranAudioNotifier.withoutPlayer(QuranAudioState()),
          ),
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
          home: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byWidget(page)));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder markOf(int verse) =>
      find.byTooltip('Tandai Terakhir Baca').at(verse - 1);

  testWidgets('the place before comes back', (tester) async {
    await box.put('last_read', {
      'surah': 2,
      'verse': 255,
      'surahName': 'Al-Baqarah',
    });
    await box.put('list', ['112:4']);
    final container = await open(tester, const SurahDetailScreen(surahId: 112));
    QuranBookmarksState state() => container.read(quranBookmarksProvider);

    await tap(tester, markOf(3));
    expect((state().lastReadSurah, state().lastReadVerse), (112, 3));
    // Saved while the message is there: that stays.
    await tap(tester, find.byTooltip('Simpan Ayat').first);

    await tap(tester, find.text('Urungkan'));
    expect((state().lastReadSurah, state().lastReadVerse), (2, 255));
    expect(state().lastReadSurahName, 'Al-Baqarah');
    expect(state().bookmarkedKeys, {'112:4', '112:1'});
    expect(box.get('last_read'), containsPair('verse', 255));
  });

  testWidgets('the first place can be taken back too', (tester) async {
    final container = await open(tester, const SurahDetailScreen(surahId: 112));
    await tap(tester, markOf(2));
    expect(container.read(quranBookmarksProvider).lastReadVerse, 2);
    await tap(tester, find.text('Urungkan'));
    expect(container.read(quranBookmarksProvider).lastReadSurah, isNull);
    expect(box.containsKey('last_read'), isFalse);
  });

  testWidgets('the same verse again leaves nothing to undo', (tester) async {
    await box.put('last_read', {'surah': 112, 'verse': 2});
    await open(tester, const SurahDetailScreen(surahId: 112));
    await tap(tester, markOf(2));
    expect(find.textContaining('Terakhir baca ditandai'), findsOneWidget);
    expect(find.text('Urungkan'), findsNothing);
  });

  testWidgets('a verse removed from the list comes back to its row', (
    tester,
  ) async {
    await box.put('list', ['2:255', '18:10', '112:1']);
    final container = await open(tester, const QuranHomeScreen());
    await tap(tester, find.widgetWithText(Tab, 'Tersimpan'));
    List<String> rows() => [
      for (final row in find.byType(GlassContainer).evaluate())
        if ((row.widget as GlassContainer).semanticLabel case final label?
            when label.startsWith('Buka Surah '))
          label.substring(11).split('.').first,
    ];
    const all = [
      'Al-Baqarah, Ayat 255',
      'Al-Kahf, Ayat 10',
      'Al-Ikhlas, Ayat 1',
    ];

    await tap(tester, find.byTooltip('Hapus dari simpanan').at(1));
    expect(rows(), [all.first, all.last]);
    expect(
      find.text('Surah Al-Kahf, ayat 10 dihapus dari simpanan'),
      findsOneWidget,
    );
    await tap(tester, find.text('Urungkan'));
    expect(rows(), all);
    expect(box.get('list'), unorderedEquals(['2:255', '18:10', '112:1']));

    // Saved again in the reader before the message is gone.
    await tap(tester, find.byTooltip('Hapus dari simpanan').at(1));
    await container
        .read(quranBookmarksProvider.notifier)
        .toggleBookmark(18, 10);
    await tester.pump();
    await tap(tester, find.text('Urungkan'));
    expect(rows(), all);
  });
}
