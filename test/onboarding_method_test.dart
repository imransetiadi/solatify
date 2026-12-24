import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/widgets/method_suggestion_card.dart';
import 'package:solatify/features/settings/domain/entities/settings_state.dart';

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

  Future<void> openSummary(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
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
