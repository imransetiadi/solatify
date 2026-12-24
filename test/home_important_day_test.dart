import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/hijri_calendar/data/datasources/hijri_calendar_local_data_source.dart';
import 'package:solatify/features/hijri_calendar/presentation/widgets/upcoming_event_card.dart';
import 'package:solatify/features/home/presentation/screens/home_screen.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'support/contrast.dart';

/// Home announces the days with a fast, a prayer or nights to get ready for,
/// from three days before. Dates by the Umm al-Qura calendar.
void main() {
  tzdata.initializeTimeZones();
  late DateTime now;
  late Box<dynamic> settings;

  setUp(() async {
    await initializeDateFormatting();
    settings = await Hive.openBox<dynamic>(
      HiveService.settingsBoxName,
      bytes: Uint8List(0),
    );
    await Hive.openBox<dynamic>(
      HiveService.locationBoxName,
      bytes: Uint8List(0),
    );
    await Hive.openBox<dynamic>(
      HiveService.trackerBoxName,
      bytes: Uint8List(0),
    );
  });
  tearDown(Hive.close);

  Future<void> openHome(
    WidgetTester tester, {
    String language = 'id',
    ThemeData? theme,
    Size size = const Size(400, 2600),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: AppRoutes.hijriCalendar,
          builder: (_, _) => const Text('the calendar'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clockProvider.overrideWithValue(() => now)],
        child: MaterialApp.router(
          theme: theme ?? AppTheme.lightTheme,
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
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  List<String> cardTexts(WidgetTester tester) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.byType(UpcomingEventCard),
        matching: find.byType(Text),
      ),
    ))
      text.data!,
  ];

  test('the days with a worship to get ready for', () {
    final events = buildHijriEvents(DateTime(2026, 7));
    expect(
      {
        for (final event in events)
          if (event.hasWorship) (event.hijriMonth, event.hijriDay),
      },
      {(1, 9), (1, 10), (9, 1), (9, 20), (10, 1), (12, 9), (12, 10)},
    );
  });

  testWidgets('from three days before until the day itself', (tester) async {
    const ramadan = 'Bulan Ramadan';
    for (final (day, expected) in [
      (4, <String>[]),
      (5, [ramadan, '3 hari lagi, Senin, 8 Februari']),
      (7, [ramadan, 'Besok, Senin, 8 Februari']),
      (8, [ramadan, 'Hari ini, Senin, 8 Februari']),
      (9, <String>[]),
    ]) {
      now = DateTime(2027, 2, day, 9);
      await openHome(tester);
      expect(cardTexts(tester), expected, reason: '$day February');
    }
  });

  testWidgets('two days in a row take turns', (tester) async {
    now = DateTime(2027, 5, 15, 9);
    await openHome(tester, language: 'en');
    expect(cardTexts(tester), [
      'Day of Arafah (9 Dhu al-Hijjah)',
      'Today, Saturday, 15 May',
    ]);
    now = DateTime(2027, 5, 16, 9);
    await openHome(tester, language: 'en');
    expect(cardTexts(tester).last, 'Today, Sunday, 16 May');
  });

  testWidgets('from Maghrib on the day of tomorrow is next, if there is one', (
    tester,
  ) async {
    // Home shows the times of Jakarta; the clock of a test is on UTC.
    DateTime jakarta(int year, int month, int day, int hour, int minute) =>
        DateTime.utc(year, month, day, hour - 7, minute).toLocal();
    const arafah = 'Hari Arafah (9 Dzulhijjah)';
    for (final (time, expected) in [
      (jakarta(2027, 5, 15, 17, 30), [arafah, 'Hari ini, Sabtu, 15 Mei']),
      (
        jakarta(2027, 5, 15, 18, 30),
        ['Hari Raya Idul Adha', 'Besok, Minggu, 16 Mei'],
      ),
      // Not two days before.
      (jakarta(2027, 5, 14, 18, 30), [arafah, 'Besok, Sabtu, 15 Mei']),
      // The nights begin at this Maghrib.
      (
        jakarta(2027, 2, 27, 18, 30),
        ['10 Malam Terakhir Ramadan', 'Hari ini, Sabtu, 27 Februari'],
      ),
    ]) {
      now = time;
      await openHome(tester);
      expect(cardTexts(tester), expected, reason: '$time');
    }
  });

  testWidgets('no line for the days without a worship', (tester) async {
    // Isra and Miraj, 27 Rajab 1448.
    now = DateTime(2027, 1, 5, 9);
    await openHome(tester);
    expect(cardTexts(tester), isEmpty);
  });

  testWidgets("it follows the user's correction of the Hijri date", (
    tester,
  ) async {
    now = DateTime(2027, 2, 9, 9);
    await tester.runAsync(() => settings.put('hijri_day_adjustment', 1));
    await openHome(tester);
    expect(cardTexts(tester).last, 'Hari ini, Selasa, 9 Februari');
  });

  testWidgets('a tap opens the calendar', (tester) async {
    now = DateTime(2027, 2, 5, 9);
    final semantics = tester.ensureSemantics();
    await openHome(tester);
    expect(
      tester.getSemantics(find.text('Bulan Ramadan')),
      isSemantics(
        isButton: true,
        label: 'Bulan Ramadan\n3 hari lagi, Senin, 8 Februari',
      ),
    );
    await tester.tap(find.byType(UpcomingEventCard));
    await tester.pumpAndSettle();
    expect(find.text('the calendar'), findsOneWidget);
    semantics.dispose();
  });

  for (final (name, theme) in [
    ('light', AppTheme.lightTheme),
    ('dark', AppTheme.darkTheme),
  ]) {
    testWidgets('it can be read and fits the largest text, $name', (
      tester,
    ) async {
      now = DateTime(2027, 2, 24, 9);
      await openHome(tester, theme: theme);
      expect(cardTexts(tester).first, '10 Malam Terakhir Ramadan');
      expect(
        await faintTexts(tester, within: find.byType(UpcomingEventCard)),
        isEmpty,
      );
      await openHome(
        tester,
        theme: theme,
        size: const Size(320, 3600),
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
