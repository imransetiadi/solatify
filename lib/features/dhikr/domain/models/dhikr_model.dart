class Dhikr {
  Dhikr({
    required this.id,
    required this.title,
    required this.arabicText,
    required this.latinText,
    required this.meaning,
    required this.count,
    this.note = '',
    this.titleEn = '',
    this.meaningEn = '',
    this.noteEn = '',
  });
  final int id;
  final String title;
  final String arabicText;
  final String latinText;
  final String meaning;
  final int count; // how many times to repeat
  final String note;

  /// English versions; an empty one falls back to the Indonesian text.
  final String titleEn;
  final String meaningEn;
  final String noteEn;

  String titleFor({required bool english}) =>
      english && titleEn.isNotEmpty ? titleEn : title;
  String meaningFor({required bool english}) =>
      english && meaningEn.isNotEmpty ? meaningEn : meaning;
  String noteFor({required bool english}) =>
      english && noteEn.isNotEmpty ? noteEn : note;
}
