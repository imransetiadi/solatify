import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_city_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/other_city_card.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

const _newYork = OfflineCity(
  name: 'New York',
  country: 'New York, Amerika Serikat',
  latitude: 40.7143,
  longitude: -74.006,
  timezoneName: 'America/New_York',
);
const _london = OfflineCity(
  name: 'London',
  country: 'Inggris, Britania Raya',
  latitude: 51.5085,
  longitude: -0.1257,
  timezoneName: 'Europe/London',
);
const _istanbul = OfflineCity(
  name: 'Istanbul',
  country: 'Turki',
  latitude: 41.0138,
  longitude: 28.9497,
  timezoneName: 'Europe/Istanbul',
);
const _tromso = OfflineCity(
  name: 'Tromsø',
  country: 'Troms, Norwegia',
  latitude: 69.6489,
  longitude: 18.9551,
  timezoneName: 'Europe/Oslo',
);
const _karachi = OfflineCity(
  name: 'Karachi',
  country: 'Pakistan',
  latitude: 24.8607,
  longitude: 67.0011,
  timezoneName: 'Asia/Karachi',
);
const _astana = OfflineCity(
  name: 'Astana',
  country: 'Kazakstan',
  latitude: 51.1801,
  longitude: 71.446,
  timezoneName: 'Asia/Almaty',
);
const _tokyo = OfflineCity(
  name: 'Tokyo',
  country: 'Jepang',
  latitude: 35.6895,
  longitude: 139.6917,
  timezoneName: 'Asia/Tokyo',
);
const _nairobi = OfflineCity(
  name: 'Nairobi',
  country: 'Kenya',
  latitude: -1.2833,
  longitude: 36.8167,
  timezoneName: 'Africa/Nairobi',
);

/// The times of one city beside those of the own one.
void main() {
  late Directory folder;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('other_city');
    Hive.init(folder.path);
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    for (final name in ['settings', 'prayer_tracker', 'location_cache']) {
      await Hive.openBox<dynamic>(name);
    }
  });

  tearDown(() async {
    PrayerTimezoneService.deviceTimezone = null;
    await Hive.close();
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });

  ProviderContainer appAt(DateTime now) {
    final app = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    addTearDown(app.dispose);
    return app;
  }

  Future<OtherCityDay> dayIn(
    ProviderContainer app,
    OfflineCity city, {
    DateTime? day,
  }) async {
    expect(await app.read(otherCityProvider.notifier).choose(city), isTrue);
    return app.read(otherCityDayProvider(day))!;
  }

  String clock(DateTime? time) =>
      time == null ? '-' : DateFormat('HH:mm').format(time);

  /// 05:00 on Friday 25 December 2026 in Jakarta.
  final fridayMorning = DateTime.utc(2026, 12, 24, 22);

  test('is kept, and read again at the next start', () async {
    final app = appAt(fridayMorning);
    expect(app.read(otherCityProvider), isNull);
    expect(app.read(otherCityDayProvider(null)), isNull);
    await app.read(otherCityProvider.notifier).choose(_newYork);

    final later = appAt(fridayMorning);
    final place = later.read(otherCityProvider)!;
    expect(place.label, 'New York, New York, Amerika Serikat');
    expect(place.latitude, _newYork.latitude);
    expect(PrayerTimezoneService.forLocation(place), 'America/New_York');

    await later.read(otherCityProvider.notifier).remove();
    expect(appAt(fridayMorning).read(otherCityProvider), isNull);
  });

  test('anything else in its place is no city', () async {
    for (final value in <Object>[
      'London',
      7,
      <String, Object?>{'city': 'London', 'country': 'Inggris'},
      <String, Object?>{
        'latitude': '51',
        'longitude': 0,
        'city': 'London',
        'country': 'Inggris',
        'timezone': null,
      },
    ]) {
      await Hive.box<dynamic>('settings').put('other_city', value);
      expect(appAt(fridayMorning).read(otherCityProvider), isNull);
    }
  });

  test('shows the day, the clock and the next prayer there', () async {
    final day = await dayIn(appAt(fridayMorning), _newYork);
    // Still Thursday, half an hour after Maghrib.
    expect(day.date.weekday, DateTime.thursday);
    expect(day.date.day, 24);
    expect(clock(day.now), '17:00');
    expect(clock(day.times['magrib']), '16:33');
    expect(day.nextKey, 'isya');
    expect(day.times.values.every((time) => time.day == 24), isTrue);
  });

  test('a picked day is that date there, with no next prayer', () async {
    final day = await dayIn(
      appAt(fridayMorning),
      _newYork,
      day: DateTime(2026, 12, 25),
    );
    expect(day.date.day, 25);
    expect(day.times['subuh']!.day, 25);
    expect(day.nextKey, isNull);
  });

  test('uses the method of that country, or the own one', () async {
    final app = appAt(fridayMorning);
    await app.read(settingsProvider.notifier).updateCalculationMethod('Egypt');
    final turkey = await dayIn(app, _istanbul);
    expect((turkey.method, turkey.isMethodOfCountry), ('Turkey', true));
    final kenya = await dayIn(app, _nairobi);
    expect((kenya.method, kenya.isMethodOfCountry), ('Egypt', false));
  });

  test('names the Hanafi Asr where it is common and not the own one', () async {
    final app = appAt(fridayMorning);
    final karachi = await dayIn(app, _karachi);
    expect(clock(karachi.times['ashar']), '15:30');
    expect(clock(karachi.hanafiAsr), '16:14');
    final astana = await dayIn(app, _astana);
    expect(astana.hanafiAsr!.isAfter(astana.times['ashar']!), isTrue);
    expect((await dayIn(app, _istanbul)).hanafiAsr, isNull);
    expect((await dayIn(app, _nairobi)).hanafiAsr, isNull);

    await app.read(settingsProvider.notifier).updateAsrMadhab('hanafi');
    final own = await dayIn(app, _karachi);
    expect(clock(own.times['ashar']), '16:14');
    expect(own.hanafiAsr, isNull);
  });

  test('minutes of correction are for the own mosque only', () async {
    final app = appAt(fridayMorning);
    final before = (await dayIn(app, _istanbul)).times;
    final settings = app.read(settingsProvider.notifier);
    await settings.updatePrayerOffsets('subuh', 7);
    expect(app.read(otherCityDayProvider(null))!.times, before);
    await settings.updateAsrMadhab('hanafi');
    final after = app.read(otherCityDayProvider(null))!.times;
    expect(after['ashar']!.isAfter(before['ashar']!), isTrue);
    expect(after['subuh'], before['subuh']);
  });

  group('short nights', () {
    final june = DateTime(2026, 6, 21);

    test('without a rule of their own, the recommended one', () async {
      final app = appAt(fridayMorning);
      await app.read(settingsProvider.notifier).updateCalculationMethod('MWL');
      final day = await dayIn(app, _london, day: june);
      // One-seventh of a night from 21:21 to 04:43.
      expect(clock(day.times['isya']), '22:25');
      expect(clock(day.times['subuh']), '03:40');
      expect(day.dependsOnRule, isTrue);
    });

    test('the rule that the user chose', () async {
      final app = appAt(fridayMorning);
      await app
          .read(settingsProvider.notifier)
          .updateHighLatitudeRule('middle');
      final day = await dayIn(app, _london, day: june);
      expect(clock(day.times['isya']), startsWith('01:0'));
      expect(day.dependsOnRule, isTrue);
    });

    test('are not spoken of where the twilight ends', () async {
      final app = appAt(fridayMorning);
      expect((await dayIn(app, _istanbul, day: june)).dependsOnRule, isFalse);
      expect((await dayIn(app, _nairobi, day: june)).dependsOnRule, isFalse);
      final winter = DateTime(2026, 12, 21);
      expect((await dayIn(app, _london, day: winter)).dependsOnRule, isFalse);
    });

    test('the Isha of yesterday after midnight comes first', () async {
      // 00:30 in London.
      final app = appAt(DateTime.utc(2026, 6, 20, 23, 30));
      await app
          .read(settingsProvider.notifier)
          .updateHighLatitudeRule('middle');
      expect((await dayIn(app, _london)).nextKey, isNull);
    });
  });

  test('no times where the sun does not rise', () async {
    final day = await dayIn(appAt(fridayMorning), _tromso);
    expect(day.times, isEmpty);
    expect(day.nextKey, isNull);
    expect(day.dependsOnRule, isFalse);
  });

  group('on the Schedule page', () {
    var now = fridayMorning;

    Future<ProviderContainer> open(
      WidgetTester tester, {
      OfflineCity? other,
      String language = 'id',
    }) async {
      now = fridayMorning;
      tester.view.physicalSize = const Size(400, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          townSearchProvider.overrideWith((ref) => BundledTowns.fallback),
        ],
      );
      addTearDown(app.dispose);
      await tester.runAsync(() async {
        await app.read(settingsProvider.notifier).updateLanguage(language);
        await app.read(locationProvider.notifier).savedPlaceRead;
        if (other != null) {
          await app.read(otherCityProvider.notifier).choose(other);
        }
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: app,
          child: MaterialApp(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const PrayerScheduleScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return app;
    }

    /// The choice is saved, which only real time can finish; so can what waits
    /// for the end of an animation that the tap started.
    Future<void> tapAndSave(WidgetTester tester, Finder finder) async {
      Future<void> wait() =>
          Future<void>.delayed(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await tester.tap(finder);
        await wait();
      });
      await tester.pumpAndSettle();
      await tester.runAsync(wait);
    }

    Finder inCard(String text) => find.descendant(
      of: find.byType(OtherCityCard),
      matching: find.textContaining(text),
    );

    testWidgets('a city is chosen, and the own one stays', (tester) async {
      final app = await open(tester);
      await tester.tap(find.text('Lihat waktu salat di kota lain'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih kota lain'), findsOneWidget);
      // Only the own page marks the own city.
      expect(find.textContaining('Saat ini'), findsNothing);
      await tester.enterText(find.byType(TextField), 'Istanbul');
      await tester.pumpAndSettle();
      await tapAndSave(tester, find.widgetWithText(ListTile, 'Istanbul').first);

      expect(find.byType(AlertDialog), findsNothing);
      expect(inCard('Istanbul'), findsWidgets);
      expect(
        inCard('Diyanet (Turkey), yang banyak dipakai di'),
        findsOneWidget,
      );
      expect(inCard('tetap mengikuti Jakarta'), findsOneWidget);
      expect(app.read(locationProvider).city, 'Jakarta');
      expect(find.textContaining('Lokasi diubah'), findsNothing);
    });

    testWidgets('says why the times follow that method', (tester) async {
      final app = await open(tester, other: _karachi);
      Future<void> show(OfflineCity city) async {
        await tester.runAsync(
          () => app.read(otherCityProvider.notifier).choose(city),
        );
        await tester.pumpAndSettle();
      }

      expect(inCard('Karachi, yang banyak dipakai di Pakistan.'), findsOne);
      expect(
        inCard('Menurut mazhab Hanafi, yang umum di sana, Ashar dimulai pukul'),
        findsOne,
      );

      await show(_astana);
      expect(inCard('yang mengikuti jadwal resmi di Kazakstan.'), findsOne);
      expect(inCard('banyak dipakai'), findsNothing);

      await show(_tokyo);
      expect(inCard('yang paling dekat dengan jadwal Tokyo Camii.'), findsOne);
      expect(inCard('Hanafi'), findsNothing);
    });

    testWidgets('names the day there while it is another one', (tester) async {
      await open(tester, other: _newYork);
      expect(
        inCard('Di sana sekarang pukul 17:00, Kamis, 24 Desember'),
        findsOneWidget,
      );
      expect(inCard('Isya · Berikutnya'), findsOneWidget);

      // The next day of the strip: the same date in both cities.
      await tester.tap(find.text('26'));
      await tester.pumpAndSettle();
      expect(inCard('Di sana sekarang'), findsNothing);
      expect(inCard('Berikutnya'), findsNothing);
    });

    testWidgets('the clock there goes on', (tester) async {
      await open(tester, other: _newYork, language: 'en');
      expect(inCard('It is 17:00 there now, Thursday'), findsOneWidget);
      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      await tester.pump();
      expect(inCard('It is 17:01 there now'), findsOneWidget);
    });

    testWidgets('can be removed and put back', (tester) async {
      final app = await open(tester, other: _istanbul);
      await tapAndSave(tester, find.byTooltip('Hapus Istanbul'));
      expect(find.text('Lihat waktu salat di kota lain'), findsOneWidget);
      expect(find.text('Istanbul dihapus dari jadwal'), findsOneWidget);

      await tapAndSave(tester, find.text('Urungkan'));
      expect(app.read(otherCityProvider)!.city, 'Istanbul');
      expect(inCard('Istanbul'), findsWidgets);
    });

    testWidgets('says why there are no times', (tester) async {
      await open(tester, other: _tromso);
      expect(inCard('waktunya tidak bisa dihitung'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
