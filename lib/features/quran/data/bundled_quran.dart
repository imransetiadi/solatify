import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:solatify/features/quran/domain/basmalah.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/verse_search.dart';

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

  /// Both texts parsed once per bundle, off the UI isolate: they are 2.5 MB
  /// together, and scanning them on every surah open caused a visible
  /// stall on slower phones.
  static final Expando<Future<_ParsedText>> _parsed = Expando();

  Future<_ParsedText> _text() {
    final cached = _parsed[_bundle];
    if (cached != null) return cached;
    final loading = () async {
      final arabic = await _bundle.loadString(arabicAsset, cache: false);
      final translation = await _bundle.loadString(
        translationAsset,
        cache: false,
      );
      return compute(_ParsedText.parse, (arabic, translation));
    }();
    _parsed[_bundle] = loading;
    // A failed load is not kept, so the next open tries again.
    loading.catchError((Object _) {
      _parsed[_bundle] = null;
      return const _ParsedText({}, {});
    });
    return loading;
  }

  /// Search in both texts. Takes a moment to prepare, off the UI isolate.
  Future<VerseSearch> verseSearch() async =>
      compute(_buildVerseSearch, await _text());

  static VerseSearch _buildVerseSearch(_ParsedText text) => VerseSearch([
    for (final MapEntry(key: surah, value: verses) in text.arabic.entries)
      for (final verse in verses.keys) text.verse(surah, verse)!,
  ]);

  /// Looks up single verses at once, so that a list does not change its height
  /// while it scrolls. Null for a verse that does not exist.
  Future<VerseText? Function(int surah, int verse)> verseLookup() async =>
      (await _text()).verse;

  Future<Surah> surah(int number) async {
    final index = await surahList();
    final meta = index.firstWhere((s) => s.number == number);
    final text = await _text();
    final arabic = text.arabic[number] ?? const <int, String>{};
    final translation = text.translation[number] ?? const <int, String>{};
    if (arabic.isEmpty || arabic.length != meta.numberOfVerses) {
      throw StateError('Bundled surah $number is incomplete');
    }
    // Recitation files are numbered through the whole Qur'an (1..6236).
    final versesBefore = index
        .where((s) => s.number < number)
        .fold(0, (total, s) => total + s.numberOfVerses);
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
            audioUrl: Verse.recitationUrl(versesBefore + entry.key),
          ),
      ],
    );
  }

  /// Tanzil writes the Basmalah in front of verse 1, although it is not part
  /// of that verse. Splits its four words from the verse so that each can be
  /// shown in its place. Joined with a space, the two are Tanzil's exact text.
  /// Al-Fatihah, where it is verse 1, and At-Tawbah, which has none, are left
  /// whole.
  static ({String? basmalah, String verse}) splitBasmalah(
    int surah,
    String firstVerse,
  ) {
    if (!opensWithBasmalah(surah)) return (basmalah: null, verse: firstVerse);
    final words = firstVerse.split(' ');
    if (words.length <= 4) return (basmalah: null, verse: firstVerse);
    return (basmalah: words.take(4).join(' '), verse: words.skip(4).join(' '));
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

/// Every verse of the bundled Arabic text and translation, by surah then
/// verse number.
class _ParsedText {
  const _ParsedText(this.arabic, this.translation);

  final Map<int, Map<int, String>> arabic;
  final Map<int, Map<int, String>> translation;

  VerseText? verse(int surah, int verse) {
    final text = arabic[surah]?[verse];
    if (text == null) return null;
    return VerseText(
      surah: surah,
      verse: verse,
      arabic: verse == 1 ? BundledQuran.splitBasmalah(surah, text).verse : text,
      translation: translation[surah]?[verse] ?? '',
    );
  }

  static _ParsedText parse((String, String) sources) =>
      _ParsedText(_parseAll(sources.$1), _parseAll(sources.$2));

  /// `surah|verse|text` lines; `#` lines and blanks are Tanzil's notice.
  static Map<int, Map<int, String>> _parseAll(String source) {
    final surahs = <int, Map<int, String>>{};
    for (final line in const LineSplitter().convert(source)) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final first = line.indexOf('|');
      final second = line.indexOf('|', first + 1);
      if (first < 0 || second < 0) continue;
      final surah = int.tryParse(line.substring(0, first));
      final verse = int.tryParse(line.substring(first + 1, second));
      if (surah == null || verse == null) continue;
      (surahs[surah] ??= <int, String>{})[verse] = line.substring(second + 1);
    }
    return surahs;
  }
}
