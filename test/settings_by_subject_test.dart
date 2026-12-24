import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/settings/presentation/providers/settings_provider.dart';
import 'package:solatify/features/settings/presentation/screens/settings_screen.dart';
import 'package:solatify/features/settings/presentation/widgets/settings_tiles.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

void main() {
  late Directory tempDir;
  late Box<dynamic> settings;

  setUp(() async {
    tzdata.initializeTimeZones();
    tempDir = Directory.systemTemp.createTempSync('settings_by_subject_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    await initializeDateFormatting('en_US', null);
    // In memory: a write from a tap would hold up the file at the end.
    settings = await Hive.openBox<dynamic>(
      HiveService.settingsBoxName,
      bytes: Uint8List(0),
    );
    await Hive.openBox<dynamic>(HiveService.locationBoxName);
    await Hive.openBox<dynamic>(HiveService.trackerBoxName);
  });

  tearDown(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<ProviderContainer> open(
    WidgetTester tester, {
    String language = 'id',
    Size size = const Size(360, 640),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => settings.put('language', language));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: Locale(language),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const SettingsScreen(),
        ),
      ),
    );
    await settle(tester);
    return ProviderScope.containerOf(
      tester.element(find.byType(SettingsScreen)),
    );
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await settle(tester);
    await tester.tap(what);
    await settle(tester);
  }

  /// Lets the answer of a dialog be written to the disk.
  Future<void> saved(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    await settle(tester);
  }

  Finder row(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(SettingsTile));

  // The notice on the ihtiyat, on the page below the sheet, has this button too.
  final resetButton = find.text('Kembalikan semua koreksi').last;

  for (final (language, sections) in [
    (
      'id',
      [
        'WAKTU SALAT',
        'NOTIFIKASI ADZAN',
        'PENGINGAT LAIN',
        'KEANDALAN NOTIFIKASI',
        'KALENDER DAN TRACKER',
        'BAHASA DAN TAMPILAN',
      ],
    ),
    (
      'en',
      [
        'PRAYER TIMES',
        'ADHAN NOTIFICATIONS',
        'OTHER REMINDERS',
        'NOTIFICATION RELIABILITY',
        'CALENDAR AND TRACKER',
        'LANGUAGE AND APPEARANCE',
      ],
    ),
  ]) {
    testWidgets('the sections go from the times to the looks ($language)', (
      tester,
    ) async {
      await open(tester, language: language);
      final headers = tester
          .widgetList<SettingsSectionHeader>(find.byType(SettingsSectionHeader))
          .map((header) => header.title)
          .toList();
      expect(headers.take(sections.length), sections);
    });
  }

  testWidgets('the corrections stand with the method that they change', (
    tester,
  ) async {
    await open(tester);
    final group = find.ancestor(
      of: find.text('Koreksi Waktu Salat'),
      matching: find.byType(SettingsGroup),
    );
    expect(
      find.descendant(of: group, matching: find.text('Metode Perhitungan')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: row('Koreksi Waktu Salat'),
        matching: find.text('Tanpa koreksi'),
      ),
      findsOneWidget,
    );
    expect(find.text('Koreksi Subuh'), findsNothing);
  });

  testWidgets('the calendar stands with its adjustment', (tester) async {
    await open(tester);
    final group = find.ancestor(
      of: find.text('Penyesuaian Tanggal Hijriah'),
      matching: find.byType(SettingsGroup),
    );
    expect(
      find.descendant(of: group, matching: find.text('Kalender Hijriah')),
      findsOneWidget,
    );
  });

  testWidgets('the row tells the corrections, and the sheet resets them', (
    tester,
  ) async {
    final app = await open(tester);
    await tester.runAsync(() async {
      final notifier = app.read(settingsProvider.notifier);
      await notifier.updatePrayerOffsets('subuh', 2);
      await notifier.updatePrayerOffsets('isya', -1);
    });
    await settle(tester);
    expect(find.text('Subuh +2 menit, Isya -1 menit'), findsOneWidget);

    await tap(tester, find.text('Koreksi Waktu Salat'));
    for (final prayer in ['Subuh', 'Dzuhur', 'Ashar', 'Magrib', 'Isya']) {
      expect(find.text('Koreksi $prayer'), findsOneWidget);
    }
    expect(
      find.descendant(
        of: row('Koreksi Subuh'),
        matching: find.text('+2 menit'),
      ),
      findsOneWidget,
    );

    await tap(tester, resetButton);
    await tester.tap(find.text('Kembalikan'));
    await saved(tester);
    expect(app.read(settingsProvider).prayerOffsets.values, everyElement(0));
    // The sheet stays, and has nothing left to reset.
    expect(find.text('Koreksi Subuh'), findsOneWidget);
    expect(find.text('Kembalikan semua koreksi'), findsNothing);
    expect(find.text('Tanpa koreksi'), findsOneWidget);
  });

  testWidgets('a new correction shows in the sheet and on the page', (
    tester,
  ) async {
    final app = await open(tester, language: 'en');
    await tap(tester, find.text('Prayer Time Correction'));
    await tap(tester, find.text('Asr correction'));
    await tester.enterText(find.byType(TextField), '3');
    await settle(tester);
    await tester.tap(find.text('Save'));
    await saved(tester);
    expect(app.read(settingsProvider).prayerOffsets['ashar'], 3);
    expect(
      find.descendant(
        of: row('Asr correction'),
        matching: find.textContaining('+3'),
      ),
      findsOneWidget,
    );
    expect(find.text('Asr +3 minutes'), findsOneWidget);
  });

  testWidgets('the sheet fits a small phone with large letters', (
    tester,
  ) async {
    final app = await open(tester, size: const Size(320, 568), textScale: 2);
    await tester.runAsync(
      () => app.read(settingsProvider.notifier).updatePrayerOffsets('isya', 5),
    );
    await settle(tester);
    await tap(tester, find.text('Koreksi Waktu Salat'));
    await tester.ensureVisible(resetButton);
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
