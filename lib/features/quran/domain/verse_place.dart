import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/domain/surah_search.dart';

/// The place of a verse as people type or copy it: "2:255", "QS 2 255",
/// "Al-Baqarah 255", "yasin ayat 9", "QS. Al-Baqarah [2]: 255-257" (the first
/// of them), "ayat 9 surat yasin". Null when [text] is not such a place.
///
/// [VersePlace.surahs] is one surah when its number or whole name was typed,
/// also if it has no such verse, and otherwise all with that part of a name
/// and that verse.
typedef VersePlace = ({List<Surah> surahs, int verse});

VersePlace? versePlaceIn(List<Surah> surahs, String text) {
  final typed = text
      .replaceAllMapped(_easternDigits, (digit) => _westernDigit(digit[0]!))
      .replaceAll(_brackets, ' ')
      .trim()
      .toLowerCase();

  final numbers = _twoNumbers.firstMatch(typed);
  if (numbers != null) {
    final number = int.parse(numbers[1]!);
    final surah = surahs.where((surah) => surah.number == number);
    final verse = int.parse(numbers[2]!);
    return surah.isEmpty ? null : (surahs: [surah.first], verse: verse);
  }

  final String name;
  final int verse;
  if (_verseFirst.firstMatch(typed) case final match?) {
    name = match[2]!;
    verse = int.parse(match[1]!);
  } else if (_nameFirst.firstMatch(typed) case final match?) {
    // "Al-Baqarah 2: 255" has the number of the surah as well.
    name = match[1]!.replaceFirst(_numberAtEnd, '');
    verse = int.parse(match[2]!);
  } else {
    return null;
  }

  final whole = surahsWithWholeName(surahs, name);
  if (whole.isNotEmpty) return (surahs: whole, verse: verse);
  // Fewer letters are part of nearly every name.
  if (_letters.allMatches(name).length < 3) return null;
  final part = [
    for (final surah in searchSurahs(surahs, name))
      if (surah.hasVerse(verse)) surah,
  ];
  return part.isEmpty ? null : (surahs: part, verse: verse);
}

extension SurahVerses on Surah {
  bool hasVerse(int verse) => verse >= 1 && verse <= numberOfVerses;
}

const _verseWord = r'(?:(?:ayat|ayah|aya|verses?)\.?\s*)';
const _upTo = r'(?:\s*[-–—]\s*\d{1,3})?$';

final _twoNumbers = RegExp(
  r'^(?:(?:qs|q\.s|surat|surah|sura|quran)\.?\s*)?(\d{1,3})[\s:.,;/-]+'
  '$_verseWord?'
  r'(\d{1,3})'
  '$_upTo',
);
final _nameFirst = RegExp(
  r'^(.*?\p{L}.*?)[\s:.,;/-]*'
  '$_verseWord?'
  r'(\d{1,3})'
  '$_upTo',
  unicode: true,
);
final _verseFirst = RegExp(
  '^$_verseWord'
  r'(\d{1,3})(?:\s*[-–—]\s*\d{1,3})?[\s,]+(?:of\s+|dari\s+)?(.*\p{L}.*)$',
  unicode: true,
);
final _numberAtEnd = RegExp(r'[\s/:.,-]*\d{1,3}\s*$');
final _brackets = RegExp(r'[()\[\]]');
final _letters = RegExp(r'\p{L}', unicode: true);

/// The digits of Arabic and of Persian and Urdu.
final _easternDigits = RegExp('[\u0660-\u0669\u06f0-\u06f9]');

String _westernDigit(String digit) {
  final code = digit.codeUnitAt(0);
  return '${code - (code < 0x06f0 ? 0x0660 : 0x06f0)}';
}
