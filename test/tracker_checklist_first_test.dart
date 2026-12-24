import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_constants.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_heatmap_card.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_prayer_checklist.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_ui_helpers.dart';

import 'support/cut_texts.dart';
import 'support/spoken.dart';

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

  Future<void> open(WidgetTester tester, {String language = 'id'}) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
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

    await tester.tap(find.text('Yesterday'));
    await tester.pumpAndSettle();
    final yesterday = addCalendarDays(DateTime.now(), -1);
    expect(find.text('Worship Checklist'), findsOneWidget);
    expect(
      find.text(
        'Tap the prayers that you prayed on '
        '${trackerLongDate(yesterday, isEnglish: true)}.',
      ),
      findsOneWidget,
    );
  });
}
