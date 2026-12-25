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
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/core/widgets/solatify_design_tokens.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_date_selector.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_heatmap_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_prayer_checklist.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

import 'support/cut_texts.dart';

/// The page is opened up to five times a day to tick a prayer. It used to
/// begin with two weeks of past days, and the prayers were out of sight.
void main() {
  setUpAll(loadPhoneFonts);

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

  Future<void> open(
    WidgetTester tester, {
    String language = 'id',
    DateTime Function() clock = DateTime.now,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clockProvider.overrideWithValue(clock)],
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
          home: const TrackerScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder prayer(String name) => find.descendant(
    of: find.byType(TrackerPrayerChecklist),
    matching: find.text(name),
  );

  testWidgets('all five prayers are in sight when the page opens', (
    tester,
  ) async {
    await open(tester);

    final page = tester.getRect(find.byType(SingleChildScrollView).first);
    for (final name in ['Subuh', 'Dzuhur', 'Ashar', 'Magrib', 'Isya']) {
      final row = tester.getRect(prayer(name));
      expect(page.contains(row.topLeft), isTrue, reason: name);
      expect(page.contains(row.bottomRight), isTrue, reason: name);
    }
  });

  testWidgets('open at midnight it stays on the day that ends, as yesterday', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final midnight = addCalendarDays(today, 1);
    var now = midnight.subtract(const Duration(minutes: 1));
    await open(tester, clock: () => now);
    expect(find.text('Ceklis Ibadah Hari Ini'), findsOneWidget);
    expect(find.text('Ke hari ini'), findsNothing);

    now = midnight;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Ceklis Ibadah Hari Ini'), findsNothing);
    expect(find.text('Ceklis Ibadah'), findsOneWidget);
    expect(find.text('Ke hari ini'), findsOneWidget);
    // The prayers of that day, to be ticked.
    expect(prayer('Isya'), findsOneWidget);
    final day = trackerLongDate(today, isEnglish: false);
    expect(find.textContaining('ditunaikan pada $day'), findsOneWidget);
  });

  testWidgets('a day chosen in the calendar brings up its prayers', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Ceklis Ibadah Hari Ini'), findsOneWidget);

    final date = addCalendarDays(DateTime.now(), -5);
    final day = find.descendant(
      of: find.byType(TrackerHeatmapCard),
      matching: find.text('${date.day}'),
    );
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    expect(prayer('Subuh').hitTestable(), findsNothing);

    await tester.tap(day);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih tanggal ini'));
    await tester.pumpAndSettle();

    expect(prayer('Subuh').hitTestable(), findsOneWidget);
    // Not "today" for a day in the past.
    expect(find.text('Progress Hari Ini'), findsNothing);
    expect(find.text('Progress ${trackerLongDate(date)}'), findsOneWidget);
    expect(find.text('Ceklis Ibadah Hari Ini'), findsNothing);
    expect(find.text('Ceklis Ibadah'), findsOneWidget);
    expect(
      find.text(
        'Tandai salat yang sudah ditunaikan pada ${trackerLongDate(date)}.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('"start with one check" only as long as there is none', (
    tester,
  ) async {
    const start =
        'Mulai dari satu tanda hari ini. Semoga Allah mudahkan langkahmu.';
    await tester.runAsync(
      () => Hive.box<dynamic>(HiveConstants.trackerBox).put(
        dayKey(DateTime.now()),
        {
          'date': DateTime.now().toIso8601String(),
          'prayers': {'subuh': true},
        },
      ),
    );
    await open(tester);
    expect(find.text('1/5 salat tertandai'), findsOneWidget);
    expect(find.text(start), findsNothing);
    expect(find.text('Semoga Allah mudahkan langkahmu.'), findsOneWidget);
  });

  testWidgets('the past day is named in English too', (tester) async {
    await open(tester, language: 'en');
    expect(find.text("Today's Worship Checklist"), findsOneWidget);
    expect(find.text("Today's Progress"), findsOneWidget);

    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();
    final yesterday = addCalendarDays(DateTime.now(), -1);
    expect(find.text('Worship Checklist'), findsOneWidget);
    expect(find.text("Yesterday's Progress"), findsOneWidget);
    expect(find.text("Today's Progress"), findsNothing);
    expect(
      find.text(
        'Tap the prayers that you prayed on '
        '${trackerLongDate(yesterday, isEnglish: true)}.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the button "Back to today" stands beside the date', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();

    Future<void> show(DateTime day, String language) => tester.pumpWidget(
      MaterialApp(
        theme: phoneTheme(AppTheme.lightTheme),
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: SolatifySpacing.md),
            child: TrackerDateSelector(
              today: DateUtils.dateOnly(DateTime.now()),
              selectedDate: day,
              onSelectDate: (_) {},
            ),
          ),
        ),
      ),
    );

    for (final (language, label) in [
      ('id', 'Ke hari ini'),
      ('en', 'Back to today'),
    ]) {
      // The longest names of days and months.
      for (var day = 20; day < 28; day++) {
        final date = DateTime(now.year, now.month == 9 ? 11 : 9, day);
        await show(date, language);
        await tester.pumpAndSettle();
        final isEnglish = language == 'en';
        final name = trackerLongDate(
          date,
          isEnglish: isEnglish,
          shortWeekday: isEnglish,
        );
        expect(
          tester.getCenter(find.text(label)).dy,
          moreOrLessEquals(tester.getCenter(find.text(name)).dy, epsilon: 1),
          reason: name,
        );
      }
    }

    expect(
      find.bySemanticsLabel(RegExp('Showing [A-Z][a-z]+day, ')),
      findsOneWidget,
      reason: 'the weekday is not shortened for screen readers',
    );

    final lastYear = DateTime(now.year - 1, 12, 24);
    await show(lastYear, 'id');
    await tester.pumpAndSettle();
    expect(
      find.text(trackerLongDate(lastYear, withYear: true)),
      findsOneWidget,
    );
  });
}
