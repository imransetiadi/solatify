/// Indonesian names for the regions of other countries, for
/// `build_towns.dart`.
library;

/// Where GeoNames has none, or one that is wrong or in another language, and
/// the rule has no better one either. By country and name.
const _fixed = {
  ('CD', 'North Kivu'): 'Kivu Utara',
  ('CD', 'South Kivu'): 'Kivu Selatan',
  ('CO', 'La Guajira Department'): 'Departemen La Guajira',
  ('DE', 'Lower Saxony'): 'Niedersachsen',
  ('EG', 'North Sinai'): 'Sinai Utara',
  ('EG', 'South Sinai'): 'Sinai Selatan',
  ('FM', 'Pohnpei State'): 'Negara Bagian Pohnpei',
  ('GB', 'England'): 'Inggris',
  ('GB', 'Scotland'): 'Skotlandia',
  ('GH', 'Greater Accra'): 'Accra Raya',
  ('IR', 'West Azerbaijan'): 'Provinsi Azerbaijan Barat',
  ('KE', 'Turkana County'): 'County Turkana',
  ('MX', 'Mexico City'): 'Kota Meksiko',
  ('NG', 'Nasarawa State'): 'Nasarawa',
  ('OM', 'Southeastern Governorate'): 'Kegubernuran Asy-Syarqiyah Selatan',
  ('PH', 'Zamboanga Peninsula'): 'Semenanjung Zamboanga',
  ('PL', 'Lower Silesia'): 'Provinsi Silesia Hilir',
  ('PS', 'Gaza Strip'): 'Jalur Gaza',
  ('PS', 'West Bank'): 'Tepi Barat',
  ('SA', 'Eastern Province'): 'Provinsi Timur',
  ('SA', 'Mecca Region'): 'Provinsi Makkah',
  ('SA', 'Medina Region'): 'Provinsi Madinah',
  ('SA', 'Northern Borders Region'): 'Provinsi Perbatasan Utara',
  ('TN', 'Sidi Bouzid Governorate'): 'Kegubernuran Sidi Bouzid',
  ('TN', 'Zaghouan Governorate'): 'Kegubernuran Zaghouan',
  ('UZ', 'Tashkent Region'): 'Provinsi Tashkent',
  ('VN', 'Ho Chi Minh City (HCMC)'): 'Kota Ho Chi Minh',
  ('ZA', 'Eastern Cape'): 'Tanjung Timur',
  ('ZA', 'Northern Cape'): 'Tanjung Utara',
  ('ZA', 'Western Cape'): 'Tanjung Barat',
  ('ZW', 'Mashonaland Central'): 'Mashonaland Tengah',
};

/// Where GeoNames calls most of the regions "Provinsi".
const _provincesOf = {'KG', 'KZ', 'SA', 'UZ'};

/// Names whose English words are part of the name.
const _untouched = {
  ('BS', 'Long Island'),
  ('HK', 'Kowloon City'),
  ('NG', 'Plateau State'),
  ('NI', 'North Caribbean Coast'),
  ('NI', 'South Caribbean Coast'),
  ('US', 'Rhode Island'),
  ('ZA', 'Free State'),
};

/// The kind of a region: behind the name in English, in front of it in
/// Indonesian.
const _kinds = {
  'Aimak': 'Provinsi',
  'Atoll': 'Atol',
  'Aymag': 'Provinsi',
  'City': 'Kota',
  'County': 'County',
  'Department': 'Departemen',
  'District': 'Distrik',
  'Division': 'Divisi',
  'Emirate': 'Keemiran',
  'Governorate': 'Kegubernuran',
  'Island': 'Pulau',
  'Islands': 'Kepulauan',
  'Krai': 'Krai',
  'Municipality': 'Kotamadya',
  'Oblast': 'Oblast',
  'Parish': 'Paroki',
  'Prefecture': 'Prefektur',
  'Province': 'Provinsi',
  'Region': 'Wilayah',
  'Republic': 'Republik',
  'State': 'Negara Bagian',
  'Voivodeship': 'Provinsi',
};

/// In front of the name in English, behind it in Indonesian.
const _directions = {
  'Central': 'Tengah',
  'East': 'Timur',
  'Eastern': 'Timur',
  'Far North': 'Ujung Utara',
  'Lower': 'Hilir',
  'North': 'Utara',
  'North Central': 'Tengah Utara',
  'North East': 'Timur Laut',
  'North West': 'Barat Laut',
  'North Western': 'Barat Laut',
  'North-East': 'Timur Laut',
  'North-West': 'Barat Laut',
  'North-Western': 'Barat Laut',
  'Northern': 'Utara',
  'South': 'Selatan',
  'South East': 'Tenggara',
  'South West': 'Barat Daya',
  'South-East': 'Tenggara',
  'South-West': 'Barat Daya',
  'Southeastern': 'Tenggara',
  'Southern': 'Selatan',
  'Upper': 'Hulu',
  'West': 'Barat',
  'Western': 'Barat',
};

/// Parts of names that are not called the same in Indonesian.
const _parts = {
  'Bengal': 'Benggala',
  'Bohemian': 'Bohemia',
  'Greece': 'Yunani',
  'Ireland': 'Irlandia',
  'Macedonia': 'Makedonia',
  'Moravian': 'Moravia',
  'Nile': 'Nil',
  'and': 'dan',
};

final _english = RegExp(
  r'\b(and|area|autonomous|bank|bay|borders|capital|central|city|coast|county|'
  r'district|division|department|east|eastern|end|far|federal|free|'
  r'governorate|greater|highlands|hill|inner|islands?|lake|leeward|line|lower|'
  r'loyalty|middle|municipality|national|new|north|northern|of|old|outer|'
  r'parish|peninsula|peoples|province|raionul|red|region|regional|rhine|'
  r'river|sea|side|sister|south|southern|state|territory|the|upper|valley|west|'
  r'western)\b',
  caseSensitive: false,
);

/// The Indonesian name of [english], a region of [country], or [english]
/// itself where there is none without doubt.
///
/// Only names with an English word in them change: to [geoNames], and where
/// that is missing or has such a word too, by rule for the words that tell the
/// kind and the direction.
String indonesianRegion(
  String english, {
  required String country,
  String? geoNames,
}) {
  final fixed = _fixed[(country, english)];
  if (fixed != null) return fixed;
  if (_untouched.contains((country, english)) || !_isEnglish(english)) {
    return english;
  }
  if (geoNames != null && !_isEnglish(geoNames)) return geoNames;

  var name = english;
  String? kind;
  final words = name.split(' ');
  if (RegExp(r'^(?:Urban )?(\w+) of (.+)$').firstMatch(name) case final found?
      when _kinds.containsKey(found[1])) {
    kind = _kinds[found[1]];
    name = found[2]!;
  } else if (words.length > 1 && _kinds.containsKey(words.last)) {
    kind = _kinds[words.removeLast()];
    name = words.join(' ');
  }
  if (kind == _kinds['Region'] && _provincesOf.contains(country)) {
    kind = _kinds['Province'];
  }

  final parts = name.split(' ');
  var certain = true;
  for (final length in [2, 1]) {
    if (parts.length < length) continue;
    final first = _directions[parts.take(length).join(' ')];
    final last = _directions[parts.skip(parts.length - length).join(' ')];
    if (first != null) {
      parts
        ..removeRange(0, length)
        ..add(first);
    } else if (last != null) {
      parts
        ..length -= length
        ..add(last);
    } else {
      continue;
    }
    // "East Macedonia and Thrace": only the first of the two is eastern.
    certain = !parts.any((part) => part == 'and' || part.contains(_joint));
    // "Northern" alone says nothing about its kind.
    if (parts.length == 1) kind ??= _kinds['Region'];
    break;
  }
  name = [?kind, for (final part in parts) _parts[part] ?? part].join(' ');
  return certain && !_isEnglish(name) ? name : english;
}

final _joint = RegExp('[-–]');

/// "County" stays the word for it in Indonesian: "County Mombasa".
bool _isEnglish(String name) =>
    _english.hasMatch(name.replaceFirst(RegExp('^County '), ''));
