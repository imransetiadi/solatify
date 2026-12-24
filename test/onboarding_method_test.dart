import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_schedule/domain/entities/location_entity.dart';
import 'package:solatify/features/prayer_schedule/domain/repositories/location_repository.dart';
import 'package:solatify/features/prayer_schedule/presentation/location_provider.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_suggestion_card.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

/// The phone finds itself in Istanbul.
class _Istanbul implements LocationRepository {
  static const _place = LocationEntity(
    latitude: 41.0082,
    longitude: 28.9784,
    city: 'Istanbul',
    country: 'Turkey',
  );

  @override
  Future<LocationEntity?> getCurrentLocation() async => _place;

  @override
  Future<LocationEntity> getCachedLocation() async => _place;

  @override
  Future<void> cacheLocation(LocationEntity location) async {}

  @override
  Future<LocationEntity?> completeName(LocationEntity location) async => null;
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('onboarding_method_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await Hive.openBox<dynamic>('settings');
    await Hive.openBox<dynamic>('location_cache');
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> seedCity(String city, String country, double lat, double lng) =>
      Hive.box<dynamic>('location_cache').put('current', <String, dynamic>{
        'latitude': lat,
        'longitude': lng,
        'city': city,
        'country': country,
      });

  Future<void> openSummary(
    WidgetTester tester, {
    Size size = const Size(800, 1600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: OnboardingScreen())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('LANJUT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lewati dahulu'));
    await tester.pumpAndSettle();
    expect(find.text('Solatify Siap Digunakan!'), findsOneWidget);
  }

  testWidgets('summary offers the method common in the chosen country', (
    tester,
  ) async {
    await tester.runAsync(() => seedCity('Istanbul', 'Turkey', 41.0, 28.97));
    await openSummary(tester);

    // The summary names the method really in use, not a fixed label.
    expect(find.text('Kemenag RI'), findsOneWidget);
    expect(find.textContaining('Diyanet (Turkey)'), findsOneWidget);
    expect(find.text('Pakai'), findsOneWidget);
    expect(find.text('Tetap yang sekarang'), findsOneWidget);
  });

  testWidgets('on a small phone the offer is in sight without scrolling', (
    tester,
  ) async {
    await tester.runAsync(() => seedCity('Istanbul', 'Turkey', 41.0, 28.97));
    // 360 x 640 without the bars of Android.
    await openSummary(tester, size: const Size(360, 592));

    expect(find.text('Pakai').hitTestable(), findsOneWidget);
  });

  testWidgets('the offer names the timetable it is chosen by', (tester) async {
    await tester.runAsync(() => seedCity('Muscat', 'Oman', 23.588, 58.383));
    await openSummary(tester, size: const Size(360, 592));

    expect(find.textContaining('jadwal Kementerian Wakaf'), findsOneWidget);
    expect(find.text('Pakai').hitTestable(), findsOneWidget);
  });

  testWidgets('the place that was found covers no button', (tester) async {
    tester.view.physicalSize = const Size(360, 592);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [locationRepositoryProvider.overrideWithValue(_Istanbul())],
        child: const MaterialApp(home: OnboardingScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('LANJUT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deteksi Lokasi Otomatis (GPS)'));
    await tester.pumpAndSettle();

    expect(find.text('Aktifkan Pengingat'), findsOneWidget);
    expect(
      find.text('Lokasi terdeteksi: Istanbul, Turkey').hitTestable(),
      findsOneWidget,
    );
    for (final button in ['Kembali', 'Lewati dahulu', 'Izinkan Notifikasi']) {
      expect(find.text(button).hitTestable(), findsOneWidget, reason: button);
    }
  });

  for (final (city, latitude, longitude, sentence, rule) in [
    (
      'Almaty',
      43.24,
      76.95,
      'dengan Ashar mazhab Hanafi. Pakai untuk jadwalmu?',
      null,
    ),
    (
      'Astana',
      51.13,
      71.43,
      'dengan Ashar mazhab Hanafi dan aturan malam pendeknya. Pakai untuk '
          'jadwalmu?',
      'twilight',
    ),
  ]) {
    testWidgets('$city: the method comes with what its timetable has', (
      tester,
    ) async {
      await tester.runAsync(
        () => seedCity(city, 'Kazakhstan', latitude, longitude),
      );
      await openSummary(tester);

      expect(find.textContaining(sentence), findsOneWidget);
      final settings = Hive.box<dynamic>('settings');
      expect(settings.get('asr_madhab'), isNull);

      await tester.runAsync(() async {
        await tester.tap(find.text('Pakai'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();

      expect(settings.get('calculation_method'), 'Kazakhstan');
      expect(settings.get('asr_madhab'), 'hanafi');
      expect(settings.get('high_latitude_rule'), rule);
      expect(find.text('Pakai'), findsNothing);
      expect(find.text('Muftiyat (Kazakhstan)'), findsOneWidget);
    });
  }

  testWidgets('no offer for Indonesia, where Kemenag is already in use', (
    tester,
  ) async {
    await tester.runAsync(() => seedCity('Bandung', 'Indonesia', -6.9, 107.6));
    await openSummary(tester);

    expect(find.text('Kemenag RI'), findsOneWidget);
    expect(find.text('Pakai'), findsNothing);
    // Reminders were skipped, and the summary says so.
    expect(find.text('Pengingat Salat'), findsOneWidget);
    expect(find.text('Mati'), findsOneWidget);
  });

  testWidgets('summary shows a method chosen earlier', (tester) async {
    await tester.runAsync(() async {
      await seedCity('Istanbul', 'Turkey', 41.0, 28.97);
      await Hive.box<dynamic>('settings').put('calculation_method', 'Turkey');
    });
    await openSummary(tester);

    expect(find.text('Diyanet (Turkey)'), findsOneWidget);
    expect(find.text('Kemenag RI'), findsNothing);
    expect(find.text('Pakai'), findsNothing);
  });

  testWidgets('the adhan is announced before it sounds', (tester) async {
    await tester.runAsync(
      () => Hive.box<dynamic>(
        'settings',
      ).put('adhan_notifications_enabled', true),
    );
    await openSummary(tester);
    expect(find.text('Aktif, dengan adzan'), findsOneWidget);

    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(
      find.text('Adzan berbunyi di HP ini setiap kali waktu salat tiba.'),
      findsOneWidget,
    );
  });

  testWidgets('no word about the adhan for another sound', (tester) async {
    await tester.runAsync(
      () => Hive.box<dynamic>('settings').putAll({
        'adhan_notifications_enabled': true,
        'notification_sound_mode': 'beep',
      }),
    );
    await openSummary(tester);
    expect(find.text('Aktif'), findsOneWidget);

    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Adzan berbunyi'), findsNothing);
  });

  test('pendingFor respects dismissal and the method in use', () {
    const base = SettingsState(
      themeMode: ThemeMode.system,
      language: 'id',
      calculationMethod: 'Kemenag',
      onboardingCompleted: false,
      prayerOffsets: {},
      adhanNotificationsEnabled: true,
    );
    expect(MethodSuggestionCard.pendingFor(base, 'Doha, Qatar'), 'Qatar');
    expect(MethodSuggestionCard.pendingFor(base, 'Lagos, Nigeria'), isNull);
    expect(
      MethodSuggestionCard.pendingFor(
        base.copyWith(methodSuggestionDismissed: true),
        'Doha, Qatar',
      ),
      isNull,
    );
    expect(
      MethodSuggestionCard.pendingFor(
        base.copyWith(calculationMethod: 'Qatar'),
        'Doha, Qatar',
      ),
      isNull,
    );
  });
}
