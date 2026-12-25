import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/core/utils/timezone_database.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/town.dart';
import 'package:solatify/features/prayer_schedule/domain/services/method_suggestion.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_key.dart';
import 'package:solatify/features/prayer_schedule/domain/services/town_search.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/manual_location_dialog.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TownSearch search;

  setUpAll(() async {
    TimezoneDatabase.ensureInitialized();
    search = await BundledTowns().load();
  });

  String shown(Town town, {bool isEnglish = false}) =>
      '${town.label(isEnglish: isEnglish)}, ${town.area(isEnglish: isEnglish)}';

  double metres(Town town, double latitude, double longitude) =>
      Geolocator.distanceBetween(
        town.latitude,
        town.longitude,
        latitude,
        longitude,
      );

  group('the data', () {
    test('covers the world and every kabupaten seat of Indonesia', () {
      expect(search.towns.length, greaterThan(60000));
      final countries = {
        for (final town in search.towns) town.region.countryEnglish,
      };
      expect(countries.length, greaterThan(200));
      final indonesian = search.towns.where(
        (town) => town.region.countryEnglish == 'Indonesia',
      );
      expect(indonesian.length, greaterThan(1500));
      expect(
        {
          for (final town in indonesian)
            if (!town.region.indonesian.contains(',')) town.region.indonesian,
        }..remove(''),
        hasLength(38),
      );
    });

    test('has a place on earth and a known time zone for every town', () {
      final offsets = <String, double>{};
      for (final town in search.towns) {
        expect(town.name, isNotEmpty);
        expect(town.latitude, inInclusiveRange(-90, 90), reason: town.name);
        expect(town.longitude, inInclusiveRange(-180, 180), reason: town.name);
        final hours = offsets[town.timezoneName!] ??=
            tz.TZDateTime(
              tz.getLocation(town.timezoneName!),
              2027,
            ).timeZoneOffset.inMinutes /
            60;
        // Around the clock, nowhere more than 4 hours from the sun.
        final apart = (hours - town.longitude / 15).abs() % 24;
        expect(
          apart < 4 || apart > 20,
          isTrue,
          reason: '${shown(town)}: ${town.timezoneName}',
        );
      }
    });

    test('has every city there was before, in the same time zone', () {
      final july = DateTime.utc(2027, 7);
      final january = DateTime.utc(2027);
      for (final city in LocationService.defaultCities) {
        final found = search
            .find(city.name)
            .where(
              (town) => metres(town, city.latitude, city.longitude) < 30000,
            );
        expect(found, isNotEmpty, reason: '${city.name}, ${city.country}');
        final before = tz.getLocation(
          PrayerTimezoneService.inferTimezoneName(
            latitude: city.latitude,
            longitude: city.longitude,
            country: city.country,
          ),
        );
        final now = tz.getLocation(found.first.timezoneName!);
        for (final day in [january, july]) {
          expect(
            tz.TZDateTime.from(day, now).timeZoneOffset,
            tz.TZDateTime.from(day, before).timeZoneOffset,
            reason: '${city.name}: $before, $now',
          );
        }
      }
    });

    test('no country is mistaken for another, in either language', () {
      // GeoNames has these on the other side of the border, or the clock of
      // Urumqi, which is not the official one of China. In the Golan Heights
      // clocks show the time of Israel.
      const known = {
        'Dhekelia',
        'Jenamas',
        'Kampong Ayer',
        'Katzrin',
        'Longwa',
        'Majdal Shams',
        'Shohimardon',
      };
      final days = [DateTime.utc(2027), DateTime.utc(2027, 7)];
      List<Duration> clock(String zone) => [
        for (final day in days)
          tz.TZDateTime.from(day, tz.getLocation(zone)).timeZoneOffset,
      ];
      final seen = <(TownRegion, String?)>{};
      for (final town in search.towns) {
        if (known.contains(town.name) || town.timezoneName == 'Asia/Urumqi') {
          continue;
        }
        if (!seen.add((town.region, town.timezoneName))) continue;
        final methods = {
          for (final isEnglish in [true, false])
            (
              suggestCalculationMethod(town.area(isEnglish: isEnglish)),
              suggestsOwnTimetable(town.area(isEnglish: isEnglish)),
              calculationMethodsToChooseFrom(
                town.area(isEnglish: isEnglish),
              ).join(),
            ),
          (
            suggestCalculationMethod(town.region.countryEnglish),
            suggestsOwnTimetable(town.region.countryEnglish),
            calculationMethodsToChooseFrom(town.region.countryEnglish).join(),
          ),
        };
        expect(methods, hasLength(1), reason: shown(town));

        final zones = {
          for (final isEnglish in [true, false])
            PrayerTimezoneService.countryTimezone(
              latitude: town.latitude,
              longitude: town.longitude,
              country: town.area(isEnglish: isEnglish),
            ),
        };
        for (final zone in zones.nonNulls) {
          expect(
            clock(zone),
            clock(town.timezoneName!),
            reason: '${shown(town)}: $zone, not ${town.timezoneName}',
          );
        }
      }
      expect(seen.length, greaterThan(4000));
    });

    test('a region decides nothing by its name', () {
      for (final label in [
        'New Ireland, Papua New Guinea',
        'Polinesia Prancis',
        'Bonaire, Belanda Karibia',
      ]) {
        expect(
          PrayerTimezoneService.countryTimezone(
            latitude: 0,
            longitude: 0,
            country: label,
          ),
          isNull,
          reason: label,
        );
      }
      expect(
        PrayerTimezoneService.inferTimezoneName(
          latitude: 34.05,
          longitude: -118.24,
          country: 'California, USA',
        ),
        'America/Los_Angeles',
      );
      const belfast = 'Northern Ireland, United Kingdom';
      expect(suggestCalculationMethod(belfast), isNull);
      expect(
        calculationMethodsToChooseFrom(belfast),
        calculationMethodsToChooseFrom('England, United Kingdom'),
      );
      expect(suggestCalculationMethod('Leinster, Ireland'), 'MWL');
    });

    test('finds every town by its own name', () {
      for (final town in search.towns) {
        expect(
          town.key,
          contains('|${townKey(town.name)}|'),
          reason: town.name,
        );
      }
    });
  });

  test('regions of other countries have Indonesian names', () {
    String of(String town) =>
        shown(search.towns.firstWhere((other) => other.name == town));
    expect(of('Makkah'), 'Makkah, Provinsi Makkah, Arab Saudi');
    expect(of('Dammam'), 'Dammam, Provinsi Timur, Arab Saudi');
    expect(of('Gaza'), 'Gaza, Jalur Gaza, Palestina');
    expect(of('Rotterdam'), 'Rotterdam, Holland Selatan, Belanda');
    expect(of('Osaka'), 'Osaka, Jepang');
    expect(of('Brooklyn'), 'Brooklyn, New York, Amerika Serikat');
  });

  test('towns are in the country of their neighbours', () {
    for (final (name, neighbour, zone) in [
      ('Ariel', 'Nablus', 'Asia/Jerusalem'),
      ('Talmon', 'Ramallah', 'Asia/Jerusalem'),
      ('Modiin Ilit', 'Ramallah', 'Asia/Jerusalem'),
      ('Majdal Shams', 'Buq‘ātā', 'Asia/Jerusalem'),
      ('Katzrin', 'Buq‘ātā', 'Asia/Jerusalem'),
      ('Abbaspur', 'Rawalakot', 'Asia/Karachi'),
      ('Fārward Kahūta', 'Rawalakot', 'Asia/Karachi'),
    ]) {
      final town = search.towns.singleWhere((town) => town.name == name);
      final other = search.towns.singleWhere((town) => town.name == neighbour);
      expect(
        town.area(isEnglish: false),
        other.area(isEnglish: false),
        reason: name,
      );
      expect(town.timezoneName, zone, reason: name);
    }
  });

  group('search', () {
    void finds(String query, String expected, {bool isEnglish = false}) =>
        expect(
          shown(search.find(query).first, isEnglish: isEnglish),
          expected,
          reason: query,
        );

    test('knows a town by its names', () {
      for (final query in ['makkah', 'Mekah', 'Mekkah', 'mecca', 'مكة']) {
        expect(search.find(query).first.name, 'Makkah', reason: query);
      }
      for (final query in ['köln', 'Koln', 'koeln', 'Cologne']) {
        expect(search.find(query).first.name, 'Köln', reason: query);
      }
      finds('kairo', 'Kairo, Mesir');
      finds('kairo', 'Cairo, Egypt', isEnglish: true);
      finds('solo', 'Surakarta, Jawa Tengah, Indonesia');
      finds('jogja', 'Yogyakarta, DI Yogyakarta, Indonesia');
      finds('sanliurfa', 'Şanlıurfa, Turki');
    });

    test('does not mind spaces, hyphens and al or el', () {
      finds('tanjungpinang', 'Tanjung Pinang, Kepulauan Riau, Indonesia');
      finds('palangka-raya', 'Palangkaraya, Kalimantan Tengah, Indonesia');
      expect(townKey(search.find('Umm al-Fahm').first.name), contains('fahm'));
    });

    test('puts the larger town first', () {
      finds('birmingham', 'Birmingham, Inggris, Britania Raya');
      finds('london', 'London, Inggris, Britania Raya');
      finds('surabay', 'Surabaya, Jawa Timur, Indonesia');
    });

    test('takes the region or country along', () {
      finds(
        'springfield illinois',
        'Springfield, Illinois, United States',
        isEnglish: true,
      );
      finds('Paris, Prancis', 'Paris, Île-de-France, Prancis');
      finds('bali', 'Denpasar, Bali, Indonesia');
      finds('inggris', 'London, Inggris, Britania Raya');
      finds('uk', 'London, Inggris, Britania Raya');
      expect(
        search.find('jawa barat').take(100).map((town) => town.region.english),
        everyElement(contains('West Java')),
      );
    });

    test('finds nothing for nothing', () {
      expect(search.find('  '), isEmpty);
      expect(search.find('qqqqxx'), isEmpty);
    });

    test('starts with the towns in the time zone of the phone', () {
      List<String> first(String? zone) =>
          search.nearestFirst(zone).take(3).map((town) => town.name).toList();
      expect(first('Asia/Jakarta').first, 'Jakarta');
      expect(first('Europe/London').first, 'London');
      expect(first('Asia/Calcutta'), first('Asia/Kolkata'));
      expect(search.nearestFirst(null).length, search.towns.length);
      expect(first(null).first, search.towns.first.name);
    });
  });

  test('the cities in the code remain when the file is missing', () {
    expect(
      shown(BundledTowns.fallback.find('bekasi').first),
      'Bekasi, Jawa Barat, Indonesia',
    );
  });

  group('the dialog', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('towns_test');
      Hive.init(tempDir.path);
      await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
    });

    tearDown(() async {
      PrayerTimezoneService.deviceTimezone = null;
      await Hive.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    Future<ProviderContainer> open(
      WidgetTester tester, {
      required String language,
      Future<TownSearch> Function()? load,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            townSearchProvider.overrideWith(
              (ref) => load == null ? search : load(),
            ),
          ],
          child: MaterialApp(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showManualLocationDialog(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('open'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      return ProviderScope.containerOf(tester.element(find.text('open')));
    }

    testWidgets('sets the town with its exact time zone', (tester) async {
      PrayerTimezoneService.deviceTimezone = 'Europe/London';
      final container = await open(tester, language: 'en');
      expect(find.text('London'), findsWidgets);
      expect(find.text('England, United Kingdom'), findsWidgets);

      // Arizona has no summer time; its neighbours do.
      await tester.enterText(find.byType(TextField), 'phoenix');
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() async {
        await tester.tap(find.text('Phoenix').first);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump(const Duration(seconds: 1));

      final location = container.read(locationProvider);
      expect(location.label, 'Phoenix, Arizona, United States');
      expect(location.timezoneName, 'America/Phoenix');
      expect(PrayerTimezoneService.forLocation(location), 'America/Phoenix');
      expect(
        Hive.box<dynamic>(HiveService.locationBoxName).get('current'),
        containsPair('timezone', 'America/Phoenix'),
      );
    });

    testWidgets('names the source of the data', (tester) async {
      await open(tester, language: 'id');
      await tester.enterText(find.byType(TextField), 'tanjungpinang');
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('GeoNames'), findsOneWidget);
    });

    testWidgets('goes back to the top for another name', (tester) async {
      await open(tester, language: 'id');
      await tester.enterText(find.byType(TextField), 'san');
      await tester.pump(const Duration(seconds: 1));
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextField), 'surabaya');
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Jawa Timur, Indonesia').hitTestable(), findsWidgets);
    });
  });

  test('the asset is in the package', () async {
    expect(await rootBundle.loadString(BundledTowns.asset), isNotEmpty);
  });
}
