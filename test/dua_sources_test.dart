import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/duas/data/datasources/dua_local_data_source.dart';

/// Arabic letters only: no diacritics or Qur'anic marks, one form of alif,
/// ya and ta marbuta, so spelling conventions do not hide a real match.
String _normalize(String text) => text
    .replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp('[^\u0621-\u064A ]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// The Uthmani script writes some long vowels differently (سبحن for
/// سبحان); compare consonants only.
String _skeleton(String text) =>
    _normalize(text).replaceAll(RegExp('[اويء ]'), '');

void main() {
  test('every dua is quoted from the source it cites', () async {
    final duas = await const DuaLocalDataSourceImpl().getDuas();

    final hadith = <int, List<String>>{};
    for (final line in File(
      'test/fixtures/dua_sources.txt',
    ).readAsLinesSync()) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split('|');
      hadith
          .putIfAbsent(int.parse(parts[0]), () => [])
          .add(parts.sublist(2).join('|'));
    }

    final quran = <String, String>{};
    for (final line in File(
      'assets/quran/tanzil_quran_uthmani.txt',
    ).readAsLinesSync()) {
      final parts = line.split('|');
      if (parts.length == 3) quran['${parts[0]}:${parts[1]}'] = parts[2];
    }
    // Duas taken from the Qur'an, by verse.
    const verses = {
      12: ['43:13', '43:14'],
      13: ['21:87'],
      15: ['20:114'],
      16: ['27:19'],
    };

    for (final dua in duas) {
      final cited = hadith[dua.id] ?? const [];
      final fromHadith = cited.any(
        (text) => _normalize(text).contains(_normalize(dua.arabicText)),
      );
      final ayat = verses[dua.id];
      final fromQuran =
          ayat != null &&
          _skeleton(
            ayat.map((v) => quran[v]!).join(' '),
          ).contains(_skeleton(dua.arabicText));
      expect(fromHadith || fromQuran, isTrue, reason: '${dua.id} ${dua.title}');
    }
  });

  test('no two duas share the same text', () async {
    final duas = await const DuaLocalDataSourceImpl().getDuas();
    final texts = duas.map((d) => _normalize(d.arabicText)).toList();
    expect(texts.toSet().length, texts.length);
  });
}
