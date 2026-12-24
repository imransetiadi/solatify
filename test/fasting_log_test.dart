import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';
import 'package:solatify/features/tracker/domain/entities/fasting_log.dart';
import 'package:solatify/features/tracker/presentation/providers/fasting_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_fasting_card.dart';

void main() {
  final first = DateTime(2027, 2, 8);
  final second = DateTime(2027, 2, 9);
  const fasted = FastDay(fasted: true);
  const missed = FastDay(fasted: false);

  group('fasts to make up', () {
    test('a day not fasted adds one, clearing or correcting removes it', () {
      var log = const FastingLog(owed: 4).withDay(first, missed);
      expect(log.owed, 5);
      log = log.withDay(second, missed);
      expect(log.owed, 6);
      log = log.withDay(first, fasted);
      expect(log.owed, 5);
      log = log.withDay(second, null);
      expect(log.owed, 4);
      expect(log.dayAt(second), isNull);
    });

    test('fasted days and a reason do not change it', () {
      var log = const FastingLog(owed: 2).withDay(first, fasted);
      expect(log.owed, 2);
      log = log.withDay(second, missed);
      log = log.withDay(
        second,
        const FastDay(fasted: false, reason: MissedFastReason.travel),
      );
      expect(log.owed, 3);
    });

    test('it never goes below zero', () {
      // Made up already, then the day turns out to have been fasted.
      final log = const FastingLog()
          .withDay(first, missed)
          .withOwed(0)
          .withDay(first, fasted);
      expect(log.owed, 0);
      expect(const FastingLog().withOwed(-3).owed, 0);
    });
  });

  test('it survives saving, and damaged data does not break it', () {
    final log = const FastingLog(owed: 3)
        .withDay(first, fasted)
        .withDay(
          second,
          const FastDay(fasted: false, reason: MissedFastReason.illness),
        );
    final read = FastingLog.fromJson(log.toJson());
    expect(read.owed, 4);
    expect(read.dayAt(first)!.fasted, isTrue);
    expect(read.dayAt(second)!.reason, MissedFastReason.illness);

    expect(FastingLog.fromJson(null).owed, 0);
    expect(FastingLog.fromJson('x').days, isEmpty);
    final odd = FastingLog.fromJson({
      'owed': -5,
      'days': {
        '2027-02-08': 'x',
        '2027-02-09': {'fasted': 'yes'},
        '2027-02-10': {'fasted': false, 'reason': 'unknown'},
      },
    });
    expect(odd.owed, 0);
    expect(odd.days.keys, ['2027-02-10']);
    expect(odd.days.values.single.reason, isNull);
  });

  group('stored on the phone', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('fasting_log_test');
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
      await container.read(fastingProvider.notifier).setOwed(6);
      await container.read(fastingProvider.notifier).setDay(first, missed);
      final backup = await const BackupService().export();
      container.dispose();
      await Hive.box<dynamic>('settings').clear();

      container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(fastingProvider).owed, 0);
      await const BackupService().restore(backup);
      refreshRestoredData(container.invalidate);
      expect(container.read(fastingProvider).owed, 7);
      expect(container.read(fastingProvider).dayAt(first)!.fasted, isFalse);
    });

    Future<void> pumpCard(
      WidgetTester tester, {
      required int? ramadanDay,
      String language = 'id',
    }) async {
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
            home: Scaffold(
              body: SingleChildScrollView(
                child: TrackerFastingCard(date: first, ramadanDay: ramadanDay),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Changes are written to a real file, outside the fake clock.
    Future<void> tap(WidgetTester tester, String label) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(label));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('a Ramadan day can be logged and cleared', (tester) async {
      await pumpCard(tester, ramadanDay: 1);
      expect(find.text('Ramadan hari ke-1'), findsOneWidget);
      expect(find.text('Tidak ada utang puasa'), findsOneWidget);
      expect(find.text('Sakit'), findsNothing);

      await tap(tester, 'Tidak puasa');
      expect(find.text('Utang puasa: 1 hari'), findsOneWidget);
      expect(find.text('Sudah ganti 1 hari'), findsNothing);
      await tap(tester, 'Sakit');
      expect(find.text('Utang puasa: 1 hari'), findsOneWidget);

      await tap(tester, 'Tidak puasa');
      expect(find.text('Tidak ada utang puasa'), findsOneWidget);
      await tap(tester, 'Puasa');
      expect(find.text('Tidak ada utang puasa'), findsOneWidget);
      expect(find.text('Sakit'), findsNothing);
    });

    testWidgets('outside Ramadan only the number is there', (tester) async {
      await pumpCard(tester, ramadanDay: null, language: 'en');
      expect(find.text('Fasted'), findsNothing);
      expect(find.text('Made one up'), findsNothing);

      await tap(tester, 'Set the number');
      await tester.enterText(find.byType(TextField), '2');
      await tap(tester, 'Save');
      expect(find.text('2 fasts to make up'), findsOneWidget);

      await tap(tester, 'Made one up');
      expect(find.text('1 fast to make up'), findsOneWidget);
      await tap(tester, 'Undo');
      expect(find.text('2 fasts to make up'), findsOneWidget);

      // Changing the number ends the offer to go back.
      await tap(tester, 'Made one up');
      expect(find.text('Undo'), findsOneWidget);
      await tap(tester, 'Set the number');
      expect(find.text('Undo'), findsNothing);
      // Lets the message finish closing before the test ends.
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    });
  });
}
