import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/surah_detail_screen.dart';
import 'package:solatify/features/quran/presentation/widgets/quran_mini_player.dart';

import 'support/native_player.dart';

class _FakeAudio extends QuranAudioNotifier {
  _FakeAudio() : super.withoutPlayer(QuranAudioState());

  final asked = <Object?>[];

  @override
  Future<void> setSleepTimer(Duration? time) async {
    asked.add(time);
    state = state.copyWith(stopsIn: () => time?.inMinutes);
  }

  @override
  Future<void> playSurahSequentially(Surah surah, {int from = 1}) async {
    asked.add('play $from');
    show(from, stopsIn: state.stopsIn);
  }

  @override
  Future<void> resume() async => asked.add('resume');

  void show(int verse, {int? stopsIn, bool isPlaying = true}) =>
      state = QuranAudioState(
        playingSurah: 2,
        playingSurahName: 'Al-Baqarah',
        playingVerse: verse,
        isPlaying: isPlaying,
        stopsIn: stopsIn,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late final Surah baqarah;
  setUpAll(() async => baqarah = await BundledQuran().surah(2));

  group('the player', () {
    const soon = Duration(milliseconds: 60);
    Future<void> wait(Duration time) => Future<void>.delayed(time);

    late NativePlayer native;
    late Directory folder;
    late ProviderContainer container;
    late QuranAudioNotifier audio;
    QuranAudioState state() => container.read(quranAudioProvider);

    setUp(() async {
      native = NativePlayer(
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger,
      );
      folder = await Directory.systemTemp.createTemp('sleep');
      container = ProviderContainer(
        overrides: [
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

    test('finishes the verse, then stops', () async {
      await audio.playSurahSequentially(baqarah, from: 3);
      await audio.setSleepTimer(soon);
      expect(state().stopsIn, 1);
      // The basmalah is the first of the list.
      native.reach(5);
      await wait(soon * 2);
      expect(state().stopsIn, 0);
      expect(state().playingVerse, 5);
      expect(state().isPlaying, isTrue);
      expect(native.count, 6, reason: 'verse 5 is the last one');

      native.reach(5, finished: true);
      await wait(soon);
      expect(state().isActive, isFalse);
      expect(state().stopsIn, isNull);
    });

    test('does not end between the basmalah and its verse', () async {
      await audio.playSurahSequentially(baqarah);
      await audio.setSleepTimer(soon);
      await wait(soon * 2);
      expect(state().stopsIn, 0);
      expect(native.count, 2);

      native.reach(1);
      await wait(soon);
      expect(state().playingVerse, 1);
      native.reach(1, finished: true);
      await wait(soon);
      expect(state().isActive, isFalse);
    });

    test('ends a part that is repeated', () async {
      await audio.repeatVerses(baqarah, (first: 7, last: 7));
      await audio.setSleepTimer(soon);
      expect(native.loopMode, isNot(0));
      await wait(soon * 2);
      expect(native.loopMode, 0);
      expect(native.count, 1);
    });

    test('goes on with another verse, until it is taken away', () async {
      await audio.setSleepTimer(const Duration(minutes: 30));
      await audio.playSurahSequentially(baqarah);
      expect(state().stopsIn, 30);
      await audio.playSurahSequentially(baqarah, from: 9);
      expect(state().stopsIn, 30);

      await audio.setSleepTimer(null);
      expect(state().stopsIn, isNull);
      expect(state().isActive, isTrue);

      await audio.setSleepTimer(soon);
      await audio.stop();
      expect(state().stopsIn, isNull);
      await audio.playSurahSequentially(baqarah);
      await wait(soon * 2);
      expect(native.count, 287, reason: 'the timer ended with the recitation');
    });

    test('more time in the last verse brings back the others', () async {
      await audio.playSurahSequentially(baqarah, from: 3);
      await audio.setSleepTimer(soon);
      await wait(soon * 2);
      expect(native.count, 4);

      await audio.setSleepTimer(const Duration(minutes: 15));
      expect(native.count, 287);
      expect(state().playingVerse, 3);
      expect(state().stopsIn, 15);
    });

    test('paused in the last verse, it stays paused', () async {
      await audio.playSurahSequentially(baqarah, from: 3);
      final loads = native.loaded.length;
      await audio.setSleepTimer(soon);
      await wait(soon * 2);
      await audio.pause();
      await wait(soon);
      expect(state().stopsIn, 0);

      await audio.setSleepTimer(null);
      await wait(soon);
      expect(state().isPlaying, isFalse);
      expect(native.isPlaying, isFalse);
      expect(state().stopsIn, isNull);
      expect(native.count, 287, reason: 'all verses are there again');
      expect(native.loaded, hasLength(loads), reason: 'the verse goes on');

      await audio.resume();
      native.reach(4);
      await wait(soon);
      expect(state().playingVerse, 4);
      expect(state().isPlaying, isTrue);
    });

    test('the bar of a paused verse does not go back to its start', () async {
      await audio.playSurahSequentially(baqarah, from: 3);
      native.reach(3, position: const Duration(seconds: 2));
      await audio.pause();
      await wait(soon);
      expect(
        state().progress,
        greaterThanOrEqualTo(const Duration(seconds: 2)),
      );

      // More of the verse has been loaded.
      native.reach(3, position: const Duration(seconds: 2));
      await wait(soon);
      expect(
        state().progress,
        greaterThanOrEqualTo(const Duration(seconds: 2)),
      );

      native.reach(4);
      await wait(soon);
      expect(state().playingVerse, 4);
      expect(state().progress, Duration.zero);
    });

    test('a part goes round again when the timer is taken away', () async {
      await audio.repeatVerses(baqarah, (first: 7, last: 9));
      final verses = [...native.sounds];
      await audio.setSleepTimer(soon);
      await wait(soon * 2);
      expect(native.count, 1);

      await audio.setSleepTimer(null);
      expect(native.sounds, verses);
      expect(native.loopMode, 2);
    });

    test('another verse tapped in the last one starts anew', () async {
      await audio.playSurahSequentially(baqarah, from: 3);
      await audio.setSleepTimer(soon);
      await wait(soon * 2);
      expect(await audio.seekToVerse(2, 2), isFalse);
      await audio.playSurahSequentially(baqarah, from: 2);
      expect(native.count, 287);
      expect(state().stopsIn, isNull);
    });

    test('leaves a paused recitation where it is', () async {
      await audio.playSurahSequentially(baqarah, from: 3);
      await audio.setSleepTimer(soon);
      await audio.pause();
      await wait(soon * 2);
      expect(state().stopsIn, isNull);
      expect(state().playingVerse, 3);
      expect(native.count, 287);
    });
  });

  Widget app(_FakeAudio audio, Widget home, {String language = 'id'}) =>
      ProviderScope(
        overrides: [
          surahDetailProvider.overrideWith(
            (ref, number) => Stream.value(baqarah),
          ),
          quranAudioProvider.overrideWith((ref) => audio),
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
          home: home,
        ),
      );

  Future<_FakeAudio> open(WidgetTester tester, {int? verse}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final audio = _FakeAudio();
    await tester.pumpWidget(
      app(audio, SurahDetailScreen(surahId: 2, initialScrollVerse: verse)),
    );
    await tester.pumpAndSettle();
    return audio;
  }

  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(find.text('Aa'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Timer tidur'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Timer tidur'));
    await tester.pumpAndSettle();
  }

  Finder button(String label) => find.widgetWithText(FilledButton, label);

  testWidgets('with nothing playing, the recitation begins', (tester) async {
    final audio = await open(tester, verse: 255);
    await openDialog(tester);
    expect(find.textContaining('Sekarang'), findsNothing);
    await tester.tap(button('Mulai'));
    await tester.pumpAndSettle();
    expect(audio.asked, [const Duration(minutes: 30), 'play 255']);
    expect(find.text('Ayat 255 · berhenti 30 menit lagi'), findsOneWidget);
  });

  testWidgets('other times, and turning it off', (tester) async {
    final audio = await open(tester);
    audio.show(9);
    await tester.pump();
    await openDialog(tester);
    await tester.tap(find.text('60'));
    await tester.pump();
    await tester.tap(button('Mulai'));
    await tester.pumpAndSettle();
    expect(audio.asked, [const Duration(minutes: 60)]);

    audio.show(9, stopsIn: 42, isPlaying: false);
    await tester.pump();
    await openDialog(tester);
    expect(find.textContaining('Sekarang: 42 menit lagi.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '20');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(audio.asked.skip(1), [const Duration(minutes: 20), 'resume']);

    await openDialog(tester);
    await tester.tap(find.text('Matikan'));
    await tester.pumpAndSettle();
    expect(audio.asked.last, isNull);
    expect(find.textContaining('berhenti'), findsNothing);
  });

  testWidgets('takes only a number of minutes that makes sense', (
    tester,
  ) async {
    await open(tester);
    await openDialog(tester);
    for (final (minutes, works) in [
      ('', false),
      ('0', false),
      ('601', false),
      ('1', true),
      ('600', true),
    ]) {
      await tester.enterText(find.byType(TextField), minutes);
      await tester.pump();
      expect(
        tester.widget<FilledButton>(button('Mulai')).onPressed != null,
        works,
        reason: '"$minutes"',
      );
    }
  });

  testWidgets('the small player says when it ends', (tester) async {
    final audio = _FakeAudio();
    await tester.pumpWidget(
      app(audio, const Scaffold(body: QuranMiniPlayer()), language: 'en'),
    );
    audio.show(4, stopsIn: 12);
    await tester.pumpAndSettle();
    expect(find.text('Verse 4 · stops in 12 min'), findsOneWidget);
    audio.show(4, stopsIn: 0);
    await tester.pumpAndSettle();
    expect(find.text('Verse 4 · stops after this verse'), findsOneWidget);
  });
}
