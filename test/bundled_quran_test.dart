import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bundled = BundledQuran();

  test('the index lists 114 surahs and 6,236 verses', () async {
    final list = await bundled.surahList();
    expect(list, hasLength(114));
    expect(list.fold<int>(0, (sum, s) => sum + s.numberOfVerses), 6236);
  });

  test('every surah has Arabic and Indonesian text for every verse', () async {
    for (var n = 1; n <= 114; n++) {
      final surah = await bundled.surah(n);
      expect(surah.bundled, isTrue);
      expect(surah.verses, hasLength(surah.numberOfVerses), reason: '$n');
      for (final verse in surah.verses!) {
        expect(verse.arabic.trim(), isNotEmpty, reason: '$n:${verse.number}');
        expect(
          verse.translation.trim(),
          isNotEmpty,
          reason: '$n:${verse.number}',
        );
      }
    }
  });

  test('text is served as Tanzil distributes it', () async {
    final fatihah = await bundled.surah(1);
    final firstLine = File(
      BundledQuran.arabicAsset,
    ).readAsLinesSync().firstWhere((l) => l.startsWith('1|1|'));
    expect(fatihah.verses!.first.arabic, firstLine.substring('1|1|'.length));
    expect(
      fatihah.verses!.first.translation,
      'Dengan menyebut nama Allah Yang Maha Pemurah lagi Maha Penyayang.',
    );
    // Tanzil puts the Basmalah inside verse 1 of the other surahs; it is
    // not stripped.
    final baqarah = await bundled.surah(2);
    final baqarahLine = File(
      BundledQuran.arabicAsset,
    ).readAsLinesSync().firstWhere((l) => l.startsWith('2|1|'));
    expect(baqarah.verses!.first.arabic, baqarahLine.substring('2|1|'.length));
    expect(
      baqarah.verses!.first.arabic,
      startsWith(fatihah.verses!.first.arabic),
    );
    final tawbah = await bundled.surah(9);
    expect(
      tawbah.verses!.first.arabic,
      isNot(startsWith(fatihah.verses!.first.arabic)),
    );
  });

  test(
    'the Basmalah is split from verse 1 without losing a character',
    () async {
      // Tanzil writes the ba with a shadda in surahs 95 and 97.
      String plain(String s) => s.replaceFirst('\u0628\u0651', '\u0628');
      final basmalah = (await bundled.surah(1)).verses!.first.arabic;
      for (var n = 1; n <= 114; n++) {
        final first = (await bundled.surah(n)).verses!.first.arabic;
        final split = BundledQuran.splitBasmalah(n, first);
        if (n == 1 || n == 9) {
          expect(split.basmalah, isNull, reason: 'surah $n');
          expect(split.verse, first);
          continue;
        }
        expect(plain(split.basmalah!), plain(basmalah), reason: 'surah $n');
        expect(split.verse, isNotEmpty);
        expect('${split.basmalah} ${split.verse}', first);
      }
    },
  );

  test(
    'bundled verses can be recited, by their number in the Qur\'an',
    () async {
      String fileOf(Surah surah, int verse) =>
          Uri.parse(surah.verses![verse - 1].audioUrl).pathSegments.last;

      final fatihah = await bundled.surah(1);
      expect(fileOf(fatihah, 1), '1.mp3');
      expect(fileOf(await bundled.surah(2), 1), '8.mp3');
      // 6222 is what the online API gives for Al-Ikhlas 1.
      expect(fileOf(await bundled.surah(112), 1), '6222.mp3');
      expect(fileOf(await bundled.surah(114), 6), '6236.mp3');
      expect(fatihah.verses!.first.audioUrl, contains('ar.alafasy'));
    },
  );

  test('the Tanzil files keep their notices and terms', () {
    final arabic = File(BundledQuran.arabicAsset).readAsStringSync();
    expect(arabic, contains('Creative Commons Attribution 3.0'));
    expect(arabic, contains('CHANGING IT IS NOT ALLOWED'));
    expect(arabic, contains('tanzil.net'));
    final translation = File(BundledQuran.translationAsset).readAsStringSync();
    expect(translation, contains('Indonesian Ministry of Religious Affairs'));
    expect(translation, contains('Source: Tanzil.net'));
  });

  test('the big text files are read once, not on every surah open', () async {
    final counting = _CountingBundle();
    final fresh = BundledQuran(bundle: counting);
    for (var n = 1; n <= 114; n++) {
      await fresh.surah(n);
    }
    expect(counting.loads[BundledQuran.arabicAsset], 1);
    expect(counting.loads[BundledQuran.translationAsset], 1);
  });
}

class _CountingBundle extends CachingAssetBundle {
  final loads = <String, int>{};

  @override
  Future<ByteData> load(String key) => rootBundle.load(key);

  @override
  Future<String> loadString(String key, {bool cache = true}) {
    loads[key] = (loads[key] ?? 0) + 1;
    return rootBundle.loadString(key, cache: cache);
  }
}
