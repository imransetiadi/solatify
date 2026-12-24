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
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/hijri_calendar/domain/services/voluntary_fast.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/entities/weekly_stats_entity.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

/// On some days one does not fast of one's own accord. The tracker offers the
/// voluntary fast on the others only, as its reminder does.
void main() {
  // Umm al-Qura: Ramadan 1447 is 18 February to 19 March 2026, Eid al-Adha
  // 27 May.
  final ramadan = DateTime(2026, 2, 20);
  final eid = DateTime(2026, 3, 20);
  final shawwal = DateTime(2026, 3, 21);

  test('not in Ramadan, on the two Eids or on the days of Tashriq', () {
    List<DateTime> without(DateTime from, int days, [HijriCorrection? hijri]) =>
        [
          for (var i = 0; i < days; i++)
            if (DateTime(from.year, from.month, from.day + i) case final day
                when !isForVoluntaryFast(
                  day,
                  hijri: hijri ?? const HijriCorrection(),
                ))
              day,
        ];
    final spring = without(DateTime(2026, 2, 1), 60);
    expect(spring, hasLength(31));
    expect(spring.first, DateTime(2026, 2, 18));
    expect(spring.last, eid);
    // Arafah, 26 May, is a day for it.
    expect(without(DateTime(2026, 5, 1), 60), [
      for (var day = 27; day <= 30; day++) DateTime(2026, 5, day),
    ]);
    // A Ramadan that the user says had 29 days.
    expect(
      without(
        DateTime(2026, 2, 1),
        60,
        const HijriCorrection(ramadanLengths: {1447: 29}),
      ).last,
      DateTime(2026, 3, 19),
    );
  });

  test('such a day can be a full one without it', () {
    PrayerLogEntity log({required bool fasted}) => PrayerLogEntity(
      date: ramadan,
      prayers: {for (final key in PrayerLogEntity.prayerKeys) key: true},
      habits: {
        for (final key in PrayerLogEntity.habitKeys)
          key: key != PrayerLogEntity.voluntaryFastKey || fasted,
      },
    );
    double progress(PrayerLogEntity? log, {required bool offered}) =>
        TrackerHeatmapDayEntity.of(
          ramadan,
          log,
          hasVoluntaryFast: offered,
        ).progress;
    expect(progress(log(fasted: false), offered: true), closeTo(10 / 11, 1e-9));
    expect(progress(log(fasted: false), offered: false), 1);
    // Ticked before the app knew better: still no more than a full day.
    expect(progress(log(fasted: true), offered: false), 1);
    expect(progress(null, offered: false), 0);
  });

  group('in the tracker', () {
    setUp(() async {
      await initializeDateFormatting();
      for (final name in [
        HiveConstants.settingsBox,
        HiveConstants.trackerBox,
        HiveConstants.locationBox,
      ]) {
        await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
      }
    });
    tearDown(Hive.close);

    Future<void> open(WidgetTester tester, DateTime day) async {
      tester.view.physicalSize = const Size(400, 5000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              trackerSelectedDateProvider.overrideWith(
                (ref) => TrackerDayNotifier()..show(day),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              locale: const Locale('id'),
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
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TrackerScreen)),
        );
        await container.read(trackerProvider.notifier).loadLogForDate(day);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('it is there on an ordinary day only', (tester) async {
      await open(tester, shawwal);
      expect(find.text('Puasa Sunnah'), findsOneWidget);
      expect(find.text('0/6 habit selesai untuk tanggal ini.'), findsOneWidget);
      for (final day in [ramadan, eid]) {
        await open(tester, day);
        expect(find.text('Tahajud'), findsOneWidget);
        expect(find.text('Puasa Sunnah'), findsNothing, reason: '$day');
        expect(
          find.text('0/5 habit selesai untuk tanggal ini.'),
          findsOneWidget,
        );
      }
    });

    testWidgets('one that was ticked before can be taken back', (tester) async {
      await tester.runAsync(
        () => Hive.box<dynamic>(HiveConstants.trackerBox).put(dayKey(ramadan), {
          'date': ramadan.toIso8601String(),
          'prayers': {'subuh': true},
          'habits': {'puasa_sunnah': true},
        }),
      );
      await open(tester, ramadan);
      expect(find.text('Puasa Sunnah'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('Puasa Sunnah'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.text('Puasa Sunnah'), findsNothing);
    });
  });
}
