import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/features/tracker/data/models/prayer_log_dto.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/entities/weekly_stats_entity.dart';
import 'package:solatify/features/tracker/domain/repositories/tracker_repository.dart';
import 'package:solatify/features/tracker/domain/usecases/get_weekly_stats.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';

class MockTrackerRepository implements TrackerRepository {
  List<PrayerLogEntity> mockLogs = [];
  DateTime? requestedDate;

  @override
  Future<PrayerLogEntity> getLogByDate(DateTime date) async {
    requestedDate = date;
    return mockLogs.first;
  }

  @override
  Future<List<PrayerLogEntity>> getWeeklyLogs(DateTime endDate) async =>
      mockLogs;

  @override
  Future<void> updatePrayerStatusDetail(
    DateTime date,
    String prayerKey,
    PrayerStatus status,
  ) async {}

  @override
  Future<void> updateHabitStatus(
    DateTime date,
    String habitKey,
    bool isDone,
  ) async {}

  @override
  Future<void> updateHabitProgress(
    DateTime date,
    String habitKey,
    int progress, {
    int? target,
  }) async {}

  @override
  Future<List<PrayerLogEntity>> getLogsBack(DateTime endDate, int days) async {
    final end = DateTime.utc(endDate.year, endDate.month, endDate.day);
    return [
      for (final log in mockLogs)
        if (end
                .difference(
                  DateTime.utc(log.date.year, log.date.month, log.date.day),
                )
                .inDays
            case >= 0 && final ago when ago < days)
          log,
    ];
  }

  @override
  Future<DateTime?> getFirstDate() async => mockLogs.isEmpty
      ? null
      : mockLogs.map((log) => log.date).reduce((a, b) => a.isBefore(b) ? a : b);

  @override
  Stream<void> get changes => const Stream.empty();

  final renamed = <(String, String)>[];

  @override
  Future<void> renameHabitKey(String oldKey, String newKey) async =>
      renamed.add((oldKey, newKey));

  /// When set, every save throws (simulates a failed Hive write).
  bool failWrites = false;

  @override
  Future<void> updatePrayerStatus(
    DateTime date,
    String prayerKey,
    bool isDone,
  ) async {
    if (failWrites) throw Exception('disk full');
  }
}

void main() {
  group('GetWeeklyStats UseCase Tests', () {
    late MockTrackerRepository repository;
    late GetWeeklyStats useCase;

    setUp(() {
      repository = MockTrackerRepository();
      useCase = GetWeeklyStats(repository);
    });

    test('should calculate correct weekly statistics', () async {
      repository.mockLogs = [
        PrayerLogEntity(
          date: DateTime.now(),
          prayers: {'subuh': true, 'dzuhur': true},
        ),
        PrayerLogEntity(
          date: DateTime.now().subtract(const Duration(days: 1)),
          prayers: {'subuh': true, 'dzuhur': false},
        ),
      ];

      final stats = await useCase.execute(DateTime.now());

      expect(stats.completionRates['subuh'], 100.0);
      expect(stats.completionRates['dzuhur'], 50.0);
      expect(stats.totalDone, 3);
      expect(stats.statusCounts[PrayerStatus.onTime], 3);
      expect(stats.statusCounts[PrayerStatus.late], 0);
    });

    test('days without a log count as missed in weekly rates', () async {
      final today = DateTime(2026, 6, 18);
      repository.mockLogs = [
        PrayerLogEntity(
          date: today.subtract(const Duration(days: 3)),
          prayers: {'subuh': true},
        ),
        PrayerLogEntity(date: today, prayers: {'subuh': true}),
      ];

      final stats = await useCase.execute(today);

      // 4 days since tracking started, Subuh done on 2 of them.
      expect(stats.completionRates['subuh'], 50.0);
    });

    test('empty days count for who began before this week', () async {
      const all = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];
      final today = DateTime(2026, 6, 18, 22);
      PrayerLogEntity prayed(int daysAgo) => PrayerLogEntity(
        date: DateTime(2026, 6, 18 - daysAgo),
        prayers: {for (final prayer in all) prayer: true},
      );
      final lastThreeDays = [for (var i = 0; i < 3; i++) prayed(i)];

      repository.mockLogs = lastThreeDays;
      final isNew = await useCase.execute(today);
      expect(isNew.completionRates.values, everyElement(100));
      expect(isNew.averagePerDay, 5);

      // The same three days after a journey without a tick.
      repository.mockLogs = [...lastThreeDays, prayed(9)];
      final isBack = await useCase.execute(today);
      expect(
        isBack.completionRates.values,
        everyElement(closeTo(300 / 7, 0.001)),
      );
      expect(isBack.averagePerDay, closeTo(15 / 7, 0.001));
      expect(isBack.strongestItemLabel, isNot('Semua salat'));
      expect(isBack.smartInsightAction, isNot(contains('Sampai kemarin')));
    });

    group('today is in progress:', () {
      final today = DateTime(2026, 6, 18, 10);
      const all = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];
      PrayerLogEntity prayed(int daysAgo, List<String> prayers) =>
          PrayerLogEntity(
            date: DateTime(2026, 6, 18 - daysAgo),
            prayers: {for (final prayer in prayers) prayer: true},
          );
      bool onlySubuh(String prayer) => prayer == 'subuh';

      test('prayers that have not begun are not missed', () async {
        repository.mockLogs = [
          prayed(0, ['subuh']),
          for (var i = 1; i < 7; i++) prayed(i, all),
        ];

        final stats = await useCase.execute(today, hasBegun: onlySubuh);

        expect(stats.completionRates.values, everyElement(100));
        expect(stats.averagePerDay, 5);
        expect(stats.strongestItemLabel, 'Semua salat');
        expect(stats.weakestItemLabel, isNull);
        expect(stats.smartInsightAction, contains('Sampai kemarin'));
        expect(stats.shareSummaryText, isNot(contains('Perlu fokus')));
      });

      test('a missed one of the days before is named', () async {
        repository.mockLogs = [
          prayed(1, ['subuh', 'dzuhur', 'magrib', 'isya']),
          for (var i = 2; i < 5; i++) prayed(i, all),
        ];

        final stats = await useCase.execute(today, hasBegun: onlySubuh);

        expect(stats.completionRates['ashar'], 75);
        expect(stats.completionRates['isya'], 100);
        expect(stats.weakestItemLabel, 'Ashar');
        expect(stats.smartInsightAction, contains('kuatkan Ashar'));
        // 19 of the 21 that have begun: Subuh of today is not ticked yet.
        expect(stats.averagePerDay, closeTo(19 / 21 * 5, 0.001));
      });

      test('on the first day nothing is called complete', () async {
        repository.mockLogs = [
          prayed(0, ['subuh']),
        ];

        final stats = await useCase.execute(
          DateTime(2026, 6, 18, 22),
          isEnglish: true,
        );

        expect(stats.averagePerDay, 1);
        expect(stats.strongestItemLabel, 'Fajr');
        expect(stats.weakestItemLabel, isNull);
        expect(stats.smartInsightAction, contains('Pick one light practice'));
      });
    });

    test('logs older than 7 days only feed the heatmap and streak', () async {
      final today = DateTime(2026, 6, 18);
      repository.mockLogs = [
        PrayerLogEntity(
          date: today.subtract(const Duration(days: 10)),
          prayers: {'subuh': true},
        ),
      ];

      final stats = await useCase.execute(today);

      expect(stats.totalDone, 0);
      expect(stats.completionRates['subuh'], 0.0);
      expect(stats.heatmap[10].progress, greaterThan(0));
    });

    test('streak counts from yesterday while today is incomplete', () async {
      final today = DateTime(2026, 6, 18);
      PrayerLogEntity fullDay(int daysAgo) => PrayerLogEntity(
        date: today.subtract(Duration(days: daysAgo)),
        prayers: {'subuh': true, 'dzuhur': true, 'ashar': true},
      );
      repository.mockLogs = [
        PrayerLogEntity(date: today, prayers: {'subuh': true}),
        fullDay(1),
        fullDay(2),
        fullDay(3),
      ];

      final stats = await useCase.execute(today);

      expect(stats.currentStreakDays, 3);
    });

    test('streak can exceed 7 days', () async {
      final today = DateTime(2026, 6, 18);
      repository.mockLogs = [
        for (var i = 0; i < 10; i++)
          PrayerLogEntity(
            date: today.subtract(Duration(days: i)),
            prayers: {'subuh': true, 'dzuhur': true, 'ashar': true},
          ),
      ];

      final stats = await useCase.execute(today);

      expect(stats.currentStreakDays, 10);
    });

    test('streak is not capped at two weeks', () async {
      final today = DateTime(2026, 6, 18);
      repository.mockLogs = [
        for (var i = 0; i < 60; i++)
          PrayerLogEntity(
            date: DateTime(today.year, today.month, today.day - i),
            prayers: {'subuh': true, 'dzuhur': true, 'ashar': true},
          ),
      ];

      final stats = await useCase.execute(today);

      expect(stats.currentStreakDays, 60);
    });

    test('streak goes on after a year, and past excused days', () async {
      // Two years and more, with six excused days every second month: these
      // used to push the oldest days out of the year that was counted.
      final today = DateTime(2026, 12, 23);
      bool excused(DateTime day) =>
          day.month.isEven && day.day >= 3 && day.day <= 8;
      final days = [
        for (var i = 0; i < 800; i++)
          DateTime(today.year, today.month, today.day - i),
      ];
      repository.mockLogs = [
        for (final day in days)
          if (!excused(day))
            PrayerLogEntity(
              date: day,
              // Today is not complete yet.
              prayers: {'subuh': true, 'dzuhur': day != today, 'ashar': true},
            ),
      ];

      final stats = await useCase.execute(today, isExcused: excused);
      expect(stats.currentStreakDays, repository.mockLogs.length - 1);

      // Never a day less from one day to the next.
      var before = 0;
      for (final day in days.take(60).toList().reversed) {
        final streak = (await useCase.execute(
          day,
          isExcused: excused,
        )).currentStreakDays;
        expect(streak, greaterThanOrEqualTo(before), reason: '$day');
        before = streak;
      }
    });

    test('insights and share text follow the app language', () async {
      final today = DateTime(2026, 6, 18);
      repository.mockLogs = [
        PrayerLogEntity(
          date: today,
          prayers: {'subuh': true, 'dzuhur': true, 'ashar': true},
        ),
      ];

      final stats = await useCase.execute(today, isEnglish: true);

      expect(stats.bestDayLabel, 'Today');
      expect(stats.smartInsightMessage, contains('1-day streak'));
      expect(stats.shareSummaryText, startsWith('Weekly Worship Progress'));
      expect(stats.shareSummaryText, isNot(contains('hari')));
    });

    test('should calculate weekly status counts', () async {
      repository.mockLogs = [
        PrayerLogEntity(
          date: DateTime.now(),
          prayers: {'subuh': true, 'dzuhur': true, 'ashar': true},
          prayerStatuses: {
            'subuh': PrayerStatus.onTime,
            'dzuhur': PrayerStatus.late,
            'ashar': PrayerStatus.qadha,
          },
        ),
      ];

      final stats = await useCase.execute(DateTime.now());

      expect(stats.statusCounts[PrayerStatus.onTime], 1);
      expect(stats.statusCounts[PrayerStatus.late], 1);
      expect(stats.statusCounts[PrayerStatus.qadha], 1);
    });

    test(
      'should build 14-day heatmap progress from prayers and habits',
      () async {
        final today = DateTime(2026, 6, 18);
        repository.mockLogs = [
          PrayerLogEntity(
            date: today,
            prayers: {
              'subuh': true,
              'dzuhur': true,
              'ashar': true,
              'magrib': true,
              'isya': true,
            },
            habits: {
              'tahajud': true,
              'dhuha': true,
              'shalawat': true,
              'sedekah': true,
              'puasa_sunnah': true,
              'murojaah': true,
            },
          ),
          PrayerLogEntity(
            date: today.subtract(const Duration(days: 1)),
            prayers: {'subuh': true},
            habits: {'dhuha': true},
          ),
        ];

        final stats = await useCase.execute(today);

        expect(stats.heatmap.length, 14);
        expect(stats.heatmap.first.progress, 1.0);
        expect(stats.heatmap[1].progress, closeTo(2 / 11, 0.001));
        expect(
          stats.heatmap.last.date,
          today.subtract(const Duration(days: 13)),
        );
      },
    );

    test('should calculate streak and actionable smart insights', () async {
      final today = DateTime(2026, 6, 18);
      repository.mockLogs = [
        PrayerLogEntity(
          date: today,
          prayers: {
            'subuh': true,
            'dzuhur': true,
            'ashar': true,
            'magrib': true,
            'isya': true,
          },
          habits: {'dhuha': true, 'shalawat': true},
        ),
        PrayerLogEntity(
          date: today.subtract(const Duration(days: 1)),
          prayers: {
            'subuh': true,
            'dzuhur': true,
            'ashar': true,
            'magrib': true,
            'isya': true,
          },
          habits: {'dhuha': true},
        ),
        PrayerLogEntity(
          date: today.subtract(const Duration(days: 2)),
          prayers: {'subuh': true, 'dzuhur': true, 'magrib': true},
          habits: {'dhuha': true},
        ),
        PrayerLogEntity(
          date: today.subtract(const Duration(days: 3)),
          prayers: {'subuh': true},
        ),
      ];

      final stats = await useCase.execute(today);

      expect(stats.currentStreakDays, 3);
      expect(stats.bestDayLabel, 'Hari ini');
      expect(stats.strongestItemLabel, 'Subuh');
      expect(stats.weakestItemLabel, 'Isya');
      expect(stats.smartInsightMessage, contains('streak 3 hari'));
      expect(stats.smartInsightAction, contains('Isya'));
    });

    test(
      'should show motivational empty insight when no tracker data exists',
      () async {
        repository.mockLogs = const [];

        final stats = await useCase.execute(DateTime(2026, 6, 18));

        expect(stats.currentStreakDays, 0);
        expect(stats.bestDayLabel, 'Belum ada data');
        expect(stats.strongestItemLabel, 'Mulai hari ini');
        expect(stats.weakestItemLabel, 'Pilih satu ibadah');
        expect(
          stats.smartInsightMessage,
          contains('Mulai dari satu checklist'),
        );
      },
    );

    test('should build a shareable weekly progress summary', () async {
      const stats = WeeklyStatsEntity(
        completionRates: {},
        totalDone: 18,
        currentStreakDays: 4,
        bestDayLabel: 'Hari ini',
        strongestItemLabel: 'Subuh',
        weakestItemLabel: 'Isya',
        smartInsightMessage: 'MasyaAllah, kamu sedang menjaga streak 4 hari.',
        smartInsightAction: 'Fokus kecil berikutnya: kuatkan Isya.',
      );

      final summary = stats.shareSummaryText;

      expect(summary, contains('Progress Ibadah Mingguan'));
      expect(summary, contains('Total salat: 18'));
      expect(summary, contains('Streak: 4 hari'));
      expect(summary, contains('Hari terbaik: Hari ini'));
      expect(summary, contains('Terkuat: Subuh'));
      expect(summary, contains('Perlu fokus: Isya'));
      expect(summary, contains('Dibuat dengan Solatify'));
    });
  });

  group('PrayerLogEntity status migration', () {
    test('checked boolean prayers default to on time status', () {
      final log = PrayerLogEntity(
        date: DateTime.now(),
        prayers: {'subuh': true, 'dzuhur': false},
      );

      expect(log.isPrayerDone('subuh'), isTrue);
      expect(log.getPrayerStatus('subuh'), PrayerStatus.onTime);
      expect(log.getPrayerStatus('dzuhur'), isNull);
    });

    test('custom habits default to empty and can be toggled', () {
      final log = PrayerLogEntity(date: DateTime.now(), prayers: const {});

      final updated = log.copyWithHabit('dhuha', true);

      expect(log.habits, isEmpty);
      expect(updated.isHabitDone('dhuha'), isTrue);
      expect(
        updated.copyWithHabit('dhuha', false).isHabitDone('dhuha'),
        isFalse,
      );
    });

    test('DTO reads legacy boolean and persists status details', () {
      final log = PrayerLogDto.fromJson({
        'date': DateTime(2026, 6, 18).toIso8601String(),
        'prayers': {'subuh': true, 'dzuhur': false},
      });

      final updated = log.copyWithStatus('subuh', PrayerStatus.late);
      final json = PrayerLogDto.fromEntity(updated).toJson();

      expect(log.getPrayerStatus('subuh'), PrayerStatus.onTime);
      expect(json['prayerStatuses']['subuh'], 'late');
    });

    test('DTO reads missing habits as empty and persists habit statuses', () {
      final log = PrayerLogDto.fromJson({
        'date': DateTime(2026, 6, 18).toIso8601String(),
        'prayers': {'subuh': true},
      });

      final updated = PrayerLogDto.fromEntity(
        log.copyWithHabit('tahajud', true),
      );
      final json = updated.toJson();

      expect(log.habits, isEmpty);
      expect(json['habits']['tahajud'], isTrue);
    });

    test('habit progress defaults to zero and can be incremented', () {
      final log = PrayerLogEntity(date: DateTime.now(), prayers: const {});

      final updated = log.copyWithHabitProgress('custom:100 Shalawat', 25);

      expect(log.getHabitProgress('custom:100 Shalawat'), 0);
      expect(updated.getHabitProgress('custom:100 Shalawat'), 25);
    });

    test('a habit with a target is done only when the target is reached', () {
      final log = PrayerLogEntity(date: DateTime.now(), prayers: const {});

      final partial = log.copyWithHabitProgress(
        'custom:Tilawah',
        1,
        target: 10,
      );
      final complete = log.copyWithHabitProgress(
        'custom:Tilawah',
        10,
        target: 10,
      );

      expect(partial.isHabitDone('custom:Tilawah'), isFalse);
      expect(complete.isHabitDone('custom:Tilawah'), isTrue);
    });
  });

  group('TrackerNotifier saving', () {
    test('a failed save keeps the checklist and reports the failure', () async {
      final failures = <Object>[];
      final reports = HiveService.saveFailures.listen(failures.add);
      addTearDown(reports.cancel);
      final repository = MockTrackerRepository()
        ..mockLogs = [
          PrayerLogEntity(date: DateTime(2026, 6, 18), prayers: const {}),
        ]
        ..failWrites = true;
      final notifier = TrackerNotifier(repository);
      await Future<void>.delayed(Duration.zero);

      await notifier.togglePrayer('subuh');
      await pumpEventQueue();

      expect(notifier.state.hasError, isFalse);
      expect(notifier.state.value!.isPrayerDone('subuh'), isFalse);
      expect(failures, hasLength(1));
      notifier.dispose();
    });
  });

  group('TrackerNotifier selected date', () {
    test('loads tracker log for selected history date', () async {
      final repository = MockTrackerRepository()
        ..mockLogs = [
          PrayerLogEntity(
            date: DateTime(2026, 6, 17),
            prayers: {'subuh': true},
          ),
        ];
      final notifier = TrackerNotifier(repository);
      final selectedDate = DateTime(2026, 6, 17);

      await notifier.loadLogForDate(selectedDate);

      expect(repository.requestedDate, selectedDate);
      expect(notifier.state, isA<AsyncData<PrayerLogEntity>>());
      expect(notifier.state.value?.date, selectedDate);
    });
  });

  group('Custom habit list', () {
    test('adds trimmed custom habit names once', () async {
      final notifier = CustomHabitNotifier(const []);

      notifier.addHabit(' Baca Al-Kahfi ');
      notifier.addHabit('Baca Al-Kahfi');

      expect(notifier.state, ['Baca Al-Kahfi']);
    });

    test('renames custom habit when new name is valid and unique', () async {
      final notifier = CustomHabitNotifier(const ['Baca Al-Kahfi']);

      notifier.renameHabit('Baca Al-Kahfi', ' Infak Jumat ');

      expect(notifier.state, ['Infak Jumat']);
    });

    test('deletes custom habit by name', () async {
      final notifier = CustomHabitNotifier(const [
        'Baca Al-Kahfi',
        'Infak Jumat',
      ]);

      notifier.deleteHabit('Baca Al-Kahfi');

      expect(notifier.state, ['Infak Jumat']);
    });

    test('stores optional target metadata for new custom habit', () async {
      final notifier = CustomHabitTargetNotifier(const {});

      notifier.setTarget('100 Shalawat', target: 100, unit: 'kali');

      expect(notifier.state['100 Shalawat']?.target, 100);
      expect(notifier.state['100 Shalawat']?.unit, 'kali');
    });
  });
}
