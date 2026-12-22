/// A region of a country, or a country without its region, as shown under
/// the name of a town.
class TownRegion {
  const TownRegion({
    required this.english,
    required this.indonesian,
    required this.countryEnglish,
    required this.countryIndonesian,
    required this.key,
  });

  /// Empty where the region is not known.
  final String english;
  final String indonesian;
  final String countryEnglish;
  final String countryIndonesian;

  /// Everything the region and its country are called, see [Town.key].
  final String key;
}

/// A town to choose by hand.
class Town {
  const Town({
    required this.name,
    required this.key,
    required this.region,
    required this.latitude,
    required this.longitude,
    this.timezoneName,
    this.indonesianName,
  });

  final String name;

  /// Where it is called something else ("Kairo").
  final String? indonesianName;

  /// Its names as they are compared (see `townKey`), each between two `|`.
  final String key;
  final TownRegion region;
  final double latitude;
  final double longitude;
  final String? timezoneName;

  String label({required bool isEnglish}) =>
      isEnglish ? name : indonesianName ?? name;

  /// "Jawa Timur, Indonesia", or only the country for a town that is named
  /// like its region.
  String area({required bool isEnglish}) {
    final inside = isEnglish ? region.english : region.indonesian;
    final country = isEnglish
        ? region.countryEnglish
        : region.countryIndonesian;
    return inside.isEmpty || inside == name ? country : '$inside, $country';
  }
}
