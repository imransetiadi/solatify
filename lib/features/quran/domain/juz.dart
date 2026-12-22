/// A verse by surah and verse number.
typedef VerseRef = ({int surah, int verse});

/// Where each of the 30 juz begins, in the common Hafs numbering that the
/// app's text uses. From Tanzil's Quran Metadata 1.0 (tanzil.net, Creative
/// Commons Attribution 3.0), checked against quran.com and alquran.cloud.
const List<VerseRef> juzStarts = [
  (surah: 1, verse: 1),
  (surah: 2, verse: 142),
  (surah: 2, verse: 253),
  (surah: 3, verse: 93),
  (surah: 4, verse: 24),
  (surah: 4, verse: 148),
  (surah: 5, verse: 82),
  (surah: 6, verse: 111),
  (surah: 7, verse: 88),
  (surah: 8, verse: 41),
  (surah: 9, verse: 93),
  (surah: 11, verse: 6),
  (surah: 12, verse: 53),
  (surah: 15, verse: 1),
  (surah: 17, verse: 1),
  (surah: 18, verse: 75),
  (surah: 21, verse: 1),
  (surah: 23, verse: 1),
  (surah: 25, verse: 21),
  (surah: 27, verse: 56),
  (surah: 29, verse: 46),
  (surah: 33, verse: 31),
  (surah: 36, verse: 28),
  (surah: 39, verse: 32),
  (surah: 41, verse: 47),
  (surah: 46, verse: 1),
  (surah: 51, verse: 31),
  (surah: 58, verse: 1),
  (surah: 67, verse: 1),
  (surah: 78, verse: 1),
];

/// The juz (1 to 30) that begins with this verse, or null.
int? juzStartingAt(int surah, int verse) {
  final index = juzStarts.indexOf((surah: surah, verse: verse));
  return index < 0 ? null : index + 1;
}

/// The juz (1 to 30) that a verse belongs to.
int juzOf(int surah, int verse) =>
    juzStarts.lastIndexWhere(
      (start) =>
          start.surah < surah || (start.surah == surah && start.verse <= verse),
    ) +
    1;

/// The last verse of [juz]. [versesIn] gives the length of a surah.
VerseRef juzEnd(int juz, int Function(int surah) versesIn) {
  if (juz == juzStarts.length) return (surah: 114, verse: versesIn(114));
  final next = juzStarts[juz];
  return next.verse > 1
      ? (surah: next.surah, verse: next.verse - 1)
      : (surah: next.surah - 1, verse: versesIn(next.surah - 1));
}
