import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/services/country_of.dart';
import 'package:timezone/timezone.dart' as tz;

/// Resolves the IANA timezone used to display prayer times for a location.
///
/// `country` is the location label stored with the city, e.g.
/// `"Jawa Timur, Indonesia"` for built-in cities or `"East Java, Indonesia"`
/// from the device geocoder (whose names follow the device language).
class PrayerTimezoneService {
  /// The device's IANA timezone, as [loadDeviceTimezone] last found it: at
  /// startup, when the app comes back and before a search by GPS. Null when
  /// unavailable (tests, desktop).
  static String? deviceTimezone;

  /// Takes a second or more on a slow phone. Whoever cannot wait that long
  /// goes on without it; the answer is still kept when it comes.
  static Future<void> loadDeviceTimezone() async {
    try {
      deviceTimezone = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (e) {
      debugPrint('Device timezone unavailable: $e');
    }
  }

  /// The timezone to show prayer times in for [location].
  static String forLocation(LocationEntity location) =>
      location.timezoneName ??
      inferTimezoneName(
        latitude: location.latitude,
        longitude: location.longitude,
        country: location.country,
      );

  /// The phone's own timezone for a place just found by GPS, or null when
  /// [country] already settles it (Indonesia's provinces, countries with a
  /// single zone) or the phone's zone cannot belong to that place.
  ///
  /// The phone is where GPS says it is, so its zone is exact where borders
  /// drawn from coordinates are not (Adelaide, Phoenix, Boise) and where the
  /// country is unknown or could not be looked up.
  static String? gpsTimezone({
    required double latitude,
    required double longitude,
    required String country,
  }) {
    final settled = countryTimezone(
      latitude: latitude,
      longitude: longitude,
      country: country,
    );
    if (settled != null) return null;
    return _deviceZoneNear(longitude, toleranceMinutes: _gpsToleranceMinutes);
  }

  /// Whether clocks in two zones show the same time, now and half a year
  /// from now. Zones go by several names ("Asia/Calcutta").
  static bool sameClock(String? zone, String? other) {
    if (zone == null || other == null) return false;
    if (zone == other) return true;
    try {
      TimezoneDatabase.ensureInitialized();
      final (a, b) = (tz.getLocation(zone), tz.getLocation(other));
      final now = DateTime.now();
      return [now, now.add(const Duration(days: 182))].every(
        (time) =>
            tz.TZDateTime.from(time, a).timeZoneOffset ==
            tz.TZDateTime.from(time, b).timeZoneOffset,
      );
    } catch (_) {
      return false;
    }
  }

  /// Whether clocks in two zones show different times at this moment. False
  /// when one of them is not known.
  static bool differNow(String zone, String other) {
    try {
      TimezoneDatabase.ensureInitialized();
      final now = DateTime.now();
      return tz.TZDateTime.from(now, tz.getLocation(zone)).timeZoneOffset !=
          tz.TZDateTime.from(now, tz.getLocation(other)).timeZoneOffset;
    } catch (_) {
      return false;
    }
  }

  /// The zone that [country] settles on its own, or null when it spans
  /// several or is not known here.
  static String? countryTimezone({
    required double latitude,
    required double longitude,
    required String country,
  }) {
    final normalized = country.toLowerCase();
    if (normalized.contains('indonesia')) {
      return _indonesiaByRegion(normalized) ??
          _indonesiaByCoordinates(latitude, longitude);
    }
    return _singleZone(countryOf(normalized), latitude, longitude);
  }

  /// Civil time strays furthest from the sun in western China and the
  /// Aleutians, a little over three hours.
  static const _gpsToleranceMinutes = 195;

  static String inferTimezoneName({
    required double latitude,
    required double longitude,
    required String country,
  }) {
    final normalized = country.toLowerCase();

    final settled = countryTimezone(
      latitude: latitude,
      longitude: longitude,
      country: country,
    );
    if (settled != null) return settled;

    // Country names follow the device language ("Deutschland", "Allemagne"),
    // so unknown ones are common. The device's own zone is right when the
    // phone is where the location is (GPS); a fixed offset has no DST.
    return _multiZone(countryOf(normalized), latitude, longitude) ??
        _deviceZoneNear(longitude) ??
        _fixedOffsetByLongitude(longitude);
  }

  /// The device timezone when its current UTC offset is within
  /// [toleranceMinutes] of the offset expected at [longitude], i.e. the
  /// phone is plausibly at the location.
  static String? _deviceZoneNear(
    double longitude, {
    int toleranceMinutes = 90,
  }) {
    final zone = deviceTimezone;
    if (zone == null || zone.isEmpty) return null;
    try {
      TimezoneDatabase.ensureInitialized();
      final offset = tz.TZDateTime.now(tz.getLocation(zone)).timeZoneOffset;
      final expectedMinutes = longitude / 15 * 60;
      // Around the clock: Kiribati is UTC+14 at 157 degrees west.
      final apart = (offset.inMinutes - expectedMinutes).abs() % 1440;
      return math.min(apart, 1440 - apart) <= toleranceMinutes ? zone : null;
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Indonesia: WIB (UTC+7), WITA (UTC+8), WIT (UTC+9) follow province borders,
  // not a single meridian. East Java (incl. Surabaya at 112.75°E) is WIB.
  // ---------------------------------------------------------------------------

  static const _witRegions = ['papua', 'maluku', 'moluccas'];

  static const _witaRegions = [
    'bali',
    'nusa tenggara',
    'sulawesi',
    'gorontalo',
    'kalimantan timur',
    'kalimantan selatan',
    'kalimantan utara',
    'east kalimantan',
    'south kalimantan',
    'north kalimantan',
  ];

  static const _wibRegions = [
    'jawa',
    'java',
    'jakarta',
    'banten',
    'yogyakarta',
    'sumatera',
    'sumatra',
    'aceh',
    'riau',
    'jambi',
    'bengkulu',
    'lampung',
    'bangka',
    'belitung',
    'kalimantan barat',
    'kalimantan tengah',
    'west kalimantan',
    'central kalimantan',
  ];

  static String? _indonesiaByRegion(String normalized) {
    bool matches(List<String> regions) => regions.any(normalized.contains);

    if (matches(_witRegions)) return 'Asia/Jayapura';
    if (matches(_witaRegions)) return 'Asia/Makassar';
    if (matches(_wibRegions)) return 'Asia/Jakarta';
    return null;
  }

  /// Used when only "Indonesia" is known (no province). Approximates the
  /// province borders that define the three zones.
  static String _indonesiaByCoordinates(double latitude, double longitude) {
    // WIT: Papua and Maluku, including Sula (~124.3°E) and Buru/Wetar.
    if (longitude >= 127.0 ||
        (latitude < 0 && latitude >= -3.0 && longitude >= 124.2) ||
        (latitude < 0 && longitude >= 125.5)) {
      return 'Asia/Jayapura';
    }

    // Java (WIB) vs Bali and Nusa Tenggara (WITA), split at the Bali Strait.
    if (latitude < -5.5) {
      return longitude >= 114.5 ? 'Asia/Makassar' : 'Asia/Jakarta';
    }

    // Sulawesi and the eastern Kalimantan coast.
    if (longitude >= 118.5) return 'Asia/Makassar';

    // Kalimantan: West/Central are WIB; South/East/North are WITA.
    if (longitude >= 108.5) {
      final isWita =
          longitude >= 115.5 ||
          (latitude < -2.2 && longitude >= 114.4) ||
          (latitude > 0.6 && longitude >= 114.2);
      return isWita ? 'Asia/Makassar' : 'Asia/Jakarta';
    }

    // Sumatra, Bangka Belitung, Riau Islands.
    return 'Asia/Jakarta';
  }

  // ---------------------------------------------------------------------------
  // Other countries. Names are matched in English and Indonesian because the
  // geocoder localises country names to the device language.
  // ---------------------------------------------------------------------------

  static const Map<String, String> _singleZoneCountries = {
    'singapore': 'Asia/Singapore',
    'singapura': 'Asia/Singapore',
    'malaysia': 'Asia/Kuala_Lumpur',
    'brunei': 'Asia/Brunei',
    'timor-leste': 'Asia/Dili',
    'timor leste': 'Asia/Dili',
    'saudi': 'Asia/Riyadh',
    'united arab emirates': 'Asia/Dubai',
    'uni emirat arab': 'Asia/Dubai',
    'qatar': 'Asia/Qatar',
    'kuwait': 'Asia/Kuwait',
    'bahrain': 'Asia/Bahrain',
    'oman': 'Asia/Muscat',
    'yemen': 'Asia/Aden',
    'yaman': 'Asia/Aden',
    'jordan': 'Asia/Amman',
    'yordania': 'Asia/Amman',
    'palestine': 'Asia/Hebron',
    'palestina': 'Asia/Hebron',
    'lebanon': 'Asia/Beirut',
    'syria': 'Asia/Damascus',
    'suriah': 'Asia/Damascus',
    'iraq': 'Asia/Baghdad',
    'irak': 'Asia/Baghdad',
    'iran': 'Asia/Tehran',
    'turkey': 'Europe/Istanbul',
    'turki': 'Europe/Istanbul',
    'türkiye': 'Europe/Istanbul',
    'egypt': 'Africa/Cairo',
    'mesir': 'Africa/Cairo',
    'morocco': 'Africa/Casablanca',
    'maroko': 'Africa/Casablanca',
    'algeria': 'Africa/Algiers',
    'aljazair': 'Africa/Algiers',
    'tunisia': 'Africa/Tunis',
    'libya': 'Africa/Tripoli',
    'sudan': 'Africa/Khartoum',
    'nigeria': 'Africa/Lagos',
    'pakistan': 'Asia/Karachi',
    'india': 'Asia/Kolkata',
    'bangladesh': 'Asia/Dhaka',
    'afghanistan': 'Asia/Kabul',
    'afganistan': 'Asia/Kabul',
    'uzbekistan': 'Asia/Tashkent',
    'maldives': 'Indian/Maldives',
    'maladewa': 'Indian/Maldives',
    'sri lanka': 'Asia/Colombo',
    'thailand': 'Asia/Bangkok',
    'vietnam': 'Asia/Ho_Chi_Minh',
    'philippines': 'Asia/Manila',
    'filipina': 'Asia/Manila',
    'japan': 'Asia/Tokyo',
    'jepang': 'Asia/Tokyo',
    'korea': 'Asia/Seoul',
    'china': 'Asia/Shanghai',
    'tiongkok': 'Asia/Shanghai',
    'hong kong': 'Asia/Hong_Kong',
    'taiwan': 'Asia/Taipei',
    'united kingdom': 'Europe/London',
    'britania raya': 'Europe/London',
    'inggris': 'Europe/London',
    'ireland': 'Europe/Dublin',
    'irlandia': 'Europe/Dublin',
    'netherlands': 'Europe/Amsterdam',
    'belanda': 'Europe/Amsterdam',
    'germany': 'Europe/Berlin',
    'jerman': 'Europe/Berlin',
    'france': 'Europe/Paris',
    'prancis': 'Europe/Paris',
    'belgium': 'Europe/Brussels',
    'belgia': 'Europe/Brussels',
    'spain': 'Europe/Madrid',
    'spanyol': 'Europe/Madrid',
    'italy': 'Europe/Rome',
    'italia': 'Europe/Rome',
    'switzerland': 'Europe/Zurich',
    'swiss': 'Europe/Zurich',
    'austria': 'Europe/Vienna',
    'sweden': 'Europe/Stockholm',
    'swedia': 'Europe/Stockholm',
    'norway': 'Europe/Oslo',
    'norwegia': 'Europe/Oslo',
    'denmark': 'Europe/Copenhagen',
    'bosnia': 'Europe/Sarajevo',
    'new zealand': 'Pacific/Auckland',
    'selandia baru': 'Pacific/Auckland',
    'south africa': 'Africa/Johannesburg',
    'afrika selatan': 'Africa/Johannesburg',
    'senegal': 'Africa/Dakar',
    'mali': 'Africa/Bamako',
    'mauritania': 'Africa/Nouakchott',
    'mauritanie': 'Africa/Nouakchott',
    'niger': 'Africa/Niamey',
    'chad': 'Africa/Ndjamena',
    'somalia': 'Africa/Mogadishu',
    'ethiopia': 'Africa/Addis_Ababa',
    'etiopia': 'Africa/Addis_Ababa',
    'kenya': 'Africa/Nairobi',
    'tanzania': 'Africa/Dar_es_Salaam',
    'uganda': 'Africa/Kampala',
    'ghana': 'Africa/Accra',
    'ivory coast': 'Africa/Abidjan',
    'pantai gading': 'Africa/Abidjan',
    "côte d'ivoire": 'Africa/Abidjan',
    'gambia': 'Africa/Banjul',
    'djibouti': 'Africa/Djibouti',
    'jibuti': 'Africa/Djibouti',
    'eritrea': 'Africa/Asmara',
    'comoros': 'Indian/Comoro',
    'komoro': 'Indian/Comoro',
    'sierra leone': 'Africa/Freetown',
    'burkina faso': 'Africa/Ouagadougou',
    'benin': 'Africa/Porto-Novo',
    'togo': 'Africa/Lome',
    'cameroon': 'Africa/Douala',
    'kamerun': 'Africa/Douala',
    'mozambique': 'Africa/Maputo',
    'mozambik': 'Africa/Maputo',
    'tajikistan': 'Asia/Dushanbe',
    'kyrgyzstan': 'Asia/Bishkek',
    'kirgizstan': 'Asia/Bishkek',
    'turkmenistan': 'Asia/Ashgabat',
    'azerbaijan': 'Asia/Baku',
    'azerbaigan': 'Asia/Baku',
    'albania': 'Europe/Tirane',
    'kosovo': 'Europe/Belgrade',
    'serbia': 'Europe/Belgrade',
    'north macedonia': 'Europe/Skopje',
    'makedonia utara': 'Europe/Skopje',
    'montenegro': 'Europe/Podgorica',
    'poland': 'Europe/Warsaw',
    'polandia': 'Europe/Warsaw',
    'portugal': 'Europe/Lisbon',
    'greece': 'Europe/Athens',
    'yunani': 'Europe/Athens',
    'bulgaria': 'Europe/Sofia',
    'finland': 'Europe/Helsinki',
    'finlandia': 'Europe/Helsinki',
    'myanmar': 'Asia/Yangon',
    'cambodia': 'Asia/Phnom_Penh',
    'kamboja': 'Asia/Phnom_Penh',
    'nepal': 'Asia/Kathmandu',
  };

  static String? _multiZone(
    String normalized,
    double latitude,
    double longitude,
  ) {
    if (isOverseas(normalized)) return null;
    if (normalized.contains('united states') ||
        normalized.contains('amerika serikat') ||
        normalized == 'usa') {
      return _unitedStates(latitude, longitude);
    }
    if (normalized.contains('canada') || normalized.contains('kanada')) {
      return _canada(longitude);
    }
    if (normalized.contains('australia')) {
      return _australia(latitude, longitude);
    }
    if (RegExp(r'(^|[^a-z])(russia|rusia)($|[^a-z])').hasMatch(normalized)) {
      return _russia(latitude, longitude);
    }
    return null;
  }

  /// The zone of a country that has only one, apart from the far-off islands
  /// of Spain, Portugal and New Zealand.
  static String? _singleZone(
    String normalized,
    double latitude,
    double longitude,
  ) {
    if (isOverseas(normalized)) return null;
    // One timezone (UTC+5) since March 2024.
    if (RegExp(
      r'(^|[^a-z])(kazakhstan|kazakstan)($|[^a-z])',
    ).hasMatch(normalized)) {
      return 'Asia/Almaty';
    }

    for (final entry in _singleZoneCountries.entries) {
      // Whole-word match, so e.g. "romania" does not match "oman".
      final pattern = RegExp(
        '(^|[^a-z])${RegExp.escape(entry.key)}(\$|[^a-z])',
      );
      if (pattern.hasMatch(normalized)) {
        return switch (entry.value) {
          'Europe/Madrid' when longitude < -13 => 'Atlantic/Canary',
          'Europe/Lisbon' when longitude < -20 => 'Atlantic/Azores',
          'Pacific/Auckland' when longitude < 0 => 'Pacific/Chatham',
          _ => entry.value,
        };
      }
    }
    return null;
  }

  /// Reference cities with the timezone each one uses. Russia spans eleven
  /// zones and its borders follow regions, not meridians, so a place is given
  /// the zone of the nearest reference city, but only within
  /// [_russiaMaxKm]; farther away the caller falls back to the device zone
  /// or a fixed offset.
  static const List<(double, double, String)> _russiaCities = [
    (54.71, 20.51, 'Europe/Kaliningrad'),
    (55.76, 37.62, 'Europe/Moscow'),
    (59.93, 30.34, 'Europe/Moscow'),
    (55.79, 49.12, 'Europe/Moscow'), // Kazan
    (56.33, 44.00, 'Europe/Moscow'), // Nizhny Novgorod
    (42.98, 47.50, 'Europe/Moscow'), // Makhachkala
    (43.32, 45.69, 'Europe/Moscow'), // Grozny
    (53.20, 50.15, 'Europe/Samara'),
    (54.32, 48.39, 'Europe/Samara'), // Ulyanovsk
    (54.99, 73.37, 'Asia/Omsk'),
    (55.03, 82.92, 'Asia/Novosibirsk'),
    (56.01, 92.85, 'Asia/Krasnoyarsk'),
    (52.29, 104.30, 'Asia/Irkutsk'),
    (62.03, 129.73, 'Asia/Yakutsk'),
    (43.12, 131.89, 'Asia/Vladivostok'),
    (54.74, 55.97, 'Asia/Yekaterinburg'), // Ufa
    (56.84, 60.65, 'Asia/Yekaterinburg'),
    (55.16, 61.40, 'Asia/Yekaterinburg'), // Chelyabinsk
    (51.77, 55.10, 'Asia/Yekaterinburg'), // Orenburg
    (58.01, 56.25, 'Asia/Yekaterinburg'), // Perm
  ];
  static const double _russiaMaxKm = 300;

  static String? _russia(double latitude, double longitude) {
    String? best;
    var bestKm = _russiaMaxKm;
    for (final (lat, lon, zone) in _russiaCities) {
      final km = _distanceKm(latitude, longitude, lat, lon);
      if (km < bestKm) {
        bestKm = km;
        best = zone;
      }
    }
    return best;
  }

  static double _distanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const radius = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) *
            math.cos(rad(lat2)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * radius * math.asin(math.sqrt(a));
  }

  static String _unitedStates(double latitude, double longitude) {
    if (longitude < -150 && latitude < 30) return 'Pacific/Honolulu';
    if (longitude < -130) return 'America/Anchorage';
    if (longitude < -114.5) return 'America/Los_Angeles';
    if (longitude < -101) return 'America/Denver';
    if (longitude < -87.5) return 'America/Chicago';
    return 'America/New_York';
  }

  static String _canada(double longitude) {
    if (longitude < -120) return 'America/Vancouver';
    if (longitude < -102) return 'America/Edmonton';
    if (longitude < -90) return 'America/Winnipeg';
    if (longitude < -68) return 'America/Toronto';
    return 'America/Halifax';
  }

  static String _australia(double latitude, double longitude) {
    if (longitude < 129) return 'Australia/Perth';
    if (longitude < 138) {
      return latitude > -26 ? 'Australia/Darwin' : 'Australia/Adelaide';
    }
    if (latitude > -28.2) return 'Australia/Brisbane';
    return 'Australia/Sydney';
  }

  /// Last resort for unknown countries: a fixed offset from longitude. It has
  /// no DST, but is far closer than assuming Jakarta time everywhere.
  /// Note the inverted sign in IANA `Etc/GMT` names: UTC+7 is `Etc/GMT-7`.
  static String _fixedOffsetByLongitude(double longitude) {
    final offset = (longitude / 15).round().clamp(-12, 14);
    if (offset == 0) return 'Etc/GMT';
    return offset > 0 ? 'Etc/GMT-$offset' : 'Etc/GMT+${-offset}';
  }
}
