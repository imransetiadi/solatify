import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';
import 'package:solatify/features/tracker/domain/entities/owed_prayers.dart';
import 'package:solatify/features/tracker/presentation/providers/owed_prayers_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_owed_prayers_card.dart';

void main() {
  test('each prayer has its own number, never below zero', () {
    final owed = const OwedPrayers()
        .withCount('subuh', 3)
        .withCount('isya', 10950)
        .withCount('ashar', -1);
    expect(owed.of('subuh'), 3);
    expect(owed.of('ashar'), 0);
    expect(owed.of('magrib'), 0);
    expect(owed.total, 10953);
    expect(owed.withCount('isya', 0).total, 3);
    expect(owed.withCount('isya', 99999).of('isya'), OwedPrayers.maxOwed);
  });

  test('it survives saving, and damaged data does not break it', () {
    final owed = const OwedPrayers().withCount('dzuhur', 2);
    expect(OwedPrayers.fromJson(owed.toJson()).of('dzuhur'), 2);
    expect(OwedPrayers.fromJson(null).total, 0);
    expect(OwedPrayers.fromJson('x').total, 0);
    expect(
      OwedPrayers.fromJson({'subuh': 'x', 'isya': -4, 'ashar': 7, 3: 3}).total,
      7,
    );
  });

  group('stored on the phone', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('owed_prayers_test');
      Hive.init(tempDir.path);
      for (final name in BackupService.boxNames) {
        await Hive.openBox<dynamic>(name);
      }
    });

    tearDown(() async {
      await Hive.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('it is part of the backup', () async {
      var container = ProviderContainer();
      await container
          .read(owedPrayersProvider.notifier)
          .set(const OwedPrayers().withCount('subuh', 6));
      final backup = await const BackupService().export();
      container.dispose();
      await Hive.box<dynamic>('settings').clear();

      container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(owedPrayersProvider).total, 0);
      await const BackupService().restore(backup);
      refreshRestoredData(container.invalidate);
      expect(container.read(owedPrayersProvider).of('subuh'), 6);
    });

    Future<void> pumpCard(WidgetTester tester, String language) async {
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
            home: const Scaffold(
              body: SingleChildScrollView(child: TrackerOwedPrayersCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Changes are written to a real file, outside the fake clock.
    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.runAsync(() async {
        await tester.tap(finder);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('numbers are set, made up one by one, and undone', (
      tester,
    ) async {
      await pumpCard(tester, 'id');
      expect(find.text('Tidak ada utang salat'), findsOneWidget);
      expect(find.text('Sudah qadha 1'), findsNothing);

      await tap(tester, find.text('Ubah jumlah'));
      await tester.enterText(find.byType(TextField).at(0), '2');
      await tester.enterText(find.byType(TextField).at(4), '1');
      await tap(tester, find.text('Simpan'));
      expect(find.text('Utang salat: 3'), findsOneWidget);
      expect(find.text('Subuh  2', findRichText: true), findsOneWidget);
      expect(find.textContaining('Ashar', findRichText: true), findsNothing);

      await tap(tester, find.text('Sudah qadha 1').last);
      expect(find.text('Isya: semua sudah diqadha'), findsOneWidget);
      expect(find.text('Utang salat: 2'), findsOneWidget);
      await tap(tester, find.text('Urungkan'));
      expect(find.text('Isya  1', findRichText: true), findsOneWidget);
      expect(
        Hive.box<dynamic>('settings').get(OwedPrayersNotifier.storageKey),
        {'subuh': 2, 'isya': 1},
      );
      // Lets the message finish closing before the test ends.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    });

    testWidgets('undo leaves changes to other prayers alone', (tester) async {
      await tester.runAsync(
        () => Hive.box<dynamic>(
          'settings',
        ).put(OwedPrayersNotifier.storageKey, {'subuh': 5, 'dzuhur': 5}),
      );
      await pumpCard(tester, 'en');
      expect(find.text('10 prayers to make up'), findsOneWidget);
      await tap(tester, find.text('Made one up').first);
      expect(find.text('Fajr: 4 left'), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TrackerOwedPrayersCard)),
      );
      await tester.runAsync(
        () => container
            .read(owedPrayersProvider.notifier)
            .set(container.read(owedPrayersProvider).withCount('dzuhur', 1)),
      );
      await tap(tester, find.text('Undo'));
      expect(find.text('6 prayers to make up'), findsOneWidget);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    });

    testWidgets('the offer to undo ends when the numbers are changed', (
      tester,
    ) async {
      await tester.runAsync(
        () => Hive.box<dynamic>(
          'settings',
        ).put(OwedPrayersNotifier.storageKey, {'subuh': 5}),
      );
      await pumpCard(tester, 'id');
      await tap(tester, find.text('Sudah qadha 1'));
      expect(find.text('Urungkan'), findsOneWidget);
      await tap(tester, find.text('Ubah jumlah'));
      expect(find.text('Urungkan'), findsNothing);
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    });

    testWidgets('closing the sheet changes nothing', (tester) async {
      await pumpCard(tester, 'en');
      await tap(tester, find.text('Set the number'));
      await tester.enterText(find.byType(TextField).at(1), '9');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('No prayers to make up'), findsOneWidget);
    });
  });
}
