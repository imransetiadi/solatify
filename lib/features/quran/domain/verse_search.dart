import 'package:solatify/core/utils/search_text.dart';

/// A verse as it is published, see `assets/quran/README.md`.
class VerseText {
  const VerseText({
    required this.surah,
    required this.verse,
    required this.arabic,
    required this.translation,
  });

  final int surah;
  final int verse;
  final String arabic;
  final String translation;
}

/// Finds verses by words of the translation or of the Arabic text, in the
/// order of the Qur'an.
class VerseSearch {
  VerseSearch(this.verses)
    : _translations = [
        for (final verse in verses) _wordForms(verse.translation),
      ],
      _arabic = [for (final verse in verses) looseArabic(verse.arabic)];

  final List<VerseText> verses;

  /// By verse: the words of the translation in every form they can be found
  /// by, each after a space.
  final List<String> _translations;

  /// By verse, see [looseArabic].
  final List<String> _arabic;

  /// With fewer letters nearly every verse fits.
  static const int _minLetters = 3;
  static const int _minArabicLetters = 2;

  /// Verses better known by a name than by their words.
  static const _names = {
    'ayat kursi': (2, 255),
    'ayat al kursi': (2, 255),
    'ayatul kursi': (2, 255),
  };

  static (int, int)? _named(String query) =>
      _names[SearchText.words(query).join(' ')];

  /// Whether [query] is what a verse is called, and not words of it.
  static bool isName(String query) => _named(query) != null;

  static bool canSearch(String query) =>
      RegExp(r'\p{L}', unicode: true).allMatches(query).length >=
      (isArabic(query) ? _minArabicLetters : _minLetters);

  static bool isArabic(String query) =>
      RegExp('[\u0620-\u064a]').hasMatch(query);

  /// Without [inTranslation] only Arabic words and [_names] are looked for.
  List<VerseText> find(String query, {bool inTranslation = true}) {
    if (!canSearch(query)) return const [];
    if (isArabic(query)) {
      final typed = _arabicPattern(query);
      final copied = looseArabic(query.trim());
      return [
        for (var i = 0; i < verses.length; i++)
          if (typed.hasMatch(_arabic[i]) || _arabic[i].contains(copied))
            verses[i],
      ];
    }
    final named = _named(query);
    if (named != null) {
      return [
        for (final verse in verses)
          if ((verse.surah, verse.verse) == named) verse,
      ];
    }
    if (!inTranslation) return const [];
    final words = wordsToFind(query);
    return [
      for (var i = 0; i < verses.length; i++)
        if (words.every((word) => word.any(_translations[i].contains)))
          verses[i],
    ];
  }

  /// For each word of [query] what to look for in [_wordForms]: the
  /// beginning of a word as it was typed, or a whole word in another
  /// spelling, so that "sholat" finds "shalat".
  static List<List<String>> wordsToFind(String query) => [
    for (final word in SearchText.words(query))
      [
        ' $word',
        if (SearchText.fold(word) case final folded
            when folded.length >= _minFoldedLength && word != _notAzab)
          '=$folded=',
      ],
  ];

  /// Short words turn into others: "isya" is not Isa.
  static const int _minFoldedLength = 4;

  /// Good manners, and not a spelling of "azab".
  static const _notAzab = 'adab';

  /// Whether [word] of a translation is one that was looked for with
  /// [wordsToFind].
  static bool isFoundBy(String word, List<List<String>> wordsToFind) {
    final forms = _wordForms(word);
    return wordsToFind.any((word) => word.any(forms.contains));
  }

  /// Each word, also without its prefix: "sabar" finds "bersabar" while "api"
  /// does not find "tetapi". And between "=" the common spelling of the word
  /// without its prefix and ending.
  static String _wordForms(String text) {
    final forms = StringBuffer();
    for (final word in SearchText.words(text)) {
      forms.write(_forms[word] ??= _formsOf(word));
    }
    return forms.toString();
  }

  /// The translation has far fewer different words than words.
  static final Map<String, String> _forms = {};

  static String _formsOf(String word) {
    final beginnings = {word, _without(_prefix, word)};
    final folded = {
      for (final form in beginnings) ...{
        SearchText.fold(form),
        SearchText.fold(_without(_ending, form)),
      },
    };
    return '${beginnings.map((form) => ' $form').join()} =${folded.join('=')}=';
  }

  static String _without(RegExp affix, String word) {
    final rest = word.replaceFirst(affix, '');
    return rest.length > 2 ? rest : word;
  }

  static final _prefix = RegExp(
    '^(?:ber|ter|per|mem|men|meng|me|pem|pen|peng|di|ke|se)',
  );
  static final _ending = RegExp(r'(?:nya|mu|ku|lah|kah|kan|an)$');

  /// The Uthmani text with the letters that people type. No vowel marks, one
  /// kind of alef, and letters that are only written as a mark in full. Every
  /// hamza inside a word is there as a hamza, after its seat if it has one.
  static String looseArabic(String text) => text
      // A long a that is written over waw or ya: salat, tawrat.
      .replaceAll('\u0648\u0670', '\u0627')
      .replaceAll(RegExp('\u0649\u0670(?=[\u0620-\u064a\u0671])'), '\u0627')
      .replaceAll('\u0649\u0670', '\u0649')
      .replaceAll('\u0670', '\u0627')
      .replaceAll('\u0640', '')
      // The article before a lam is written with one lam: al-layl.
      .replaceAll('\u0671\u0644\u0651', '\u0627\u0644$_silentLam')
      // Small waw and ya in the middle of a word: Dawud, Ibrahim.
      .replaceAll(RegExp('\u06e5(?=[\u064b-\u0652]*[\u0620-\u064a])'), '\u0648')
      .replaceAll('\u06e7', '\u064a')
      .replaceAll('\u0654', '\u0621')
      .replaceAll(_marks, '')
      .replaceAll(RegExp('(?<![^ ])[\u0622\u0623\u0625]'), '\u0627')
      .replaceAll(_hamzaBeforeAlef, '')
      .replaceAll(RegExp('[\u0623\u0625]'), '\u0627\u0621')
      .replaceAll('\u0622', '\u0621\u0627')
      .replaceAll('\u0671', '\u0627')
      .replaceAll('\u0624', '\u0648\u0621')
      .replaceAll('\u0626', '\u064a\u0621')
      .replaceAll('\u0649', '\u064a')
      .replaceAll('\u0629', '\u0647');

  static const _silentLam = '\u0640';

  /// The Uthmani way to begin a word with a long a: amanu, al-akhirah.
  static final _hamzaBeforeAlef = RegExp('(?<![^ ])\u0621(?=\u0627)');
  static final _marks = RegExp('[\u0610-\u061a\u064b-\u065f\u06d6-\u06ed]');

  /// The everyday spelling leaves out some long a's (Rahman) and people leave
  /// out hamzas, so the text may have both where [query] has none.
  static RegExp _arabicPattern(String query) {
    const alef = '\u0627', waw = '\u0648', ya = '\u064a', hamza = '\u0621';
    final words = query
        .replaceAll(RegExp('[\u0610-\u061a\u0640\u064b-\u065f\u0670]'), '')
        .replaceAll(RegExp('[^\u0621-\u064a\u0671 ]'), ' ')
        .replaceAll(_hamzaBeforeAlef, '')
        .trim()
        .split(RegExp(' +'));
    final pattern = StringBuffer();
    for (final (index, word) in words.indexed) {
      if (index > 0) pattern.write(r'\s*');
      for (var i = 0; i < word.length;) {
        final letter = word[i];
        var run = 1;
        while (i + run < word.length && word[i + run] == letter) {
          run++;
        }
        if (i > 0) pattern.write('[$alef$hamza]{0,2}?');
        pattern.write(switch (letter) {
          '\u0627' || '\u0671' => alef,
          '\u0622' || '\u0623' || '\u0625' when i == 0 => alef,
          '\u0622' => '$hamza?$alef',
          '\u0621' ||
          '\u0623' ||
          '\u0624' ||
          '\u0625' ||
          '\u0626' => '[$alef$waw$ya]?$hamza[$alef$waw$ya]?',
          '\u0644' =>
            run == 1 ? '\u0644$_silentLam?' : '\u0644[\u0644$_silentLam]',
          waw => '$waw{1,2}',
          '\u0649' || ya => '$ya{1,2}',
          '\u0629' => '\u0647',
          _ => letter * run,
        });
        i += run;
      }
    }
    return RegExp(pattern.toString());
  }
}
