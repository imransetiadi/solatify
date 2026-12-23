import 'package:solatify/features/quran/domain/models/quran_models.dart';

/// Finds a surah by any of the ways its name is usually written in Latin
/// letters: Al-Kahf, al kahfi; Ad-Duha, dhuha; Al-Kausar, kautsar, kawthar.
///
/// With only 114 names an extra hit costs little, while a missing one leaves
/// the reader stuck, so this folds more than the general content search does.
/// A surah whose whole name was typed comes first: "ala" is also part of many
/// other names.
List<Surah> searchSurahs(List<Surah> surahs, String text) {
  final query = _SurahQuery(text);
  if (query.isEmpty) return surahs;
  final hits = surahs.where(query.matches).toList(growable: false);
  return [
    ...hits.where(query.isNameOf),
    ...hits.where((surah) => !query.isNameOf(surah)),
  ];
}

/// The surah whose whole name was typed, with or without its article.
List<Surah> surahsWithWholeName(List<Surah> surahs, String text) =>
    surahs.where(_SurahQuery(text).isNameOf).toList(growable: false);

class _SurahQuery {
  _SurahQuery(String text)
    : _number = int.tryParse(
        text.toLowerCase().replaceFirst(_surahWord, '').trim(),
      ),
      _plain = _squeeze(text),
      _names = _foldedQueries(text);

  final int? _number;
  final String _plain;
  final Set<String> _names;

  bool get isEmpty => _plain.isEmpty;

  bool matches(Surah surah) {
    if (_number != null) return surah.number == _number;
    if (_squeeze(surah.name).contains(_plain) ||
        _squeeze(surah.translation).contains(_plain) ||
        _squeeze(surah.translationEn).contains(_plain)) {
      return true;
    }
    final name = _fold(surah.name);
    final otherNames = _otherNames[surah.number] ?? const [];
    return _names.any(
      (query) =>
          name.contains(query) ||
          otherNames.any((other) => _fold(other).contains(query)),
    );
  }

  /// Whether the query is the whole name, with or without its article.
  bool isNameOf(Surah surah) =>
      _names.contains(_fold(surah.name)) ||
      _names.contains(
        _fold(surah.name.toLowerCase().replaceFirst(_article, '')),
      );

  /// Names people use that are not a spelling of the one shown. Only used to
  /// find the surah.
  static const _otherNames = <int, List<String>>{
    9: ['baraah'],
    17: ['bani israil'],
    18: ['al kahfi'],
    23: ['al mukminun'],
    32: ['as sajadah'],
    40: ['al mukmin'],
    41: ['ha mim sajdah'],
    62: ['al jumat', 'al jumah'],
    67: ['tabarak'],
    76: ['ad dahr'],
    94: ['al insyirah', 'alam nasyrah'],
    96: ['iqra'],
    97: ['al qadar', 'lailatul qadar'],
    99: ['az zilzal'],
    103: ['wal ashri'],
    111: ['al masad', 'tabbat'],
  };

  static final _notLetters = RegExp(r"[-'’‘`ʿʾ\s]");
  static final _surahWord = RegExp(r'^\s*(surat|surah|sura|q\.?s\.?)\s+');
  static final _article = RegExp(
    r'^\s*(al|ar|an|as|asy|ash|at|ath|ats|ad|adh|adz|az)[\s-]+',
  );
  static final _repeated = RegExp(r'(.)\1+');

  static String _squeeze(String text) =>
      text.toLowerCase().replaceAll(_notLetters, '');

  /// "th" stands for two Arabic letters: Thaha is Taha, but Kawthar is Kausar.
  static Set<String> _foldedQueries(String text) {
    final lower = text.toLowerCase().replaceFirst(_surahWord, '');
    final withoutArticle = lower.replaceFirst(_article, '');
    return {
      for (final query in {
        lower,
        if (withoutArticle.trim().isNotEmpty) withoutArticle,
      })
        for (final th in ['t', 's']) _fold(query, th: th),
    }..remove('');
  }

  static String _fold(String text, {String th = 't'}) {
    var folded = _squeeze(text).replaceAll('th', th);
    for (final MapEntry(:key, :value) in _letters.entries) {
      folded = folded.replaceAll(key, value);
    }
    return folded.replaceAllMapped(_repeated, (match) => match[1]!);
  }

  static const _letters = {
    'sy': 's',
    'sh': 's',
    'ts': 's',
    'dz': 'd',
    'dh': 'd',
    'dl': 'd',
    'kh': 'k',
    'gh': 'g',
    'z': 'd',
    'q': 'k',
    'p': 'f',
    'w': 'u',
    'y': 'i',
    'o': 'a',
    'e': 'i',
  };
}
