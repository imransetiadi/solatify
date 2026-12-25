import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

import 'support/painted.dart';
import 'support/spoken.dart';

class _FakeAudio extends QuranAudioNotifier {
  _FakeAudio() : super.withoutPlayer(QuranAudioState());

  void recite(
    int surah,
    int verse, {
    bool isPlaying = true,
    bool isLoading = false,
  }) => state = QuranAudioState(
    playingSurah: surah,
    playingSurahName: 'Surah',
    playingVerse: verse,
    isPlaying: isPlaying,
    isLoading: isLoading,
  );

  void moveTo(Duration progress) => state = state.copyWith(
    progress: progress,
    totalDuration: const Duration(seconds: 10),
  );

  void fail() => state = QuranAudioState(failureCount: 1);

  final startedFrom = <int>[];

  @override
  Future<void> playSurahSequentially(Surah surah, {int from = 1}) async =>
      startedFrom.add(from);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final surahs = <int, Surah>{};
  setUpAll(() async {
    final bundled = BundledQuran();
    for (final number in [2, 112]) {
      surahs[number] = await bundled.surah(number);
    }
  });

  Future<_FakeAudio> open(
    WidgetTester tester, {
    int surah = 2,
    int? verse,
    bool reduceMotion = false,
    double width = 390,
    double height = 844,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final audio = _FakeAudio();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          surahDetailProvider.overrideWith(
            (ref, number) => Stream.value(surahs[number]!),
          ),
          quranAudioProvider.overrideWith((ref) => audio),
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
            child: child!,
          ),
          home: SurahDetailScreen(surahId: surah, initialScrollVerse: verse),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return audio;
  }

  final list = find.byType(CustomScrollView);

  /// Distance from the top of the list to the number badge of [verse].
  double topOf(WidgetTester tester, int verse) =>
      tester.getTopLeft(find.text('$verse')).dy - tester.getTopLeft(list).dy;

  double heightOf(WidgetTester tester) => tester.getSize(list).height;

  testWidgets('the list goes along with the recitation', (tester) async {
    final audio = await open(tester, verse: 250);
    // Short verses, a page-long one (255) and the end of the surah.
    for (var verse = 250; verse <= 286; verse++) {
      audio.recite(2, verse);
      await tester.pumpAndSettle();
      expect(
        topOf(tester, verse),
        inInclusiveRange(0, heightOf(tester) - 170),
        reason: 'verse $verse',
      );
      expect(tester.takeException(), isNull);
    }
  });

  for (final (name, width, height) in [
    ('a small phone', 568.0, 320.0),
    ('a phone', 800.0, 360.0),
  ]) {
    testWidgets('on $name on its side the list goes along too', (tester) async {
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      final audio = await open(
        tester,
        verse: 250,
        width: width,
        height: height,
      );
      for (var verse = 250; verse <= 262; verse++) {
        audio.recite(2, verse);
        await tester.pumpAndSettle();
        expect(topOf(tester, verse), greaterThanOrEqualTo(0), reason: '$verse');
        // The panel is there for the eye to check: the verse begins above it.
        final panel = tester.getTopLeft(find.byTooltip('Hentikan')).dy;
        expect(
          tester.getBottomLeft(find.text('$verse')).dy,
          lessThan(panel),
          reason: '$verse',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('five times a second only the thin bar is painted', (
    tester,
  ) async {
    final audio = await open(tester);
    audio.recite(2, 3);
    audio.moveTo(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final painted = await paintedDuring(() async {
      audio.moveTo(const Duration(seconds: 4));
      await tester.pump();
    });
    expect(painted, isNotEmpty);
    expect(painted, hasLength(lessThan(8)), reason: '$painted');
  });

  testWidgets('it stays still while the next verse can be seen whole', (
    tester,
  ) async {
    final audio = await open(tester, surah: 112, height: 1400);
    audio.recite(112, 1);
    await tester.pumpAndSettle();
    final before = topOf(tester, 1);
    audio.recite(112, 2);
    await tester.pumpAndSettle();
    // The border of the highlighted verse moves its text half a pixel.
    expect(topOf(tester, 1), closeTo(before, 1));
  });

  testWidgets('whoever scrolls away is left alone until they resume', (
    tester,
  ) async {
    final audio = await open(tester, verse: 250);
    audio.recite(2, 250);
    await tester.pumpAndSettle();

    await tester.drag(list, const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(find.text('250'), findsNothing);
    final seen = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        )
        .position;
    final offset = seen.pixels;

    audio.recite(2, 251);
    await tester.pumpAndSettle();
    audio.recite(2, 252);
    await tester.pumpAndSettle();
    expect(seen.pixels, offset);

    audio.recite(2, 252, isPlaying: false);
    await tester.pumpAndSettle();
    expect(seen.pixels, offset);
    audio.recite(2, 252);
    await tester.pumpAndSettle();
    expect(topOf(tester, 252), inInclusiveRange(0, 60));

    // And from here it goes along again.
    audio.recite(2, 253);
    await tester.pumpAndSettle();
    audio.recite(2, 254);
    await tester.pumpAndSettle();
    expect(topOf(tester, 254), inInclusiveRange(0, heightOf(tester) - 170));
  });

  testWidgets('resuming inside a long verse does not go back to its start', (
    tester,
  ) async {
    final audio = await open(tester, verse: 282);
    audio.recite(2, 282);
    await tester.pumpAndSettle();
    await tester.drag(list, const Offset(0, -700));
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        )
        .position;
    final offset = position.pixels;
    expect(offset, greaterThan(300));

    audio.recite(2, 282, isPlaying: false);
    await tester.pumpAndSettle();
    audio.recite(2, 282);
    await tester.pumpAndSettle();
    expect(position.pixels, offset);
  });

  testWidgets('verses recited with the screen off are caught up', (
    tester,
  ) async {
    final audio = await open(tester, verse: 250);
    audio.recite(2, 250);
    await tester.pumpAndSettle();
    // No frame is drawn between these.
    for (var verse = 251; verse <= 275; verse++) {
      audio.recite(2, verse);
    }
    await tester.pumpAndSettle();
    expect(topOf(tester, 275), inInclusiveRange(0, 60));
  });

  testWidgets('another surah does not move this one', (tester) async {
    final audio = await open(tester, verse: 250);
    audio.recite(112, 1);
    await tester.pumpAndSettle();
    audio.recite(112, 2);
    await tester.pumpAndSettle();
    expect(topOf(tester, 250), inInclusiveRange(0, 60));
  });

  testWidgets('with reduced motion it jumps at once', (tester) async {
    final audio = await open(tester, verse: 250, reduceMotion: true);
    audio.recite(2, 250);
    await tester.pumpAndSettle();
    for (final verse in [251, 252, 253]) {
      audio.recite(2, verse);
      await tester.pump();
      await tester.pump();
    }
    expect(topOf(tester, 253), inInclusiveRange(0, heightOf(tester) - 170));
  });

  testWidgets('nobody loses their place when nothing can be heard', (
    tester,
  ) async {
    final audio = await open(tester, verse: 250);
    audio.recite(2, 1, isPlaying: false, isLoading: true);
    await tester.pump(const Duration(seconds: 1));
    expect(topOf(tester, 250), inInclusiveRange(0, 60));
    audio.fail();
    await tester.pump(const Duration(seconds: 1));
    expect(topOf(tester, 250), inInclusiveRange(0, 60));

    // Started, but the sound has yet to arrive.
    audio.recite(2, 100, isPlaying: false, isLoading: true);
    await tester.pump(const Duration(seconds: 1));
    audio.recite(2, 100, isLoading: true);
    await tester.pump(const Duration(seconds: 1));
    expect(topOf(tester, 250), inInclusiveRange(0, 60));
    audio.recite(2, 100);
    await tester.pumpAndSettle();
    expect(topOf(tester, 100), inInclusiveRange(0, 60));

    // A pause in the sound is not a new start for someone who scrolled away.
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.text('100'), findsNothing);
    audio.recite(2, 100, isLoading: true);
    await tester.pump(const Duration(seconds: 1));
    audio.recite(2, 100);
    await tester.pumpAndSettle();
    expect(find.text('100'), findsNothing);
  });

  testWidgets('the recitation begins with the verse being read', (
    tester,
  ) async {
    final audio = await open(tester, verse: 250);
    await tester.tap(find.byTooltip('Putar dari ayat 250'));
    expect(audio.startedFrom, [250]);

    await tester.drag(list, const Offset(0, -900));
    await tester.pumpAndSettle();
    final read = tester
        .widgetList<Text>(find.textContaining(RegExp(r'Ayat \d+ / 286')))
        .single
        .data!;
    final verse = int.parse(RegExp(r'\d+').firstMatch(read)![0]!);
    expect(verse, greaterThan(250));
    await tester.tap(find.byTooltip('Putar dari ayat $verse'));
    expect(audio.startedFrom, [250, verse]);
  });

  testWidgets('a surah that can be seen whole is recited from its beginning', (
    tester,
  ) async {
    final audio = await open(tester, surah: 112, height: 1100);
    await tester.drag(list, const Offset(0, -60));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Putar Semua Ayat (4 Ayat)'));
    expect(audio.startedFrom, [1]);
  });

  testWidgets('a screen reader does not speak over the recitation', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final audio = await open(tester);
    final spokenByItself = <String>[];
    void visit(SemanticsNode node) {
      if (node.flagsCollection.isLiveRegion) spokenByItself.add(node.label);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    for (final verse in [1, 2]) {
      audio.recite(2, verse);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          RegExp('Surah Al-Baqarah\\nMemutar · Ayat $verse'),
        ),
        findsOneWidget,
      );
      visit(tester.getSemantics(find.byType(SurahDetailScreen)));
      expect(spokenFaults(tester), isEmpty);
    }
    expect(spokenByItself, isEmpty);
    handle.dispose();
  });
}
