import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/location_service.dart';
import 'package:solatify/features/prayer_schedule/data/bundled_towns.dart';
import 'package:solatify/features/prayer_schedule/presentation/screens/prayer_schedule_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/town_search_provider.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('prayer_schedule_test_dir');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await Hive.openBox<dynamic>('settings');
    await Hive.openBox<dynamic>('prayer_tracker');
    await Hive.openBox<dynamic>('location_cache');
    await Hive.openBox<dynamic>('prayer_schedules');
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  testWidgets('PrayerScheduleScreen render test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PrayerScheduleScreen())),
    );

    await tester.pump();

    // Verify it renders the title
    expect(find.text('Jadwal Salat'), findsOneWidget);
  });

  testWidgets('can change manual city without layout exception', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          townSearchProvider.overrideWith((ref) => BundledTowns.fallback),
        ],
        child: const MaterialApp(home: PrayerScheduleScreen()),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();

    expect(find.text('Pilih kota'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Bekasi');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bekasi').first);
    await tester.pumpAndSettle();

    expect(find.text('Bekasi'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  Future<void> seedIstanbul() =>
      Hive.box<dynamic>('location_cache').put('current', <String, dynamic>{
        'latitude': 41.0082,
        'longitude': 28.9784,
        'city': 'Istanbul',
        'country': 'Turkey',
      });

  testWidgets('no method suggestion for the Indonesian default', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PrayerScheduleScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pakai'), findsNothing);
  });

  testWidgets('suggests the method common in the chosen country', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(seedIstanbul);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PrayerScheduleScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Diyanet (Turkey)'), findsOneWidget);
    expect(find.text('Pakai'), findsOneWidget);
  });

  testWidgets('shows suhoor and iftar times only during Ramadan', (
    WidgetTester tester,
  ) async {
    // 2027-02-20 is in Ramadan 1448; 2027-04-20 is not.
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: PrayerScheduleScreen(initialDate: DateTime(2027, 2, 20)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Sahur berakhir saat Subuh'), findsOneWidget);
    expect(find.textContaining('Berbuka saat Magrib'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: PrayerScheduleScreen(
            key: const ValueKey('april'),
            initialDate: DateTime(2027, 4, 20),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Berbuka saat Magrib'), findsNothing);
  });

  testWidgets('labels Dhuhr as Jumuah on Fridays only', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: PrayerScheduleScreen(initialDate: DateTime(2027, 1, 1)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dzuhur (Jumat)'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: PrayerScheduleScreen(
            key: const ValueKey('saturday'),
            initialDate: DateTime(2027, 1, 2),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dzuhur (Jumat)'), findsNothing);
    expect(find.text('Dzuhur'), findsWidgets);
  });

  test('choosing a method applies it and answers the suggestion', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(settingsProvider.notifier);
    expect(container.read(settingsProvider).methodSuggestionDismissed, false);

    await notifier.updateCalculationMethod('Turkey');

    final state = container.read(settingsProvider);
    expect(state.calculationMethod, 'Turkey');
    expect(state.methodSuggestionDismissed, true);
    expect(
      Hive.box<dynamic>('settings').get('method_suggestion_dismissed'),
      true,
    );
  });

  test(
    'keeping the current method dismisses the suggestion for good',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(settingsProvider.notifier).dismissMethodSuggestion();

      expect(container.read(settingsProvider).methodSuggestionDismissed, true);
      expect(container.read(settingsProvider).calculationMethod, 'Kemenag');
      expect(
        Hive.box<dynamic>('settings').get('method_suggestion_dismissed'),
        true,
      );
    },
  );

  testWidgets('dark mode selected date uses dark accent color', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const PrayerScheduleScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();
    final tomorrow = DateTime.now().add(const Duration(days: 1)).day.toString();
    await tester.tap(find.text(tomorrow).first);
    await tester.pumpAndSettle();

    final selectedDateCards = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .where((widget) {
          final decoration = widget.decoration;
          return decoration is BoxDecoration &&
              decoration.color == AppTheme.redAccentDark;
        })
        .toList();

    expect(selectedDateCards, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  test(
    'offline city list covers Indonesian regions and searchable province text',
    () {
      final cities = LocationService.defaultCities;

      expect(
        cities.where((city) => city.country.contains('Indonesia')).length,
        greaterThanOrEqualTo(80),
      );
      expect(
        cities.any(
          (city) =>
              city.name == 'Sorong' &&
              city.country.contains('Papua Barat Daya'),
        ),
        isTrue,
      );
      expect(
        cities.any(
          (city) =>
              city.name == 'Tanjung Selor' &&
              city.country.contains('Kalimantan Utara'),
        ),
        isTrue,
      );
      expect(
        cities.any(
          (city) =>
              city.name == 'Mamuju' && city.country.contains('Sulawesi Barat'),
        ),
        isTrue,
      );
      expect(
        cities.any(
          (city) =>
              city.name == 'Kupang' &&
              city.country.contains('Nusa Tenggara Timur'),
        ),
        isTrue,
      );
    },
  );
}
