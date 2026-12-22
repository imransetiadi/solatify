/// Text prepared for searching, used both for the content and for the query.
///
/// Arabic terms are written in many ways in Latin letters: salat, shalat,
/// sholat; dzikir, zikir, dhikr; Ar-Rahman, arrahman. A word is therefore
/// compared as typed and also with those spellings folded together.
class SearchText {
  SearchText(String text) : this._(words(text));

  SearchText._(this._plainWords)
    : _foldedWords = _plainWords.map(fold).toList(growable: false);

  final List<String> _plainWords;
  final List<String> _foldedWords;

  late final String _plain = _plainWords.join(' ');
  late final String _folded = ' ${_foldedWords.join(' ')}';
  late final String _joined = _collapse(_foldedWords.join());

  /// Shorter words would turn up by chance across word boundaries.
  static const int _minJoinedLength = 6;

  bool get isEmpty => _plainWords.isEmpty;

  /// Whether every word of [query] occurs in this text.
  bool matches(SearchText query) {
    if (query.isEmpty) return false;
    for (var i = 0; i < query._plainWords.length; i++) {
      final folded = query._foldedWords[i];
      final found =
          _plain.contains(query._plainWords[i]) ||
          // Folding makes words shorter, so they only count from the start of
          // a word: "isya" must not find "bisa".
          _folded.contains(' $folded') ||
          (folded.length >= _minJoinedLength && _joined.contains(folded));
      if (!found) return false;
    }
    return true;
  }

  static final _arabicMarks = RegExp(
    '[\u0610-\u061a\u0640\u064b-\u065f\u0670\u06d6-\u06ed]',
  );
  static final _alef = RegExp('[\u0622\u0623\u0625\u0671]');
  static final _apostrophes = RegExp("['`\u2018\u2019\u02bb-\u02bf]");
  static final _separators = RegExp('[^a-z0-9\u0600-\u06ff]+');
  static final _repeated = RegExp(r'(.)\1+');

  /// The words of [text] in small letters, without marks and punctuation.
  static List<String> words(String text) => text
      .toLowerCase()
      .replaceAll(_apostrophes, '')
      .replaceAll(_arabicMarks, '')
      .replaceAll(_alef, '\u0627')
      .replaceAll(_separators, ' ')
      .trim()
      .split(' ')
      .where((word) => word.isNotEmpty)
      .toList(growable: false);

  static String _collapse(String text) =>
      text.replaceAllMapped(_repeated, (match) => match[1]!);

  /// Letters that stand for the same Arabic letter, longest first.
  static const _letters = {
    'sy': 's',
    'sh': 's',
    'ts': 's',
    'dz': 'd',
    'dh': 'd',
    'dl': 'd',
    'th': 't',
    'kh': 'k',
    'gh': 'g',
    'z': 'd',
    'q': 'k',
  };

  /// Spellings that differ by more than one letter, after folding [_letters].
  static const _beginnings = {
    'solat': 'salat',
    'solawat': 'salawat',
    'selawat': 'salawat',
    'soleh': 'saleh',
    'salih': 'saleh',
    'dikir': 'dikr',
    'ramadon': 'ramadan',
    'romadon': 'ramadan',
    'romadan': 'ramadan',
    'rejeki': 'redeki',
    'ridki': 'redeki',
    'surat': 'surah',
    'kahfi': 'kahf',
  };

  /// [word], one of [words], in the spelling that all others share.
  static String fold(String word) {
    var folded = word;
    for (final MapEntry(:key, :value) in _letters.entries) {
      folded = folded.replaceAll(key, value);
    }
    folded = _collapse(folded);
    for (final MapEntry(:key, :value) in _beginnings.entries) {
      if (folded.startsWith(key)) {
        return value + folded.substring(key.length);
      }
    }
    return folded;
  }
}
