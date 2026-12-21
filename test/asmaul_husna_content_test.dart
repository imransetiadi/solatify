import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/features/asmaul_husna/data/datasources/asmaul_husna_local_data_source.dart';

/// Strips harakat and unifies letter forms so that spelling variants of the
/// same name compare equal.
String _norm(String s) {
  return s
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp('[ؤء]'), 'و')
      .replaceAll('وو', 'و')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

void main() {
  test('names follow the list narrated in Tirmidzi 3507', () async {
    final names = await const AsmaulHusnaLocalDataSourceImpl().getAsmaulHusna();
    expect(names.map((n) => n.number), List.generate(99, (i) => i + 1));

    // Arabic list as it appears in Tirmidzi 3507 (normalized, from the
    // fawazahmed0/hadith-api Arabic edition).
    final list = _norm(
      File('test/fixtures/tirmidhi_3507_names.txt').readAsStringSync(),
    );
    var position = 0;
    final missing = <int>[];
    for (final name in names) {
      final key = _norm(name.arabicName);
      final found = list.indexOf(key, position);
      if (found < 0) {
        missing.add(name.number);
      } else {
        position = found + key.length;
      }
    }
    // Al-Ahad (67) is in many printed lists but not in this edition's text.
    expect(missing, [67]);
  });

  test('Al-Hadi is spelled with ya, not hamza', () async {
    final names = await const AsmaulHusnaLocalDataSourceImpl().getAsmaulHusna();
    expect(names[93].arabicName, 'الهادي');
  });

  test('every name has an English meaning and explanation', () async {
    final names = await const AsmaulHusnaLocalDataSourceImpl().getAsmaulHusna();
    final indonesian = RegExp(
      r'\b(yang|maha|dan|kepada|segala|hamba|tidak|memberi|dengan)\b',
      caseSensitive: false,
    );
    for (final name in names) {
      final meaning = name.meaningFor(english: true);
      final description = name.descriptionFor(english: true);
      expect(name.meaningEn, isNotEmpty, reason: '${name.number}');
      expect(name.descriptionEn, isNotEmpty, reason: '${name.number}');
      expect(indonesian.hasMatch(meaning), isFalse, reason: meaning);
      expect(indonesian.hasMatch(description), isFalse, reason: description);
      expect(name.meaningFor(english: false), name.meaning);
      expect(name.descriptionFor(english: false), name.description);
    }
  });
}
