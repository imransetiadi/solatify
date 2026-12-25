/// The country in the label of a place: "Region, Country" or "Country".
///
/// A region can be called like another country: New Ireland belongs to Papua
/// New Guinea and Northern Ireland to the United Kingdom.
String countryOf(String label) => label.split(',').last.trim();

/// Whether [country] is one of the lands overseas that have the name of a
/// country far away in their own, as "Guyana Prancis" has. Only those that
/// would be mistaken for it in one of the two languages.
bool isOverseas(String country) {
  final name = country.toLowerCase();
  return const [
    'belanda karibia',
    'caribbean netherlands',
    'guyana prancis',
    'polinesia prancis',
    'virgin amerika serikat',
    'virgin inggris',
    'wilayah selatan prancis',
  ].any(name.contains);
}
