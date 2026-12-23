import 'package:solatify/features/quran/domain/juz.dart';

/// The verses of prostration, in the common Hafs numbering that the app's
/// text uses. From Tanzil's Quran Metadata 1.0 (tanzil.net, Creative Commons
/// Attribution 3.0), checked against alquran.cloud. The Arabic text itself has
/// no sign for them.
///
/// Scholars differ on some of them, so the app only marks them and gives no
/// ruling.
const Set<VerseRef> sajdahVerses = {
  (surah: 7, verse: 206),
  (surah: 13, verse: 15),
  (surah: 16, verse: 50),
  (surah: 17, verse: 109),
  (surah: 19, verse: 58),
  (surah: 22, verse: 18),
  (surah: 22, verse: 77),
  (surah: 25, verse: 60),
  (surah: 27, verse: 26),
  (surah: 32, verse: 15),
  (surah: 38, verse: 24),
  (surah: 41, verse: 38),
  (surah: 53, verse: 62),
  (surah: 84, verse: 21),
  (surah: 96, verse: 19),
};
