import 'package:solatify/features/prayer_schedule/domain/services/country_of.dart';

/// A commonly used calculation method for a country, to suggest (never to
/// apply silently) to someone who has not chosen one.
///
/// Only countries where one method is well established are listed, or where one
/// was written after the country's own timetable ([suggestsOwnTimetable]) or
/// comes close to a published one ([timetableBehindSuggestion]); for any
/// other the answer is null and nothing is suggested. The country is the
/// location label stored with the city (English or Indonesian names, as the
/// device geocoder localises them).
String? suggestCalculationMethod(String country) => _find(country)?.method;

/// Whether the method suggested for [country] was written after that
/// country's own published timetable, instead of being what many use there.
bool suggestsOwnTimetable(String country) =>
    _find(country)?.ownTimetable ?? false;

/// Whose timetable the suggestion for [country] was compared with, or null
/// where the method is simply what many people there use.
Timetable? timetableBehindSuggestion(String country) =>
    _find(country)?.timetable;

/// Published timetables that a method of the app comes close to all year.
enum Timetable {
  /// mara.gov.om, Muscat, every day of 2026: within 4 minutes.
  oman,

  /// tokyocamii.org, June to November 2026: within 1 minute.
  tokyoCamii,

  /// lma.org.au, 2026 and 2027: Fajr, Maghrib and Isha within 1 minute, Dhuhr
  /// up to 7 minutes earlier in the app. Its Asr follows no method.
  lakemba,
}

_Suggestion? _find(String country) {
  for (final entry in _suggestions) {
    if (_isIn(country, entry.names)) return entry;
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
  final normalized = countryOf(country).toLowerCase();
  if (isOverseas(normalized)) return false;
  return names.any(
    (name) => RegExp(
      '(^|[^a-z])${RegExp.escape(name)}(\$|[^a-z])',
    ).hasMatch(normalized),
  );
}

class _Suggestion {
  const _Suggestion(
    this.method,
    this.names, {
    this.timetable,
    this.ownTimetable = false,
  });
  final String method;
  final List<String> names;
  final Timetable? timetable;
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
  _Suggestion('Dubai', ['oman'], timetable: Timetable.oman),
  _Suggestion('Turkey', ['japan', 'jepang'], timetable: Timetable.tokyoCamii),
  _Suggestion('Qatar', ['australia'], timetable: Timetable.lakemba),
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
