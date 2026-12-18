import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:solatify/features/quran/data/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('quran_bundled_test');
    Hive.init(tempDir.path);
    await Hive.openBox<dynamic>('settings');
    await Hive.openBox<dynamic>('quran_index');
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
      final list = await repository.getSurahList();
      expect(list, hasLength(114));
      final surah = await repository.getSurahDetail(112);
      expect(surah.bundled, isTrue);
      expect(surah.verses, hasLength(4));
    },
  );

  test('online data still wins over the bundled text', () async {
    final repository = QuranRepository(
      client: MockClient((request) async {
        if (request.url.path.endsWith('/surah/112')) {
          return http.Response(
            '{"data":{"number":112,"name":{"transliteration":{"id":"Al-Ikhlas"}},'
            '"numberOfVerses":1,"verses":[{"number":{"inSurah":1},'
            '"text":{"arab":"x"},"translation":{"id":"t","en":"e"}}]}}',
            200,
          );
        }
        return http.Response('{}', 404);
      }),
    );
    final surah = await repository.getSurahDetail(112);
    expect(surah.bundled, isFalse);
  });
}
