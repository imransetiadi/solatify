import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/data/datasources/location_local_data_source.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/data/repositories/location_repository_impl.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/town.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:timezone/timezone.dart' as tz;

class _MemoryStore implements LocationLocalDataSource {
  _MemoryStore([this.data]);

  Map<String, dynamic>? data;

  @override
  Future<Map<String, dynamic>?> getCachedLocation() async => data;

  @override
  Future<void> cacheLocation(Map<String, dynamic> locationData) async =>
      data = locationData;
}

LocationRepositoryImpl _repository({
  _MemoryStore? store,
  ({String city, String country})? place,
  List<Town> Function(double latitude, double longitude)? towns,
  bool isEnglish = false,
}) => LocationRepositoryImpl(
  localDataSource: store ?? _MemoryStore(),
  nearestTowns: (latitude, longitude) async =>
      (towns ?? BundledTowns.fallback.nearest)(latitude, longitude),
  isEnglish: () => isEnglish,
  geocode: (_, _) async => place,
);

/// Minutes between the zone used for [location] and the [real] one, on a
/// December and a June day (both sides of daylight saving).
List<int> _minutesOff(LocationEntity location, String real) => [
  for (final day in [DateTime.utc(2026, 12, 22), DateTime.utc(2026, 6, 22)])
    (tz.TZDateTime.from(
              day,
              tz.getLocation(PrayerTimezoneService.forLocation(location)),
            ).timeZoneOffset -
            tz.TZDateTime.from(day, tz.getLocation(real)).timeZoneOffset)
        .inMinutes,
];

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TimezoneDatabase.ensureInitialized();
  });
  tearDown(() => PrayerTimezoneService.deviceTimezone = null);

  // Without internet these used to be named after, and given the timezone
  // of, a built-in city as far away as another continent.
  const farFromBuiltInCities = {
    'Asia/Kuching': (1.55, 110.33),
    'Asia/Shanghai': (31.23, 121.47),
    'Asia/Kathmandu': (27.72, 85.32),
    'America/Sao_Paulo': (-23.53, -46.62),
    'America/Argentina/Buenos_Aires': (-34.60, -58.45),
    'Africa/Abidjan': (5.32, -4.03),
    'Africa/Blantyre': (-15.78, 35.0),
    'Europe/Athens': (37.97, 23.72),
    'Europe/Helsinki': (60.17, 24.97),
    'Europe/Oslo': (59.91, 10.75),
    'Asia/Urumqi': (43.8, 87.58),
    'Pacific/Kiritimati': (1.87, -157.33),
    'Asia/Makassar': (-1.0, 114.9),
  };

  test('a GPS place without internet uses the timezone of the phone', () async {
    for (final MapEntry(key: zone, value: (lat, lon))
        in farFromBuiltInCities.entries) {
      PrayerTimezoneService.deviceTimezone = zone;
      final location = await _repository().locate(lat, lon);
      expect(_minutesOff(location, zone), [0, 0], reason: zone);
      expect(location.country, isEmpty, reason: zone);
    }
  });

  test('a place no one could name shows its coordinates', () async {
    final location = await _repository().locate(59.9139, 10.7522);
    expect(location.label, 'GPS 59.91, 10.75');
  });

  test('a place near a built-in city still takes its name', () async {
    final location = await _repository().locate(-6.25, 106.80);
    expect(location.label, contains('Jakarta'));
    expect(PrayerTimezoneService.forLocation(location), 'Asia/Jakarta');
  });

  test('countries with several zones use the one of the phone', () async {
    for (final (zone, lat, lon, country) in [
      ('Australia/Adelaide', -34.93, 138.60, 'South Australia, Australia'),
      ('America/Phoenix', 33.45, -112.07, 'Arizona, United States'),
      ('America/Boise', 43.61, -116.20, 'Idaho, United States'),
      ('America/St_Johns', 47.56, -52.71, 'Newfoundland, Canada'),
      ('America/Santiago', -33.45, -70.67, 'Chile'),
    ]) {
      PrayerTimezoneService.deviceTimezone = zone;
      final location = await _repository(
        place: (city: 'x', country: country),
      ).locate(lat, lon);
      expect(_minutesOff(location, zone), [0, 0], reason: zone);
    }
  });

  test(
    'a phone still on the zone of home does not win over the place',
    () async {
      // Just landed: the country settles it, whatever the phone says.
      PrayerTimezoneService.deviceTimezone = 'Asia/Jakarta';
      final singapore = await _repository(
        place: (city: 'Singapore', country: 'Singapore'),
      ).locate(1.35, 103.82);
      expect(PrayerTimezoneService.forLocation(singapore), 'Asia/Singapore');

      final ende = await _repository(
        place: (city: 'Ende', country: 'Nusa Tenggara Timur, Indonesia'),
      ).locate(-8.85, 121.65);
      expect(PrayerTimezoneService.forLocation(ende), 'Asia/Makassar');

      // Three hours apart is still possible for a phone, so nothing here can
      // tell; far more than that is not.
      PrayerTimezoneService.deviceTimezone = 'Europe/London';
      final perth = await _repository(
        place: (city: 'Perth', country: 'Western Australia, Australia'),
      ).locate(-31.95, 115.86);
      expect(PrayerTimezoneService.forLocation(perth), 'Australia/Perth');
    },
  );

  test('far islands do not get mainland time', () {
    String zone(double lat, double lon, String country) =>
        PrayerTimezoneService.inferTimezoneName(
          latitude: lat,
          longitude: lon,
          country: country,
        );
    expect(zone(28.1, -15.4, 'Canarias, Spain'), 'Atlantic/Canary');
    expect(zone(40.4, -3.7, 'Spain'), 'Europe/Madrid');
    expect(zone(37.7, -25.7, 'Portugal'), 'Atlantic/Azores');
    expect(zone(32.6, -16.9, 'Portugal'), 'Europe/Lisbon');
    expect(zone(-43.9, -176.6, 'New Zealand'), 'Pacific/Chatham');
  });

  test('the timezone survives a restart', () async {
    final store = _MemoryStore();
    PrayerTimezoneService.deviceTimezone = 'America/Sao_Paulo';
    final found = await _repository(store: store).locate(-23.53, -46.62);
    await _repository(store: store).cacheLocation(found);

    // Back home, without looking the location up again.
    PrayerTimezoneService.deviceTimezone = 'Asia/Jakarta';
    final loaded = await _repository(store: store).getCachedLocation();
    expect(PrayerTimezoneService.forLocation(loaded), 'America/Sao_Paulo');
  });

  test('a place saved under a distant city is repaired', () async {
    PrayerTimezoneService.deviceTimezone = 'America/Sao_Paulo';
    final loaded = await _repository(
      store: _MemoryStore({
        'latitude': -23.53,
        'longitude': -46.62,
        'city': 'Dakar',
        'country': 'Senegal',
      }),
    ).getCachedLocation();
    expect(loaded.label, 'GPS -23.53, -46.62');
    expect(PrayerTimezoneService.forLocation(loaded), 'America/Sao_Paulo');
  });

  test('a city picked by hand keeps its name', () async {
    PrayerTimezoneService.deviceTimezone = 'Asia/Jakarta';
    final loaded = await _repository(
      store: _MemoryStore({
        'latitude': 14.7167,
        'longitude': -17.4677,
        'city': 'Dakar',
        'country': 'Senegal',
      }),
    ).getCachedLocation();
    expect(loaded.label, 'Dakar, Senegal');
    expect(PrayerTimezoneService.forLocation(loaded), 'Africa/Dakar');
  });

  test('a nameless place gets its name when there is internet', () async {
    final store = _MemoryStore({
      'latitude': 59.9139,
      'longitude': 10.7522,
      'city': 'GPS 59.91, 10.75',
      'country': '',
      'timezone': 'Europe/Oslo',
    });
    final container = ProviderContainer(
      overrides: [
        locationRepositoryProvider.overrideWithValue(
          _repository(store: store, place: (city: 'Oslo', country: 'Norway')),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.read(locationProvider);
    await pumpEventQueue();

    final location = container.read(locationProvider);
    expect(location.label, 'Oslo, Norway');
    expect(PrayerTimezoneService.forLocation(location), 'Europe/Oslo');
    expect(store.data!['city'], 'Oslo');
  });

  group('without internet, with the towns of the package', () {
    late TownSearch world;

    setUpAll(
      () => world = BundledTowns.parse(
        File(BundledTowns.asset).readAsStringSync(),
      ),
    );

    Future<LocationEntity> locate(
      double latitude,
      double longitude, {
      required String phone,
      bool isEnglish = false,
    }) {
      PrayerTimezoneService.deviceTimezone = phone;
      return _repository(
        towns: world.nearest,
        isEnglish: isEnglish,
      ).locate(latitude, longitude);
    }

    test('a place takes the name of the nearest town, and keeps its own '
        'coordinates', () async {
      for (final (lat, lon, zone, label) in [
        (1.55, 110.33, 'Asia/Kuching', 'Kuching, Sarawak, Malaysia'),
        (-8.85, 121.65, 'Asia/Makassar', 'Ende, Nusa Tenggara Timur'),
        (24.467, 39.611, 'Asia/Riyadh', 'Madinah'),
        (42.32, -83.18, 'America/Detroit', 'Dearborn, Michigan'),
        (59.9139, 10.7522, 'Europe/Oslo', 'Oslo, Norwegia'),
      ]) {
        final location = await locate(lat, lon, phone: zone);
        expect(location.label, startsWith(label));
        expect((location.latitude, location.longitude), (lat, lon));
        expect(_minutesOff(location, zone), [0, 0], reason: label);
      }
    });

    test('the name is in the language of the app', () async {
      final (lat, lon) = (30.05, 31.25);
      final indonesian = await locate(lat, lon, phone: 'Africa/Cairo');
      final english = await locate(
        lat,
        lon,
        phone: 'Africa/Cairo',
        isEnglish: true,
      );
      expect(indonesian.country, endsWith('Mesir'));
      expect(english.country, endsWith('Egypt'));
    });

    test('far from every town it shows the coordinates', () async {
      final sahara = await locate(23, 10, phone: 'Africa/Algiers');
      expect(sahara.label, 'GPS 23.00, 10.00');
      expect(PrayerTimezoneService.forLocation(sahara), 'Africa/Algiers');
    });

    test('near a border the times stay on the clock of the phone', () async {
      // Valenca in Portugal and Tui in Spain, an hour apart, face each other
      // across a river.
      for (final phone in ['Europe/Lisbon', 'Europe/Madrid']) {
        final location = await locate(42.03, -8.64, phone: phone);
        expect(_minutesOff(location, phone), [0, 0], reason: phone);
      }
    });

    test('a phone still on the zone of home gets the time of the place, '
        'unless both are within reach', () async {
      final perth = await locate(-31.95, 115.86, phone: 'Asia/Tokyo');
      expect(PrayerTimezoneService.forLocation(perth), 'Australia/Perth');

      // Batam, on the time of Jakarta, is 25 km from Singapore.
      final singapore = await locate(1.29, 103.85, phone: 'Asia/Jakarta');
      expect(singapore.label, contains('Singapura'));
      expect(PrayerTimezoneService.forLocation(singapore), 'Asia/Jakarta');
    });

    test('a place saved without a name gets one, on the clock it was saved '
        'with', () async {
      final store = _MemoryStore();
      PrayerTimezoneService.deviceTimezone = 'Asia/Jakarta';
      final named = await _repository(store: store, towns: world.nearest)
          .completeName(
            const LocationEntity(
              latitude: 59.9139,
              longitude: 10.7522,
              city: 'GPS 59.91, 10.75',
              country: '',
              timezoneName: 'Europe/Oslo',
            ),
          );
      expect(named!.city, 'Oslo');
      expect(named.timezoneName, 'Europe/Oslo');
      expect(store.data!['city'], 'Oslo');
    });

    test('the towns are found in the package itself', () async {
      final towns = await BundledTowns().nearest(1.55, 110.33);
      expect(towns.first.name, 'Kuching');
    });
  });
}
