/// A commonly used calculation method for a country, to suggest (never to
/// apply silently) to someone who has not chosen one.
///
/// Only countries where one method is well established are listed, or that have
/// a method after their own timetable; for any other the answer is null and
/// nothing is suggested. The country is the
/// location label stored with the city (English or Indonesian names, as the
/// device geocoder localises them).
String? suggestCalculationMethod(String country) => _find(country)?.method;

/// Whether the method suggested for [country] was written after that
/// country's own published timetable, instead of being what many use there.
bool suggestsOwnTimetable(String country) =>
    _find(country)?.ownTimetable ?? false;

_Suggestion? _find(String country) {
  final normalized = country.toLowerCase();
  for (final entry in _suggestions) {
    for (final name in entry.names) {
      final pattern = RegExp('(^|[^a-z])${RegExp.escape(name)}(\$|[^a-z])');
      if (pattern.hasMatch(normalized)) return entry;
    }
  }
  return null;
}

class _Suggestion {
  const _Suggestion(this.method, this.names, {this.ownTimetable = false});
  final String method;
  final List<String> names;
  final bool ownTimetable;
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
    'united kingdom',
    'britania raya',
    'inggris',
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
  _Suggestion('Algeria', ['algeria', 'aljazair'], ownTimetable: true),
  _Suggestion('Tunisia', ['tunisia'], ownTimetable: true),
  _Suggestion('Kazakhstan', ['kazakhstan', 'kazakstan'], ownTimetable: true),
  _Suggestion('Kyrgyzstan', [
    'kyrgyzstan',
    'kirgizstan',
    'kirgistan',
  ], ownTimetable: true),
  _Suggestion('Uzbekistan', ['uzbekistan'], ownTimetable: true),
];
