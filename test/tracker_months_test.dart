import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

import 'support/cut_texts.dart';
import 'support/spoken.dart';

/// Every day is kept, so every day can be looked at and corrected, not only
/// the last two weeks.
void main() {
  late Directory tempDir;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime ago(int days) => DateTime(today.year, today.month, today.day - days);
  String monthLabel(DateTime date) =>
      DateFormat('MMMM yyyy', 'id_ID').format(date);

  setUpAll(loadPhoneFonts);

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('tracker_months_test');
    Hive.init(tempDir.path);
    await initializeDateFormatting('id_ID', null);
    for (final name in [
      HiveConstants.settingsBox,
      HiveConstants.trackerBox,
      HiveConstants.locationBox,
    ]) {
      await Hive.openBox<dynamic>(name);
    }
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<void> seed(WidgetTester tester, Iterable<int> daysAgo) =>
      tester.runAsync(
        () => Hive.box<dynamic>(HiveConstants.trackerBox).putAll({
          for (final days in daysAgo)
            dayKey(ago(days)): {
              'date': ago(days).toIso8601String(),
              'prayers': {'subuh': true, 'dzuhur': true, 'isya': true},
            },
        }),
      );

  Future<void> open(
    WidgetTester tester, {
    double width = 360,
    double textScale = 1,
    String language = 'id',
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = Size(width, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: phoneTheme(theme ?? AppTheme.lightTheme),
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: const TrackerScreen(),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
  }

  /// Changes are written to a real file, outside the fake clock.
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
  }

  final back = find.widgetWithIcon(IconButton, Icons.chevron_left_rounded);
  final forward = find.widgetWithIcon(IconButton, Icons.chevron_right_rounded);
  bool isOn(WidgetTester tester, Finder button) =>
      tester.widget<IconButton>(button).onPressed != null;
  Finder day(DateTime date) => find.bySemanticsLabel(
    RegExp('^${DateFormat('EEEE, d MMMM', 'id_ID').format(date)}, '),
  );

  testWidgets('nothing to go back to in the first two weeks', (tester) async {
    await seed(tester, [for (var i = 0; i < 14; i++) i]);
    await open(tester);
    expect(find.text('14 dari 14 hari ada catatan'), findsOneWidget);
    expect(back, findsNothing);
    expect(forward, findsNothing);
  });

  testWidgets('back to the month of the first day, and forward again', (
    tester,
  ) async {
    await seed(tester, [0, 20, 400]);
    await open(tester);
    expect(find.text('14 hari terakhir'), findsOneWidget);
    expect(isOn(tester, forward), isFalse);

    var month = DateTime(ago(14).year, ago(14).month);
    await tap(tester, back);
    expect(find.text('14 hari terakhir'), findsNothing);
    while (isOn(tester, back)) {
      expect(find.text(monthLabel(month)), findsOneWidget);
      await tap(tester, back);
      month = DateTime(month.year, month.month - 1);
    }
    expect(month, DateTime(ago(400).year, ago(400).month));
    expect(find.text(monthLabel(month)), findsOneWidget);
    expect(day(ago(400)), findsOneWidget);

    while (isOn(tester, forward)) {
      await tap(tester, forward);
    }
    expect(find.text('14 hari terakhir'), findsOneWidget);
    expect(isOn(tester, back), isTrue);
  });

  testWidgets('an old day is opened, corrected and shown as such', (
    tester,
  ) async {
    await seed(tester, [for (var i = 0; i < 90; i++) i]);
    await open(tester);
    final old = ago(80);
    while (find.text(monthLabel(old)).evaluate().isEmpty) {
      await tap(tester, back);
    }
    final semantics = tester.ensureSemantics();
    expect(tester.getSemantics(day(old)).label, contains('27 persen'));
    await tap(tester, day(old));
    final longDate = DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(old);
    expect(find.text(longDate), findsOneWidget);
    await tap(tester, find.text('Pilih tanggal ini'));

    // The same month is still there, with the day chosen.
    expect(find.text(monthLabel(old)), findsOneWidget);
    // The checklist comes before the insight.
    await tap(tester, find.text('Ashar').first);
    final log =
        Hive.box<dynamic>(HiveConstants.trackerBox).get(dayKey(old)) as Map;
    expect((log['prayers'] as Map)['ashar'], isTrue);
    expect(tester.getSemantics(day(old)).label, contains('36 persen'));
    semantics.dispose();

    await tap(tester, find.text('Ke hari ini'));
    expect(find.text('14 hari terakhir'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('days to come cannot be opened', (tester) async {
    await seed(tester, [0, 40]);
    await open(tester);
    await tap(tester, back);
    while (isOn(tester, forward) &&
        find.text(monthLabel(today)).evaluate().isEmpty &&
        find.text('14 hari terakhir').evaluate().isEmpty) {
      await tap(tester, forward);
    }
    final tomorrow = ago(-1);
    if (find.text(monthLabel(tomorrow)).evaluate().isNotEmpty) {
      expect(day(tomorrow), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  for (final language in ['id', 'en']) {
    for (final (width, textScale) in [(360.0, 1.0), (360.0, 1.5)]) {
      for (final (name, theme) in [
        ('light', AppTheme.lightTheme),
        ('dark', AppTheme.darkTheme),
      ]) {
        testWidgets(
          'a month in $language, $name, $width px, text x$textScale',
          (tester) async {
            await seed(tester, [for (var i = 0; i < 90; i++) i]);
            await tester.runAsync(
              () => Hive.box<dynamic>(HiveConstants.settingsBox).put(
                ExcusedDaysNotifier.storageKey,
                ExcusedDays(
                  enabled: true,
                  days: {for (var i = 40; i < 46; i++) dayKey(ago(i))},
                ).toJson(),
              ),
            );
            await open(
              tester,
              width: width,
              textScale: textScale,
              language: language,
              theme: theme,
            );
            for (var i = 0; i < 2; i++) {
              await tap(tester, back);
              expect(tester.takeException(), isNull);
              expect(cutTexts(tester), isEmpty);
              expect(spokenFaults(tester), isEmpty);
            }
          },
        );
      }
    }
  }
}
