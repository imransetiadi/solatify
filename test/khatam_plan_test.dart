import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:solatify/core/backup/backup_service.dart';
import 'package:solatify/core/database/hive_service.dart';
import 'package:solatify/core/localization/app_localizations.dart';
import 'package:solatify/core/utils/calendar_days.dart';
import 'package:solatify/features/hijri_calendar/domain/entities/hijri_correction.dart';
import 'package:solatify/features/quran/data/bundled_quran.dart';
import 'package:solatify/features/quran/domain/juz.dart';
import 'package:solatify/features/quran/domain/khatam_plan.dart';
import 'package:solatify/features/quran/domain/models/quran_models.dart';
import 'package:solatify/features/quran/presentation/khatam_provider.dart';
import 'package:solatify/features/quran/presentation/quran_provider.dart';
import 'package:solatify/features/quran/presentation/screens/quran_home_screen.dart';
import 'package:solatify/features/settings/presentation/widgets/backup_section.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final start = DateTime(2027, 2, 8);

  /// Reads each day's part and returns how many juz each day had.
  List<int> readAlong(int days) {
    var plan = KhatamPlan(lastDay: addCalendarDays(start, days - 1));
    final perDay = <int>[];
    for (var i = 0; i < days; i++) {
      final today = addCalendarDays(start, i);
      final part = plan.partOn(today);
      if (part == null) break;
      perDay.add(part.juz.length);
      for (final juz in part.juz) {
        plan = plan.toggle(juz, today);
      }
    }
    expect(plan.isComplete, isTrue, reason: '$days days');
    return perDay;
  }

  test('doing each part finishes on time, whatever the length', () {
    for (final days in [1, 7, 20, 29, 30, 31, 60, 90]) {
      expect(readAlong(days).reduce((a, b) => a + b), 30);
    }
    expect(readAlong(30), everyElement(1));
    expect(readAlong(20).toSet(), {2, 1});
  });

  test('with more days than juz, a juz has several days', () {
    final plan = KhatamPlan(lastDay: addCalendarDays(start, 89));
    final part = plan.partOn(start)!;
    expect(part.juz, [1]);
    expect(part.dueBy, DateTime(2027, 2, 10));
  });

  test('a tick today does not add another juz to today', () {
    var plan = KhatamPlan(lastDay: addCalendarDays(start, 14));
    expect(plan.partOn(start)!.juz, [1, 2]);
    plan = plan.toggle(1, start);
    expect(plan.partOn(start)!.juz, [2]);
    plan = plan.toggle(2, start);
    expect(plan.partOn(start)!.juz, isEmpty);
    expect(plan.partOn(addCalendarDays(start, 1))!.juz, [3, 4]);
    // Taking a tick away brings the juz back.
    expect(plan.toggle(1, start).partOn(start)!.juz, [1]);
  });

  test('missed days are spread over the days that are left', () {
    final plan = KhatamPlan(lastDay: addCalendarDays(start, 29));
    expect(plan.partOn(addCalendarDays(start, 15))!.juz, [1, 2]);
    expect(plan.partOn(addCalendarDays(start, 29))!.juz, hasLength(30));
    // After the last day there is no part, but nothing is lost.
    expect(plan.partOn(addCalendarDays(start, 30)), isNull);
    expect(plan.juzLeft, 30);
  });

  test('juz read out of order are skipped', () {
    var plan = KhatamPlan(lastDay: addCalendarDays(start, 29));
    for (final juz in [1, 2, 30]) {
      plan = plan.toggle(juz, addCalendarDays(start, -1));
    }
    expect(plan.partOn(start)!.juz, [3]);
  });

  test('a stored plan reads back, and nonsense is left out', () {
    final plan = KhatamPlan(lastDay: start, finished: {3: start});
    final back = KhatamPlan.fromMap(plan.toMap())!;
    expect(back.lastDay, start);
    expect(back.finished, {3: start});
    expect(KhatamPlan.fromMap(null), isNull);
    expect(KhatamPlan.fromMap({'lastDay': 'soon'}), isNull);
    expect(
      KhatamPlan.fromMap({
        'lastDay': '2027-02-08',
        'finished': {'0': '2027-02-01', '31': '2027-02-01', 'x': 1, '4': 'y'},
      })!.finished,
      isEmpty,
    );
  });

  test('juz as text', () {
    expect(juzListText([5]), '5');
    expect(juzListText([5, 6]), '5, 6');
    expect(juzListText([4, 5, 6, 7, 9]), '4–7, 9');
  });

  test('the juz of a verse', () {
    expect(juzOf(1, 1), 1);
    expect(juzOf(2, 141), 1);
    expect(juzOf(2, 142), 2);
    expect(juzOf(2, 255), 3);
    expect(juzOf(114, 6), 30);
  });

  test('the end of Ramadan is offered from three months before', () {
    // On the Umm al-Qura calendar, Ramadan 1448 runs from 8 February
    // to 8 March 2027.
    final lastDay = DateTime(2027, 3, 8);
    expect(endOfRamadanNear(DateTime(2026, 11, 1)), isNull);
    expect(endOfRamadanNear(DateTime(2026, 12, 22)), lastDay);
    expect(endOfRamadanNear(DateTime(2027, 2, 20)), lastDay);
    expect(
      endOfRamadanNear(DateTime(2027, 2, 20), hijri: HijriCorrection(days: 1)),
      DateTime(2027, 3, 9),
    );
    // Too late to start a target for this one.
    expect(endOfRamadanNear(DateTime(2027, 3, 5)), isNull);
  });

  group('stored', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('khatam_');
      Hive.init(tempDir.path);
      for (final name in BackupService.boxNames) {
        await Hive.openBox<dynamic>(name);
      }
    });
    tearDown(() async {
      await Hive.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('moves to a new phone with the backup', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(khatamPlanProvider.notifier);
      await notifier.set(KhatamPlan(lastDay: start, finished: {7: start}));
      final backup = await const BackupService().export();
      await notifier.set(null);
      expect(
        Hive.box<dynamic>(HiveService.quranBookmarksBoxName).keys,
        isEmpty,
      );

      await const BackupService().restore(backup);
      refreshRestoredData(container.invalidate);
      expect(container.read(khatamPlanProvider)!.finished.keys, [7]);
      // The bookmarks share the box and are not disturbed by it.
      expect(container.read(quranBookmarksProvider).bookmarkedKeys, isEmpty);
    });
  });

  group('on the Quran screen', () {
    late List<Surah> surahs;
    setUpAll(() async {
      await initializeDateFormatting('id_ID');
      await initializeDateFormatting('en_US');
      surahs = await BundledQuran().surahList();
    });

    Future<List<String>> pumpHome(
      WidgetTester tester, {
      KhatamPlan? plan,
      Size size = const Size(390, 844),
      double textScale = 1,
      String language = 'id',
      QuranBookmarksState? bookmarks,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final opened = <String>[];
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const QuranHomeScreen()),
          GoRoute(
            path: '/quran/surah/:id',
            builder: (_, state) {
              opened.add(state.uri.toString());
              return const SizedBox();
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            surahListProvider.overrideWith((ref) => surahs),
            khatamPlanProvider.overrideWith((ref) => _InMemory(plan)),
            if (bookmarks != null)
              quranBookmarksProvider.overrideWith(
                (ref) => _Bookmarks(bookmarks),
              ),
          ],
          child: MaterialApp.router(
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
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return opened;
    }

    KhatamPlan planFor(int days, {Iterable<int> done = const []}) {
      final today = DateUtils.dateOnly(DateTime.now());
      return KhatamPlan(
        lastDay: addCalendarDays(today, days - 1),
        finished: {for (final juz in done) juz: addCalendarDays(today, -1)},
      );
    }

    testWidgets('set a target, tick a juz, remove and undo', (tester) async {
      await pumpHome(tester);
      expect(find.text('TARGET KHATAM'), findsNothing);
      await tester.tap(find.text('Juz'));
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNothing);
      await tester.tap(find.text('Buat target khatam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('30 hari'));
      await tester.pumpAndSettle();
      expect(find.text('Hari ini: juz 1'), findsOneWidget);
      expect(find.text('Buat target khatam'), findsNothing);

      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();
      expect(find.text('Bagian hari ini selesai'), findsOneWidget);
      expect(find.textContaining('1 dari 30 juz'), findsOneWidget);

      await tester.tap(find.byTooltip('Opsi target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus target'));
      await tester.pumpAndSettle();
      expect(find.text('TARGET KHATAM'), findsNothing);
      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 dari 30 juz'), findsOneWidget);

      // A new target ends the offer to bring the old one back.
      await tester.tap(find.byTooltip('Opsi target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus target'));
      await tester.pumpAndSettle();
      expect(find.text('Urungkan'), findsOneWidget);
      await tester.tap(find.text('Buat target khatam'));
      await tester.pumpAndSettle();
      expect(find.text('Urungkan'), findsNothing);
    });

    testWidgets('the card opens the juz to read', (tester) async {
      final opened = await pumpHome(tester, plan: planFor(29, done: [1]));
      await tester.tap(find.text('Hari ini: juz 2'));
      await tester.pumpAndSettle();
      expect(opened, ['/quran/surah/2?scroll_to=142']);
    });

    testWidgets('the card goes on where the reader left off', (tester) async {
      // Two juz a day; the reader is in the second.
      final opened = await pumpHome(
        tester,
        plan: planFor(14, done: [1, 2]),
        bookmarks: QuranBookmarksState(
          lastReadSurah: 4,
          lastReadVerse: 5,
          bookmarkedKeys: {},
        ),
      );
      await tester.tap(find.text('Hari ini: juz 3, 4'));
      await tester.pumpAndSettle();
      expect(opened, ['/quran/surah/4?scroll_to=5']);
    });

    testWidgets('a new length keeps the ticks', (tester) async {
      await pumpHome(tester, plan: planFor(0, done: [1, 2]));
      // The last day was yesterday: what is left, without a date.
      expect(find.text('Sisa 28 juz'), findsOneWidget);
      expect(find.text('2 dari 30 juz'), findsOneWidget);
      await tester.tap(find.byTooltip('Opsi target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ubah target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('30 hari'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 dari 30 juz · Sampai'), findsOneWidget);
      expect(find.text('Hari ini: juz 3'), findsOneWidget);
    });

    testWidgets('all done, then a new round starts empty', (tester) async {
      await pumpHome(
        tester,
        plan: planFor(5, done: [for (var juz = 1; juz <= 30; juz++) juz]),
        language: 'en',
      );
      expect(find.text('All 30 juz are done'), findsOneWidget);
      await tester.tap(find.byTooltip('Target options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('60 days'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0 of 30 juz'), findsOneWidget);
      expect(find.textContaining('Juz 1, until'), findsOneWidget);
    });

    testWidgets('fits a small phone with large text', (tester) async {
      await pumpHome(
        tester,
        plan: planFor(3, done: [1, 5, 9]),
        size: const Size(320, 568),
        textScale: 1.5,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Juz'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

/// Keeps the plan without a box to write to.
class _InMemory extends KhatamPlanNotifier {
  _InMemory(KhatamPlan? plan) {
    state = plan;
  }

  @override
  Future<void> set(KhatamPlan? plan) async => state = plan;
}

class _Bookmarks extends QuranBookmarksNotifier {
  _Bookmarks(QuranBookmarksState bookmarks) {
    state = bookmarks;
  }
}
