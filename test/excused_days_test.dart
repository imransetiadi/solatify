import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';
import 'package:solatify/features/tracker/domain/entities/excused_days.dart';
import 'package:solatify/features/tracker/domain/entities/fasting_log.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/repositories/tracker_repository.dart';
import 'package:solatify/features/tracker/domain/usecases/get_weekly_stats.dart';
import 'package:solatify/features/tracker/presentation/providers/excused_days_provider.dart';
import 'package:solatify/features/tracker/presentation/providers/fasting_provider.dart';
import 'package:solatify/features/tracker/presentation/screens/tracker_screen.dart';

class _Logs implements TrackerRepository {
  _Logs(this.logs);

  final List<PrayerLogEntity> logs;

  @override
  Future<List<PrayerLogEntity>> getWeeklyLogs(DateTime endDate) async => logs;

  @override
  Future<List<PrayerLogEntity>> getLogsBack(DateTime end, int days) async =>
      logs;

  @override
  Future<DateTime?> getFirstDate() async => logs.first.date;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  DateTime feb(int day) => DateTime(2027, 2, day);

  group('a period', () {
    test('goes on day by day until it is finished', () {
      var days = const ExcusedDays(
        enabled: true,
      ).start(feb(3), ongoing: true, today: feb(3));
      expect(days.contains(feb(3)), isTrue);
      expect(days.contains(feb(4)), isFalse);

      // The app is opened again three days later.
      days = days.caughtUp(DateTime(2027, 2, 6, 21));
      expect(
        [for (var d = 2; d < 8; d++) days.contains(feb(d))],
        [false, true, true, true, true, false],
      );
      expect(days.firstDayOf(feb(6)), feb(3));

      // She only says on the 6th that the 5th was the last day.
      days = days.finishOn(feb(5));
      expect(days.contains(feb(5)), isTrue);
      expect(days.contains(feb(6)), isFalse);
      expect(days.caughtUp(feb(9)).contains(feb(9)), isFalse);
    });

    test('can be marked from an earlier day', () {
      final days = const ExcusedDays().start(
        feb(3),
        ongoing: true,
        today: feb(6),
      );
      expect(days.days, hasLength(4));
      expect(days.isPartOfOngoing(feb(3)), isTrue);
      expect(days.isPartOfOngoing(feb(2)), isFalse);
    });

    test('of an earlier month is not touched by the one going on', () {
      final days = const ExcusedDays()
          .start(DateTime(2027, 1, 10), ongoing: false, today: feb(6))
          .start(feb(5), ongoing: true, today: feb(6));
      expect(days.isPartOfOngoing(DateTime(2027, 1, 10)), isFalse);
      expect(days.finishOn(feb(5)).days, {'2027-01-10', '2027-02-05'});
    });

    test('one day can be taken out, the newest one ends it', () {
      final days = const ExcusedDays().start(
        feb(3),
        ongoing: true,
        today: feb(6),
      );
      final corrected = days.without(feb(4));
      expect(corrected.isOngoing, isTrue);
      expect(corrected.caughtUp(feb(7)).days, {
        '2027-02-03',
        '2027-02-05',
        '2027-02-06',
        '2027-02-07',
      });
      final ended = days.without(feb(6)).caughtUp(feb(8));
      expect(ended.days, hasLength(3));
    });

    test('ends when the setting is turned off; past days stay', () {
      final days = const ExcusedDays(enabled: true)
          .start(feb(3), ongoing: true, today: feb(4))
          .withEnabled(false)
          .caughtUp(feb(8));
      expect(days.days, hasLength(2));
      expect(days.enabled, isFalse);
    });

    test('is saved, and damaged data does not break it', () {
      final days = const ExcusedDays(
        enabled: true,
      ).start(feb(3), ongoing: true, today: feb(4));
      final read = ExcusedDays.fromJson(days.toJson());
      expect(read.enabled, isTrue);
      expect(read.days, days.days);
      expect(read.markedUntil, feb(4));

      expect(ExcusedDays.fromJson('x').days, isEmpty);
      final odd = ExcusedDays.fromJson({
        'days': [1, 'x', '2027-02-03'],
        'markedUntil': 'y',
      });
      expect(odd.days, {'2027-02-03'});
      expect(odd.isOngoing, isFalse);
    });
  });

  group('statistics', () {
    const keys = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];
    PrayerLogEntity prayed(int day, [int count = 5]) => PrayerLogEntity(
      date: feb(day),
      prayers: {for (final (i, key) in keys.indexed) key: i < count},
    );

    test('the streak passes over the days, without counting them', () async {
      final useCase = GetWeeklyStats(
        _Logs([prayed(1), prayed(2), prayed(3), prayed(8), prayed(9)]),
      );
      bool excused(DateTime date) => date.day >= 4 && date.day <= 7;

      expect((await useCase.execute(feb(9))).currentStreakDays, 2);
      final stats = await useCase.execute(feb(9), isExcused: excused);
      expect(stats.currentStreakDays, 5);
      // The week of 3 to 9 February has three days that count, all complete.
      expect(stats.completionRates.values, everyElement(100));
      expect(stats.heatmap.where((day) => !day.counts), hasLength(4));
      expect(stats.shareSummaryText.toLowerCase(), isNot(contains('haid')));
    });

    test('on the first day only the prayers she did pray count', () async {
      final stats = await GetWeeklyStats(
        _Logs([prayed(8), prayed(9, 2)]),
      ).execute(feb(9), isExcused: (date) => date.day == 9);
      expect(stats.completionRates.values, everyElement(100));
      expect(stats.totalDone, 7);
      expect(stats.currentStreakDays, 1);
    });

    test('a whole week without prayers has no rates and keeps the '
        'streak', () async {
      final stats = await GetWeeklyStats(
        _Logs([prayed(1), prayed(2)]),
      ).execute(feb(10), isEnglish: true, isExcused: (date) => date.day >= 3);
      expect(stats.currentStreakDays, 2);
      expect(stats.smartInsightMessage, contains('2-day streak'));
      expect(stats.smartInsightAction, isNot(contains('strengthen')));
    });
  });

  group('in the app', () {
    late Directory tempDir;
    final today = DateUtils.dateOnly(DateTime.now());

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('excused_days_test');
      Hive.init(tempDir.path);
      for (final name in BackupService.boxNames) {
        await Hive.openBox<dynamic>(name);
      }
      await Hive.box<dynamic>('settings').put('language', 'id');
    });

    tearDown(() async {
      await Hive.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('Ramadan days go into the fasting log and come out again', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final fasting = container.read(fastingProvider.notifier);
      // 1 Ramadan 1448 is 8 February 2027; she fasted the 9th.
      await fasting.setDay(feb(9), const FastDay(fasted: true));
      final notifier = container.read(excusedDaysProvider.notifier);
      const none = ExcusedDays(enabled: true);
      await notifier.save(none);
      final marked = none.start(feb(6), ongoing: true, today: feb(11));
      await notifier.save(marked);

      var log = container.read(fastingProvider);
      expect(log.dayAt(feb(7)), isNull);
      expect(log.dayAt(feb(8))!.reason, MissedFastReason.menstruation);
      expect(log.dayAt(feb(9))!.fasted, isTrue);
      expect(log.owed, 3);

      // An answer she changed herself is hers.
      await fasting.setDay(
        feb(10),
        const FastDay(fasted: false, reason: MissedFastReason.illness),
      );
      await notifier.save(none);
      log = container.read(fastingProvider);
      expect(log.dayAt(feb(8)), isNull);
      expect(log.dayAt(feb(9))!.fasted, isTrue);
      expect(log.dayAt(feb(10))!.reason, MissedFastReason.illness);
      expect(log.owed, 1);
    });

    test('new days are marked when the app is opened, also after a '
        'restore', () async {
      final started = DateTime(today.year, today.month, today.day - 2);
      await Hive.box<dynamic>('settings').put(
        ExcusedDaysNotifier.storageKey,
        const ExcusedDays(
          enabled: true,
        ).start(started, ongoing: true, today: started).toJson(),
      );
      final backup = await const BackupService().export();

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(excusedDaysProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(excusedDaysProvider).days, hasLength(3));
      expect(container.read(excusedDaysProvider).contains(today), isTrue);

      await container
          .read(excusedDaysProvider.notifier)
          .save(const ExcusedDays());
      await const BackupService().restore(backup);
      refreshRestoredData(container.invalidate);
      container.read(excusedDaysProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(excusedDaysProvider).days, hasLength(3));
    });

    Future<void> pumpTracker(WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              locale: Locale('id'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: TrackerScreen(),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
    }

    /// Changes are written to a real file, outside the fake clock.
    Future<void> tap(WidgetTester tester, String label) async {
      await tester.runAsync(() async {
        await tester.tap(find.text(label));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
    }

    testWidgets('nobody sees it before turning it on', (tester) async {
      await pumpTracker(tester);
      expect(find.text('Subuh'), findsOneWidget);
      expect(find.text('Haid atau nifas'), findsNothing);
    });

    testWidgets('mark, finish, undo and remove', (tester) async {
      await tester.runAsync(
        () => Hive.box<dynamic>('settings').put(
          ExcusedDaysNotifier.storageKey,
          const ExcusedDays(enabled: true).toJson(),
        ),
      );
      await pumpTracker(tester);
      await tap(tester, 'Haid atau nifas');
      await tap(tester, 'Mulai hari ini, sampai saya tandai selesai');

      expect(find.text('Tidak dihitung'), findsOneWidget);
      expect(find.textContaining('sejak ${today.day}/'), findsOneWidget);
      expect(find.text('0/5 salat tertandai'), findsNothing);
      expect(find.text('–'), findsOneWidget);
      expect(find.text('Subuh'), findsNothing);

      // On the last day the prayers are there again, but nothing is missed.
      await tap(tester, 'Ini hari terakhirnya');
      expect(find.text('Subuh'), findsOneWidget);
      expect(find.text('Tidak dihitung'), findsOneWidget);
      await tap(tester, 'Urungkan');
      expect(find.text('Subuh'), findsNothing);

      await tap(tester, 'Hapus tanda');
      expect(find.text('Tidak dihitung'), findsNothing);
      expect(find.text('Haid atau nifas'), findsOneWidget);
      expect(find.text('Urungkan'), findsOneWidget);
      // A new mark ends the offer to bring the old one back.
      await tap(tester, 'Haid atau nifas');
      expect(find.text('Urungkan'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    });
  });
}
