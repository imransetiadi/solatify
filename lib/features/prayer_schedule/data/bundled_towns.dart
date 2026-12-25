import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/town.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_key.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';

/// The towns of the world in the package, see `assets/places/README.md`.
class BundledTowns {
  BundledTowns({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  static const asset = 'assets/places/towns.txt';

  /// The credit the licence of GeoNames asks for.
  static const attribution = 'GeoNames (geonames.org), CC BY 4.0';

  Future<TownSearch> load() async =>
      compute(parse, await _bundle.loadString(asset, cache: false));

  /// See [TownSearch.nearest]. Only the towns found leave the isolate.
  Future<List<Town>> nearest(double latitude, double longitude) async {
    try {
      return await compute(_nearest, (
        await _bundle.loadString(asset, cache: false),
        latitude,
        longitude,
      ));
    } catch (e) {
      debugPrint('Towns unavailable: $e');
      return fallback.nearest(latitude, longitude);
    }
  }

  static List<Town> _nearest((String, double, double) asked) =>
      parse(asked.$1).nearest(asked.$2, asked.$3);

  /// See [TownSearch.inLanguage].
  Future<List<({String city, String country})?>> inLanguage(
    List<({String city, String country, double latitude, double longitude})>
    places, {
    required bool isEnglish,
  }) async => compute(_inLanguage, (
    await _bundle.loadString(asset, cache: false),
    places,
    isEnglish,
  ));

  static List<({String city, String country})?> _inLanguage(
    (
      String,
      List<({String city, String country, double latitude, double longitude})>,
      bool,
    )
    asked,
  ) {
    final (text, places, isEnglish) = asked;
    final towns = parse(text);
    return [
      for (final place in places) towns.inLanguage(place, isEnglish: isEnglish),
    ];
  }

  /// The cities in the code, should the file fail to load.
  static final TownSearch fallback = TownSearch([
    for (final city in LocationService.defaultCities)
      Town(
        name: city.name,
        key: '|${townKey(city.name)}|',
        region: TownRegion(
          english: '',
          indonesian: '',
          countryEnglish: city.country,
          countryIndonesian: city.country,
          key: '|${townKey(city.country)}|',
        ),
        latitude: city.latitude,
        longitude: city.longitude,
      ),
  ]);

  static String _key(Iterable<String> names) => '|${names.join('|')}|';

  /// Four lists with an empty line in between: countries, regions, time
  /// zones and towns, written by `tool/build_towns.dart`.
  static TownSearch parse(String text) {
    final [countryRows, regionRows, zones, townRows] = [
      for (final list in text.split('\n\n')) list.split('\n'),
    ];
    final countries = [for (final row in countryRows) row.split('\t')];
    final regions = [
      for (final row in regionRows)
        if (row.split('\t') case [final country, final english, final local])
          if (countries[int.parse(country)] case [
            final countryEnglish,
            final countryLocal,
            final otherNames,
          ])
            TownRegion(
              english: english,
              indonesian: local,
              countryEnglish: countryEnglish,
              countryIndonesian: countryLocal,
              key: _key({
                for (final name in [
                  english,
                  local,
                  countryEnglish,
                  countryLocal,
                ])
                  townKey(name),
                otherNames,
              }),
            ),
    ];
    return TownSearch([
      for (final row in townRows)
        if (row.split('\t') case [
          final name,
          final keys,
          final region,
          final latitude,
          final longitude,
          final zone,
          ...final indonesianName,
        ])
          Town(
            name: name,
            // A name that is its own key is not written twice.
            key: keys.isEmpty || keys.startsWith('|')
                ? '|${name.toLowerCase()}$keys|'
                : '|$keys|',
            region: regions[int.parse(region)],
            latitude: double.parse(latitude),
            longitude: double.parse(longitude),
            timezoneName: zones[int.parse(zone)],
            indonesianName: indonesianName.firstOrNull,
          ),
    ]);
  }
}
