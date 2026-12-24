import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:solatify/features/prayer_schedule/presentation/prayer_times_provider.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'support/contrast.dart';
import 'support/cut_texts.dart';
import 'support/spoken.dart';

/// Who uses the tracker ticks a prayer on Home, the page that opens first.
void main() {
  // Asr in Jakarta was at 15:07, Maghrib comes at 18:07.
  late DateTime now;
  final today = DateTime(2026, 12, 28);
  late ProviderContainer container;

  DateTime jakarta(int year, int month, int day, int hour) =>
      tz.TZDateTime(tz.getLocation('Asia/Jakarta'), year, month, day, hour);

  setUpAll(() async {
    tz_data.initializeTimeZones();
    now = jakarta(2026, 12, 28, 16);
    await loadPhoneFonts();
  });

  setUp(() async {
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveConstants.settingsBox,
      HiveConstants.trackerBox,
      HiveConstants.locationBox,
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
  });

  tearDown(Hive.close);

  Future<void> write(DateTime day, Map<String, Object> log) =>
      Hive.box<dynamic>(
        HiveConstants.trackerBox,
      ).put(dayKey(day), {'date': day.toIso8601String(), ...log});

  Map<String, dynamic>? written(DateTime day) {
    final log = Hive.box<dynamic>(HiveConstants.trackerBox).get(dayKey(day));
    return log == null ? null : Map<String, dynamic>.from(log as Map);
  }

  Future<void> open(
    WidgetTester tester, {
    String language = 'id',
    double textScale = 1,
    DateTime? at,
  }) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => at ?? now)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: phoneTheme(AppTheme.lightTheme),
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
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Finder ticks() => find.bySemanticsLabel(RegExp('^Sudah salat '));
  Finder tick(String prayer) => find.bySemanticsLabel('Sudah salat $prayer');

  testWidgets('nothing to tick for somebody who never used the tracker', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Dzuhur'), findsOneWidget);
    expect(ticks(), findsNothing);
  });

  testWidgets('the prayers whose time has come can be ticked', (tester) async {
    await write(DateTime(2026, 12, 27), {
      'prayers': {'isya': true},
    });
    await open(tester);
    expect(ticks(), findsNWidgets(3));

    await tap(tester, tick('Dzuhur'));
    expect(written(today)!['prayers'], containsPair('dzuhur', true));
    expect(
      tester.getSemantics(tick('Dzuhur')),
      isSemantics(hasCheckedState: true, isChecked: true, hasTapAction: true),
    );
    expect(find.text('Dzuhur ditandai selesai'), findsOneWidget);

    await tap(tester, find.text('Urungkan'));
    expect(written(today)!['prayers'], containsPair('dzuhur', false));
    expect(
      tester.getSemantics(tick('Dzuhur')),
      isSemantics(hasCheckedState: true, isChecked: false),
    );
  });

  testWidgets('unticked by mistake, a late prayer is late again', (
    tester,
  ) async {
    await write(today, {
      'prayers': {'subuh': true},
      'prayerStatuses': {'subuh': PrayerStatus.late.name},
    });
    await open(tester);
    final before = written(today)!['prayerStatuses'];

    await tap(tester, tick('Subuh'));
    expect(find.text('Subuh batal ditandai'), findsOneWidget);
    expect(written(today)!['prayers'], containsPair('subuh', false));

    await tap(tester, find.text('Urungkan'));
    expect(written(today)!['prayers'], containsPair('subuh', true));
    expect(written(today)!['prayerStatuses'], before);
  });

  testWidgets('Home and the page Tracker show the same', (tester) async {
    await write(today, {
      'prayers': {'subuh': true},
    });
    await open(tester);
    await container.read(trackerProvider.notifier).loadLogForDate(today);

    await tap(tester, tick('Dzuhur'));
    expect(
      container.read(trackerProvider).value!.isPrayerDone('dzuhur'),
      isTrue,
    );

    await container.read(trackerProvider.notifier).togglePrayer('ashar');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.getSemantics(tick('Ashar')),
      isSemantics(hasCheckedState: true, isChecked: true),
    );
  });

  testWidgets('a day without prayers asks for none', (tester) async {
    await write(today, {
      'prayers': {'subuh': true},
    });
    await Hive.box<dynamic>(HiveConstants.settingsBox).put(
      ExcusedDaysNotifier.storageKey,
      ExcusedDays(enabled: true, days: {dayKey(today)}).toJson(),
    );
    await open(tester);
    // Prayed before it began.
    expect(ticks(), findsOneWidget);
    expect(tick('Subuh'), findsOneWidget);
  });

  testWidgets('before Fajr there is nothing to tick yet', (tester) async {
    await write(DateTime(2026, 12, 27), {
      'prayers': {'isya': true},
    });
    await open(tester, at: jakarta(2026, 12, 28, 2));
    expect(find.text('Subuh'), findsOneWidget);
    expect(ticks(), findsNothing);
  });

  group('between midnight and Fajr', () {
    final yesterday = DateTime(2026, 12, 27);
    final row = find.text('Isya semalam');

    testWidgets('Isha of last night can still be ticked', (tester) async {
      await write(yesterday, {
        'prayers': {'magrib': true},
      });
      await open(tester, at: jakarta(2026, 12, 28, 0));
      expect(row, findsOneWidget);
      expect(ticks(), findsOneWidget);

      await tap(tester, tick('Isya semalam'));
      expect(written(yesterday)!['prayers'], containsPair('isya', true));
      expect(written(yesterday)!['prayers'], containsPair('magrib', true));
      expect(written(today), isNull);
      expect(find.text('Isya semalam ditandai selesai'), findsOneWidget);
      expect(row, findsNothing);

      await tap(tester, find.text('Urungkan'));
      expect(written(yesterday)!['prayers'], containsPair('isya', false));
      expect(row, findsOneWidget);
    });

    testWidgets('not after Fajr has begun', (tester) async {
      await write(yesterday, {
        'prayers': {'magrib': true},
      });
      await open(tester, at: jakarta(2026, 12, 28, 6));
      expect(row, findsNothing);
      expect(ticks(), findsOneWidget);
    });

    testWidgets('not for somebody who never used the tracker', (tester) async {
      await open(tester, at: jakarta(2026, 12, 28, 2));
      expect(row, findsNothing);
    });

    testWidgets('not after a day without prayers', (tester) async {
      await write(yesterday, {
        'prayers': {'subuh': true},
      });
      await Hive.box<dynamic>(HiveConstants.settingsBox).put(
        ExcusedDaysNotifier.storageKey,
        ExcusedDays(enabled: true, days: {dayKey(yesterday)}).toJson(),
      );
      await open(tester, at: jakarta(2026, 12, 28, 2));
      expect(row, findsNothing);
    });

    testWidgets('not before it began, where that is after midnight', (
      tester,
    ) async {
      await Hive.box<dynamic>(HiveConstants.locationBox).put('current', {
        'latitude': 59.33,
        'longitude': 18.07,
        'city': 'Stockholm',
        'country': 'Sweden',
        'timezone': 'Europe/Stockholm',
      });
      await Hive.box<dynamic>(
        HiveConstants.settingsBox,
      ).put('calculation_method', 'MWL');
      await write(DateTime(2027, 5, 9), {
        'prayers': {'magrib': true},
      });
      final stockholm = tz.getLocation('Europe/Stockholm');
      await open(tester, at: tz.TZDateTime(stockholm, 2027, 5, 10, 0, 5));
      final late = container.read(prayerTimesProvider).lateTimes['isya'];
      expect(late, isNotNull);
      expect(row, findsNothing);
      await tester.pumpWidget(const SizedBox());

      await open(tester, at: late!.add(const Duration(minutes: 1)));
      final fajr = container.read(prayerTimesProvider).todayTimes['subuh']!;
      expect(late.isBefore(fajr.subtract(const Duration(minutes: 1))), isTrue);
      expect(row, findsOneWidget);
    });
  });

  for (final language in ['id', 'en']) {
    for (final textScale in [1.0, 1.5]) {
      testWidgets('there is room for last night ($language, x$textScale)', (
        tester,
      ) async {
        await write(DateTime(2026, 12, 27), {
          'prayers': {'magrib': true},
        });
        await open(
          tester,
          language: language,
          textScale: textScale,
          at: jakarta(2026, 12, 28, 1),
        );
        final tick = find.byIcon(Icons.radio_button_unchecked_rounded);
        expect(tick, findsOneWidget);
        expect(cutTexts(tester), isEmpty);
        expect(spokenFaults(tester), isEmpty);
        expect(await faintTexts(tester, within: tick), isEmpty);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        expect(tester.takeException(), isNull);
      });
      // The first of January is a Friday, with the longest name.
      for (final day in [DateTime(2026, 12, 28), DateTime(2027)]) {
        testWidgets('there is room for it ($language, text x$textScale, '
            '${dayKey(day)})', (tester) async {
          await write(day, {
            'prayers': {'subuh': true},
          });
          await open(
            tester,
            language: language,
            textScale: textScale,
            at: jakarta(day.year, day.month, day.day, 13),
          );
          for (var i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
          expect(
            find.byIcon(Icons.radio_button_unchecked_rounded),
            findsOneWidget,
          );
          expect(cutTexts(tester), isEmpty);
          expect(spokenFaults(tester), isEmpty);
          for (final icon in [
            Icons.check_circle_rounded,
            Icons.radio_button_unchecked_rounded,
          ]) {
            expect(
              await faintTexts(tester, within: find.byIcon(icon)),
              isEmpty,
            );
          }
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
