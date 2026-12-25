import 'dart:math' as math;

import 'package:solatify/features/prayer_schedule/domain/entities/town.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_key.dart';

/// Finds towns by any of their names, their region or their country.
class TownSearch {
  const TownSearch(this.towns);

  /// The largest first.
  final List<Town> towns;

  /// With fewer letters nearly every name has them somewhere inside.
  static const int _minInside = 3;

  /// Names Android still uses for zones that were renamed since.
  static const _renamedZones = {
    'Asia/Calcutta': 'Asia/Kolkata',
    'Asia/Dacca': 'Asia/Dhaka',
    'Asia/Katmandu': 'Asia/Kathmandu',
    'Asia/Rangoon': 'Asia/Yangon',
    'Asia/Saigon': 'Asia/Ho_Chi_Minh',
    'Asia/Ujung_Pandang': 'Asia/Makassar',
    'Africa/Asmera': 'Africa/Asmara',
    'America/Buenos_Aires': 'America/Argentina/Buenos_Aires',
    'Europe/Kiev': 'Europe/Kyiv',
  };

  /// All towns, those in [timezone] before the rest of the world.
  List<Town> nearestFirst(String? timezone) {
    final zone = _renamedZones[timezone] ?? timezone;
    return [
      ...towns.where((town) => town.timezoneName == zone),
      ...towns.where((town) => town.timezoneName != zone),
    ];
  }

  /// How far away a town may be and still lend its name to a place.
  static const double _nearKilometers = 50;

  /// The nearest town to a coordinate in each time zone within reach, the
  /// nearest of all first. More than one only near a border.
  List<Town> nearest(double latitude, double longitude) {
    // A degree of latitude is never shorter than 110 km.
    const reach = _nearKilometers / 110;
    final byZone = <String?, (double, Town)>{};
    for (final town in towns) {
      if ((town.latitude - latitude).abs() > reach) continue;
      final away = _kilometers(town, latitude, longitude);
      if (away > _nearKilometers) continue;
      final closest = byZone[town.timezoneName];
      if (closest == null || away < closest.$1) {
        byZone[town.timezoneName] = (away, town);
      }
    }
    final found = byZone.values.toList()..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, town) in found) town];
  }

  /// What a place is called in one language, given its names in either one or
  /// in both. What is not in this list stays, such as a village that the
  /// phone's geocoder named. Null when its country is not here.
  ({String city, String country})? inLanguage(
    ({String city, String country, double latitude, double longitude}) place, {
    required bool isEnglish,
  }) {
    final comma = place.country.lastIndexOf(',');
    final region = comma < 0 ? '' : place.country.substring(0, comma).trim();
    final country = place.country.substring(comma + 1).trim();
    TownRegion? ofCountry;
    TownRegion? named;
    Town? nearest;
    var closest = _nearKilometers;
    for (final town in towns) {
      final TownRegion(:english, :indonesian, :countryEnglish) = town.region;
      if (country != countryEnglish &&
          country != town.region.countryIndonesian) {
        continue;
      }
      ofCountry ??= town.region;
      if (region.isNotEmpty && (region == english || region == indonesian)) {
        named ??= town.region;
      }
      if (place.city != town.name && place.city != town.indonesianName) {
        continue;
      }
      final away = _kilometers(town, place.latitude, place.longitude);
      if (away < closest) {
        closest = away;
        nearest = town;
      }
    }
    if (ofCountry == null) return null;
    final city = nearest?.label(isEnglish: isEnglish) ?? place.city;
    if (nearest != null && (region.isEmpty || nearest.region == named)) {
      return (city: city, country: nearest.area(isEnglish: isEnglish));
    }
    final inside = named == null
        ? region
        : isEnglish
        ? named.english
        : named.indonesian;
    final whole = isEnglish
        ? ofCountry.countryEnglish
        : ofCountry.countryIndonesian;
    return (city: city, country: inside.isEmpty ? whole : '$inside, $whole');
  }

  static double _kilometers(Town town, double latitude, double longitude) {
    const radians = math.pi / 180;
    final up = math.sin((town.latitude - latitude) * radians / 2);
    final across = math.sin((town.longitude - longitude) * radians / 2);
    return 12742 *
        math.asin(
          math.sqrt(
            up * up +
                math.cos(latitude * radians) *
                    math.cos(town.latitude * radians) *
                    across *
                    across,
          ),
        );
  }

  /// The towns for [query], best match first and the larger one first among
  /// equals: the whole name of the town, its region or country, the beginning
  /// of its name, a later word of it, the beginning of the region or country,
  /// and last a part of a word.
  List<Town> find(String query) {
    final key = townKey(query);
    if (key.isEmpty) return const [];
    final words = key.split(' ');
    // Thousands of towns share a region: look at each of them once.
    final inRegion = <TownRegion, List<bool>>{};
    final whole = '|$key|';

    final ranked = List.generate(5, (_) => <Town>[]);
    for (final town in towns) {
      final region = inRegion[town.region] ??= [
        for (final word in words) _hasWord(town.region.key, word),
      ];
      final rank = _rank(
        town.key,
        key,
        words,
        inRegion: region,
        isRegion: town.region.key.contains(whole),
      );
      if (rank != null) ranked[rank].add(town);
    }
    final found = [for (final towns in ranked) ...towns];
    if (found.isNotEmpty) return found;

    // "Tanjungpinang" for "Tanjung Pinang", "Umm al-Fahm" for "Umm el-Fahm".
    final joined = '|${words.join()}';
    final bare = _withoutArticles('|$key');
    return [
      for (final town in towns)
        if (town.key.replaceAll(' ', '').contains(joined) ||
            (bare.length > _minInside &&
                _withoutArticles(town.key).contains(bare)))
          town,
    ];
  }

  static final _articles = RegExp(r'\b(al|el)\b| ');

  static String _withoutArticles(String names) =>
      names.replaceAll(_articles, '');

  static int? _rank(
    String names,
    String key,
    List<String> words, {
    required List<bool> inRegion,
    required bool isRegion,
  }) {
    final inside = names.contains(key);
    if (isRegion || (inside && names.contains('|$key|'))) return 0;
    if (inside) {
      if (names.contains('|$key')) return 1;
      if (names.contains(' $key')) return 2;
    }
    if (words.length > 1) {
      // "Bandung, Jawa Barat"
      var inName = 0;
      var missing = false;
      for (var i = 0; i < words.length && !missing; i++) {
        if (_hasWord(names, words[i])) {
          inName++;
        } else if (!inRegion[i]) {
          missing = true;
        }
      }
      if (!missing && inName > 0) return 2;
    }
    if (inRegion.every((found) => found)) return 3;
    return inside && key.length >= _minInside ? 4 : null;
  }

  static bool _hasWord(String names, String start) =>
      names.contains('|$start') || names.contains(' $start');
}
