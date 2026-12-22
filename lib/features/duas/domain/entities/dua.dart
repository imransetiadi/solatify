class Dua {
  const Dua({
    required this.id,
    required this.title,
    required this.category,
    required this.arabicText,
    required this.latinText,
    required this.meaning,
    required this.source,
    this.surah,
    this.verse,
  });

  final int id;
  final String title;
  final String category;
  final String arabicText;
  final String latinText;
  final String meaning;
  final String source;

  /// Where the dua is in the Qur'an (its first verse), or null when it comes
  /// from the hadith only.
  final int? surah;
  final int? verse;
}
