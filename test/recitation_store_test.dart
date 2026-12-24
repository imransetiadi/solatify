import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solatify/features/quran/data/recitation_store.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/recitation_size.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/recitation_provider.dart';

/// Recitations that are downloaded to listen to them without internet.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory parent;
  late List<int> asked;
  late Future<http.Response> Function(int ayah) answer;

  http.Response audio(int ayah) => http.Response.bytes(
    List.filled(ayah, 1),
    200,
    headers: {'content-type': 'audio/mpeg'},
  );

  RecitationStore newStore() => RecitationStore(
    parentFolder: () async => parent,
    temporaryFolder: () async => Directory('${parent.path}/temporary'),
    pauseBeforeRetry: Duration.zero,
    newClient: () => MockClient((request) {
      final ayah = int.parse(
        request.url.pathSegments.last.replaceFirst('.mp3', ''),
      );
      expect('${request.url}', Verse.recitationUrl(ayah));
      asked.add(ayah);
      return answer(ayah);
    }),
  );

  setUp(() async {
    parent = await Directory.systemTemp.createTemp('recitations');
    asked = [];
    answer = (ayah) async => audio(ayah);
  });
  tearDown(() => parent.delete(recursive: true));

  final never = Completer<void>().future;
  const basmalah = RecitationStore.basmalah;

  Future<List<int>> download(
    RecitationStore store,
    int surah, {
    required int firstAyah,
    required int verses,
    Future<void>? stopped,
  }) async {
    final progress = <int>[];
    await store.download(
      surah,
      firstAyah: firstAyah,
      verses: verses,
      onProgress: progress.add,
      stopped: stopped ?? never,
    );
    return progress;
  }

  group('the files', () {
    test('a surah is kept verse by verse, under its own numbers', () async {
      final store = newStore();
      expect(await store.all(), isEmpty);
      // Al-Ikhlas: the ayahs 6222 to 6225 of the Qur'an.
      final progress = await download(store, 112, firstAyah: 6222, verses: 4);
      expect(progress, [0, 1, 2, 3, 4]);
      // And the basmalah, which is verse 1 of the Qur'an.
      expect(asked..sort(), [1, 6222, 6223, 6224, 6225]);
      expect(await store.all(), {
        112: (verses: 4, bytes: 6222 + 6223 + 6224 + 6225, isComplete: true),
      });

      final fileOf = await store.filesOf(112);
      expect(await File.fromUri(fileOf(3)!).length(), 6224);
      expect(await File.fromUri(fileOf(basmalah)!).length(), 1);
      expect(fileOf(5), isNull);
      expect((await store.filesOf(113))(1), isNull);

      await store.delete(112);
      expect(await store.all(), isEmpty);
      expect((await store.filesOf(112))(3), isNull);
    });

    test('the basmalah is kept once for all surahs', () async {
      final store = newStore();
      Future<Uri?> kept() async => (await store.filesOf(112))(basmalah);

      // It is a verse of the first, and the other has none.
      await download(store, 1, firstAyah: 1, verses: 7);
      await download(store, 9, firstAyah: 1236, verses: 2);
      expect(asked, hasLength(9));
      expect((await kept())!.path, endsWith('/1/1.mp3'));

      await download(store, 112, firstAyah: 6222, verses: 4);
      await download(store, 113, firstAyah: 6226, verses: 5);
      expect(asked.where((ayah) => ayah == 1), hasLength(2));
      for (final surah in [1, 9, 113]) {
        await store.delete(surah);
      }
      expect(await File.fromUri((await kept())!).length(), 1);
      await store.delete(112);
      expect(await kept(), isNull);
      expect(parent.listSync(recursive: true).whereType<File>(), isEmpty);
    });

    test('a part that is repeated is fetched once', () async {
      final store = newStore();
      Future<void> fetch(int surah, List<int> verses, {int before = 0}) =>
          store.fetchForRepeating(surah, {
            for (final verse in verses)
              verse: Verse.recitationUrl(before + verse),
          }, stopped: never);

      await fetch(1, [1, 2, 3]);
      expect(asked..sort(), [1, 2, 3]);
      var fileOf = await store.filesOf(1);
      expect(await File.fromUri(fileOf(3)!).length(), 3);
      expect(fileOf(4), isNull);
      // Not one of the surahs that somebody keeps.
      expect(await store.all(), isEmpty);

      // The same again needs no internet, and what is not needed goes.
      asked.clear();
      await fetch(1, [2, 3, 4]);
      expect(asked, [4]);
      fileOf = await store.filesOf(1);
      expect(
        [for (var i = 1; i <= 4; i++) fileOf(i) != null],
        [false, true, true, true],
      );
      asked.clear();
      await fetch(112, [1], before: 6221);
      expect(asked, [6222]);
      expect((await store.filesOf(1))(2), isNull);

      // Nor does a surah that is kept.
      await download(store, 113, firstAyah: 6226, verses: 5);
      asked.clear();
      await fetch(113, [1, 2], before: 6225);
      expect(asked, isEmpty);

      // Without internet it does not try for long.
      answer = (_) async => throw http.ClientException('offline');
      await expectLater(
        fetch(114, [1], before: 6230),
        throwsA(isA<http.ClientException>()),
      );
      expect(asked, [6231]);
    });

    test('a download that was broken off goes on where it stopped', () async {
      final store = newStore();
      answer = (ayah) async =>
          ayah == 4 ? throw const SocketException('no network') : audio(ayah);
      await expectLater(
        download(store, 1, firstAyah: 1, verses: 7),
        throwsA(isA<SocketException>()),
      );
      // Tried again before giving up.
      expect(asked.where((ayah) => ayah == 4), hasLength(3));
      final kept = (await store.all())[1]!;
      expect(kept.isComplete, isFalse);
      expect(kept.verses, inInclusiveRange(3, 6));
      // What is there can be listened to.
      final fileOf = await store.filesOf(1);
      expect(fileOf(1), isNotNull);
      expect(fileOf(4), isNull);

      asked.clear();
      answer = (ayah) async => audio(ayah);
      final progress = await download(store, 1, firstAyah: 1, verses: 7);
      expect(progress.first, kept.verses);
      expect(progress.last, 7);
      expect(asked, hasLength(7 - kept.verses));
      expect((await store.all())[1]!.isComplete, isTrue);
    });

    test('files that a dying phone left empty are fetched again', () async {
      await download(newStore(), 1, firstAyah: 1, verses: 7);
      final folder = '${parent.path}/recitations/ar.alafasy';
      for (final verse in [2, 5]) {
        File('$folder/1/$verse.mp3').writeAsBytesSync(const []);
      }

      final store = newStore();
      expect((await store.filesOf(1))(2), isNull, reason: 'streamed');
      expect((await store.filesOf(1))(3), isNotNull);
      expect(await store.all(), {
        1: (verses: 5, bytes: 1 + 3 + 4 + 6 + 7, isComplete: false),
      });
      expect((await store.filesOf(1))(3), isNotNull);

      asked.clear();
      final progress = await download(store, 1, firstAyah: 1, verses: 7);
      expect(asked..sort(), [2, 5]);
      expect(progress, [5, 6, 7]);
      expect((await store.all())[1]!.isComplete, isTrue);
      expect(Directory('$folder/1.part').existsSync(), isFalse);
    });

    test('a page of the Wi-Fi or half a file is not a recitation', () async {
      for (final wrong in [
        http.Response('<html>', 200, headers: {'content-type': 'text/html'}),
        http.Response('', 404, headers: {'content-type': 'audio/mpeg'}),
      ]) {
        final store = newStore();
        answer = (_) async => wrong;
        await expectLater(
          download(store, 1, firstAyah: 1, verses: 7),
          throwsA(isA<http.ClientException>()),
        );
        expect((await store.all())[1]!.verses, 0);
      }

      final store = RecitationStore(
        parentFolder: () async => parent,
        pauseBeforeRetry: Duration.zero,
        newClient: () => MockClient.streaming(
          (_, _) async => http.StreamedResponse(
            Stream.value([1, 2, 3]),
            200,
            contentLength: 10,
            headers: {'content-type': 'audio/mpeg'},
          ),
        ),
      );
      await expectLater(
        download(store, 1, firstAyah: 1, verses: 7),
        throwsA(isA<http.ClientException>()),
      );
      expect((await store.all())[1]!.verses, 0);
    });

    test('a download that is stopped ends without an error', () async {
      final store = newStore();
      final stopped = Completer<void>();
      answer = (ayah) async {
        if (ayah == 5) stopped.complete();
        return audio(ayah);
      };
      await download(
        store,
        1,
        firstAyah: 1,
        verses: 7,
        stopped: stopped.future,
      );
      final kept = (await store.all())[1]!;
      expect(kept.isComplete, isFalse);
      expect(kept.verses, lessThan(7));
    });
  });

  group('one surah after the other', () {
    Surah surah(int number, int verses) => Surah(
      number: number,
      name: 'Surah $number',
      translation: '',
      numberOfVerses: verses,
      revelation: '',
    );
    final surahs = [surah(1, 7), surah(2, 10), surah(3, 5)];

    late ProviderContainer container;
    RecitationsState now() => container.read(recitationsProvider);
    RecitationsNotifier recitations() =>
        container.read(recitationsProvider.notifier);
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 150));
    setUp(() {
      container = ProviderContainer(
        overrides: [recitationStoreProvider.overrideWith((_) => newStore())],
      );
      container.listen(recitationsProvider, (_, _) {});
    });
    tearDown(() => container.dispose());

    Future<RecitationsState> afterNewStart() async {
      final next = ProviderContainer(
        overrides: [recitationStoreProvider.overrideWith((_) => newStore())],
      );
      addTearDown(next.dispose);
      next.listen(recitationsProvider, (_, _) {});
      await settle();
      return next.read(recitationsProvider);
    }

    test('the verses are counted from the start of the Qur\'an', () async {
      recitations().keep(surahs[2], surahs);
      recitations().keep(surahs[0], surahs);
      // A second tap changes nothing.
      recitations().keep(surahs[0], surahs);
      expect(now().bySurah[1]!.status, RecitationStatus.waiting);
      await settle();
      expect(asked.take(5).toList()..sort(), [18, 19, 20, 21, 22]);
      expect(asked[5], 1, reason: 'the basmalah');
      expect(asked.skip(6).toList()..sort(), [1, 2, 3, 4, 5, 6, 7]);
      expect(now().bySurah.keys, unorderedEquals([1, 3]));
      expect(
        now().bySurah.values.map((r) => r.status),
        everyElement(RecitationStatus.kept),
      );
      expect(now().bytes, 1 + 2 + 3 + 4 + 5 + 6 + 7 + 18 + 19 + 20 + 21 + 22);
      expect(now().failureCount, 0);

      // They are still there after a new start of the app.
      expect((await afterNewStart()).bySurah.keys.toSet(), {1, 3});

      await recitations().delete(3);
      expect(now().bySurah.keys, [1]);
    });

    test('without a connection all stop, and go on later', () async {
      answer = (_) async => throw const SocketException('no network');
      recitations().keep(surahs[0], surahs);
      recitations().keep(surahs[1], surahs);
      await settle();
      expect(now().bySurah, isEmpty);
      expect(now().failure, RecitationFailure.connection);
      expect(now().failureCount, 1);
      // Nothing to continue either, though a folder was made.
      expect((await afterNewStart()).bySurah, isEmpty);

      // Still nothing when the app comes back: not told a second time.
      recitations().didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(now().bySurah, isEmpty);
      expect(now().failureCount, 1);

      answer = (ayah) async => audio(ayah);
      recitations().didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(now().bySurah.keys.toSet(), {1, 2});
      expect(now().bySurah[2]!.status, RecitationStatus.kept);
    });

    test('a stopped surah stays stopped, the next one goes on', () async {
      final slow = Completer<void>();
      answer = (ayah) async {
        if (ayah > 3 && ayah <= 7) await slow.future;
        return audio(ayah);
      };
      recitations().keep(surahs[0], surahs);
      recitations().keep(surahs[1], surahs);
      await settle();
      expect(now().bySurah[1]!.status, RecitationStatus.downloading);
      expect(now().bySurah[1]!.verses, 3);
      await recitations().stop(1);
      expect(now().bySurah[1]!.status, RecitationStatus.stopped);
      slow.complete();
      await settle();
      expect(now().bySurah[1]!.status, RecitationStatus.stopped);
      expect(now().bySurah[2]!.status, RecitationStatus.kept);
      expect(now().failureCount, 0);

      // It does not start by itself.
      asked.clear();
      recitations().didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(asked, isEmpty);

      recitations().keep(surahs[0], surahs);
      await settle();
      expect(now().bySurah[1]!.status, RecitationStatus.kept);
    });

    test('a full phone is told as such', () async {
      // A file where the folder should be cannot be written to.
      await File('${parent.path}/recitations').writeAsString('');
      recitations().keep(surahs[0], surahs);
      await settle();
      expect(now().failure, RecitationFailure.space);
      asked.clear();
      recitations().didChangeAppLifecycleState(AppLifecycleState.resumed);
      await settle();
      expect(asked, isEmpty);
    });
  });

  test('sizes are written in the language of the app', () {
    expect(megabytes(recitationBytes(1), 'id'), '0,8 MB');
    expect(megabytes(recitationBytes(1), 'en'), '0.8 MB');
    expect(megabytes(recitationBytes(2), 'id'), '121 MB');
    expect(megabytes(1789964739, 'id'), '1,8 GB');
    for (var surah = 1; surah <= 114; surah++) {
      expect(recitationBytes(surah), greaterThanOrEqualTo(200000));
    }
  });
}
