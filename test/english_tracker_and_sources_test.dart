import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/localization/islamic_content_localizer.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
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

  Widget habits() => TrackerHabitSection(
    habits: const {},
    habitProgress: const {},
    customHabits: const [],
    customHabitTargets: const {},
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
