import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';

import 'support/native_player.dart';

class _Preferences extends QuranReaderPreferencesNotifier {
  _Preferences({required bool goesOn}) {
    state = QuranReaderPreferences(goesOnWithNextSurah: goesOn);
  }

  @override
  Future<void> updateGoesOnWithNextSurah(bool value) async =>
      state = state.copyWith(goesOnWithNextSurah: value);
}

class _FakeAudio extends QuranAudioNotifier {
  _FakeAudio() : super.withoutPlayer(QuranAudioState());

  void recite(int surah, int verse, {bool isLoading = false}) =>
      state = QuranAudioState(
        playingSurah: surah,
        playingSurahName: 'Nama $surah',
        playingVerse: verse,
        isPlaying: !isLoading,
        isLoading: isLoading,
      );
}

/// After a surah the recitation goes on with the next one, for whoever wants
/// that.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final surahs = <int, Surah>{};
  setUpAll(() async {
    for (final number in [2, 8, 9, 111, 112, 113, 114]) {
      surahs[number] = await BundledQuran().surah(number);
    }
  });

  group('the player', () {
    late NativePlayer native;
    late Directory folder;
    late ProviderContainer container;
    late QuranAudioNotifier audio;
    QuranAudioState now() => container.read(quranAudioProvider);
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 80));
    Future<void> finish() async {
      native.reach(native.count - 1, finished: true);
      await settle();
    }

    Future<void> goOn(bool value) => container
        .read(quranReaderPreferencesProvider.notifier)
        .updateGoesOnWithNextSurah(value);

    setUp(() async {
      native = NativePlayer(
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger,
      );
      folder = await Directory.systemTemp.createTemp('next');
      container = ProviderContainer(
        overrides: [
          quranReaderPreferencesProvider.overrideWith(
            (_) => _Preferences(goesOn: true),
          ),
          recitationStoreProvider.overrideWithValue(
            RecitationStore(
              parentFolder: () async => Directory('${folder.path}/kept'),
              temporaryFolder: () async => folder,
              newClient: () =>
                  MockClient((_) async => http.Response('sound', 200)),
            ),
          ),
        ],
      );
      audio = container.read(quranAudioProvider.notifier);
    });
    tearDown(() async {
      container.dispose();
      await folder.delete(recursive: true);
    });

    /// The sounds of a surah.
    List<String> soundsOf(int surah) => [
      if (surah != 9) Verse.recitationUrl(1),
      for (final verse in surahs[surah]!.verses!) verse.audioUrl,
    ];

    test('has the next surah before this one ends, up to An-Nas', () async {
      await audio.playSurahSequentially(surahs[112]!);
      await settle();
      expect(native.sounds, soundsOf(112));

      native.reach(2);
      await settle();
      expect(native.sounds, [...soundsOf(112), ...soundsOf(113)]);
      expect(now().playingSurah, 112);
      expect(now().playingVerse, 2);

      // The basmalah of Al-Falaq.
      native.reach(5);
      await settle();
      expect(now().playingSurah, 113);
      expect(now().playingSurahName, 'Al-Falaq');
      expect(now().playingVerse, 1);
      expect(now().isPlaying, isTrue);

      native.reach(10);
      await settle();
      expect(now().playingVerse, 5);
      expect(native.sounds.skip(11), soundsOf(114));
      native.reach(17);
      await settle();
      expect(now().playingSurah, 114);
      expect(now().playingVerse, 6);
      expect(native.count, 18);
      await finish();
      expect(now().isActive, isFalse);
      expect(
        native.loaded,
        hasLength(1),
        reason:
            'in the background Android '
            'does not let it go on after an end',
      );
    });

    test('begun near the end, the next one is there at once', () async {
      await audio.playSurahSequentially(surahs[8]!, from: 75);
      await settle();
      expect(native.sounds, [...soundsOf(8), ...soundsOf(9)]);
      native.reach(76);
      await settle();
      expect(now().playingSurah, 9);
      expect(now().playingVerse, 1);
    });

    test('one step back leads to the surah before', () async {
      await audio.playSurahSequentially(surahs[112]!, from: 4);
      await settle();
      native.reach(5);
      await settle();
      native.reach(4);
      await settle();
      expect(now().playingSurah, 112);
      expect(now().playingVerse, 4);
      expect(await audio.seekToVerse(113, 2), isFalse);
      expect(await audio.seekToVerse(112, 2), isTrue);
    });

    test('follows the switch while a surah is recited', () async {
      await goOn(false);
      await audio.playSurahSequentially(surahs[112]!, from: 4);
      await settle();
      expect(native.sounds, soundsOf(112));
      await finish();
      expect(now().isActive, isFalse);

      // Turned on during the last verse.
      await audio.playSurahSequentially(surahs[112]!, from: 4);
      await settle();
      await goOn(true);
      await finish();
      expect(now().playingSurah, 113);
      expect(native.loaded.last, soundsOf(113));

      // Turned off when the next one was there already.
      native.reach(5);
      await settle();
      expect(native.count, greaterThan(6));
      await goOn(false);
      native.reach(6);
      await settle();
      expect(now().isActive, isFalse);
    });

    test('a single verse and a repeated part are not followed', () async {
      await audio.playVerse(
        surahNumber: 112,
        verseNumber: 4,
        audioUrl: surahs[112]!.verses!.last.audioUrl,
      );
      await settle();
      expect(native.count, 1);
      await finish();
      expect(now().isActive, isFalse);

      await audio.repeatVerses(surahs[112]!, (first: 1, last: 4));
      await settle();
      expect(native.count, 5);
    });

    test('the sleep timer goes along and ends it', () async {
      await audio.playSurahSequentially(surahs[112]!, from: 4);
      await audio.setSleepTimer(const Duration(minutes: 30));
      await settle();
      native.reach(9);
      await settle();
      expect(now().playingSurah, 113);
      expect(now().stopsIn, 30);
      expect(native.count, 18);

      await audio.setSleepTimer(const Duration(milliseconds: 20));
      await settle();
      expect(now().stopsIn, 0);
      expect(native.count, 10, reason: 'verse 4 is the last one');

      // More time brings back what follows, behind what was there.
      await audio.setSleepTimer(const Duration(minutes: 15));
      await settle();
      expect(now().playingSurah, 113);
      expect(now().playingVerse, 4);
      expect(native.sounds, [
        ...soundsOf(112),
        ...soundsOf(113),
        ...soundsOf(114),
      ]);
    });

    test('an error in the next surah is tried again there', () async {
      await audio.playSurahSequentially(surahs[112]!, from: 4);
      await settle();
      native.reach(7);
      await settle();
      native.breakOff(7);
      await settle();
      expect(now().failureCount, 1);
      await audio.retryAfterFailure();
      await settle();
      expect(now().playingSurah, 113);
      expect(now().playingVerse, 2);
      expect(native.loaded.last, soundsOf(113));
    });

    test('stopped meanwhile, it stays quiet', () async {
      await audio.playSurahSequentially(surahs[112]!, from: 4);
      await audio.stop();
      await settle();
      expect(now().isActive, isFalse);
      expect(native.count, 5);
    });
  });

  group('the reader', () {
    late _FakeAudio audio;
    late GoRouter router;

    Future<void> open(WidgetTester tester, int surah, {int? verse}) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      audio = _FakeAudio();
      router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('beranda')),
          ),
          GoRoute(
            path: '/quran/surah/:id',
            builder: (_, state) => SurahDetailScreen(
              key: state.pageKey,
              surahId: int.parse(state.pathParameters['id']!),
              initialScrollVerse: int.tryParse(
                state.uri.queryParameters['scroll_to'] ?? '',
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            surahDetailProvider.overrideWith(
              (ref, number) => Stream.value(surahs[number]!),
            ),
            quranAudioProvider.overrideWith((ref) => audio),
            quranReaderPreferencesProvider.overrideWith(
              (_) => _Preferences(goesOn: false),
            ),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('id'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
          ),
        ),
      );
      router.push(
        '/quran/surah/$surah${verse == null ? '' : '?scroll_to=$verse'}',
      );
      await tester.pumpAndSettle();
    }

    int shown(WidgetTester tester) => tester
        .widget<SurahDetailScreen>(find.byType(SurahDetailScreen))
        .surahId;

    testWidgets('turns to the next surah with the recitation', (tester) async {
      await open(tester, 112);
      audio.recite(112, 4);
      await tester.pumpAndSettle();
      audio.recite(113, 1, isLoading: true);
      // The spinner never settles.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(shown(tester), 113);
      audio.recite(113, 1);
      await tester.pumpAndSettle();
      expect(find.text('Al-Falaq'), findsWidgets);
      expect(find.text('112'), findsNothing);

      // One step back, not through all surahs that were heard.
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('beranda'), findsOneWidget);
    });

    testWidgets('opens the right one after a while in the background', (
      tester,
    ) async {
      await open(tester, 111);
      audio.recite(111, 5);
      await tester.pumpAndSettle();
      // No frame between these.
      for (final (surah, verse) in [(112, 1), (112, 4), (113, 1), (113, 5)]) {
        audio.recite(surah, verse);
      }
      await tester.pumpAndSettle();
      expect(shown(tester), 113);
      expect(find.text('Ayat 5 / 5'), findsOneWidget);
    });

    testWidgets('leaves whoever reads something else in peace', (tester) async {
      await open(tester, 111, verse: 1);
      audio.recite(110, 3);
      await tester.pump();
      audio.recite(112, 1);
      await tester.pumpAndSettle();
      expect(shown(tester), 111, reason: 'another surah was recited');
      expect(find.text('Surah Nama 112'), findsOneWidget);
    });

    testWidgets('leaves whoever scrolled away in peace', (tester) async {
      await open(tester, 2, verse: 100);
      audio.recite(2, 286);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 4000));
      await tester.pumpAndSettle();
      audio.recite(3, 1);
      await tester.pumpAndSettle();
      expect(shown(tester), 2);
    });

    testWidgets('has the switch, which is off at first', (tester) async {
      await open(tester, 112);
      await tester.tap(find.text('Aa'));
      await tester.pumpAndSettle();
      final row = find.widgetWithText(
        SwitchListTile,
        'Lanjut ke surah berikutnya',
      );
      await tester.scrollUntilVisible(
        row,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      expect(tester.widget<SwitchListTile>(row).value, isFalse);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(row).value, isTrue);
    });
  });

  test('the switch is kept', () {
    const off = QuranReaderPreferences();
    expect(off.goesOnWithNextSurah, isFalse);
    final on = off.copyWith(goesOnWithNextSurah: true);
    expect(
      QuranReaderPreferences.fromJson(on.toJson()).goesOnWithNextSurah,
      isTrue,
    );
    expect(
      QuranReaderPreferences.fromJson(const {}).goesOnWithNextSurah,
      isFalse,
    );
  });
}
