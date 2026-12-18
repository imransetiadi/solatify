import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:solatify/features/quran/domain/models/quran_models.dart';

/// Offline fallback: the Tanzil Arabic text and the Kemenag Indonesian
/// translation shipped in `assets/quran/`. The text is used exactly as
/// Tanzil distributes it (see `assets/quran/README.md`).
class BundledQuran {
  BundledQuran({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  static const arabicAsset = 'assets/quran/tanzil_quran_uthmani.txt';
  static const translationAsset =
      'assets/quran/tanzil_translation_id_indonesian.txt';
  static const indexAsset = 'assets/quran/surah_index.json';

  /// Tanzil's own wording for the required source line.
  static const attributionEn =
      'Arabic text: Tanzil Project (tanzil.net). Translation: Indonesian '
      'Ministry of Religious Affairs, via Tanzil.';
  static const attributionId =
      'Teks Arab: Tanzil Project (tanzil.net). Terjemahan: Kementerian Agama '
      'RI, melalui Tanzil.';

  Future<List<Surah>> surahList() async {
    final raw = jsonDecode(await _bundle.loadString(indexAsset)) as List;
    return [
      for (final item in raw)
        _metaToSurah(Map<String, dynamic>.from(item as Map)),
    ];
  }

  Future<Surah> surah(int number) async {
    final index = await surahList();
    final meta = index.firstWhere((s) => s.number == number);
    final arabic = _parse(await _bundle.loadString(arabicAsset), number);
    final translation = _parse(
      await _bundle.loadString(translationAsset),
      number,
    );
    if (arabic.isEmpty || arabic.length != meta.numberOfVerses) {
      throw StateError('Bundled surah $number is incomplete');
    }
    return Surah(
      number: meta.number,
      name: meta.name,
      translation: meta.translation,
      translationEn: meta.translationEn,
      numberOfVerses: meta.numberOfVerses,
      revelation: meta.revelation,
      bundled: true,
      verses: [
        for (final entry in arabic.entries)
          Verse(
            number: entry.key,
            arabic: entry.value,
            latin: '',
            translation: translation[entry.key] ?? '',
            audioUrl: '',
          ),
      ],
    );
  }

  /// `surah|verse|text` lines; `#` lines and blanks are Tanzil's notice.
  static Map<int, String> _parse(String source, int surah) {
    final verses = <int, String>{};
    for (final line in const LineSplitter().convert(source)) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final first = line.indexOf('|');
      final second = line.indexOf('|', first + 1);
      if (first < 0 || second < 0) continue;
      if (int.tryParse(line.substring(0, first)) != surah) continue;
      final verse = int.tryParse(line.substring(first + 1, second));
      if (verse == null) continue;
      verses[verse] = line.substring(second + 1);
    }
    return verses;
  }

  static Surah _metaToSurah(Map<String, dynamic> m) => Surah(
    number: m['number'] as int,
    name: m['name'] as String,
    translation: m['translation'] as String,
    translationEn: m['translationEn'] as String,
    numberOfVerses: m['numberOfVerses'] as int,
    revelation: m['revelation'] as String,
  );
}
