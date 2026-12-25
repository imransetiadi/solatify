import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/entities/weekly_stats_entity.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_habit_section.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_habit_sheets.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_prayer_checklist.dart';

void main() {
  Future<void> open(WidgetTester tester, String language, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget habits({
    Map<String, int> progress = const {},
    Map<String, CustomHabitTarget> targets = const {},
  }) => TrackerHabitSection(
    habits: const {},
    habitProgress: progress,
    customHabits: targets.keys.toList(),
    customHabitTargets: targets,
    onToggleHabit: (_) {},
    onAddHabit: (_, _, _) {},
    onRenameHabit: (_, _) {},
    onDeleteHabit: (_) {},
    onUpdateHabitProgress: (_, _) {},
  );

  Widget prayers() => TrackerPrayerChecklist(
    today: DateTime(2026, 12, 24),
    log: PrayerLogEntity(date: DateTime(2026, 12, 22), prayers: const {}),
    onTogglePrayer: (_) {},
    onUpdateStatus: (_, _) {},
  );

  testWidgets('English tracker names prayers and habits in English', (
    tester,
  ) async {
    await open(tester, 'en', Column(children: [prayers(), habits()]));
    for (final name in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Tahajjud'), findsOneWidget);
    expect(find.text('Charity'), findsOneWidget);
    expect(find.text('Subuh'), findsNothing);
    expect(find.text('Sedekah'), findsNothing);
  });

  testWidgets('Indonesian tracker keeps its names', (tester) async {
    await open(tester, 'id', Column(children: [prayers(), habits()]));
    for (final name in ['Subuh', 'Isya', 'Tahajud', 'Puasa Sunnah']) {
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('more than the target of a habit is shown', (tester) async {
    await open(
      tester,
      'en',
      habits(
        progress: {'custom:Read': 7},
        targets: {'Read': const CustomHabitTarget(target: 5, unit: 'pages')},
      ),
    );
    // Otherwise the first two taps on the minus button seem to do nothing.
    expect(find.text('7/5 pages'), findsOneWidget);
    expect(find.bySemanticsLabel('Read, 7 of 5 pages, done'), findsOneWidget);
  });

  test('one day in English is not "1 days"', () {
    WeeklyStatsEntity week(int streak) => WeeklyStatsEntity(
      completionRates: const {},
      totalDone: 5,
      currentStreakDays: streak,
      isEnglish: true,
    );
    expect(week(1).shareSummaryText, contains('Streak: 1 day\n'));
    expect(week(2).shareSummaryText, contains('Streak: 2 days\n'));
    expect(week(0).shareSummaryText, contains('Streak: 0 days\n'));
  });

  test('habit templates follow the language and offer the same habits', () {
    final id = trackerHabitTemplates(isEnglish: false);
    final en = trackerHabitTemplates(isEnglish: true);
    expect(en.map((t) => t.target), id.map((t) => t.target));
    expect(en.map((t) => t.name), isNot(contains('Sedekah Harian')));
  });

  test('sources lose the Indonesian short forms in English only', () {
    const source = 'QS. Az-Zukhruf 13-14; HR. Abu Dawud 2602, Ibnu Majah 3285';
    expect(
      const AppLocalizations(Locale('en')).trSource(source),
      'Qur\'an, Az-Zukhruf 13-14; Abu Dawud 2602, Ibn Majah 3285',
    );
    expect(const AppLocalizations(Locale('id')).trSource(source), source);
  });
}
