import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/navigation/app_routes.dart';
import 'package:solatify/core/navigation/router.dart';
import 'package:solatify/core/services/today_provider.dart';
import 'package:solatify/core/theme/theme.dart';
import 'package:solatify/features/tracker/data/models/prayer_log_dto.dart';
import 'package:solatify/features/tracker/domain/entities/prayer_log_entity.dart';
import 'package:solatify/features/tracker/domain/services/day_key.dart';
import 'package:solatify/features/tracker/presentation/providers/tracker_provider.dart';
import 'package:solatify/features/tracker/presentation/widgets/tracker_insight_card.dart';
import 'package:solatify/main.dart';

/// The card after Subuh: six complete days, and only Subuh has begun.
void main() {
  const prayers = ['subuh', 'dzuhur', 'ashar', 'magrib', 'isya'];

  setUp(() async {
    await initializeDateFormatting();
    for (final name in [
      HiveService.settingsBoxName,
      HiveService.trackerBoxName,
      HiveService.locationBoxName,
      HiveService.quranBookmarksBoxName,
    ]) {
      await Hive.openBox<dynamic>(name, bytes: Uint8List(0));
    }
    await HiveService.saveSetting('language', 'id');
  });

  tearDown(Hive.close);

  Future<void> show(WidgetTester tester, {String? missedYesterday}) async {
    final now = DateTime.now();
    final box = Hive.box<dynamic>(HiveService.trackerBoxName);
    for (var daysAgo = 0; daysAgo < 7; daysAgo++) {
      final day = DateTime(now.year, now.month, now.day - daysAgo);
      await box.put(
        dayKey(day),
        PrayerLogDto.fromEntity(
          PrayerLogEntity(
            date: day,
            prayers: {
              for (final prayer in prayers)
                prayer: daysAgo == 0
                    ? prayer == 'subuh'
                    : daysAgo > 1 || prayer != missedYesterday,
            },
          ),
        ).toJson(),
      );
    }
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          trackerTodayTimesProvider.overrideWithValue({
            for (final prayer in prayers)
              prayer: now.add(Duration(hours: prayer == 'subuh' ? -1 : 1)),
          }),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Consumer(
                builder: (context, ref, _) => TrackerInsightCard(
                  weeklyStatsAsync: ref.watch(trackerWeeklyStatsProvider),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('prayers still to come do not need focus', (tester) async {
    await show(tester);

    expect(find.text('100%'), findsNWidgets(5));
    expect(find.text('5,0/hari'), findsOneWidget);
    expect(find.text('Semua salat'), findsOneWidget);
    expect(find.text('Perlu fokus'), findsNothing);
    expect(find.textContaining('kuatkan'), findsNothing);
  });

  testWidgets('a prayer missed yesterday does', (tester) async {
    await show(tester, missedYesterday: 'ashar');

    expect(find.text('83%'), findsOneWidget);
    expect(find.text('100%'), findsNWidgets(4));
    expect(find.text('4,8/hari'), findsOneWidget);
    expect(find.text('Perlu fokus'), findsOneWidget);
    expect(find.textContaining('kuatkan Ashar'), findsOneWidget);
  });

  testWidgets('back in the app, the prayers begun since then count', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    DateTime at(int hour) => DateTime(today.year, today.month, today.day, hour);
    var now = at(12);
    await HiveService.saveSetting('onboarding_completed', true);
    await Hive.box<dynamic>(HiveService.trackerBoxName).put(
      dayKey(today),
      PrayerLogDto.fromEntity(
        PrayerLogEntity(date: today, prayers: const {'subuh': true}),
      ).toJson(),
    );
    tester.view.physicalSize = const Size(400, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> wait() async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    goRouter.go(AppRoutes.tracker);
    addTearDown(() => goRouter.go(AppRoutes.splash));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          trackerTodayTimesProvider.overrideWithValue({
            for (final prayer in prayers)
              prayer: at(prayer == 'subuh' ? 5 : 13),
          }),
        ],
        child: const SolatifyApp(),
      ),
    );
    await wait();
    expect(find.text('5,0/hari'), findsOneWidget);

    now = at(14);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await wait();
    expect(find.text('1,0/hari'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
