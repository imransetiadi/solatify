import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// Stands in for the native side of just_audio and notes what it is told.
class _NativePlayer {
  _NativePlayer(this.messenger) {
    messenger.setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.just_audio.methods'),
      (call) async {
        if (call.method == 'init') {
          final id = (call.arguments as Map)['id'];
          messenger
            ..setMockMethodCallHandler(
              MethodChannel('com.ryanheise.just_audio.methods.$id'),
              _handle,
            )
            ..setMockStreamHandler(
              EventChannel('com.ryanheise.just_audio.events.$id'),
              MockStreamHandler.inline(
                onListen: (_, events) => _events = events,
              ),
            )
            ..setMockStreamHandler(
              EventChannel('com.ryanheise.just_audio.data.$id'),
              MockStreamHandler.inline(onListen: (_, _) {}),
            );
        }
        return <String, Object?>{};
      },
    );
  }

  final TestDefaultBinaryMessenger messenger;
  MockStreamHandlerEventSink? _events;
  int? loopMode;
  bool isPlaying = false;
  final loaded = <List<String>>[];
  int? startIndex;

  /// What ExoPlayer and AVPlayer report when verse number [index] of the list
  /// cannot be loaded, or [code] for another reason.
  void breakOff(int index, {int code = 0}) => _events?.success({
    'processingState': 0,
    'updateTime': DateTime.now().millisecondsSinceEpoch,
    'updatePosition': 0,
    'bufferedPosition': 0,
    'duration': null,
    'currentIndex': index,
    'errorCode': code,
    'errorMessage': 'Source error',
  });

  Future<Object?> _handle(MethodCall call) async {
    final arguments = call.arguments as Map;
    if (call.method == 'setLoopMode') loopMode = arguments['loopMode'] as int;
    if (call.method == 'play') isPlaying = true;
    if (call.method == 'load') {
      final source = arguments['audioSource'] as Map;
      loaded.add([
        for (final child in source['children'] as List)
          (child as Map)['uri'] as String,
      ]);
      startIndex = arguments['initialIndex'] as int?;
      const ready = 3;
      _events?.success({
        'processingState': ready,
        'updateTime': DateTime.now().millisecondsSinceEpoch,
        'updatePosition': 0,
        'bufferedPosition': 0,
        'duration': 5000000,
        'currentIndex': arguments['initialIndex'],
      });
    }
    return <String, Object?>{'duration': 5000000};
  }
}

class _FakeAudio extends QuranAudioNotifier {
  _FakeAudio() : super.withoutPlayer(QuranAudioState());

  (int, VerseRange)? asked;

  @override
  Future<void> repeatVerses(Surah surah, VerseRange range) async {
    asked = (surah.number, range);
    show(surah.number, range.first, repeating: range);
  }

  void show(int surah, int verse, {VerseRange? repeating}) =>
      state = QuranAudioState(
        playingSurah: surah,
        playingSurahName: 'Al-Baqarah',
        playingVerse: verse,
        isPlaying: true,
        repeating: repeating,
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late final Surah baqarah;
  setUpAll(() async => baqarah = await BundledQuran().surah(2));

  group('the player', () {
    // LoopMode.off and LoopMode.all of just_audio.
    const once = 0;
    const again = 2;

    late _NativePlayer native;
    late Directory folder;
    late ProviderContainer container;
    late QuranAudioNotifier audio;
    late Completer<void> internet;

    setUp(() async {
      native = _NativePlayer(
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger,
      );
      folder = await Directory.systemTemp.createTemp('repeat');
      internet = Completer()..complete();
      container = ProviderContainer(
        overrides: [
          recitationStoreProvider.overrideWithValue(
            RecitationStore(
              parentFolder: () async => Directory('${folder.path}/kept'),
              temporaryFolder: () async => folder,
              newClient: () => MockClient((request) async {
                await internet.future;
                return http.Response(
                  'sound',
                  200,
                  headers: {'content-type': 'audio/mpeg'},
                );
              }),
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

    test('goes round the chosen verses, and through others once', () async {
      await audio.repeatVerses(baqarah, (first: 3, last: 5));
      expect(native.loopMode, again);
      // Fetched once: from the internet it would be again in every round.
      expect(native.loaded.last, [
        for (final verse in [3, 4, 5])
          Uri.file(
            '${folder.path}/repeated/ar.alafasy/2/$verse.mp3',
          ).toString(),
      ]);
      var state = container.read(quranAudioProvider);
      expect(state.repeating, (first: 3, last: 5));
      expect(state.playingVerse, 3);
      expect(state.copyWith(isPlaying: true).repeating, state.repeating);

      // Another verse than those: it alone, and only once.
      expect(await audio.seekToVerse(2, 9), isFalse);
      await audio.playVerse(
        surahNumber: 2,
        verseNumber: 9,
        audioUrl: baqarah.verses![8].audioUrl,
      );
      expect(native.loopMode, once);
      state = container.read(quranAudioProvider);
      expect(state.repeating, isNull);

      await audio.repeatVerses(baqarah, (first: 7, last: 7));
      expect(native.loopMode, again);
      expect(native.loaded.last.single, endsWith('/2/7.mp3'));
      await audio.stop();
      expect(container.read(quranAudioProvider).repeating, isNull);

      await audio.playSurahSequentially(baqarah);
      expect(native.loopMode, once);
      expect(native.loaded.last, hasLength(286));
      expect(native.startIndex, 0);
    });

    test('begins with the verse asked for and has the others too', () async {
      await audio.playSurahSequentially(baqarah, from: 255);
      expect(native.loaded.last, hasLength(286));
      expect(native.startIndex, 254);
      expect(container.read(quranAudioProvider).playingVerse, 255);
    });

    test('says so when the internet is lost in the middle', () async {
      QuranAudioState now() => container.read(quranAudioProvider);
      Future<void> settle() =>
          Future<void>.delayed(const Duration(milliseconds: 50));

      await audio.playSurahSequentially(baqarah, from: 255);
      await settle();
      expect(now().isPlaying, isTrue);

      native.breakOff(255);
      await settle();
      expect(now().isActive, isFalse, reason: 'it does not go on "playing"');
      expect(now().failureCount, 1);
      expect(audio.canRetry, isTrue);

      // "Try again" goes on with the verse that was missing.
      await audio.retryAfterFailure();
      await settle();
      expect(native.loaded.last, hasLength(286));
      expect(native.startIndex, 255);
      expect(now().isPlaying, isTrue);
      expect(now().playingVerse, 256);
      expect(now().failureCount, 1);

      // The old error does not end a new recitation.
      native.breakOff(255);
      await settle();
      expect(now().failureCount, 2);
      await audio.playSurahSequentially(baqarah);
      await settle();
      expect(now().isPlaying, isTrue);
      expect(now().playingVerse, 1);
      expect(now().failureCount, 2);

      // Nor does it end one whose verses are still being fetched.
      internet = Completer();
      final repeating = audio.repeatVerses(baqarah, (first: 3, last: 3));
      await settle();
      native.breakOff(0);
      await settle();
      expect(now().failureCount, 2);
      internet.complete();
      await repeating;
      await settle();
      expect(now().isPlaying, isTrue);
      expect(now().playingVerse, 3);

      // Loading that was ended on purpose is no failure.
      native.breakOff(0, code: 10000000);
      await settle();
      expect(now().failureCount, 2);
    });

    test('tells the progress a few times a second', () async {
      await audio.repeatVerses(baqarah, (first: 3, last: 3));
      final told = <Duration>{};
      final listening = container.listen(
        quranAudioProvider,
        (_, state) => told.add(state.progress),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      listening.close();
      expect(told.length, inInclusiveRange(2, 10));
    });

    test('streams a long part', () async {
      await audio.repeatVerses(baqarah, (first: 1, last: 21));
      expect(native.loopMode, again);
      expect(native.loaded.last, [
        for (final verse in baqarah.verses!.take(21)) verse.audioUrl,
      ]);
    });

    test('waits for the verses, unless it is stopped', () async {
      internet = Completer();
      final start = audio.repeatVerses(baqarah, (first: 3, last: 5));
      await pumpEventQueue();
      expect(container.read(quranAudioProvider).isLoading, isTrue);
      expect(native.loaded, isEmpty);
      // What the player still holds is not that part.
      expect(await audio.seekToVerse(2, 4), isTrue);
      await audio.resume();
      expect(native.isPlaying, isFalse);

      await audio.stop();
      await start;
      internet.complete();
      await pumpEventQueue();
      expect(native.loaded, isEmpty);
      expect(container.read(quranAudioProvider).isActive, isFalse);
    });

    test('streams what cannot be fetched', () async {
      internet = Completer()..completeError(http.ClientException('offline'));
      internet.future.ignore();
      await audio.repeatVerses(baqarah, (first: 3, last: 3));
      expect(native.loaded.last, [baqarah.verses![2].audioUrl]);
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
    await tester.tap(find.text('Ulangi ayat'));
    await tester.pumpAndSettle();
  }

  final first = find.widgetWithText(TextField, 'Dari');
  final last = find.widgetWithText(TextField, 'Sampai');
  String textIn(WidgetTester tester, Finder field) =>
      tester.widget<TextField>(field).controller!.text;
  VoidCallback? start(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Putar'))
      .onPressed;

  testWidgets('one tap repeats the verse being read', (tester) async {
    final audio = await open(tester, verse: 255);
    await openDialog(tester);
    expect(textIn(tester, first), '255');
    expect(textIn(tester, last), '255');

    await tester.tap(find.widgetWithText(FilledButton, 'Putar'));
    await tester.pumpAndSettle();
    expect(audio.asked, (2, (first: 255, last: 255)));
    expect(find.text('Ayat 255 · diulang'), findsOneWidget);
  });

  testWidgets('a part is repeated, and suggested again', (tester) async {
    final audio = await open(tester);
    await openDialog(tester);
    await tester.enterText(first, '3');
    await tester.enterText(last, '5');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(audio.asked, (2, (first: 3, last: 5)));
    expect(find.text('Ayat 3 · ulang 3–5'), findsOneWidget);

    audio.show(2, 4, repeating: (first: 3, last: 5));
    await tester.pumpAndSettle();
    await openDialog(tester);
    expect(textIn(tester, first), '3');
    expect(textIn(tester, last), '5');

    await tester.tap(find.text('Seluruh surah'));
    await tester.pump();
    expect(textIn(tester, first), '1');
    expect(textIn(tester, last), '286');
    expect(start(tester), isNotNull);
  });

  testWidgets('starts only with verses that are there', (tester) async {
    await open(tester);
    await openDialog(tester);
    expect(find.text('1–286'), findsNWidgets(2));
    await tester.enterText(first, '5');
    await tester.pump();
    expect(find.text('5–286'), findsOneWidget);
    expect(textIn(tester, last), '5');
    expect(start(tester), isNotNull);
    for (final (from, to, works) in [
      ('5', '3', false),
      ('0', '3', false),
      ('280', '287', false),
      ('', '3', false),
      ('280', '286', true),
    ]) {
      await tester.enterText(first, from);
      await tester.enterText(last, to);
      await tester.pump();
      expect(start(tester) != null, works, reason: '$from to $to');
    }
  });

  testWidgets('the small player says what is repeated', (tester) async {
    final audio = _FakeAudio();
    await tester.pumpWidget(
      app(audio, const Scaffold(body: QuranMiniPlayer()), language: 'en'),
    );
    audio.show(2, 4, repeating: (first: 3, last: 5));
    await tester.pumpAndSettle();
    expect(find.text('Verse 4 · repeating 3–5'), findsOneWidget);
  });
}
