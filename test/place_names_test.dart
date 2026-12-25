import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_city_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/place_names_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

class _Towns extends BundledTowns {
  int read = 0;

  @override
  Future<List<({String city, String country})?>> inLanguage(
    List<({String city, String country, double latitude, double longitude})>
    places, {
    required bool isEnglish,
  }) {
    read++;
    return super.inLanguage(places, isEnglish: isEnglish);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a saved place', () {
    late TownSearch towns;
    setUpAll(() async => towns = await BundledTowns().load());

    void check(
      (String, String) indonesian,
      (String, String) english, {
      required double latitude,
      required double longitude,
      (String, String)? saved,
    }) {
      for (final from in [saved ?? indonesian, english]) {
        for (final isEnglish in [true, false]) {
          final (city, country) = from;
          final name = towns.inLanguage((
            city: city,
            country: country,
            latitude: latitude,
            longitude: longitude,
          ), isEnglish: isEnglish);
          expect(
            (name!.city, name.country),
            isEnglish ? english : indonesian,
            reason: '$from',
          );
        }
      }
    }

    test('is called as in the list, from either language', () {
      check(
        ('Kairo', 'Mesir'),
        ('Cairo', 'Egypt'),
        latitude: 30.063,
        longitude: 31.25,
      );
      check(
        ('Surabaya', 'Jawa Timur, Indonesia'),
        ('Surabaya', 'East Java, Indonesia'),
        latitude: -7.249,
        longitude: 112.751,
      );
      // Saved by version 1.11.0.
      check(
        ('Makkah', 'Provinsi Makkah, Arab Saudi'),
        ('Makkah', 'Mecca Region, Saudi Arabia'),
        saved: ('Makkah', 'Mecca Region, Arab Saudi'),
        latitude: 21.427,
        longitude: 39.826,
      );
    });

    test('keeps what is not in the list', () {
      // From the geocoder of the phone.
      check(
        ('Depok', 'Daerah Istimewa Yogyakarta, Indonesia'),
        ('Depok', 'Daerah Istimewa Yogyakarta, Indonesia'),
        latitude: -7.76,
        longitude: 110.4,
      );
      check(
        ('Badr', 'Provinsi Madinah, Arab Saudi'),
        ('Badr', 'Medina Region, Saudi Arabia'),
        latitude: 23.78,
        longitude: 38.79,
      );
      // A town of the same name far away does not lend its own.
      check(
        ('Cairo', 'Illinois, Amerika Serikat'),
        ('Cairo', 'Illinois, United States'),
        latitude: 37.005,
        longitude: -89.176,
      );
      for (final country in ['', 'Endonezya']) {
        expect(
          towns.inLanguage((
            city: 'GPS -7.25, 112.75',
            country: country,
            latitude: -7.25,
            longitude: 112.75,
          ), isEnglish: true),
          isNull,
        );
      }
    });
  });

  group('with the app', () {
    late _Towns towns;

    setUp(() async {
      for (final name in [
        HiveConstants.settingsBox,
        HiveConstants.locationBox,
      ]) {
        await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
      }
      towns = _Towns();
    });
    tearDown(Hive.close);

    ProviderContainer start() {
      final container = ProviderContainer(
        overrides: [bundledTownsProvider.overrideWithValue(towns)],
      );
      addTearDown(container.dispose);
      container.listen(placeNamesProvider, (_, _) {});
      return container;
    }

    Future<void> until(bool Function() isSo) async {
      for (var i = 0; i < 100 && !isSo(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(isSo(), isTrue);
    }

    bool named(String edition) =>
        HiveService.getSetting('place_names') == edition;

    const cairo = {
      'latitude': 30.063,
      'longitude': 31.25,
      'city': 'Cairo',
      'country': 'Egypt',
      'timezone': 'Africa/Cairo',
    };
    const makkah = {
      'latitude': 21.427,
      'longitude': 39.826,
      'city': 'Makkah',
      'country': 'Mecca Region, Arab Saudi',
      'timezone': 'Asia/Riyadh',
    };

    test('old names are changed once after the update', () async {
      await HiveService.saveSetting('language', 'id');
      await HiveService.cacheLocation(cairo);
      await HiveService.saveSetting('other_city', makkah);
      final container = start();
      await until(() => named('id 2'));
      expect(container.read(locationProvider).label, 'Kairo, Mesir');
      expect(container.read(locationProvider).timezoneName, 'Africa/Cairo');
      expect(
        container.read(otherCityProvider)!.label,
        'Makkah, Provinsi Makkah, Arab Saudi',
      );
      expect(HiveService.getCachedLocation()!['city'], 'Kairo');
      expect(towns.read, 1);

      final next = start();
      await next.read(locationProvider.notifier).savedPlaceRead;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(next.read(locationProvider).label, 'Kairo, Mesir');
      expect(towns.read, 1, reason: 'the list is long');
    });

    test('names follow the language', () async {
      await HiveService.saveSetting('language', 'id');
      await HiveService.cacheLocation(cairo);
      final container = start();
      await until(() => named('id 2'));
      await container.read(settingsProvider.notifier).updateLanguage('en');
      container.read(placeNamesProvider);
      await until(() => named('en 2'));
      expect(container.read(locationProvider).label, 'Cairo, Egypt');
    });

    test('a city chosen in the meantime stays', () async {
      await HiveService.saveSetting('language', 'id');
      await HiveService.cacheLocation(cairo);
      final container = start();
      await container.read(locationProvider.notifier).savedPlaceRead;
      await container
          .read(locationProvider.notifier)
          .setManualCity(
            const OfflineCity(
              name: 'Surabaya',
              country: 'Jawa Timur, Indonesia',
              latitude: -7.249,
              longitude: 112.751,
            ),
          );
      await until(() => towns.read == 1);
      await Future<void>.delayed(const Duration(seconds: 2));
      expect(
        container.read(locationProvider).label,
        'Surabaya, Jawa Timur, Indonesia',
      );
    });

    test('nothing is read or saved before a place is chosen', () async {
      final container = start();
      await container.read(locationProvider.notifier).savedPlaceRead;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(towns.read, 0);
      expect(HiveService.getSetting('place_names'), isNull);
    });
  });
}
