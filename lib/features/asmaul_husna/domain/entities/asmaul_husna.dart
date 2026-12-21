class AsmaulHusna {
  const AsmaulHusna({
    required this.number,
    required this.arabicName,
    required this.latinName,
    required this.meaning,
    required this.description,
    this.meaningEn = '',
    this.descriptionEn = '',
  });

  final int number;
  final String arabicName;
  final String latinName;
  final String meaning;
  final String description;
  final String meaningEn;
  final String descriptionEn;

  /// The meaning in the reader's language, falling back to Indonesian.
  String meaningFor({required bool english}) =>
      english && meaningEn.isNotEmpty ? meaningEn : meaning;

  /// The explanation in the reader's language, falling back to Indonesian.
  String descriptionFor({required bool english}) =>
      english && descriptionEn.isNotEmpty ? descriptionEn : description;
}
