import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/prayer_schedule/data/prayer_timezone_service.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/other_zone_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

/// After a flight the phone has the clock of the new place, but the prayer
/// times stay those of the old one until the user says otherwise.
void main() {
  tzdata.initializeTimeZones();
  const notice = 'HP-mu ada di zona waktu lain';
  late String? phoneZone;
  late LocationEntity place;

  setUp(() async {
    phoneZone = 'Asia/Riyadh';
    place = const LocationEntity(
      latitude: -7.2575,
      longitude: 112.7521,
      city: 'Surabaya',
      country: 'Indonesia',
      timezoneName: 'Asia/Jakarta',
    );
    await initializeDateFormatting();
    for (final box in [
      HiveService.settingsBoxName,
      HiveService.locationBoxName,
      HiveService.trackerBoxName,
    ]) {
      await Hive.openBox<dynamic>(box, bytes: Uint8List(0));
    }
  });
  tearDown(() async {
    PrayerTimezoneService.deviceTimezone = null;
    await Hive.close();
  });

  Future<void> openHome(
    WidgetTester tester, {
    String language = 'id',
    Size size = const Size(400, 2600),
    double textScale = 1,
    bool asksPhone = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const HomeScreen())],
    );
    addTearDown(router.dispose);
    PrayerTimezoneService.deviceTimezone = asksPhone ? null : phoneZone;
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (!asksPhone)
            phoneZoneCheckProvider.overrideWithValue(() async => phoneZone),
          locationRepositoryProvider.overrideWithValue(_Places(() => place)),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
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
          routerConfig: router,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> comeBack(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(seconds: 1));
  }

  test('compares what the clocks show, not the names', () {
    bool differ(String zone, String other) =>
        PrayerTimezoneService.differNow(zone, other);
    expect(differ('Asia/Riyadh', 'Asia/Jakarta'), isTrue);
    expect(differ('Asia/Makassar', 'Asia/Jakarta'), isTrue);
    expect(differ('Asia/Bangkok', 'Asia/Jakarta'), isFalse);
    expect(differ('Not/AZone', 'Asia/Jakarta'), isFalse);
  });

  testWidgets('says so when the phone is in another zone', (tester) async {
    await openHome(tester);
    expect(find.text(notice), findsOneWidget);
    expect(
      find.text('Jadwal salat dan adzan masih mengikuti Surabaya.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Ubah Lokasi'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Pilih kota'), findsOneWidget);
  });

  testWidgets('says nothing when the clocks agree or the zone is not known', (
    tester,
  ) async {
    for (final zone in ['Asia/Jakarta', 'Asia/Bangkok', null]) {
      phoneZone = zone;
      await openHome(tester);
      expect(find.text(notice), findsNothing, reason: '$zone');
    }
  });

  testWidgets('notices the new zone when the app comes back', (tester) async {
    phoneZone = 'Asia/Jakarta';
    await openHome(tester);
    expect(find.text(notice), findsNothing);

    phoneZone = 'Asia/Riyadh';
    await comeBack(tester);
    expect(find.text(notice), findsOneWidget);
  });

  testWidgets('waits for a slow phone, at the start and later', (tester) async {
    const channel = MethodChannel('flutter_timezone');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) => Future.delayed(
        const Duration(seconds: 3),
        () => {'identifier': phoneZone},
      ),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await openHome(tester, asksPhone: true);
    expect(find.text(notice), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text(notice), findsOneWidget);

    phoneZone = 'Asia/Jakarta';
    await comeBack(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text(notice), findsNothing);
  });

  testWidgets('keeping the place holds for this journey only', (tester) async {
    await openHome(tester);
    await tester.tap(find.text('Tetap Surabaya'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(notice), findsNothing);

    await openHome(tester);
    expect(find.text(notice), findsNothing, reason: 'remembered');

    phoneZone = 'Europe/Istanbul';
    await comeBack(tester);
    // The same clock as Riyadh, but another place.
    expect(find.text(notice), findsOneWidget);

    phoneZone = 'Asia/Jakarta';
    await comeBack(tester);
    expect(find.text(notice), findsNothing);
    phoneZone = 'Asia/Riyadh';
    await comeBack(tester);
    expect(find.text(notice), findsOneWidget, reason: 'the next journey');
  });

  testWidgets('fits a small phone with large text, in English', (tester) async {
    await openHome(
      tester,
      language: 'en',
      size: const Size(320, 5200),
      textScale: 2,
    );
    expect(find.text('Your phone is in another time zone'), findsOneWidget);
    expect(find.text('Keep Surabaya'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Places implements LocationRepository {
  _Places(this._place);

  final LocationEntity Function() _place;

  @override
  Future<LocationEntity> getCachedLocation() async => _place();

  @override
  Future<LocationEntity?> completeName(LocationEntity place) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
