/// A commonly used calculation method for a country, to suggest (never to
/// apply silently) to someone who has not chosen one.
///
/// Only countries where one method is well established are listed; for any
/// other the answer is null and nothing is suggested. The country is the
/// location label stored with the city (English or Indonesian names, as the
/// device geocoder localises them).
String? suggestCalculationMethod(String country) {
  for (final entry in _suggestions) {
    if (_isIn(country, entry.names)) return entry.method;
  }
  return null;
}

/// The methods to choose from in [country], where its mosques follow different
/// timetables, so that no single one can be suggested. Empty elsewhere.
///
/// United Kingdom, compared in December 2026: the London Unified Prayer
/// Timetable (every day of 2026 and 2027 at East London Mosque) and Cambridge
/// Central Mosque are close to the Moonsighting Committee, the Manchester
/// Central Mosque to the Muslim World League.
List<String> calculationMethodsToChooseFrom(String country) =>
    _isIn(country, _unitedKingdom)
    ? const ['MoonsightingCommittee', 'MWL']
    : const [];

const _unitedKingdom = ['united kingdom', 'britania raya', 'inggris'];

bool _isIn(String country, List<String> names) {
  final normalized = country.toLowerCase();
  return names.any(
    (name) => RegExp(
      '(^|[^a-z])${RegExp.escape(name)}(\$|[^a-z])',
    ).hasMatch(normalized),
  );
}

class _Suggestion {
  const _Suggestion(this.method, this.names);
  final String method;
  final List<String> names;
}

const List<_Suggestion> _suggestions = [
  _Suggestion('Kemenag', ['indonesia']),
  _Suggestion('Singapore', ['singapore', 'singapura']),
  _Suggestion('JAKIM', ['malaysia']),
  _Suggestion('Makkah', ['saudi']),
  _Suggestion('Dubai', ['united arab emirates', 'uni emirat arab']),
  _Suggestion('Qatar', ['qatar']),
  _Suggestion('Kuwait', ['kuwait']),
  _Suggestion('Egypt', ['egypt', 'mesir']),
  _Suggestion('Turkey', ['turkey', 'turki', 'türkiye']),
  _Suggestion('Tehran', ['iran']),
  _Suggestion('Karachi', [
    'pakistan',
    'india',
    'bangladesh',
    'afghanistan',
    'afganistan',
  ]),
  _Suggestion('ISNA', [
    'united states',
    'amerika serikat',
    'usa',
    'canada',
    'kanada',
  ]),
  _Suggestion('MWL', [
    'ireland',
    'irlandia',
    'france',
    'prancis',
    'germany',
    'jerman',
    'netherlands',
    'belanda',
    'belgium',
    'belgia',
    'spain',
    'spanyol',
    'italy',
    'italia',
    'sweden',
    'swedia',
    'norway',
    'norwegia',
    'denmark',
    'switzerland',
    'swiss',
    'austria',
  ]),
];
