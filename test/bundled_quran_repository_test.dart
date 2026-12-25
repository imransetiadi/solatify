import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solatify/features/quran/data/quran_repository.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';

http.Response _ikhlas() => http.Response(
  '{"data":{"number":112,"name":{"transliteration":{"id":"Al-Ikhlas"}},'
  '"numberOfVerses":1,"verses":[{"number":{"inSurah":1},'
  '"text":{"arab":"x"},"translation":{"id":"t","en":"e"}}]}}',
  200,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('quran_bundled_test');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>('settings');
    await Hive.openBox<dynamic>('quran_surah_details');
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test(
    'offline with no cache, the repository serves the bundled text',
    () async {
      final repository = QuranRepository(
        client: MockClient(
          (_) async => throw const SocketException('Failed host lookup'),
        ),
      );
      final surah = await repository.readSurah(112).last;
      expect(surah.bundled, isTrue);
      expect(surah.verses, hasLength(4));
    },
  );

  test('the list of surahs does not ask the server', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await http.runWithClient(
      () async => expect(
        await container.read(surahListProvider.future),
        hasLength(114),
      ),
      () => MockClient((_) => fail('asked the server')),
    );
  });

  test('online data still wins over the bundled text', () async {
    final repository = QuranRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/surah/112')) return _ikhlas();
        return http.Response('{}', 404);
      }),
    );
    final surah = await repository.readSurah(112).last;
    expect(surah.bundled, isFalse);
  });

  test('the bundled text does not wait for the server', () async {
    final answer = Completer<http.Response>();
    final repository = QuranRepository(
      client: MockClient((_) => answer.future),
    );
    final surahs = StreamIterator(repository.readSurah(112));

    expect(await surahs.moveNext(), isTrue);
    expect(surahs.current.bundled, isTrue);

    answer.complete(_ikhlas());
    expect(await surahs.moveNext(), isTrue);
    expect(surahs.current.bundled, isFalse);
    expect(await surahs.moveNext(), isFalse);

    // From now on it is on the phone.
    expect((await repository.readSurah(112).single).bundled, isFalse);
  });

  test('the bundled text stays when the server never answers', () async {
    final repository = QuranRepository(
      client: MockClient((_) => Completer<http.Response>().future),
      requestTimeout: const Duration(milliseconds: 50),
    );
    final surahs = await repository.readSurah(112).toList();
    expect(surahs.map((s) => s.bundled), [true, true]);
    expect(surahs.map((s) => s.fetching), [true, false]);
  });

  test('without a fallback, the full timeout applies', () async {
    final repository = QuranRepository(
      offlineFallback: false,
      client: MockClient((_) => Completer<http.Response>().future),
      requestTimeout: const Duration(milliseconds: 400),
    );
    final watch = Stopwatch()..start();
    await expectLater(
      repository.readSurah(112).last,
      throwsA(isA<QuranLoadException>()),
    );
    expect(
      watch.elapsed,
      greaterThanOrEqualTo(const Duration(milliseconds: 350)),
    );
  });
}
