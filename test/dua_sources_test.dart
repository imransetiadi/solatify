import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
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

const _quranCategory = "dari Al-Qur'an";

/// `verse -> text` of a Tanzil file.
Map<String, String> _tanzil(String path) => {
  for (final parts in File(
    path,
  ).readAsLinesSync().map((line) => line.split('|')))
    if (parts.length == 3) '${parts[0]}:${parts[1]}': parts[2],
};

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

    final quran = _tanzil('assets/quran/tanzil_quran_uthmani.txt');
    // Duas taken from the Qur'an, by verse.
    const verses = {
      12: ['43:13', '43:14'],
      13: ['21:87'],
      15: ['20:114'],
      16: ['27:19'],
    };

    for (final dua in duas) {
      // Checked word for word in the next test.
      if (dua.category == _quranCategory) continue;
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

  test('duas from the Qur\'an are word for word the verse they cite', () async {
    final quran = _tanzil('assets/quran/tanzil_quran_uthmani.txt');
    final indonesian = <String, String>{};
    final english = <String, String>{};
    for (final line in File(
      'test/fixtures/quran_duas.txt',
    ).readAsLinesSync().where((line) => !line.startsWith('#'))) {
      final [verse, id, en] = line.split('|');
      indonesian[verse] = id;
      english[verse] = en;
    }
    const en = AppLocalizations(Locale('en'));

    final duas = (await const DuaLocalDataSourceImpl().getDuas())
        .where((dua) => dua.category == _quranCategory)
        .toList();
    expect(duas, hasLength(10));

    for (final dua in duas) {
      // "QS. Taha 25-28" also has to agree with the verse that is opened.
      final [first, ...rest] = RegExp(
        r'(\d+)(?:-(\d+))?$',
      ).firstMatch(dua.source)!.groups([1, 2]).nonNulls.map(int.parse).toList();
      final last = rest.firstOrNull ?? first;
      expect(dua.verse, first, reason: dua.title);
      final verses = [for (var v = first; v <= last; v++) '${dua.surah}:$v'];
      String joined(Map<String, String> text, String separator) =>
          verses.map((verse) => text[verse]!).join(separator);

      expect(joined(quran, ' '), endsWith(dua.arabicText), reason: dua.title);
      // Without the closing mark: a dua is a sentence of its own.
      String words(String text) => text.replaceAll(RegExp(r'[.,]$'), '');
      expect(
        joined(indonesian, '\n'),
        contains(words(dua.meaning)),
        reason: dua.title,
      );
      expect(
        joined(english, '\n'),
        contains(words(en.tr(dua.meaning))),
        reason: dua.title,
      );
    }
  });

  test('a dua that cites the Qur\'an can open its verse', () async {
    final surahs = {
      for (final surah
          in jsonDecode(
                File('assets/quran/surah_index.json').readAsStringSync(),
              )
              as List)
        surah['number'] as int: surah['name'] as String,
    };
    for (final dua in await const DuaLocalDataSourceImpl().getDuas()) {
      final cited = RegExp(r'^QS\. (.+?) (\d+)').firstMatch(dua.source);
      expect(dua.verse, cited == null ? null : int.parse(cited[2]!));
      if (cited == null) {
        expect(dua.surah, isNull, reason: dua.title);
      } else {
        // Some names are written without the closing hamza: Al-Isra.
        expect(
          surahs[dua.surah]!.replaceAll(RegExp(r"'$"), ''),
          cited[1],
          reason: dua.title,
        );
      }
    }
  });

  test('no two duas share the same text', () async {
    final duas = await const DuaLocalDataSourceImpl().getDuas();
    final texts = duas.map((d) => _normalize(d.arabicText)).toList();
    expect(texts.toSet().length, texts.length);
  });
}
