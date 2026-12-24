import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';

import 'support/native_player.dart';

/// The files of verse 1 do not contain the basmalah. The app plays that of the
/// same reciter, verse 1 of Al-Fatihah, in front of them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late NativePlayer native;
  late Directory folder;
  late RecitationStore store;
  late ProviderContainer container;
  late QuranAudioNotifier audio;
  var isOnline = true;
  final basmalah = Verse.recitationUrl(1);
  QuranAudioState now() => container.read(quranAudioProvider);
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  setUp(() async {
    isOnline = true;
    native = NativePlayer(
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger,
    );
    folder = await Directory.systemTemp.createTemp('basmalah');
    store = RecitationStore(
      parentFolder: () async => Directory('${folder.path}/kept'),
      temporaryFolder: () async => folder,
      pauseBeforeRetry: Duration.zero,
      newClient: () => MockClient(
        (_) async => isOnline
            ? http.Response(
                'sound',
                200,
                headers: {'content-type': 'audio/mpeg'},
              )
            : throw http.ClientException('offline'),
      ),
    );
    container = ProviderContainer(
      overrides: [recitationStoreProvider.overrideWithValue(store)],
    );
    audio = container.read(quranAudioProvider.notifier);
  });
  tearDown(() async {
    container.dispose();
    await folder.delete(recursive: true);
  });

  test('comes first in every surah but Al-Fatihah and At-Tawbah', () async {
    for (var number = 1; number <= 114; number++) {
      final surah = await BundledQuran().surah(number);
      await audio.playSurahSequentially(surah);
      expect(native.loaded.last, [
        if (number != 1 && number != 9) basmalah,
        for (final verse in surah.verses!) verse.audioUrl,
      ], reason: surah.name);
      expect(native.startIndex, 0);
      expect(now().playingVerse, 1);
    }
  });

  test('leads to verse 1, and the numbers after it stay right', () async {
    final ikhlas = await BundledQuran().surah(112);
    await audio.playSurahSequentially(ikhlas);
    final heard = <int?>[];
    for (var index = 0; index < native.count; index++) {
      native.reach(index);
      await settle();
      heard.add(now().playingVerse);
    }
    expect(heard, [1, 1, 2, 3, 4]);

    await audio.playSurahSequentially(ikhlas, from: 3);
    expect(native.startIndex, 3);
    expect(now().playingVerse, 3);
  });

  test('comes with verse 1 alone and in every round of a part', () async {
    final ikhlas = await BundledQuran().surah(112);
    Future<void> play(int verse) => audio.playVerse(
      surahNumber: 112,
      verseNumber: verse,
      audioUrl: ikhlas.verses![verse - 1].audioUrl,
    );
    await play(1);
    expect(native.loaded.last, [basmalah, ikhlas.verses!.first.audioUrl]);
    await play(2);
    expect(native.loaded.last, [ikhlas.verses![1].audioUrl]);

    await audio.repeatVerses(ikhlas, (first: 1, last: 2));
    expect(now().repeating, (first: 1, last: 2));
    expect(
      [for (final uri in native.loaded.last) uri.split('/').last],
      ['0.mp3', '1.mp3', '2.mp3'],
      reason: 'fetched before the first round',
    );
    await audio.repeatVerses(ikhlas, (first: 2, last: 3));
    expect(native.loaded.last, hasLength(2));
  });

  test('is on the phone with a surah that is kept', () async {
    final ikhlas = await BundledQuran().surah(112);
    Future<void> keep() => store.download(
      112,
      firstAyah: 6222,
      verses: 4,
      onProgress: (_) {},
      stopped: Future.any([]),
    );
    await keep();
    isOnline = false;
    await audio.playSurahSequentially(ikhlas);
    expect(native.loaded.last, hasLength(5));
    expect(native.loaded.last, everyElement(startsWith('file:')));

    // Kept by an older version: works without it, and gets it later.
    final file = File('${folder.path}/kept/recitations/ar.alafasy/0.mp3');
    await file.delete();
    await audio.playSurahSequentially(ikhlas);
    await settle();
    expect(native.loaded.last, hasLength(4));
    expect(native.loaded.last, everyElement(startsWith('file:')));
    expect(now().failureCount, 0);

    isOnline = true;
    await audio.playSurahSequentially(ikhlas);
    await settle();
    expect(await file.exists(), isTrue);
    await audio.playSurahSequentially(ikhlas);
    expect(native.loaded.last, hasLength(5));
  });
}
