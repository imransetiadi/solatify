import 'dart:io';

import 'package:adhan/adhan.dart' show HighLatitudeRule;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/domain/services/high_latitude_night.dart';
import 'package:solatify/features/prayer_schedule/domain/usecases/update_location.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/high_latitude_rule_card.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_choice_card.dart';
import 'package:solatify/features/settings/data/datasources/settings_local_data_source.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Where the twilight lasts all night, the default rule lets Isha and Fajr
/// begin at the same minute, 49 nights a year in London.
void main() {
  tzdata.initializeTimeZones();

  test('the rule recommended by the adhan library', () {
    const seventh = HighLatitudeRule.seventh_of_the_night;
    expect(recommendedHighLatitudeRule(51.5), seventh);
    expect(recommendedHighLatitudeRule(-53.2), seventh);
    expect(recommendedHighLatitudeRule(48), isNull);
    expect(recommendedHighLatitudeRule(-6.2), isNull);
  });

  test('rounding can put Isha after Fajr, but not by long', () {
    final fajr = DateTime(2026, 7, 5, 1, 4);
    bool next(int minutes) =>
        ishaComesNext((isha: fajr.add(Duration(minutes: minutes)), fajr: fajr));
    expect(next(-180), isTrue);
    expect(next(3), isTrue);
    expect(next(11), isFalse);
  });

  group('on screen', () {
    const source = SettingsLocalDataSourceImpl();
    late Directory tempDir;
    late DateTime now;
    late Box<dynamic> box;

    setUp(() async {
      await initializeDateFormatting();
      tempDir = Directory.systemTemp.createTempSync('high_latitude_card');
      Hive.init(tempDir.path);
      box = await Hive.openBox<dynamic>(HiveService.settingsBoxName);
      await box.put('calculation_method', 'MWL');
      await Hive.openBox<dynamic>(HiveService.locationBoxName);
      await Hive.openBox<dynamic>(HiveService.trackerBoxName);
      now = tz.TZDateTime(tz.getLocation('Europe/London'), 2026, 6, 21, 15);
    });

    tearDown(() async {
      await Hive.close();
      tempDir.deleteSync(recursive: true);
    });

    Future<void> open(
      WidgetTester tester, {
      LocationEntity place = _london,
      String language = 'id',
      double width = 400,
      double textScale = 1,
      Widget screen = const PrayerScheduleScreen(),
    }) async {
      tester.view.physicalSize = Size(width, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(() => now),
            locationProvider.overrideWith(
              (ref) => LocationNotifier(
                _Place(place),
                UpdateLocation(_Place(place)),
              ),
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
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: textScale,
              maxScaleFactor: textScale,
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    // The widget takes no room when there is nothing to ask.
    final card = find.descendant(
      of: find.byType(HighLatitudeRuleCard),
      matching: find.byType(OutlinedButton),
    );

    testWidgets('the card compares the rules, and a tap picks one', (
      tester,
    ) async {
      await open(tester);
      expect(card, findsNWidgets(3));
      expect(find.text('Tengah malam (dipakai sekarang)'), findsOneWidget);
      expect(find.text('Isya 01:02, Subuh 01:02'), findsOneWidget);
      expect(find.text('Isya 22:25, Subuh 03:40'), findsOneWidget);
      expect(find.textContaining('Disarankan'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Sepertujuh malam'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(card, findsNothing);
      expect(find.text('22:25'), findsOneWidget);
      expect(source.getSettings().highLatitudeRule, 'seventh');
    });

    testWidgets('keeping the present rule is an answer too', (tester) async {
      expect(source.getSettings().highLatitudeRuleChosen, isFalse);
      await open(tester);
      await tester.runAsync(() async {
        await tester.tap(find.text('Tengah malam (dipakai sekarang)'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(card, findsNothing);
      expect(source.getSettings().highLatitudeRule, 'middle');

      // Also after the app is started again.
      await open(tester);
      expect(card, findsNothing);
    });

    testWidgets('no card when the two are apart, or the rule was chosen', (
      tester,
    ) async {
      await open(tester, place: _jakarta);
      expect(card, findsNothing);

      now = tz.TZDateTime(tz.getLocation('Europe/London'), 2026, 12, 21, 15);
      await open(tester);
      expect(card, findsNothing);
    });

    for (final screen in const [PrayerScheduleScreen(), HomeScreen()]) {
      testWidgets('the method is asked first ($screen)', (tester) async {
        await tester.runAsync(() => box.put('calculation_method', 'Kemenag'));
        await open(tester, screen: screen);
        expect(find.byType(MethodChoiceCard), findsOneWidget);
        expect(card, findsNothing);

        await tester.runAsync(() async {
          await tester.tap(find.text('Muslim World League'));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(MethodChoiceCard), findsNothing);
        expect(source.getSettings().calculationMethod, 'MWL');
        expect(card, findsNWidgets(3));
      });
    }

    testWidgets('Home asks too, and names Isha after Maghrib', (tester) async {
      now = tz.TZDateTime(tz.getLocation('Europe/London'), 2026, 7, 8, 22);
      await open(tester, screen: const HomeScreen());
      expect(find.text('Saat ini waktu Magrib'), findsOneWidget);
      expect(find.text('Menuju Isya'), findsOneWidget);
      expect(find.bySemanticsLabel('Isya, 01:05, Berikutnya'), findsOneWidget);
      expect(card, findsNWidgets(3));
      expect(find.text('Isya 01:05, Subuh 01:05'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.text('Sepertujuh malam'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(card, findsNothing);
      expect(find.text('Menuju Isya'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Isya, 2.*')), findsOneWidget);
      expect(source.getSettings().highLatitudeRule, 'seventh');
    });

    testWidgets('Home asks nothing where the two are apart', (tester) async {
      await tester.runAsync(() => box.put('calculation_method', 'Kemenag'));
      await open(tester, place: _jakarta, screen: const HomeScreen());
      expect(find.text('Pakai'), findsNothing);
      expect(find.text('Isya dan Subuh masuk bersamaan'), findsNothing);
    });

    for (final screen in const [PrayerScheduleScreen(), HomeScreen()]) {
      for (final language in ['id', 'en']) {
        testWidgets('it fits at the largest text ($screen, $language)', (
          tester,
        ) async {
          await open(
            tester,
            language: language,
            width: 320,
            textScale: 1.5,
            screen: screen,
          );
          expect(card, findsNWidgets(3));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}

const _london = LocationEntity(
  latitude: 51.5074,
  longitude: -0.1278,
  city: 'London',
  country: 'Britania Raya',
  timezoneName: 'Europe/London',
);

const _jakarta = LocationEntity(
  latitude: -6.2,
  longitude: 106.8,
  city: 'Jakarta',
  country: 'Indonesia',
  timezoneName: 'Asia/Jakarta',
);

class _Place implements LocationRepository {
  const _Place(this.place);

  final LocationEntity place;

  @override
  Future<LocationEntity> getCachedLocation() async => place;

  @override
  Future<LocationEntity?> getCurrentLocation() async => place;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}
