// Writes assets/places/towns.txt from the files of GeoNames.
//
//   dart run tool/build_towns.dart <folder>
//
// The folder holds these files of https://download.geonames.org/export/dump/,
// unpacked: cities5000.txt, cities500.txt, ID.txt, admin1CodesASCII.txt,
// admin2Codes.txt, countryInfo.txt, alternateNamesV2.txt.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:solatify/features/prayer_schedule/domain/services/town_key.dart';

import 'indonesian_regions.dart';

/// Parts of a town, and places that no longer exist.
const _notTowns = {'PPLX', 'PPLQ', 'PPLH', 'PPLW', 'PPLCH'};

/// A part of a town this big is looked for by its own name (Subang Jaya).
const _bigPart = 100000;

/// Seats of the Indonesian provinces, kabupaten and kecamatan. GeoNames has
/// no population for most of them, so they are not in cities5000.
const _indonesianSeats = {'PPLA', 'PPLA2', 'PPLA3'};

/// Where the name marked as preferred is not the usual one.
const _countryNames = {
  'PS': (en: 'Palestine', id: 'Palestina'),
  'NL': (en: 'Netherlands', id: 'Belanda'),
  'US': (en: 'United States', id: 'Amerika Serikat'),
  'GB': (en: 'United Kingdom', id: 'Britania Raya'),
  'TL': (en: 'Timor-Leste', id: 'Timor Leste'),
  'CI': (en: 'Ivory Coast', id: 'Pantai Gading'),
  'CD': (en: 'DR Congo', id: 'Republik Demokratik Kongo'),
  'CG': (en: 'Republic of the Congo', id: 'Republik Kongo'),
  'VA': (en: 'Vatican', id: 'Vatikan'),
  'MM': (en: 'Myanmar', id: 'Myanmar'),
  'MK': (en: 'North Macedonia', id: 'Makedonia Utara'),
  'BQ': (en: 'Caribbean Netherlands', id: 'Belanda Karibia'),
};

/// What the towns are called in Indonesian, by country and name.
const _indonesianNames = {
  ('DK', 'Copenhagen'): 'Kopenhagen',
  ('DZ', 'Algiers'): 'Aljir',
  ('EG', 'Cairo'): 'Kairo',
  ('GR', 'Athens'): 'Athena',
  ('IQ', 'Baghdad'): 'Bagdad',
  ('IR', 'Tehran'): 'Teheran',
  ('IT', 'Rome'): 'Roma',
  ('CZ', 'Prague'): 'Praha',
  ('PL', 'Warsaw'): 'Warsawa',
  ('PS', _alQuds): 'Al-Quds (Yerusalem)',
  ('RU', 'Moscow'): 'Moskwa',
  ('SG', 'Singapore'): 'Singapura',
  ('SY', 'Damascus'): 'Damaskus',
};

/// The owner's choice for Jerusalem, which GeoNames has as "Jerusalem" in
/// Israel and "East Jerusalem" in Palestine. The clocks in all of the city
/// follow the zone of the first.
const _alQuds = 'Al-Quds (Jerusalem)';
const _alQudsId = '281184';
const _partsOfAlQuds = {'7498240', '7303419'};

/// Towns that GeoNames has under another country than their neighbours, and
/// the region of those: the West Bank, the Golan Heights and Azad Kashmir.
/// The owner's choice too.
const _regionOf = {
  '8199394': ('PS', 'WE'), // Ariel
  '8199392': ('PS', 'WE'), // Talmon
  '8199378': ('PS', 'WE'), // Modiin Ilit
  '167444': ('SY', '03'), // Majdal Shams
  '443093': ('SY', '03'), // Katzrin
  '12524521': ('PK', '06'), // Abbaspur
  '13527012': ('PK', '06'), // Fārward Kahūta
};

/// Common names that GeoNames does not have, by country and name.
const _moreNames = {
  ('SA', 'Makkah'): 'Mekah',
  ('PS', _alQuds): 'Baitul Maqdis',
};

/// GeoNames has these with or without "Provinsi", or under an old name.
const _provinces = {
  'Aceh': 'Aceh',
  'Bali': 'Bali',
  'Bangka–Belitung Islands': 'Kepulauan Bangka Belitung',
  'Banten': 'Banten',
  'Bengkulu': 'Bengkulu',
  'Central Java': 'Jawa Tengah',
  'Central Kalimantan': 'Kalimantan Tengah',
  'Central Papua': 'Papua Tengah',
  'Central Sulawesi': 'Sulawesi Tengah',
  'East Java': 'Jawa Timur',
  'East Kalimantan': 'Kalimantan Timur',
  'East Nusa Tenggara': 'Nusa Tenggara Timur',
  'Gorontalo': 'Gorontalo',
  'Highland Papua': 'Papua Pegunungan',
  'Jakarta': 'DKI Jakarta',
  'Jambi': 'Jambi',
  'Lampung': 'Lampung',
  'Maluku': 'Maluku',
  'North Kalimantan': 'Kalimantan Utara',
  'North Maluku': 'Maluku Utara',
  'North Sulawesi': 'Sulawesi Utara',
  'North Sumatra': 'Sumatera Utara',
  'Papua': 'Papua',
  'Riau': 'Riau',
  'Riau Islands': 'Kepulauan Riau',
  'South Kalimantan': 'Kalimantan Selatan',
  'South Papua': 'Papua Selatan',
  'South Sulawesi': 'Sulawesi Selatan',
  'South Sumatra': 'Sumatera Selatan',
  'Southeast Sulawesi': 'Sulawesi Tenggara',
  'Southwest Papua': 'Papua Barat Daya',
  'West Java': 'Jawa Barat',
  'West Kalimantan': 'Kalimantan Barat',
  'West Nusa Tenggara': 'Nusa Tenggara Barat',
  'West Papua': 'Papua Barat',
  'West Sulawesi': 'Sulawesi Barat',
  'West Sumatra': 'Sumatera Barat',
  'Yogyakarta': 'DI Yogyakarta',
};

/// Jakarta Selatan and the other four: millions live in each, but GeoNames
/// has them only as districts.
const _jakarta = 'Kota Administrasi ';

const _maxNames = 10;
const _maxNameLength = 40;

class _Place {
  _Place(List<String> row)
    : id = row[0],
      name = row[1],
      ascii = row[2],
      latitude = double.parse(row[4]),
      longitude = double.parse(row[5]),
      kind = row[7],
      country = row[8],
      admin1 = row[10],
      admin2 = row[11],
      population = int.parse(row[14]),
      zone = row[17];

  final String id;
  String name;
  final String ascii;
  final double latitude;
  final double longitude;
  final String kind;
  String country;
  String admin1;
  final String admin2;
  final int population;
  final String zone;
  String region = '';
}

class _Name {
  const _Name(this.language, this.text, {required this.preferred});
  final String language;
  final String text;
  final bool preferred;
}

Future<void> main(List<String> args) async {
  final folder = args.single;
  Stream<List<String>> rows(String file) => File('$folder/$file')
      .openRead()
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .where((line) => line.isNotEmpty && !line.startsWith('#'))
      .map((line) => line.split('\t'));

  final countries = <String, ({String name, String id, List<String> speaks})>{};
  await for (final row in rows('countryInfo.txt')) {
    countries[row[0]] = (
      name: row[4],
      id: row[16],
      speaks: [
        for (final language in row[15].split(',').take(3))
          language.split('-').first,
      ],
    );
  }

  final admin1 = <String, ({String name, String id})>{};
  await for (final row in rows('admin1CodesASCII.txt')) {
    admin1[row[0]] = (name: row[1], id: row[3]);
  }
  final admin2 = <String, String>{};
  await for (final row in rows('admin2Codes.txt')) {
    admin2[row[0]] = row[1];
  }

  final places = <String, _Place>{};
  await for (final row in rows('cities5000.txt')) {
    final place = _Place(row);
    if (!_notTowns.contains(place.kind) ||
        (place.kind == 'PPLX' && place.population >= _bigPart)) {
      places[place.id] = place;
    }
  }
  await for (final row in rows('cities500.txt')) {
    if (row[8] == 'ID' && _indonesianSeats.contains(row[7])) {
      places.putIfAbsent(row[0], () => _Place(row));
    }
  }

  await for (final row in rows('ID.txt')) {
    if (row[7] == 'ADM2' && row[1].startsWith('${_jakarta}Jakarta')) {
      places[row[0]] = _Place(row)..name = row[1].substring(_jakarta.length);
    }
  }

  final wanted = {
    ...places.keys,
    for (final country in countries.values) country.id,
    for (final region in admin1.values) region.id,
  };
  final names = <String, List<_Name>>{};
  await for (final row in rows('alternateNamesV2.txt')) {
    if (!wanted.contains(row[1])) continue;
    // Neither nicknames ("Big Apple") nor names of the past.
    if (row.skip(6).take(2).contains('1')) continue;
    names
        .putIfAbsent(row[1], () => [])
        .add(
          _Name(
            row[2],
            row[3].trim(),
            preferred: row.length > 4 && row[4] == '1',
          ),
        );
  }

  String? inIndonesian(String id) {
    final found = [
      for (final name in names[id] ?? const <_Name>[])
        if (name.language == 'id') name,
    ];
    if (found.isEmpty) return null;
    return found
        .firstWhere((name) => name.preferred, orElse: () => found.first)
        .text;
  }

  String indonesian(String id, String otherwise) =>
      inIndonesian(id) ?? otherwise;

  for (final part in _partsOfAlQuds) {
    if (places.remove(part) == null) throw StateError('No place $part');
  }
  places[_alQudsId]!
    ..name = _alQuds
    ..country = 'PS'
    ..admin1 = '';
  for (final MapEntry(key: id, value: (country, admin1)) in _regionOf.entries) {
    places[id]!
      ..country = country
      ..admin1 = admin1;
  }

  // Indonesian towns under their own names.
  for (final place in places.values) {
    if (place.country == 'ID' &&
        (place.name.startsWith('South ') || place.name.endsWith(' City'))) {
      place.name = indonesian(place.id, place.name);
    }
    // A name in letters most phones here cannot type.
    if (!RegExp('^[a-z]').hasMatch(townKey(place.name))) {
      place.name = place.ascii;
    }
  }

  final kinds = ['PPLC', 'PPLA', 'PPLA2', 'PPLA3'];
  int rank(_Place place) {
    final index = kinds.indexOf(place.kind);
    return index < 0 ? kinds.length : index;
  }

  final ordered = places.values.toList()
    ..sort((a, b) {
      final bySize = b.population.compareTo(a.population);
      if (bySize != 0) return bySize;
      final byRank = rank(a).compareTo(rank(b));
      return byRank != 0 ? byRank : a.name.compareTo(b.name);
    });

  // Two towns of one name in one region: the same place twice, or told
  // apart by the district.
  final groups = <String, List<_Place>>{};
  for (final place in ordered) {
    place.region = '${place.country}.${place.admin1}';
    groups
        .putIfAbsent('${townKey(place.name)}|${place.region}', () => [])
        .add(place);
  }
  final kept = <_Place>[];
  for (final group in groups.values) {
    final different = <_Place>[];
    for (final place in group) {
      if (different.every((other) => _kilometres(place, other) > 15)) {
        different.add(place);
      }
    }
    if (different.length > 1) {
      for (final place in different) {
        final code = '${place.region}.${place.admin2}';
        if (admin2.containsKey(code)) place.region = code;
      }
    }
    kept.addAll(different);
  }
  final order = {for (final (i, place) in ordered.indexed) place: i};
  kept.sort((a, b) => order[a]!.compareTo(order[b]!));

  final countryRows = <String>[];
  final countryIndex = <String, int>{};
  final regionRows = <String>[];
  final regionIndex = <String, int>{};
  final zoneRows = <String>[];
  final zoneIndex = <String, int>{};
  final townRows = <String>[];

  int countryOf(String code) => countryIndex.putIfAbsent(code, () {
    final country = countries[code]!;
    final fixed = _countryNames[code];
    final english = fixed?.en ?? country.name;
    final local = fixed?.id ?? indonesian(country.id, country.name);
    // "Inggris", "UK" and the like.
    final others = {
      for (final name in names[country.id] ?? const <_Name>[])
        if (const {'en', 'id', 'abbr'}.contains(name.language) &&
            name.text.length <= _maxNameLength)
          townKey(name.text),
      if (code == 'GB') 'uk',
    }..removeAll({townKey(english), townKey(local), ''});
    countryRows.add([english, local, others.join('|')].join('\t'));
    return countryRows.length - 1;
  });

  int regionOf(_Place place) => regionIndex.putIfAbsent(place.region, () {
    final parts = place.region.split('.');
    final outer = admin1['${parts[0]}.${parts[1]}'];
    final district = parts.length > 2 ? '${admin2[place.region]}, ' : '';
    final english = outer == null ? '' : '$district${outer.name}';
    final local = outer == null
        ? ''
        : parts[0] == 'ID'
        ? '$district${_provinces[outer.name]!}'
        : district +
              indonesianRegion(
                outer.name,
                country: parts[0],
                geoNames: inIndonesian(outer.id),
              );
    regionRows.add([countryOf(parts[0]), english, local].join('\t'));
    return regionRows.length - 1;
  });

  final readable = RegExp('^[a-z0-9 \u0600-\u06ff]+\$');
  final foreign = RegExp(
    '[^\u0000-\u024f\u1e00-\u1eff\u0300-\u036f'
    '\u2010-\u201f\u02bb-\u02bf\u0600-\u06ff]',
  );
  for (final place in kept) {
    final own = townKey(place.name);
    final keys = <String>{own};
    void add(String name) {
      if (name.length > _maxNameLength || foreign.hasMatch(name)) return;
      final key = townKey(name);
      if (keys.length >= _maxNames || !readable.hasMatch(key)) return;
      // "Kota Surakarta" is found by "Surakarta" already.
      if (keys.any((other) => ' $key '.contains(' $other '))) return;
      keys.add(key);
    }

    final local = _indonesianNames[(place.country, place.name)];
    if (local != null) add(local);
    final another = _moreNames[(place.country, place.name)];
    if (another != null) add(another);
    add(place.ascii);
    for (final language in {
      'en',
      'id',
      ...countries[place.country]!.speaks,
      // Many Indonesian names (Solo) come without a language.
      if (place.country == 'ID') '',
    }) {
      final found = [
        for (final name in names[place.id] ?? const <_Name>[])
          if (name.language == language) name,
      ];
      for (final name in found) {
        if (name.preferred) add(name.text);
      }
      for (final name in found) {
        if (!name.preferred) add(name.text);
      }
    }
    final simple = own == place.name.toLowerCase();
    townRows.add(
      [
        place.name,
        // Nothing for a name that is its own key: most of them.
        [if (simple) '' else own, ...keys.skip(1)].join('|'),
        regionOf(place),
        place.latitude.toStringAsFixed(3),
        place.longitude.toStringAsFixed(3),
        zoneIndex.putIfAbsent(place.zone, () {
          zoneRows.add(place.zone);
          return zoneRows.length - 1;
        }),
        ?local,
      ].join('\t'),
    );
  }

  final out = File('assets/places/towns.txt')
    ..writeAsStringSync(
      [
        countryRows,
        regionRows,
        zoneRows,
        townRows,
      ].map((rows) => rows.join('\n')).join('\n\n'),
    );
  stdout.writeln(
    '${townRows.length} towns, ${regionRows.length} regions, '
    '${countryRows.length} countries, ${zoneRows.length} time zones, '
    '${out.lengthSync()} bytes, ${gzip.encode(out.readAsBytesSync()).length} '
    'compressed',
  );
}

double _kilometres(_Place a, _Place b) {
  const radians = math.pi / 180;
  final x =
      (a.longitude - b.longitude) *
      math.cos((a.latitude + b.latitude) / 2 * radians);
  final y = a.latitude - b.latitude;
  return math.sqrt(x * x + y * y) * 111.2;
}
